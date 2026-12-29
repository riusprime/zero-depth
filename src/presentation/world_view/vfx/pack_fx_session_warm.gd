class_name PackFxSessionWarm
extends Node
## The VFX pack's warm-up, once a session, from Main's arrival (instead of one spawn per effect behind every floor's
## loading cover, which froze the cover for 0.5 s a frame and made a load 3-4 times longer).
## - The effect scenes are queued (PackFx.request_scenes), read on loader threads a few at a time (PackFx.pump_requests,
##   every frame here) and kept for the session (PackFx keeps them: a scene that is let go takes its compiled shaders
##   with it).
## - Drawing (`draws`, a first launch: BootSplash holds the title until boot_warm_progress() is 1): a tiny off-screen
##   SubViewport with its own World3D and a camera holds a PackFx. The ids no floor has warmed yet are spawned in front
##   of the camera (PackFx.warm) and go back to their pool two frames later; the frame that draws one compiles its
##   shaders and pipelines. Paced so the load is level, not a burst: after a quick frame (under SLOW_MS) a batch of ids
##   starts, the batch doubling after each quick frame up to BATCH_MAX, the spawning stopping after SPAWN_BUDGET_MS of
##   the frame, only while the id's family has room; after a slow frame (the last batch compiling) none starts and the
##   batch halves, HOLD_MAX slow frames in a row at most.
## - Reading only (a later launch, the menu up): the scenes are read and nothing is drawn. Even made from the driver's
##   cache, a first draw's pipelines held a menu frame for 40-110 ms, so the first floor's load draws them under its
##   cover instead (WorldViewRoot's paced pack warm-up, PackFx.pending_warm_ids).
## - A floor that loads before this is done warms only what is left (PackFx.pending_warm_ids).
## Cosmetic only: nothing here reads or writes the sim.

## Once every id is warmed, the viewport stops after this many frames (the last ones drawn and back in their pool).
const STEP_FRAMES := 4
const SLOW_MS := ViewBuildQueue.PACED_SLOW_MS
const SPAWN_BUDGET_MS := 6.0
const BATCH_MAX := 2
## The title splash waits for this group's jobs (the app's boot scene names the same group).
const BOOT_GROUP := &"boot_warm"
const HOLD_MAX := ViewBuildQueue.PACED_HOLD_MAX
const VIEW_SIZE := Vector2i(96, 96)

## Tests: start() adds the warm-up without a renderer too.
static var headless_too := false

## False: the scenes are read, no id is drawn (the first floor's cover draws them).
var draws := true
var fx: PackFx = null
var _viewport: SubViewport = null
var _camera: Camera3D = null
var _todo: Array[StringName] = []
var _frame := 0
var _batch := 1
var _held := 0
var _last_us := 0
## The ids left when it started (boot_warm_progress).
var _total := 1
var _prepare: ViewBuildQueue.PipelinePace
var _two_pass := false


## Adds the warm-up to `parent` (Main, at boot) in PackFx.warm_mode "menu", when it is wanted(); `p_draws` false
## reads the scenes only. Returns it (null: not wanted).
static func start(parent: Node, p_draws: bool = true) -> PackFxSessionWarm:
	if PackFx.warm_mode != &"menu" or not (wanted() or (headless_too and PackFx.available())):
		return null
	var w := PackFxSessionWarm.new(p_draws)
	parent.add_child(w)
	return w


## False without a renderer (the headless tests) or without the pack's table.
static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and PackFx.available()


func _init(p_draws: bool = true) -> void:
	draws = p_draws


func _ready() -> void:
	name = "PackFxSessionWarm"
	add_to_group(BOOT_GROUP)
	PackFx.request_scenes(not draws)
	_last_us = Time.get_ticks_usec()
	if not draws:
		return
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.msaa_3d = get_tree().root.msaa_3d
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 8.0
	_viewport.add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 10.0, 10.0), Vector3.ZERO)
	fx = PackFx.new()
	fx.camera = _camera
	_viewport.add_child(fx)
	_todo = fx.pending_warm_ids()
	_total = maxi(1, _todo.size())
	_two_pass = not _todo.is_empty() and ViewBuildQueue.PipelinePace.supported()
	if _two_pass:
		# Register the effects before rendering them. This gives the driver
		# the entire read pass to build the initial surface pipelines.
		_prepare = ViewBuildQueue.PipelinePace.new()
		fx.hide()


func _exit_tree() -> void:
	if _prepare != null:
		_prepare.finish()
	# A direct SceneTree.quit() can skip Main's window-close notification.
	# Collect outstanding scene reads before ResourceLoader tears down.
	PackFx.finish_reads()


## On the title timeout, stop drawing and leave the remaining ids for
## the first floor. An outstanding probe must release its workers first.
func boot_warm_finish() -> bool:
	if _prepare != null:
		if _prepare.pending():
			return false
		_prepare.finish()
		_prepare = null
	_todo.clear()
	if PackFx.requests_queued():
		PackFx.request_scenes(true)
	return true


func done() -> bool:
	return _prepare == null and _todo.is_empty()


## 0 to 1 for the title splash: the share of the ids warmed; 1 once no id is left and no scene waits to be read.
func boot_warm_progress() -> float:
	if done() and not PackFx.requests_queued():
		return 1.0
	var share := 1.0 - float(_todo.size()) / float(_total)
	if _two_pass:
		share = share * 0.6 if _prepare != null else 0.6 + share * 0.4
	return clampf(share, 0.0, 0.99)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_us) / 1000.0
	_last_us = now
	if DisplayServer.get_name() == "headless" and not ViewWarmup.common_done():
		return  # Let the model job finish writing the dummy renderer's material pool.
	PackFx.pump_requests()
	if _todo.is_empty() and _prepare != null:
		if not fx._warm_nodes.is_empty() or not _prepare.ready(ViewWarmup.active_workers()):
			return
		_prepare = null
		fx.show()
		_todo = fx.pending_warm_ids()
	if _todo.is_empty():
		# DRAW_CALLS.md: the last effect drawn and back in its pool, the viewport stops rendering (it
		# rendered its empty world every frame of the session, a whole extra 3D pass). The scenes no id still
		# needed go on being read until the queue is empty.
		_frame += 1
		if _frame % STEP_FRAMES == 0:
			if _viewport != null:
				_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			set_process(PackFx.requests_queued())
		return
	if frame_ms > ViewBuildQueue.slow_frame_ms() and _held < HOLD_MAX:
		_held += 1
		_batch = maxi(1, int(_batch / 2.0))
		return
	_held = 0
	_step(now)
	_batch = mini(BATCH_MAX, _batch * 2)


## Up to `_batch` ids whose scenes are read, in the table's order, while their family has room (PackFx.cap_for: an
## id spawned past it would push out one not drawn yet), until SPAWN_BUDGET_MS of this frame is spent.
func _step(from_us: int) -> void:
	var def := PackFx.shared_def()
	var room := {}
	var n := 0
	var i := 0
	while i < _todo.size() and n < _batch:
		var id: StringName = _todo[i]
		if not PackFx.scenes_ready(id):
			return  # the reads go in the table's order: none after this one is read either
		var family: StringName = def.families[def.row(id)]
		if not room.has(family):
			room[family] = fx.cap_for(family) - fx.live_count(family)
		if int(room[family]) <= 0:
			i += 1
			continue
		room[family] = int(room[family]) - 1
		_todo.remove_at(i)
		if not PackFx.is_warmed(id):
			fx.warm(id, _prepare == null)
			n += 1
		if (Time.get_ticks_usec() - from_us) / 1000.0 > SPAWN_BUDGET_MS:
			return
