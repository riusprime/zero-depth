class_name ViewBuildQueue
extends RefCounted
## v0.8.0 N12 (owner O70: "the loading screens still freeze the game … it should be like a surely animation where
## things move and then open it, but never stop moving or freezing"; docs/roadmap/v0.8.0/evidence/LOADS_NO_FREEZE.md):
## a floor's view built as a queue of jobs, so a load can spread it over frames while the loading cover keeps moving.
## - add(): a main-thread job. add_worker(): isolated work (pure data or private detached nodes,
##   no active scene tree or live state). The next job waits for the task to finish.
## - add_next(): from inside a running job, a job that runs right after it (a build that learns its own parts as it
##   goes: each room's crystals, each piece of a wall mesh), in the order added.
## - step(budget_ms): runs main-thread jobs until the budget is spent (a job is never cut: one longer than the budget
##   runs alone in its frame), or starts / waits on a worker job; true when the queue is done. CoverLoads calls it
##   once a frame behind the cover.
## - add_next_paced(): a job whose cost lands on the frame after it (an effect's first draw compiles its pipelines):
##   after a frame under PACED_SLOW_MS up to a batch of them start (the batch doubling after each quick frame, up to
##   PACED_MAX); after a slower frame none starts and the batch halves (PACED_HOLD_MAX slow frames in a row at most),
##   so those draws are spread over the frames and the cover keeps moving.
## - run_all(): every job now, in order, on the calling thread (a worker job too): the one-call build the tools, the
##   tests and WorldViewRoot.setup() use. The jobs and their order are the same either way, so a view built in slices
##   is the view built in one call.
## Any view builder can join the queue (StageView's parts, a wall-mesh builder): it only adds jobs.

enum Work { MAIN, CPU, READ, STARTED }

const AssetJob := preload("../asset_job.gd")

## add_next_paced()'s pacing: a frame over PACED_SLOW_MS starts none; a batch is PACED_MAX at most.
const PipelinePace := preload("pipeline_pace.gd")
const PACED_SLOW_MS := 25.0
const PACED_MAX := 2
const PACED_HOLD_MAX := 2

## The load probe's frame breakdown: the frame the last step() ran on, how long it took and which jobs
## ran in it (a tool reads them; nothing in the game does). kept only while `probe` is on (the load probe
## turns it on; off in the game).
static var probe := false
static var probe_frame := -1
static var probe_step_ms := 0.0
static var probe_jobs := PackedStringArray()

## Milliseconds per job name (summed when a name repeats), and the longest single main-thread job.
var ms := {}
var longest_ms := 0.0
var longest := ""
## Frames step() was called on (the frames the build was spread over), and the longest time one call took.
var steps := 0
var longest_step_ms := 0.0
var _jobs: Array[Dictionary] = []
var _next := 0
## The jobs run and dropped (_release).
var _ran := 0
var _insert_at := -1
var _task := AssetJob.new()
var _task_from := 0
var _task_name := ""
var _paced_batch := 1
var _paced_left := 0
var _paced_held := 0
var _last_step_us := 0
var _graphics: PipelinePace
var _graphics_from := 0
var _graphics_name := ""


func add(job_name: String, job: Callable) -> void:
	_push({"name": job_name, "job": job, "work": Work.MAIN})


func add_worker(job_name: String, job: Callable) -> void:
	_push({"name": job_name, "job": job, "work": Work.CPU})


## Take ownership of a pool task that started in parallel with earlier jobs.
## A newer pool task cannot wait for an unfinished older one (ERR_BUSY).
## Poll it here between frames, then collect it on the queue's owner.
func add_started_worker(job_name: String, task_id: int) -> void:
	assert(task_id >= 0)
	_push({"name": job_name, "work": Work.STARTED, "task_id": task_id})


## RendererDummy has no rendering thread to serialize mesh allocation with
## the tree's cleanup. Keep these jobs on its owner in headless tests.
func add_render(job_name: String, job: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		add(job_name, job)
	else:
		_push({"name": job_name, "job": job, "work": Work.READ})


## From inside a running job: `job` runs right after it (after any added before it the same way).
func add_next(job_name: String, job: Callable) -> void:
	_insert(job_name, job, Work.MAIN)


func add_next_worker(job_name: String, job: Callable) -> void:
	_insert(job_name, job, Work.CPU)


## Same ownership rule for nested jobs that make meshes or materials.
func add_next_render(job_name: String, job: Callable) -> void:
	_insert(job_name, job, Work.MAIN if DisplayServer.get_name() == "headless" else Work.READ)


## End the slice after activating a new camera or render target. The next
## slice then sees its real cost, even if allocation was deferred until draw.
func add_next_draw(job_name: String, job: Callable, paced := false) -> void:
	_insert(job_name, job, Work.MAIN, paced, true)


## Submit the hidden surfaces now. Give queued pipeline compilation jobs
## time to finish before the first full draw. Synchronous tools never poll.
func add_next_graphics(job_name: String) -> void:
	if steps > 0 and PipelinePace.supported():
		add_next_draw(job_name, _begin_graphics.bind(job_name))


func _begin_graphics(job_name: String) -> void:
	_graphics = PipelinePace.new()
	_graphics_from = Time.get_ticks_usec()
	_graphics_name = job_name


func add_next_paced(job_name: String, job: Callable) -> void:
	_insert(job_name, job, Work.MAIN, true)


func done() -> bool:
	return _next >= _jobs.size() and not _task.active() and _graphics == null


func size() -> int:
	return _ran + _jobs.size()


## Runs jobs for about `budget_ms` of this frame; true when every job ran.
func step(budget_ms: float) -> bool:
	steps += 1
	var from := Time.get_ticks_usec()
	if probe:
		probe_jobs = PackedStringArray()
	_pace(from)
	var out := _step(budget_ms, from)
	var took := (Time.get_ticks_usec() - from) / 1000.0
	longest_step_ms = maxf(longest_step_ms, took)
	if probe:
		probe_frame = Engine.get_process_frames()
		probe_step_ms = took
	return out


func _step(budget_ms: float, from: int) -> bool:
	if _graphics != null:
		if not _graphics.ready(ViewWarmup.active_workers()):
			if probe:
				probe_jobs.append("wait:" + _graphics_name)
			return false
		_note(_graphics_name, _graphics_from, false)
		_graphics = null
	while true:
		if _task.active():  # a worker job may still be adding jobs: the list is not read until it is done
			if _task.pending():
				if probe:
					probe_jobs.append("wait:" + _task_name)
				return false
			_task.finish()
			_insert_at = -1
			_note(_task_name, _task_from, false)
			_next += 1
			continue
		if _next >= _jobs.size():
			break
		var j := _jobs[_next]
		if j.get("paced", false):
			if _paced_left <= 0:
				return false  # the next frame
			_paced_left -= 1
		if j["work"] != Work.MAIN:
			_task_from = Time.get_ticks_usec()
			_task_name = j["name"]
			_insert_at = _next + 1
			if j["work"] == Work.STARTED:
				_task.adopt(j["task_id"])
				continue  # Poll now. A warm load may already have the result.
			_task.start(j["job"], _task_name, j["work"] == Work.READ)
			return false
		_run(j)
		if j.get("draw", false):
			break
		if (Time.get_ticks_usec() - from) / 1000.0 >= budget_ms:
			break
	if done():
		_release()
	return done()


## How many paced jobs this step may start, from the time since the last step (the last frame, its draw included).
func _pace(now_us: int) -> void:
	var frame_ms := (now_us - _last_step_us) / 1000.0 if _last_step_us > 0 else 0.0
	_last_step_us = now_us
	# A stable 30 FPS cap is not a slow draw. A budget miss suspends work
	# briefly, even on a display whose refresh rate we cannot query.
	if frame_ms > slow_frame_ms() and _paced_held < PACED_HOLD_MAX:
		_paced_held += 1
		_paced_batch = maxi(1, int(_paced_batch / 2.0))
		_paced_left = 0
		return
	_paced_held = 0
	_paced_left = _paced_batch
	_paced_batch = mini(PACED_MAX, _paced_batch * 2)


## A 30 FPS cap is an ordinary 33 ms cadence for both the title and floor
## queues. Allow 15 percent timing jitter before reducing a batch.
static func slow_frame_ms() -> float:
	if Engine.max_fps > 0:
		return maxf(PACED_SLOW_MS, 1150.0 / Engine.max_fps)
	return PACED_SLOW_MS


## Every job left, now and on this thread.
func run_all() -> void:
	while _next < _jobs.size():
		_run(_jobs[_next])
	_release()


## A tool that owns its view throughout construction can split run_all()
## across frames. No handover to new workers. Like run_all(), never mix
## this with step() on the same queue. Even a zero budget runs one job.
func run_owner_slice(budget_ms: float) -> bool:
	var deadline := Time.get_ticks_usec() + int(1000.0 * budget_ms)
	while _next < _jobs.size():
		var j := _jobs[_next]
		_run(j)
		if j.get("draw", false) or Time.get_ticks_usec() >= deadline:
			break
	if done():
		_release()
	return done()


## The jobs that ran are dropped. A job is a Callable that may bind this queue (WorldViewRoot's
## pack warm-up, StageKit's kit) and the view's reader: kept, they made a cycle (queue -> job -> queue) that held the
## reader, and so the floor's whole World, after its view was freed.
func _release() -> void:
	_ran += _jobs.size()
	_jobs.clear()
	_next = 0


func _run(j: Dictionary) -> void:
	var t := Time.get_ticks_usec()
	_insert_at = _next + 1
	if j["work"] == Work.STARTED:  # Synchronous run_all().
		_task.adopt(j["task_id"])
		_task.finish()
	else:
		(j["job"] as Callable).call()
	_insert_at = -1
	_note(j["name"], t, j["work"] == Work.MAIN)
	if probe and OS.get_thread_caller_id() == OS.get_main_thread_id():
		probe_jobs.append("%s:%.0f" % [j["name"], (Time.get_ticks_usec() - t) / 1000.0])
	_next += 1


func _push(j: Dictionary) -> void:
	_jobs.append(j)


func _insert(
	job_name: String, job: Callable, work: Work, paced: bool = false, draw := false
) -> void:
	var j := {"name": job_name, "job": job, "work": work, "paced": paced, "draw": draw}
	if _insert_at < 0:  # not inside a job: at the end
		_push(j)
		return
	_jobs.insert(_insert_at, j)
	_insert_at += 1


func _note(job_name: String, since: int, main_thread: bool) -> void:
	var took := (Time.get_ticks_usec() - since) / 1000.0
	ms[job_name] = float(ms.get(job_name, 0.0)) + took
	if main_thread and took > longest_ms:
		longest_ms = took
		longest = job_name
