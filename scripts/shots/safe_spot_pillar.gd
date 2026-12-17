extends SceneTree
## Renders the light pillar over a boss's safe spot for the owner, in the real game view (WorldViewRoot and the HUD at
## the game's own camera size, centred on the hero) of a real World stepped tick by tick into the cast:
##   tide.png     the Tidecaller's High Tide (TideLab's walled room, the Frozen Shore), the hero far from the dry
##                circle, the water half up, the gold pillar rising from the circle;
##   foundry.png  the Foundry's Overpressure (ForgeLab's walled room, the Red Canyon), the hero far from the one safe
##                slab, the floor heating, the cool pillar rising from the slab.
## A tool, not a test. Needs a renderer (no --headless); run it off screen:
##   godot --path . --position -10000,-10000 --audio-driver Dummy --resolution 1920x1080 \
##     -s scripts/shots/safe_spot_pillar.gd -- boss=tide
## (boss=foundry for the other). Writes build/shots/<version>/safe_spot_pillar/ and prints the path with what the sim
## held at that moment.

const SIZE := Vector2i(1920, 1080)
## The game's own camera size (IsoRig.view_size).
const VIEW := 17.0
const NEVER := 9
const SETTLE := 14
## How far into the cast the shot is taken (per mille): the pillar at full strength, the player still has time.
const INTO := 540

var _vp: SubViewport
var _world: World
var _view: WorldViewRoot
var _hud: Hud
var _reader: WorldReader
var _boss := -1
var _hero := Vector2.ZERO
var _which := "tide"
var _dir := ""
var _stage := 0
var _wait := 12


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_which = String(args.get("boss", _which))
	_dir = "res://build/shots/%s/safe_spot_pillar/" % GameVersion.label()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	TranslationServer.set_locale("en")
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	var biome := &"frozen_shore"
	if _which == "foundry":
		biome = &"red_canyon"
		_hero = Vector2(-3.0, -4.0)
		var s := ForgeLab.fight(_hero, Vector2.ZERO)
		_world = s[0]
		_boss = s[1]
		ForgeLab.hush(_world, _boss)
		var f := ForgeLab.forge(_world, _boss)
		for p: StringName in [&"plate_phase", &"slab_phase", &"scald_phase"]:
			f.set(p, NEVER)
		f.drop_ticks = 0
		ForgeLab.set_phase(_world, _boss, 2)
		_world.step(InputFrame.new())
		ForgeLab.slab(_world, _boss, Vector2(5.0, 5.0), 6000)
		_world.boss_fight.fg_over_due = _world.tick + 1
	else:
		_hero = Vector2(6.3, 4.0)
		var s := TideLab.fight(_hero, Vector2(-6.0, 6.0))
		_world = s[0]
		_boss = s[1]
		TideLab.hush(_world, _boss)
		var d := TideLab.dance(_world, _boss)
		d.rip_phase = NEVER
		d.mael_phase = NEVER
		d.ht_phase = 2
		TideLab.set_phase(_world, _boss, 2)
		_world.step(InputFrame.new())
	_reader = WorldReader.new(_world)
	_view = WorldViewRoot.new()
	_vp.add_child(_view)
	var def: BiomeDefinition = ContentRepository.load_all().get_def(&"biomes", biome)
	_view.stage.mood = def.mood
	_view.stage.prop_style = def.id
	_view.stage.look = def.look
	_view.setup(_reader, def.palette, 14.0)
	_view.rig.view_size = VIEW
	_view.rig.camera.size = VIEW
	_view.rig.snap_to(SimPlane.to_3d(_hero))
	_view.rig.set_process(false)
	_view.rig.set_physics_process(false)
	_view.rig.camera.current = true
	_hud = Hud.new()
	_vp.add_child(_hud)
	_hud.objective_hints.gate = _always


func _always(_reason: StringName) -> bool:
	return true


## The cast's progress now (per mille; -1 none or over).
func _cast() -> int:
	if _which == "foundry":
		return int(_reader.boss_forge().get("overpressure", {}).get("cast", -1))
	return int(_reader.boss_dance().get("high_tide", {}).get("cast", -1))


func _process(_delta: float) -> bool:
	if _wait > 0:
		_wait -= 1
		_hud.sync(_reader)
		return false
	if _stage == 0:
		for k in 1500:
			if _cast() >= INTO:
				break
			_world.actors.set_pos(0, _hero)
			_world.actors.hp[0] = _world.actors.max_hp[0]  # shot setup: an ordinary bar, refilled each tick
			_world.step(InputFrame.new())
			_view.sync()
			_hud.sync(_reader)
		_stage = 1
		_wait = SETTLE
		return false
	_save()
	quit(0)
	return true


func _save() -> void:
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(_dir + "%s.png" % _which)
	img.save_png(path)
	var views: Node = _view.forge_slag if _which == "foundry" else _view.tide_dance
	var pillars: SafeSpotPillars = views.get(&"pillars" if _which == "foundry" else &"pillar")
	print(
		(
			"safe_spot_pillar: %s  tick %d cast %d hero %s pillars %s"
			% [path, _world.tick, _cast(), _hero, pillars.shown()]
		)
	)
