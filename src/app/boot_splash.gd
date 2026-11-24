class_name BootSplash
extends CanvasLayer
## The game's first scene: the title (the owner's menu logo on the loading cover's ink, the same picture as
## project.godot's boot splash) over everything until the menu is warm, so the menu is smooth from its first frame.
## - main.tscn loads on a loader thread: loading it compiles every script of the game (about 8 s in the Windows
##   export, one core); read on the main thread, that held the window with no frame drawn, so Windows showed it as not
##   responding. Here the window keeps drawing and answering.
## - Then Main goes in under the title and the warm-up jobs run: every node in WARM_GROUP (the effect pack's warm-up,
##   PackFxSessionWarm; the run's model files, BootWarm). Each answers boot_warm_progress() (0 to 1) and paces its own
##   work, so the load stays level instead of compiling everything in one burst on the menu's first frames.
## - The title lifts (a short fade) once every job is done and the frames have settled; HOLD_MAX_MS at most.
## A thin bar under the logo fills as the work goes (no text). Input waits until the title is gone.
## This script names no game class: the boot scene compiles nothing of the game before its first frame.
## App only: nothing here reads or writes the sim.

enum Phase { LOAD, WARM, FADE }

const MAIN := "res://src/app/main.tscn"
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
## The title lifts after this long under it even if a job never reports done (a job's boot_warm_finish() runs).
const HOLD_MAX_MS := 120000
const FADE_S := 0.3
const LAYER := 128

## The main scene once it is in the tree (tests).
var main: Node = null
var phase := Phase.LOAD
## The bar's shown fill, 0 to 1 (never goes back).
var shown := 0.0
var _target := 0.0
var _requested := false
var _frame: Control = null
var _fill: ColorRect = null
var _jobs := {}  # instance id -> the job's last progress (a job that freed itself counts as done)
var _job_nodes := {}  # instance id -> the job
var _names := {}  # instance id -> the job's node name
var _done_ms := {}  # a job's node name -> when it was done (the measuring runs' stdout line)
var _settled := 0
var _last_us := 0
var _warm_from_ms := 0
var _main_ms := 0
var _fade := 0.0


func _ready() -> void:
	layer = LAYER
	_build()
	_last_us = Time.get_ticks_usec()
	_requested = ResourceLoader.load_threaded_request(MAIN, "PackedScene") == OK
	if not _requested:
		push_warning("BootSplash: could not start loading %s on a thread; reading it now" % MAIN)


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
			_target = LOAD_SHARE + (1.0 - LOAD_SHARE) * _jobs_progress()
			_settled = _settled + 1 if frame_ms < SETTLE_MS else 0
			var held := Time.get_ticks_msec() - _warm_from_ms
			if (_target >= 1.0 and _settled >= SETTLE_FRAMES) or held >= HOLD_MAX_MS:
				_lift()
		Phase.FADE:
			_fade += delta / FADE_S
			_frame.modulate.a = 1.0 - clampf(_fade, 0.0, 1.0)
			if _fade >= 1.0:
				queue_free()
	shown = maxf(shown, lerpf(shown, _target, clampf(delta * BAR_EASE, 0.0, 1.0)))
	if phase == Phase.FADE:
		shown = 1.0  # the last stretch fills at once
	_fill.size = Vector2(BAR_W * shown, BAR_H)


func _poll_load() -> void:
	if _requested:
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(MAIN, progress)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				_target = LOAD_SHARE * float(progress[0])
			return
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			push_warning("BootSplash: the threaded load of %s failed; reading it now" % MAIN)
	var scene := (
		(ResourceLoader.load_threaded_get(MAIN) if _requested else load(MAIN)) as PackedScene
	)
	if scene == null:
		scene = load(MAIN) as PackedScene
	_swap(scene)


## Main goes in under the title (the tree's current scene when the splash was), the warm-up jobs start, and the title
## moves to the parent's end so it hears input first.
func _swap(scene: PackedScene) -> void:
	main = scene.instantiate()
	var parent := get_parent()
	var tree := get_tree()
	var was_current := tree.current_scene == self
	parent.add_child(main)
	if was_current:
		tree.current_scene = main
	parent.move_child(self, -1)
	var warm := load(BOOT_WARM) as Script
	if warm != null:
		warm.call(&"start", main)
	_main_ms = Time.get_ticks_msec()
	_warm_from_ms = _main_ms
	_target = LOAD_SHARE
	_last_us = Time.get_ticks_usec()  # Main's _ready is not a frame of the warm-up
	phase = Phase.WARM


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


func _lift() -> void:
	for id: int in _job_nodes:
		var job: Object = _job_nodes[id]
		if is_instance_valid(job) and job.has_method(&"boot_warm_finish"):
			job.call(&"boot_warm_finish")
	_job_nodes.clear()
	phase = Phase.FADE
	_target = 1.0
	if _perf_logging():
		var line := "ZD_BOOT main_ms=%d lift_ms=%d" % [_main_ms, Time.get_ticks_msec()]
		for job_name: String in _done_ms:
			line += " %s_ms=%d" % [job_name, _done_ms[job_name]]
		print(line)


## The perf log's flag (PerfRecorder's): the measuring runs read the title's two moments from stdout.
static func _perf_logging() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-log"):
			return true
	return false
