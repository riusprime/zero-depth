class_name BootSplash
extends CanvasLayer
## The game's first scene: the title (the owner's menu logo on the loading cover's ink, the same picture as
## project.godot's boot splash) over everything until the menu is ready, so the menu is smooth from its first frame.
## - main.tscn loads on a loader thread: loading it compiles every script of the game (about 8 s in the Windows
##   export, one core); read on the main thread, that held the window with no frame drawn, so Windows showed it as not
##   responding. Here the window keeps drawing and answering.
## - Then Main goes in under the title and the warm-up jobs run: every node in WARM_GROUP (the effect pack's warm-up,
##   PackFxSessionWarm; the run's model files, BootWarm). Each answers boot_warm_progress() (0 to 1) and paces its own
##   work, so the load stays level instead of compiling everything in one burst on the menu's first frames.
## - A first launch (cold: no marker of this build, or no shader cache) holds the title until every job is done and
##   the frames have settled, then writes the marker. With a cold cache the first menu frames
##   compile shaders for hundreds of ms each, and the jobs' compiles would land on the menu.
## - A later launch (warm: the marker names this build and its GPU) lifts as soon as the frames under the title have
##   settled; the jobs go on behind the menu, each paced by its own rule, so the menu comes about as early as it did
##   before the hold. The effect job only reads its scenes there (Main starts it so): a first draw's pipelines, even
##   from the cache, held a menu frame for 40-110 ms, so the first floor's load draws them under its cover. A run
##   started meanwhile waits for the model job behind its loading cover (ViewWarmup.common_done).
## A thin bar under the logo fills as the work goes (no text). Input waits until the title is gone.
## This script names no game class: the boot scene compiles nothing of the game before its first frame.
## App only: nothing here reads or writes the sim.

## TAIL: a warm launch's title is gone (hidden, input passes) while the jobs finish behind the menu.
enum Phase { LOAD, WARM, FADE, TAIL }

const MacMetal := preload("res://src/presentation/mac_metal.gd")
const AssetJob := preload("res://src/presentation/asset_job.gd")
const PipelinePace := preload("res://src/presentation/world_view/pipeline_pace.gd")
const MAIN := "res://src/app/main.tscn"
const STUDIO := "res://src/app/studio/review_room.tscn"
const LOGO := "res://assets/ui/menu/logo.png"
## Started once Main is in the tree (BootWarm.start), loaded by path for the reason above.
const BOOT_WARM := "res://src/app/boot_warm.gd"
const WARM_GROUP := &"boot_warm"
## The logo's width on the 1920 x 1080 base, as scripts/art/make_boot_splash.gd draws it into the boot splash.
const LOGO_W := 640.0
const INK := Color("#070913")  # AstralChrome.INK, the loading cover's
const BAR_TRACK := Color("#6E76A0", 0.28)  # AstralCardArt.LINE
const BAR_FILL := Color("#E4E6FF", 0.9)  # AstralCardArt.LINE_HI
const BAR_W := 320.0
const BAR_H := 2.0
## The bar's gap under the logo.
const BAR_GAP := 36.0
## The bar's share for reading main.tscn; the warm-up jobs fill the rest.
const LOAD_SHARE := 0.4
## How fast the bar catches up with the work (share of the gap a second), so it moves smoothly.
const BAR_EASE := 6.0
## Every job done, the title waits for this many frames in a row under SETTLE_MS: a menu frame still compiling
## something (hundreds of ms on a cold cache) is drawn under the title, not on the menu.
const SETTLE_FRAMES := 20
const SETTLE_MS := 40.0
## A slow display can miss 20 consecutive fast frames forever, even when idle.
const SETTLE_MAX_MS := 1500
## After this long, release optional work to the background at the next safe handoff.
const HOLD_MAX_MS := 120000
const FADE_S := 0.3
const LAYER := 128
## The engine's shader cache folder (rendering/shader_compiler/shader_cache): gone means every shader compiles again.
const SHADER_CACHE := "user://shader_cache"

## The first launch's marker: the build and the GPU a complete warm-up ran on (the tests point it elsewhere).
static var marker_path := "user://boot_warm.cfg"

## The main scene once it is in the tree (tests).
var main: Node = null
var phase := Phase.LOAD
## This launch found its marker (is_warm_start): the title lifts once the menu is ready, not once the jobs are done.
var warm_start := false
## The bar's shown fill, 0 to 1 (never goes back).
var shown := 0.0
var _target := 0.0
var _reading_scene := true
var _studio := false
var _task := AssetJob.new()
var _menu_programs := PipelinePace.new()
var _pending: Array = []
var _material_jobs: Array[Callable] = []
var _frame: Control = null
var _fill: ColorRect = null
var _glint: ColorRect
var _sweep: TextureRect
var _pulse := 0.0
var _jobs := {}  # instance id -> the job's last progress (a job that freed itself counts as done)
var _job_nodes := {}  # instance id -> the job
var _names := {}  # instance id -> the job's node name
var _done_ms := {}  # a job's node name -> when it was done (the measuring runs' stdout line)
var _settled := 0
var _ready_since := -1
var _last_us := 0
var _warm_from_ms := 0
var _main_ms := 0
var _lift_ms := 0
var _fade := 0.0


func _ready() -> void:
	layer = LAYER
	var models := OS.get_cmdline_user_args().has("--model-trial")
	if models or OS.get_cmdline_user_args().has("--studio-review"):
		_studio = true
		_build()
		_last_us = Time.get_ticks_usec()
		if models:
			# The trial loads the character rigs immediately. Initialize them on
			# the main thread after the cover has drawn, even with an empty cache.
			set_process(false)
			await get_tree().process_frame
			_read_scene(_pending, "res://src/app/character_trial/trial.tscn")
			_load_menu()
		else:
			_start_boot_read(STUDIO, "Studio review")
		return
	# Explicit preview launches only. Load by path to leave normal boots
	# independent of presentation scripts until the background read.
	if OS.get_cmdline_user_args().has("--art-review"):
		set_process(false)
		set_process_input(false)
		var review := (load("res://src/app/art_review.tscn") as PackedScene).instantiate()
		add_child(review)
		await Signal(review, &"selected")
		review.queue_free()
		set_process_input(true)
		set_process(true)
	warm_start = is_warm_start()
	_build()
	_last_us = Time.get_ticks_usec()
	# Loading the script graph through the shared loader pool left references at
	# shutdown. Keep one tracked asset job per phase, including on early close.
	_start_boot_read(MAIN, "Main scene")


## Stock Forward+ lazily enables motion shaders on the first TAA draw. A material
## worker can otherwise get stuck while that group is being initialized. Use a
## private viewport before starting any reads. The Boost template initializes the
## group in the renderer itself. Leave the actual window and player settings alone.
func _start_boot_read(path: String, label: String) -> void:
	var patched := OS.has_feature("zd_parallel") and not OS.has_feature("editor")
	if (
		not patched
		and DisplayServer.get_name() != "headless"
		and RenderingServer.get_current_rendering_method() == &"forward_plus"
	):
		var preview := SubViewport.new()
		preview.size = Vector2i(64, 64)
		preview.own_world_3d = true
		preview.use_taa = true
		preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		preview.add_child(Camera3D.new())
		var sample := MeshInstance3D.new()
		sample.mesh = BoxMesh.new()
		sample.position.z = -3.0
		preview.add_child(sample)
		add_child(preview)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		preview.queue_free()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.force_sync()
	_task.start(_read_scene.bind(_pending, path), label)


func _build() -> void:
	_frame = Control.new()
	_frame.name = "Frame"
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_frame)
	var ink := ColorRect.new()
	ink.color = INK
	ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(ink)
	var tex := load(LOGO) as Texture2D
	var h := 0.0
	if tex != null:
		h = LOGO_W * float(tex.get_height()) / float(tex.get_width())
		var logo := TextureRect.new()
		logo.name = "Logo"
		logo.texture = tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_SCALE
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_centre(logo, Vector2(LOGO_W, h), 0.0)
		_frame.add_child(logo)
	var track := ColorRect.new()
	track.name = "Bar"
	track.color = BAR_TRACK
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centre(track, Vector2(BAR_W, BAR_H), h * 0.5 + BAR_GAP)
	_frame.add_child(track)
	_fill = ColorRect.new()
	_fill.name = "Fill"
	_fill.color = BAR_FILL
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.size = Vector2(0.0, BAR_H)
	track.add_child(_fill)
	_glint = ColorRect.new()
	_glint.name = "Activity"
	_glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glint.size = Vector2(4, 4)
	_glint.color = BAR_FILL
	track.add_child(_glint)
	var highlight := GradientTexture1D.new()
	highlight.width = 64
	highlight.gradient = Gradient.new()
	highlight.gradient.colors = PackedColorArray([Color(BAR_FILL, 0), Color(BAR_FILL, 0)])
	highlight.gradient.add_point(0.74, Color(BAR_FILL, 0.62))
	_sweep = TextureRect.new()
	_sweep.texture = highlight
	_sweep.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sweep.size = Vector2(62, BAR_H)
	_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_sweep)


## `c` centred on the screen, `dy` below its middle, `s` in size.
static func _centre(c: Control, s: Vector2, dy: float) -> void:
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = -s.x * 0.5
	c.offset_right = s.x * 0.5
	c.offset_top = dy - s.y * 0.5
	c.offset_bottom = dy + s.y * 0.5


## The bar's fill as drawn (tests): its width over the track's.
func bar_fill() -> float:
	return _fill.size.x / BAR_W


func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()  # Nothing under the title answers until it is gone


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_us) / 1000.0
	_last_us = now
	match phase:
		Phase.LOAD:
			_poll_load()
		Phase.WARM:
			_settled = _settled + 1 if frame_ms < SETTLE_MS else 0
			var jobs := _jobs_progress()
			var ready := jobs >= 1.0
			if warm_start:  # The bar follows the settling frames: the jobs go on behind the menu
				ready = true
				jobs = minf(1.0, float(_settled) / SETTLE_FRAMES)
			_target = LOAD_SHARE + (1.0 - LOAD_SHARE) * jobs
			var now_ms := Time.get_ticks_msec()
			if ready and _ready_since < 0:
				_ready_since = now_ms
			elif not ready:
				_ready_since = -1
			var settled := _settled >= SETTLE_FRAMES or now_ms - _ready_since >= SETTLE_MAX_MS
			if (ready and settled) or now_ms - _warm_from_ms >= HOLD_MAX_MS:
				_lift()
		Phase.FADE:
			_fade += delta / FADE_S
			_frame.modulate.a = 1.0 - clampf(_fade, 0.0, 1.0)
			if _fade >= 1.0:
				_gone()
		Phase.TAIL:
			if _jobs_progress() >= 1.0:
				_print_line("zd_boot_tail")
				queue_free()
	shown = maxf(shown, lerpf(shown, _target, clampf(delta * BAR_EASE, 0.0, 1.0)))
	if phase >= Phase.FADE:
		shown = 1.0  # the last stretch fills at once
	_fill.size = Vector2(BAR_W * shown, BAR_H)
	# The scene compiler can report one value for many seconds. A small
	# breathing tip keeps showing activity without inventing progress.
	_pulse += delta
	var t := fmod(_pulse * 0.53, 1.0)
	_sweep.position.x = (BAR_W - _sweep.size.x) * t
	_sweep.modulate.a = sin(t * PI) if phase < Phase.FADE else 0.0
	_glint.position = Vector2(_fill.size.x - 2.0, -1.0)
	_glint.modulate.a = (0.66 + 0.34 * sin(_pulse * 4.0)) if phase < Phase.FADE else 0.0


static func _read_scene(result: Array, path := MAIN) -> void:
	if path == MAIN and OS.has_feature("macos"):
		MacMetal.restore_shaders()
	result.append(ResourceLoader.load(path, "PackedScene"))


func _poll_load() -> void:
	if _task.active():
		if _task.pending():
			return
		_task.finish()
		if _reading_scene:
			_load_menu()
			return
	elif _reading_scene:
		return  # The editor's initial motion-vector draw is still in flight.
	# The asset job has joined. Register one small group per draw on the
	# owner, without starting another thread or touching the live scene.
	if not _material_jobs.is_empty():
		var request: Callable = _material_jobs.pop_front()
		request.call()
		return
	if PipelinePace.supported() and not _menu_programs.ready():
		return
	_swap(_pending[0], _pending[2])
	_pending.clear()


func _load_menu() -> void:
	_reading_scene = false
	var scene := _pending.pop_back() as PackedScene
	if _studio:
		set_process(false)
		set_process_input(false)
		if scene == null:
			push_error("Could not load the preview room.")
			get_tree().quit(1)
			return
		get_tree().change_scene_to_packed.call_deferred(scene)
		return
	if scene == null:
		push_warning("BootSplash: the threaded load of %s failed; reading it now" % MAIN)
		scene = load(MAIN) as PackedScene
	# Instantiation scans the audio library and constructs the loading UI.
	# Leave the theme to Main._ready. Its font connection needs the main
	# message queue, which cannot run while an early quit joins this worker.
	_target = LOAD_SHARE
	_task.start(_prepare.bind(scene, _pending, _material_jobs), "Menu")


static func _prepare(scene: PackedScene, result: Array, jobs: Array[Callable]) -> void:
	var instance := scene.instantiate()
	result.append(instance)
	result.append(instance.call(&"_prepare_menu", jobs))
	result.append(load(BOOT_WARM))


func _exit_tree() -> void:
	_menu_programs.finish()
	if _task.active():
		_task.finish()
	# The menu job may already have joined while the splash is still
	# requesting programs. Its detached Main has no other owner yet.
	if not _reading_scene and main == null and not _pending.is_empty():
		_pending[0].free()
	_material_jobs.clear()
	_pending.clear()


## Main goes in under the title (the tree's current scene when the splash was), the warm-up jobs start, and the title
## moves to the parent's end so it hears input first.
func _swap(instance: Node, warm: Script) -> void:
	main = instance
	var parent := get_parent()
	var tree := get_tree()
	var was_current := tree.current_scene == self
	parent.add_child(main)
	_prime_motion(tree.root)
	if was_current:
		tree.current_scene = main
	parent.move_child(self, -1)
	if warm != null:
		warm.call(&"start", main, not warm_start)
	_main_ms = Time.get_ticks_msec()
	_warm_from_ms = _main_ms
	_target = LOAD_SHARE
	_last_us = Time.get_ticks_usec()  # Main's _ready is not a frame of the warm-up
	phase = Phase.WARM


## With TAA, the first 3D draw switches Forward+ to motion vectors. If the
## first draw is a loaded floor, every material already registered has to
## prepare the new variants at once. Ask for the same feature with an empty
## view first. This view renders once and leaves with the title.
func _prime_motion(window: Window) -> void:
	if not window.use_taa or DisplayServer.get_name() == "headless":
		return
	if RenderingServer.get_current_rendering_method() != &"forward_plus":
		return
	var preview := SubViewport.new()
	preview.name = "MotionWarmup"
	preview.size = Vector2i(64, 64)
	preview.own_world_3d = true
	preview.use_taa = true
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	preview.add_child(Camera3D.new())
	add_child(preview)


## The mean progress of every job seen so far (none: done).
func _jobs_progress() -> float:
	var here := {}
	for job: Node in get_tree().get_nodes_in_group(WARM_GROUP):
		var id := job.get_instance_id()
		here[id] = true
		_job_nodes[id] = job
		_names[id] = String(job.name)
		_jobs[id] = clampf(float(job.call(&"boot_warm_progress")), 0.0, 1.0)
	for id: int in _jobs:
		if not here.has(id):
			_jobs[id] = 1.0
		if _jobs[id] >= 1.0 and not _done_ms.has(_names[id]):
			_done_ms[_names[id]] = Time.get_ticks_msec()
	if _jobs.is_empty():
		return 1.0
	var sum := 0.0
	for id: int in _jobs:
		sum += _jobs[id]
	return sum / _jobs.size()


## A cold launch marks only complete work. At the timeout a job may
## need another frame to detach its samples before exposing the menu.
func _lift() -> void:
	if not warm_start:
		var complete := _jobs_progress() >= 1.0
		for id: int in _job_nodes:
			var held: Variant = _job_nodes[id]  # untyped: a job freed already must not be assigned to an Object
			if is_instance_valid(held) and (held as Object).has_method(&"boot_warm_finish"):
				if not (held as Object).call(&"boot_warm_finish"):
					return
		if complete:
			write_marker()
		_job_nodes.clear()
	phase = Phase.FADE
	_target = 1.0
	_lift_ms = Time.get_ticks_msec()
	_print_line("zd_boot")


## True once the title has started to go (tests): the menu answers from the fade's end.
func lifted() -> bool:
	return phase >= Phase.FADE


## The fade is over: a cold launch's title goes; a warm one's hides and lets input through until its jobs are done.
func _gone() -> void:
	if not warm_start or _jobs_progress() >= 1.0:
		queue_free()
		return
	phase = Phase.TAIL
	_frame.visible = false
	set_process_input(false)


## The measuring runs' stdout line (with --perf-log): the moments in ms since the engine started.
func _print_line(tag: String) -> void:
	if not _perf_logging():
		return
	var line := (
		"%s start=%s main_ms=%d lift_ms=%d now_ms=%d"
		% [tag, "warm" if warm_start else "cold", _main_ms, _lift_ms, Time.get_ticks_msec()]
	)
	for job_name: String in _done_ms:
		line += " %s_ms=%d" % [job_name, _done_ms[job_name]]
	print(line)


## This build on this GPU: the game's version, the engine's build, the executable's and its pack's file times (an
## update or a new export changes them) and the video adapter and its driver (a new driver drops its caches).
static func build_id() -> String:
	var exe := OS.get_executable_path()
	var parts: Array[String] = [
		str(ProjectSettings.get_setting("application/config/version", "")),
		str(Engine.get_version_info().get("hash", "")),
		"%s@%d" % [exe.get_file(), FileAccess.get_modified_time(exe)],
	]
	var pck := exe.get_basename() + ".pck"
	if FileAccess.file_exists(pck):
		parts.append("pck@%d" % FileAccess.get_modified_time(pck))
	parts.append(RenderingServer.get_video_adapter_name())
	parts.append(RenderingServer.get_video_adapter_api_version())
	return "|".join(parts)


## A warm start: the marker names this build, and (with a renderer) the shader cache is there.
static func is_warm_start() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(marker_path) != OK or str(cfg.get_value("boot", "build", "")) != build_id():
		return false
	return DisplayServer.get_name() == "headless" or DirAccess.dir_exists_absolute(SHADER_CACHE)


## Written after a complete warm-up on a cold start: the next launch of this build is warm.
static func write_marker() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("boot", "build", build_id())
	var err := cfg.save(marker_path)
	if err != OK:
		push_warning("BootSplash: could not write %s (%s)" % [marker_path, error_string(err)])


## The perf log's flag (PerfRecorder's): the measuring runs read the title's two moments from stdout.
static func _perf_logging() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-log"):
			return true
	return false
