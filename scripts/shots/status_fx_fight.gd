extends SceneTree
## A crowded fight for the owner's read of the status effects and the hero's shot trails, in the real game view
## (WorldViewRoot over the Combat Lab room, the iso camera) of a real World stepped a tick a frame: the Gun with Wisps,
## Ember Core and Frost Core, a ring of real enemies held at their places round the hero (kept alive: their HP held
## high), the hero shooting each in turn, so the crowd chills from the game's own hits (half of it held burning).
## Needs a renderer (no --headless); run it off screen at --fixed-fps 60, so the particle trails age a tick's time a
## frame as in play (unfixed, the sim outruns them and every trail draws far too long):
##   godot --path . --fixed-fps 60 --position -10000,-10000 --audio-driver Dummy --resolution 1600x900 \
##     -s scripts/shots/status_fx_fight.gd -- out=<folder> [scene=siege] [biome=<id>] [ticks=<n>]
## Writes <out>/crowd.png (default build/shots/<version>/status_fx_fight/) and prints its path with how many enemies
## burned, how many were frozen and the shots in flight at that moment.
## scene=siege: the Siege Engine's Turret Cross instead (SiegeLab's hushed Engine, the attack started by hand: SHOT
## HELPER), its cannon embers in flight over the night rocks; writes <out>/siege.png.

const SIZE := Vector2i(1600, 900)
const SETTLE := 4
const AIM_TICKS := 12
const HELD_BURN := 8
## The siege scene: the hero off to the side, the stills this many ticks into the Turret Cross.
const SIEGE_HERO := Vector2(-6.0, 3.0)
const SIEGE_TICKS := 72
const LONG := 1 << 22
const ITEMS: Array[StringName] = [&"gun_wisps", &"ember_core", &"frost_core"]
## The crowd: [kind, where] round the hero at the room's middle.
const CROWD := [
	[ActorStore.Kind.CHARGER, Vector2(3.0, 0.5)],
	[ActorStore.Kind.CHARGER, Vector2(2.4, -2.2)],
	[ActorStore.Kind.SWARMER, Vector2(0.6, 3.0)],
	[ActorStore.Kind.SWARMER, Vector2(-2.6, 1.8)],
	[ActorStore.Kind.SHIELD_BEARER, Vector2(-3.0, -1.2)],
	[ActorStore.Kind.ARC_CASTER, Vector2(4.2, 2.6)],
	[ActorStore.Kind.SPLITTER, Vector2(-0.8, -3.2)],
	[ActorStore.Kind.CHARGER, Vector2(1.6, 4.4)],
	[ActorStore.Kind.SWARMER, Vector2(4.6, -1.0)],
	[ActorStore.Kind.SHIELD_BEARER, Vector2(-4.4, 3.4)],
]

var _vp: SubViewport
var _world: World
var _reader: WorldReader
var _view: WorldViewRoot
var _out := ""
var _run := 240
var _wait := SETTLE
var _siege := false
var _boss := -1


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	_out = args.get(
		"out",
		ProjectSettings.globalize_path("res://build/shots/%s/status_fx_fight" % GameVersion.label())
	)
	_siege = args.get("scene", "") == "siege"
	_run = int(args.get("ticks", SIEGE_TICKS if _siege else _run))
	DirAccess.make_dir_recursive_absolute(_out)
	TranslationServer.set_locale("en")
	var repo := ContentRepository.load_all()
	if _siege:
		var s := SiegeLab.only(SIEGE_HERO, Vector2.ZERO, 0, [])
		_world = s[0]
		_boss = s[1]
		_world.step(InputFrame.new())
		BossLab.start(_world, _world.actors.index_of(_boss), &"turret_cross")
		_show(repo.get_def(&"biomes", StringName(args.get("biome", "night_rocks"))), 16.0)
		return
	var t := ContentCompiler.compile_player(repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, repo.get_def(&"build", &"gun"))
	_world = StageScenario.build(11, t, ContentCompiler.compile_enemies(repo))
	_world.set_item_tables(ContentCompiler.compile_items(repo))
	_world.set_combo_tables(ContentCompiler.compile_combos(repo))
	_world.ability_tables = ContentCompiler.compile_abilities(repo)
	_world.stat_tables = ContentCompiler.compile_stat_cards(repo)
	Abilities.grant_start(_world)
	for id in ITEMS:
		_world.add_item(AttackScenario.item_index(_world.item_tables, id))
	Abilities.start_floor(_world)
	_world.actors.set_pos(0, Vector2.ZERO)
	for c: Array in CROWD:
		_world.add_enemy(c[0], c[1])
	_hold()
	_show(repo.get_def(&"biomes", StringName(args.get("biome", "ruins"))), 9.0)


## The game view over the world, the camera `size` m across, still.
func _show(biome: BiomeDefinition, size: float) -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	_reader = WorldReader.new(_world)
	_view = WorldViewRoot.new()
	_view.stage.mood = biome.mood
	_view.stage.prop_style = biome.id
	_view.stage.look = biome.look
	_vp.add_child(_view)
	_view.setup(_reader, biome.palette, 10.0)
	_view.rig.snap_to(SimPlane.to_3d(Vector2(0.8, 0.6)))
	_view.rig.view_size = size
	_view.rig.camera.size = size
	_view.rig.set_process(false)
	_view.rig.set_physics_process(false)
	_view.rig.camera.current = true


## SHOT HELPER: the hero and the crowd kept alive (HP held high) so the fight goes on round the same spot; every other
## enemy of the crowd held at HELD_BURN burn stacks (Frost's hits put the fire out: the pair's reaction), so the still
## always shows burning bodies beside the chilled and frozen ones.
func _hold() -> void:
	var a := _world.actors
	a.hp[0] = LONG
	a.max_hp[0] = LONG
	a.invuln[0] = LONG
	a.set_pos(0, Vector2.ZERO)
	for i in range(1, a.ids.size()):
		a.hp[i] = LONG
		a.max_hp[i] = LONG
		if i <= CROWD.size():  # Each stays at its place, so the hero shoots across the room
			a.set_pos(i, CROWD[i - 1][1])
			if i % 2 == 1:
				a.burn_stacks[i] = HELD_BURN
				a.burn_t[i] = 120


## The enemy the hero aims at: the next of the crowd every AIM_TICKS, so the shots fan across the room.
func _target() -> Vector2:
	return CROWD[(_world.tick / AIM_TICKS) % CROWD.size()][1]


func _process(_delta: float) -> bool:
	if _run > 0 and _siege:
		_world.actors.set_pos(0, SIEGE_HERO)
		_world.actors.hp[0] = _world.actors.max_hp[0]
		_world.step(InputFrame.new())
		_view.sync()
		_run -= 1
		return false
	if _run > 0:
		_hold()
		_world.step(
			InputFrame.make(Vector2i.ZERO, Kin.angle_of(_target()), 600, InputFrame.SHOOT, 0)
		)
		_view.sync()
		_run -= 1
		return false
	if _wait > 0:
		_wait -= 1
		return false
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := _out.path_join("siege.png" if _siege else "crowd.png")
	img.save_png(path)
	var burning := 0
	var frozen := 0
	for i in range(1, _reader.actor_count()):
		if _reader.actor_frozen(i):
			frozen += 1
		elif _reader.burn_stacks(i) > 0:
			burning += 1
	print(
		(
			"status_fx_fight: %s  tick %d burning %d frozen %d projectiles %d"
			% [path, _world.tick, burning, frozen, _reader.projectile_count()]
		)
	)
	quit(0)
	return true
