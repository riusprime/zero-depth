extends SceneTree
## Renders the Blade's finisher spin between two ticks, in the real game view (WorldViewRoot, the iso camera close on
## the hero) of a real World with the Blade build: four frames a quarter of a tick apart on one spin tick, where the
## turn is fastest (a chord there was the octagon's side). Then poses every spin tick at ten frames each and prints
## the tip's distance from the hero's centre (KitView's blade and the summoned blade): on a circle it never changes.
## Needs a renderer (no --headless); run it off screen:
##   godot --path . --position -10000,-10000 --audio-driver Dummy --resolution 1600x900 -s scripts/shots/blade_spin.gd
## Writes build/shots/v0125_spin/ (or out=<folder>) and prints each path.

const SIZE := Vector2i(1200, 900)
const SETTLE := 3
const AIM := 0
## The spin tick the four frames are taken on, and their places between it and the tick before.
const AT_TICK := 3
const FRACTIONS: Array[float] = [0.0, 0.25, 0.5, 0.75]
const SUBFRAMES := 10

var _vp: SubViewport
var _world: World
var _root: WorldViewRoot
var _reader: WorldReader
var _dir := ""
var _wait := 12
var _stage := 0
var _frame := 0
var _sweep_t := 0
var _sub := 0
var _radii: Array[float] = []
var _held: Array[float] = []


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	_dir = args.get("out", "res://build/shots/v0125_spin/").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	TranslationServer.set_locale("en")
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	var repo := ContentRepository.load_all()
	var t := ContentCompiler.compile_player(repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, repo.get_def(&"build", &"blade"))
	_world = World.new(5, t)
	_world.dummy_speed = 0.0
	_world.step(InputFrame.new())
	_reader = WorldReader.new(_world)
	_root = WorldViewRoot.new()
	_vp.add_child(_root)
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"night_rocks")
	_root.stage.mood = biome.mood
	_root.stage.prop_style = biome.id
	_root.stage.look = biome.look
	_root.setup(_reader, biome.palette, 14.0)
	_root.rig.view_size = 6.0
	_root.rig.camera.size = 6.0
	_root.rig.snap_to(SimPlane.to_3d(Vector2.ZERO))
	_root.rig.set_process(false)
	_root.rig.set_physics_process(false)
	_root.rig.camera.current = true


func _tick(pressed := 0) -> void:
	_world.actors.set_pos(0, Vector2.ZERO)
	_world.actors.hp[0] = _world.actors.max_hp[0]
	_world.step(InputFrame.make(Vector2i.ZERO, AIM, 300, 0, pressed))
	_root.sync()


## Swings the combo whole until a press starts its finisher spin.
func _start_spin() -> void:
	while _world.swing_t > 0:
		_tick()
	for k in 8:
		_tick(InputFrame.PRIMARY)
		if _reader.swing_motion() == WorldReader.MOTION_SPIN:
			return
		while _world.swing_t > 0:
			_tick()


func _process(_delta: float) -> bool:
	if _wait > 0:
		_wait -= 1
		return false
	var kit := _root.kit
	match _stage:
		0:
			_start_spin()
			if _reader.swing_motion() != WorldReader.MOTION_SPIN:
				push_error("blade_spin: the fourth press is no spin")
				quit(1)
				return true
			while _reader.swing_tick() < AT_TICK:
				_tick()
			_stage = 1
			_pose(FRACTIONS[0])
		1:
			_save(kit)
			_frame += 1
			if _frame < FRACTIONS.size():
				_pose(FRACTIONS[_frame])
			else:
				while _reader.swing_tick() > 0:  # the spin over, the next one measured from its start
					_tick()
				_start_spin()
				_sweep_t = 1
				_stage = 2
				_pose(0.0)
		2:
			_measure(kit)
			_sub += 1
			if _sub >= SUBFRAMES:
				_sub = 0
				if _sweep_t > _reader.swing_sweep_ticks():
					_report()
					quit(0)
					return true
				_tick()
				_sweep_t += 1
			_pose(float(_sub) / SUBFRAMES)
	return false


func _pose(f: float) -> void:
	_root.kit.frame_fraction = f
	_wait = SETTLE


func _centre() -> Vector3:
	return SimPlane.to_3d(_world.player_pos(), KitView.BLADE_HEIGHT)


## The tips' distance from the hero's centre as drawn this frame (the pivot: between the last two ticks' places).
func _measure(kit: KitView) -> void:
	var c := (kit.get_node("Blade") as Node3D).global_position
	_radii.append((kit.blade_tip_point() - c).length())
	_held.append((kit.summoned.tip_point() - c).length())


func _report() -> void:
	for pair: Array in [["KitView blade tip", _radii], ["summoned blade tip", _held]]:
		var r: Array[float] = pair[1]
		print(
			(
				"blade_spin: %s over %d frames: min %.4f m, max %.4f m"
				% [pair[0], r.size(), r.min(), r.max()]
			)
		)


func _save(kit: KitView) -> void:
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var f := FRACTIONS[_frame]
	var path := _dir + "spin_tick%d_f%03d.png" % [AT_TICK, roundi(f * 100.0)]
	img.save_png(path)
	print(
		(
			"blade_spin: %s  tick %d fraction %.2f yaw %.3f tip %.4f m"
			% [
				ProjectSettings.globalize_path(path),
				_reader.swing_tick(),
				f,
				kit.blade_yaw(),
				(kit.blade_tip_point() - _centre()).length()
			]
		)
	)
