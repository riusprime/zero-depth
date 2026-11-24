extends SceneTree
## The hero at 98 % heat in the real game view: a_blink.png at the blink's peak, b_between.png between two blinks
## (the same moment of the same fight, 0.5 s apart), close up on the hero. Needs a renderer; run it off screen:
##   godot --path . --position -10000,-10000 --audio-driver Dummy --resolution 1200x900 -s scripts/shots/heat_blink.gd
## Writes build/shots/<version>/heat_blink/ (or out=<folder>) and prints each path with the glow the avatar held.

const SIZE := Vector2i(1200, 900)

var _vp: SubViewport
var _world: World
var _root: WorldViewRoot
var _reader: WorldReader
var _stage := 0
var _wait := 20
var _dir := ""


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	_dir = (
		args.get("out", "res://build/shots/%s/heat_blink/" % GameVersion.label()).trim_suffix("/")
		+ "/"
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	TranslationServer.set_locale("en")
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	var s := ForgeLab.fight(Vector2(0.0, 0.0), Vector2(9.0, 0.0))
	_world = s[0]
	ForgeLab.hush(_world, s[1])
	var repo := ContentRepository.load_all()
	Heat.enable(_world, ContentCompiler.compile_heat(repo.get_def(&"heat", &"overclock")))
	_reader = WorldReader.new(_world)
	_root = WorldViewRoot.new()
	_vp.add_child(_root)
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"red_canyon")
	_root.stage.mood = biome.mood
	_root.stage.prop_style = biome.id
	_root.stage.look = biome.look
	_root.setup(_reader, biome.palette, 14.0)
	_root.rig.view_size = 7.0
	_root.rig.camera.size = 7.0
	_root.rig.snap_to(SimPlane.to_3d(Vector2(0.0, 0.0), 0.8))
	_root.rig.set_process(false)
	_root.rig.set_physics_process(false)
	_root.rig.camera.current = true


func _step() -> void:
	_world.actors.set_pos(0, Vector2.ZERO)
	_world.actors.hp[0] = _world.actors.max_hp[0]
	_world.heat.milli = 98 * HeatTable.MILLI
	_world.heat.idle = 0
	_world.step(InputFrame.new())
	_root.sync()


func _run_to(phase: int) -> void:
	for k in HeatVisuals.BLINK_EVERY_TICKS * 2:
		_step()
		if _world.tick % HeatVisuals.BLINK_EVERY_TICKS == phase:
			return


func _save(file: String) -> void:
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_dir + file)
	var node := _root.actors.actor_node(_reader.actor_id(0))
	var avatar: PlayerAvatar = node.get_meta(&"avatar")
	print(
		"heat_blink: ",
		ProjectSettings.globalize_path(_dir + file),
		"  tick ",
		_world.tick,
		" glow ",
		avatar.heat_glow()
	)


func _process(_delta: float) -> bool:
	if _wait > 0:
		_wait -= 1
		return false
	match _stage:
		0:
			_run_to(7)
			_wait = 3
		1:
			_save("a_blink.png")
			_run_to(37)
			_wait = 3
		2:
			_save("b_between.png")
			return true
	_stage += 1
	return false
