extends SceneTree
## Renders the Blade's finisher throwing its slash wave, in the real game view (WorldViewRoot, the iso camera on the
## hero) of a real World with the Blade build and a row of still dummies along the aim: frames from the spin's hit
## to the wave's last metre, so the crescent is seen leaving the spin, flying through the row and ending.
## Needs a renderer (no --headless); run it off screen:
##   godot --path . --position -10000,-10000 --audio-driver Dummy --resolution 1600x900 -s scripts/shots/blade_slash.gd
## Writes build/shots/v0125_slash/ (or out=<folder>) and prints each path. cards=<id,id> holds those cards too
## (cards=double_slash shows its ghost slashes); their names prefix the files.

const SIZE := Vector2i(1200, 900)
const SETTLE := 4
const AIM := 0
## The ticks after the spin's hit each frame is taken on.
const AFTER: Array[int] = [2, 4, 6, 8, 12]

var _vp: SubViewport
var _world: World
var _root: WorldViewRoot
var _reader: WorldReader
var _dir := ""
var _wait := 12
var _stage := 0
var _frame := 0
var _since := 0
var _prefix := ""
var _ghost_saved := false


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	_dir = args.get("out", "res://build/shots/v0125_slash/").trim_suffix("/") + "/"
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
	if args.has("cards"):  # the run's tables, as the playground has them, so a card can be held
		_world.set_item_tables(ContentCompiler.compile_items(repo))
		_world.wand_table = WandCompiler.from_repo(repo)
		_world.blade_table = BladeCompiler.from_repo(repo)
		_world.slot_table = WandCompiler.slots(repo, _world.item_tables)
		_world.pair_table = WandCompiler.pairs(repo)
	for id in String(args.get("cards", "")).split(",", false):
		for k in _world.item_tables.size():
			if _world.item_tables[k].id == StringName(id):
				_world.add_item(k)
	_prefix = String(args.get("cards", "")).replace(",", "_")
	if _prefix != "":
		_prefix += "_"
		_world.add_dummy(Vector2(1.4, 0.0), 0.35, 5000)  # in the swing's reach: a card that needs a hit fires
	for x in [3.0, 4.5]:
		_world.add_dummy(Vector2(x, 0.0), 0.35, 5000)
	_world.step(InputFrame.new())
	_reader = WorldReader.new(_world)
	_root = WorldViewRoot.new()
	_vp.add_child(_root)
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"night_rocks")
	_root.stage.mood = biome.mood
	_root.stage.prop_style = biome.id
	_root.stage.look = biome.look
	_root.setup(_reader, biome.palette, 14.0)
	_root.rig.view_size = 11.0
	_root.rig.camera.size = 11.0
	_root.rig.snap_to(SimPlane.to_3d(Vector2(3.0, 0.0)))
	_root.rig.set_process(false)
	_root.rig.set_physics_process(false)
	_root.rig.camera.current = true


func _tick(pressed := 0) -> void:
	_world.actors.set_pos(0, Vector2.ZERO)
	_world.actors.hp[0] = _world.actors.max_hp[0]
	_world.step(InputFrame.make(Vector2i.ZERO, AIM, 300, 0, pressed))
	_root.sync()


## Swings the combo until its finisher spin has hit (its wave thrown).
func _to_the_spin_hit() -> bool:
	for k in 8:
		while _world.swing_t > 0:
			_tick()
		_tick(InputFrame.PRIMARY)
		if _reader.swing_motion() == WorldReader.MOTION_SPIN:
			while _waves() == 0 and _world.swing_t > 0:
				_tick()
			return _waves() > 0
	return false


## Swings once and ticks until BladeFormView draws a ghost slash (a held card's), two ticks into it.
func _to_a_ghost() -> bool:
	_tick(InputFrame.PRIMARY)
	for k in 40:
		_tick()
		if _root.blade_forms.drawn.has(&"ghost"):
			_tick()
			_tick()
			return true
	return false


func _waves() -> int:
	var n := 0
	for i in _world.projectiles.size():
		if Attacks.projectile_spec(_world, i) != null:
			if Attacks.projectile_spec(_world, i).id == BladeWave.ID:
				n += 1
	return n


func _process(_delta: float) -> bool:
	if _wait > 0:
		_wait -= 1
		return false
	match _stage:
		-1:
			_save_as(_dir + _prefix + "ghosts.png", "the first swing's ghost slashes")
			_stage = 0
		0:
			if _prefix != "" and not _ghost_saved:
				_ghost_saved = true
				if _to_a_ghost():
					_stage = -1
					_wait = SETTLE
					return false
			if not _to_the_spin_hit():
				push_error("blade_slash: the finisher threw no wave")
				quit(1)
				return true
			_since = 0
			_stage = 1
			_advance_to(AFTER[0])
		1:
			_save()
			_frame += 1
			if _frame >= AFTER.size():
				quit(0)
				return true
			_advance_to(AFTER[_frame])
	return false


func _advance_to(after: int) -> void:
	while _since < after - 1:
		_tick()
		_since += 1
	_wait = SETTLE


func _save() -> void:
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := _dir + _prefix + "slash_after%02d.png" % AFTER[_frame]
	img.save_png(path)
	print(
		(
			"blade_slash: %s  %d ticks after the hit, waves in flight %d, drawn %s"
			% [
				ProjectSettings.globalize_path(path),
				AFTER[_frame],
				_waves(),
				_root.blade_forms.drawn
			]
		)
	)


func _save_as(path: String, what: String) -> void:
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	print(
		(
			"blade_slash: %s  %s, drawn %s"
			% [ProjectSettings.globalize_path(path), what, _root.blade_forms.drawn]
		)
	)
