class_name CoverLoads
extends RefCounted
## v0.8.0 N3 (owner O45: "we have to add loading screens so the game does not freeze when you start the game and take a
## portal"; docs/roadmap/v0.8.0/evidence/N3_RING_AND_LOADING.md): how Main runs a floor load behind the LoadingCover.
## - behind(): a load from a menu (a new run, Continue, Restart): the screen goes black with the corner mark at once,
##   COVER_FRAMES frames draw it, then the work (the floor build) runs and the cover fades out on what it built;
## - closing(): each tick of the hero's way into a portal that leads to another floor, the portal's iris closes;
## - portal(): the portal was taken: the iris closes all the way, the old floor holds, one frame draws the closed
##   cover, then the next floor loads under it (Main._floor_live opens it on the new floor).
## A load asked while another waits or runs is dropped (a second press of Play, Continue or Restart).
## v0.8.0 N12 (owner O70: "the loading screens still freeze the game … it should be like a surely animation where
## things move and then open it, but never stop moving or freezing"; evidence/LOADS_NO_FREEZE.md): the work never
## holds a frame: on_worker() runs the World's build in the background and build_view() runs the view's
## build in slices of VIEW_BUDGET_MS a frame (ViewBuildQueue), so the cover and its mark are drawn moving on every
## frame of the load. `phases` keeps the last load's timings (ms) and `frames` its frames, for the load probe.

## A load behind the cover finished (the new floor is live, its first tick not yet stepped).
signal finished

const AssetJob := preload("res://src/presentation/asset_job.gd")
const COVER_FRAMES := 2
## The iris starts closing at this part of the hero's way in (BossFlow's enter progress).
const PORTAL_COVER_FROM := 0.55
## The view's build takes about this much of each frame (a job is never cut; the longest are ~30-45 ms).
const VIEW_BUDGET_MS := 6.0
## An old floor's view (thousands of nodes; ~100 ms to free in one frame) is freed this long a frame.
const FREE_BUDGET_MS := 2.5

## The load probe's frame breakdown: the frame free_slowly() last ran a slice on, the slice's time and the
## nodes it freed (a tool reads them; nothing in the game does). kept only while `probe` is on (the probe
## turns it on; off in the game).
static var probe := false
static var probe_free_frame := -1
static var probe_free_ms := 0.0
static var probe_freed := 0

var cover := LoadingCover.new()
var waiting := false
var stopping := false
var skip_icons := Semaphore.new()
## The last load's timings in ms (the World on its worker, each view job, the longest view job) and the
## frames drawn while it ran.
var phases := {}
var frames := 0
var preparing_hall := false
var prepared_hall: HubSession
var _content: ContentRepository
var _running := false
var _retiring := 0
var _previews: Array[BuildPicker.PortalActors] = []


## A load waits for its cover or is running.
func busy() -> bool:
	return waiting or _running


## A window close never interrupts a resource in use. Workers reach their
## handoff point while the scene tree keeps rendering the cover.
func stop(tree: SceneTree) -> void:
	stopping = true
	skip_icons.post()
	ViewWarmup.stop_boot()
	while busy() or preparing_hall or _retiring > 0 or not ViewWarmup.common_done():
		await tree.process_frame


## Covers the screen black now, lets COVER_FRAMES frames draw it, then runs `work` (awaited: a load over frames) and
## fades out over `fade_s`.
func behind(tree: SceneTree, ui: Node, work: Callable, fade_s: float, hall := false) -> void:
	if busy() or stopping:
		return
	waiting = true
	cover.cover_now(LoadingCover.Style.BLACK)
	ui.move_child(cover, ui.get_child_count() - 1)
	for k in COVER_FRAMES:
		await tree.process_frame
	while (
		not stopping
		and (preparing_hall or not (ViewWarmup.hall_ready() if hall else ViewWarmup.common_done()))
	):
		await tree.process_frame
	waiting = false
	if stopping:
		return
	await _run(work)
	# A subscriber to finished can also close the game or release the whole UI.
	if not stopping and is_instance_valid(cover):
		cover.unveil(fade_s)


## Continue, a change to the profile, or entering a different mode can
## bypass the prepared hall completely.
func drop_hall(tree: SceneTree) -> void:
	if prepared_hall != null:
		retire(tree, prepared_hall)
		prepared_hall = null


## Called by the first-launch worker only. Readers wait for hall_ready
## or common_done, which join that worker before publishing its results.
func prefetch_content() -> void:
	_content = ContentRepository.load_all()


func read_content(tree: SceneTree) -> ContentRepository:
	if _content == null or not _content.current():
		var result := []
		await on_worker(
			tree, func() -> void: result.append(ContentRepository.load_all()), "content"
		)
		_content = result[0]
	return _content


func build_plan(tree: SceneTree, plan: FloorPlan) -> void:
	# Only definitions are shared. FloorPlan still generates a fresh world
	# from the chosen seed, carried run state, and optional resume payload.
	if _content != null and _content.current() and plan.repo == null:
		plan.repo = _content
	await on_worker(tree, plan.build, "world")
	_content = plan.repo


## The hero's way into a portal (one tick): the iris closes in the portal's style, when a floor load follows.
func closing(reader: WorldReader) -> void:
	var going := reader.portal_enter_progress()
	if going >= 0.0 and reader.portal_loads():
		cover.set_closing(
			LoadingCover.portal_style(reader),
			(going - PORTAL_COVER_FROM) / (1.0 - PORTAL_COVER_FROM)
		)


## The portal was taken: closes the cover, holds `driver`, waits one drawn frame, then runs `next` (the next floor,
## awaited) unless the floor was left meanwhile (`still` false).
func portal(tree: SceneTree, ui: Node, driver: SimDriver, next: Callable, still: Callable) -> void:
	if busy() or stopping:
		return
	waiting = true
	driver.paused = true
	cover.set_closing(LoadingCover.portal_style(driver.reader), 1.0)
	ui.move_child(cover, ui.get_child_count() - 1)
	await tree.process_frame
	waiting = false
	if not stopping and still.call():
		await _run(next)


## A warm repository avoids reading files but world generation still
## takes hundreds of milliseconds. Keep it off the renderer's pool too.
func on_worker(tree: SceneTree, job: Callable, label: String) -> void:
	var from := Time.get_ticks_usec()
	var task := AssetJob.new()
	task.start(job, label)
	while task.pending():
		await tree.process_frame
	task.finish()
	phases[label] = (Time.get_ticks_usec() - from) / 1000.0


## Runs the view's build queue VIEW_BUDGET_MS a frame until it is done, then lets one frame draw before
## the floor goes live (the HUD and the input are made in a frame of their own).
func build_view(tree: SceneTree, q: ViewBuildQueue) -> void:
	var from := Time.get_ticks_usec()
	# CPU-only plan generation overlaps retirement. Never allocate new
	# renderer resources on a worker while the old pools are being destroyed.
	while _retiring > 0:
		await tree.process_frame
	# At a 30 FPS cap, use part of the wait for the next frame to finish
	# more CPU jobs. Keep the same draw boundaries and paced GPU batches.
	var budget := frame_budget(VIEW_BUDGET_MS)
	q.adapt()
	while not q.step(budget):
		await tree.process_frame
	await tree.process_frame
	_previews.clear()
	for k: String in q.ms:
		phases["view:" + k] = q.ms[k]
	phases["view_longest_job"] = q.longest_ms
	phases["view_longest_step"] = q.longest_step_ms
	phases["view_frames"] = q.steps
	var delays := q.delays()
	if not delays.is_empty():
		phases["view_pressure_frames"] = delays.pressure_frames
		phases["view_render_lag_peak"] = delays.peak_lag_ms
		phases["view_longest_frame"] = delays.peak_ms
		if not delays.after.is_empty():
			phases["view_longest_after:" + str(delays.after)] = delays.peak_ms
	phases["view"] = (Time.get_ticks_usec() - from) / 1000.0


## A Continue may restore a fight with no arrival sequence. The first HUD draw
## and release of the hidden shader samples can otherwise advance that fight
## by several catch-up ticks while the screen is black. Pay for those renders
## under the existing cover, before sampling a single command or stepping AI.
func finish_view(tree: SceneTree, driver: SimDriver, black: float, portal: float) -> void:
	var start := Time.get_ticks_usec()
	var enabled := driver.is_physics_processing()
	driver.set_physics_process(false)
	for i in ShaderWarmup.FRAMES + 1:
		await tree.process_frame
		if stopping or not is_instance_valid(driver) or not driver.is_inside_tree():
			return
	driver.set_physics_process(enabled)
	phases["first_draws"] = (Time.get_ticks_usec() - start) / 1000.0
	unveil_floor(black, portal)


func unveil_floor(black: float, portal: float) -> void:
	if not cover.showing():
		cover.cover_now(LoadingCover.Style.BLACK)
	cover.unveil(portal if cover.style != LoadingCover.Style.BLACK else black)


## Remove the old scene before building its replacement. A portal replaces
## a hall or a floor under cover, so both can share the same teardown budget.
func retire(tree: SceneTree, root: Node) -> void:
	if root.get_parent() != null:
		root.get_parent().remove_child(root)
	if busy():
		free_slowly(tree, root)
	else:
		root.queue_free()


## Frees `root` (out of the tree already) FREE_BUDGET_MS a frame, its deepest nodes first.
func free_slowly(tree: SceneTree, root: Node) -> void:
	_retiring += 1
	var stack: Array[Node] = [root]
	var budget := frame_budget(FREE_BUDGET_MS)
	# Detaching the old scene already costs a frame. Start freeing on the next.
	await tree.process_frame
	# Retain the four detached portraits until the new view has rendered.
	# Releasing them while their pipelines compile can block the main thread.
	# They stay outside the tree and draw nothing during the build.
	if root is HubSession and _running:
		_previews.append((root as HubSession).portal_actors)
	while not stack.is_empty():
		var from := Time.get_ticks_usec()
		probe_freed = 0
		while not stack.is_empty() and (Time.get_ticks_usec() - from) / 1000.0 < budget:
			var n: Node = stack.back()
			if n.get_child_count() > 0:
				var c := n.get_child(n.get_child_count() - 1)
				n.remove_child(c)
				stack.append(c)
			else:
				stack.pop_back()
				if n is PackFx:
					stack.append_array((n as PackFx)._release_idle())
				n.free()
				probe_freed += 1
		if probe:
			probe_free_frame = Engine.get_process_frames()
			probe_free_ms = (Time.get_ticks_usec() - from) / 1000.0
		if not stack.is_empty():
			await tree.process_frame
	_retiring -= 1


static func frame_budget(base: float) -> float:
	if Engine.max_fps <= 0:
		return base
	return base * clampf(60.0 / Engine.max_fps, 1.0, 2.0)


func _run(work: Callable) -> void:
	_running = true
	phases = {}
	var from := Time.get_ticks_usec()
	var start_frame := Engine.get_process_frames()
	await work.call()
	_previews.clear()  # A rejected save can return without building a view.
	frames = Engine.get_process_frames() - start_frame
	phases["total"] = (Time.get_ticks_usec() - from) / 1000.0
	_running = false
	finished.emit()
