extends "res://scripts/shots/avatar_studio.gd"
## Animated costume review. No builds, abilities or weapons are added to the game.
## godot --fixed-fps 60 --audio-driver Dummy -s scripts/shots/atelier.gd
## Append -- movie for all frames, or -- live to keep the preview looping.

const GameView := preload("res://src/presentation/world_view/world_view_root.gd")
const Crescent := preload("res://src/presentation/world_view/summoner_avatar.gd")
const Pincer := preload("res://src/presentation/world_view/engineer_avatar.gd")
const OUT := "res://build/atelier/"
const STILLS := [
	0,
	53,
	102,
	120,
	125,
	179,
	219,
	264,
	298,
	326,
	350,
	380,
	412,
	448,
	469,
	482,
	504,
	535,
	576,
	616,
	660,
	700
]
const DT := 1.0 / 60.0
const LAST := 720

var _frame := -6
var _movie := false
var _live := false
var _reader: WorldReader
var _world: World
var _models: Array[PlayerAvatar] = []
var _stands: Array[Node3D] = []


func _initialize() -> void:
	_setup.call_deferred()


func _setup() -> void:
	_movie = OS.get_cmdline_user_args().has("movie")
	_live = OS.get_cmdline_user_args().has("live")
	if not _live:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		# Raw turntable frames are temporary. Keep the editor from importing all 720.
		if not FileAccess.file_exists(OUT + ".gdignore"):
			var marker := FileAccess.open(OUT + ".gdignore", FileAccess.WRITE)
			if marker == null:
				push_error("Cannot write to " + OUT)
				quit(1)
				return
			marker.close()
	physics_interpolation = false
	root.msaa_3d = Viewport.MSAA_4X
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if not _live:
		root.size = Vector2i(1920, 1080)
	_studio()
	var env := _camera.get_world_3d().environment
	if env:
		env.ssao_enabled = true
		env.ssao_radius = 0.23
		env.ssao_intensity = 2.2
		env.ssao_power = 1.55
		env.ssao_light_affect = 0.6
	var repo := ContentRepository.load_all()
	var table := ContentCompiler.compile_player(repo.get_def(&"player", &"runner"))
	_world = World.new(5, table)
	_reader = WorldReader.new(_world)
	_world.actors.set_pos(0, Vector2(-7, 0))
	_world.step(InputFrame.new())
	_models = [Crescent.new(), Pincer.new()]
	for i in 2:
		var stand := Node3D.new()
		_stands.append(stand)
		root.add_child(stand)
		var hero := _models[i]
		stand.add_child(hero)
		hero.setup()
		hero.set_process(false)
		if i == 0:
			_contact.reparent(stand, false)
		else:
			stand.add_child(_contact.duplicate())
	_pose(0)


func _pose(f: int) -> void:
	var direction := Vector2i(95, 0) if f >= 244 and f < 364 else Vector2i.ZERO
	var action := InputFrame.DASH if f == 339 else 0
	_world.step(InputFrame.make(direction, 0, 300, 0, action))
	var turn := smoothstep(25.0, 215.0, float(f))
	var side := smoothstep(228.0, 278.0, float(f)) - smoothstep(350.0, 411.0, float(f))
	var high := smoothstep(265.0, 335.0, float(f)) - smoothstep(355.0, 412.0, float(f))
	var orbit := smoothstep(478.0, 587.0, float(f)) - smoothstep(590.0, 699.0, float(f))
	var pitch := deg_to_rad(8.0 + 27.26 * high + 9.0 * orbit - 4.0 * sin(PI * turn))
	var raise := smoothstep(410, 451, f) - smoothstep(654, 719, f)
	var target := Vector3(0, 0.68 + 0.045 * orbit + 0.055 * raise, 0)
	_camera.size = 1.66 + 0.27 * side + 0.15 * orbit + 0.09 * raise
	_camera.look_at_from_position(target + Vector3(cos(pitch), sin(pitch), 0) * 8.0, target)
	for i in 2:
		var stand := _stands[i]
		var hero := _models[i]
		stand.position.z = (0.734 + 0.09 * side + 0.065 * orbit) * (1 - 2 * i)
		stand.rotation.y = TAU * turn - 0.22 - 0.99 * side + 0.91 * orbit
		hero.sync(_reader)
		if f == 412 + 48 * i or f == 559 + 10 * i:
			hero.play_flourish()
		hero.advance(DT)


func _process(_delta: float) -> bool:
	if _models.is_empty():
		return false
	if not _live and _frame >= 0 and (_movie or STILLS.has(_frame)):
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var path := OUT + "pair_%04d.png" % _frame
		if image.save_png(path) != OK:
			quit(1)
			return true
		if STILLS.has(_frame):
			print(path)
	_frame += 1
	if _frame >= LAST:
		if _live:
			_world.actors.set_pos(0, Vector2(-7, 0))
			_frame = 0
		else:
			_reader = null
			_world = null
			for stand in _stands:
				stand.free()
			GameView.drop_prebuilt()
			BossPieceModels.clear_cache()
			quit()
			return true
	if _frame > 0:
		_pose(_frame)
	return false
