extends "res://scripts/shots/avatar_studio.gd"
## Offscreen Duelist model and Blade motion review. Run with a renderer:
## godot --fixed-fps 60 --audio-driver Dummy -s scripts/shots/duelist.gd
## Add -- movie for every frame. Default saves just the key poses.

# Load the normal view dependencies in game order before the isolated rig.
# Loading KitView in isolation leaves a script dependency cycle at shutdown.
const GameView := preload("res://src/presentation/world_view/world_view_root.gd")
const OUT := "res://build/duelist/"
const DT := 1.0 / 60.0
const STILLS := [0, 60, 120, 180, 240, 278, 299, 316, 349, 374, 400, 432, 454, 510, 541, 565, 617]
const LAST := 660

var _world: World
var _reader: WorldReader
var _kit: KitView
var _hero: PlayerAvatar
var _movie := false
var _frame := -6
var _tick := 0
var _swings := 0


func _initialize() -> void:
	_setup.call_deferred()


func _setup() -> void:
	_movie = OS.get_cmdline_user_args().has("movie")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	physics_interpolation = false
	root.msaa_3d = Viewport.MSAA_4X
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1600, 900)
	_studio()
	var repo := ContentRepository.load_all()
	var table := ContentCompiler.compile_player(repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(table, repo.get_def(&"build", &"blade"))
	_world = World.new(5, table)
	_reader = WorldReader.new(_world)
	_world.actors.set_pos(0, Vector2(-7, 0))
	_world.step(InputFrame.new())
	_kit = KitView.new()
	root.add_child(_kit)
	# Spawn through the normal build selector, then isolate the rig for the studio.
	var actors := ActorViews.new()
	root.add_child(actors)
	actors.sync(_reader)
	_hero = actors.actor_node(_reader.actor_id(0)).get_meta(&"avatar")
	_hero.reparent(root, false)
	actors.free()
	_hero.set_process(false)
	_hero.arms.blade = _kit.summoned
	_hero.arms.interpolated = false
	_step()
	_lens(0)


func _lens(f: int) -> void:
	var turn := smoothstep(25.0, 215.0, float(f))
	var action := smoothstep(222.0, 315.0, float(f)) - smoothstep(563.0, 655.0, float(f))
	var angle := TAU * turn - 0.025 - action * 0.62
	var pitch := deg_to_rad(6.0 + 29.26 * action + 4 * sin(PI * turn))
	var pos := _hero.position + Vector3(0, 0.62, 0)
	pos += Vector3.RIGHT * 0.15 * action
	var dir := Vector3(cos(angle) * cos(pitch), sin(pitch), sin(angle) * cos(pitch))
	_camera.size = 1.61 + action * 1.85
	_camera.look_at_from_position(pos + dir * 8.0, pos)


func _step() -> void:
	var move := Vector2i.ZERO
	var press := 0
	if _tick >= 240 and _tick < 310:
		move = Vector2i(105, 0)
	if _tick == 293:
		press = InputFrame.DASH
	if _tick >= 326 and _swings < 4 and _world.swing_t == 0:
		press = InputFrame.PRIMARY
		_swings += 1
		print("Combo ", _swings, " at ", _tick)
	if _tick == 420:
		press = InputFrame.SKILL
	_world.step(InputFrame.make(move, 0, 300, 0, press))
	_hero.position = SimPlane.to_3d(_reader.player_pos())
	_contact.position = _hero.position
	_hero.sync(_reader)
	_kit.sync(_reader)
	_hero.advance(DT)
	_tick += 1


func _process(_delta: float) -> bool:
	if _hero == null:
		return false
	if _frame >= 0 and (_movie or STILLS.has(_frame)):
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var filename := OUT + "reed_%04d.png" % _frame
		if image.save_png(filename) != OK:
			quit(1)
			return true
		if STILLS.has(_frame):
			print(filename, " ", _reader.player_pos(), " blade ", _kit.summoned.blade_visible())
	_frame += 1
	if _frame >= LAST:
		_world = null
		_reader = null
		_hero.free()
		_kit.free()
		GameView.drop_prebuilt()
		BossPieceModels.clear_cache()
		quit()
		return true
	if _frame > 0:
		# Half speed on the combo and lunge for inspection of the hand placement.
		if _frame < 320 or _frame >= 580 or _frame % 2 == 0:
			_step()
		_lens(_frame)
	return false
