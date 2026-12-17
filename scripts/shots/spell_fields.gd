extends SceneTree
## A still of the lasting Blizzard and Venom spells on a biome's real game view (WorldViewRoot: its mood, floor and
## cast), at the game's camera size: a Blizzard field, a Venom Pool and a Toxic Cloud puff around the hero, with a
## Needle for scale. Nothing here changes the game (the zones are set into a world that is never stepped).
##   godot --path . --audio-driver Dummy --resolution 1600x900 --position -10000,-10000
##     -s scripts/shots/spell_fields.gd -- biome=frozen_shore tag=new [out=<absolute dir>]
## Writes <out>/spell_fields_<biome>_<tag>.png (default out: build/spell_fields/).

const CELL := Vector2i(1600, 900)
## [zone kind, spell, where (m from the hero), radius (m)].
const ZONES := [
	[SpellZones.BLIZZARD, Spells.BLIZZARD, Vector2(-3.2, 0.8), 2.5],
	[SpellZones.POOL, Spells.VENOM_ORB, Vector2(3.0, -0.6), 2.0],
	[SpellZones.PUFF, Spells.VENOM_ORB, Vector2(0.4, -3.4), 1.6],
]

var _out := ""
var _vp: SubViewport
var _view: WorldViewRoot
var _world: World
var _biome_id: StringName = &"frozen_shore"
var _tag := "new"
var _ids: Array[int] = []
var _t := 0
var _settle := 0.0


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_biome_id = StringName(args.get("biome", _biome_id))
	_tag = String(args.get("tag", _tag))
	_out = String(args.get("out", ProjectSettings.globalize_path("res://build/spell_fields/")))
	if not _out.ends_with("/"):
		_out += "/"
	DirAccess.make_dir_recursive_absolute(_out)
	var repo := ContentRepository.load_all()
	_vp = SubViewport.new()
	_vp.size = CELL
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	_world = StageScenario.build(
		31, PlayerTable.starting_values(), ContentCompiler.compile_enemies(repo)
	)
	_world.actors.invuln[0] = 1 << 24
	var biome: BiomeDefinition = repo.get_def(&"biomes", _biome_id)
	_view = WorldViewRoot.new()
	_view.stage.prop_style = biome.id
	_view.stage.mood = biome.mood
	_view.stage.look = biome.look
	if biome.look != null:
		_view.actors.enemy_tint = biome.look.enemy_tint
	_vp.add_child(_view)
	_view.setup(WorldReader.new(_world), biome.palette, 12.0)
	_view.actors.cull = null
	_view.rig.set_process(false)
	_view.rig.camera.current = true
	_view.rig.camera.size = _view.rig.view_size * 0.8
	_world.spell_tables = SpellCompiler.compile(repo, _world.item_tables)


func _place() -> void:
	_world.actors.set_pos(0, Vector2.ZERO)
	_ids.append(_world.add_enemy(ActorStore.Kind.NEEDLE, Vector2(5.0, 2.5)))
	for k: int in [Spells.BLIZZARD, Spells.VENOM_ORB]:  # (held, so the hero's spell view draws)
		_world.spell_slots.append(k)
		_world.spell_levels.append(3)
	for z: Array in ZONES:
		var t: SpellTable = Spells.table(_world, z[1])
		SpellZones.add(_world, z[0], t, 3, z[2], z[3], 1 << 20, 0, SpellZones.NEVER)
	_view.rig.snap_to(SimPlane.to_3d(Vector2.ZERO))


func _process(delta: float) -> bool:
	_t += 1
	if _t == 1:
		_place()
	for id in _ids:  # Out of the spawn-in: standing, not acting
		var i := _world.actors.index_of(id)
		if i >= 0:
			_world.actors.state[i] = EnemyAi.State.MOVE
			_world.actors.state_t[i] = 600
			_world.actors.invuln[i] = 0
			_world.actors.facing[i] = Kin.angle_of(-_world.actors.pos(i))
	_view.sync()
	_view.rig.snap_to(SimPlane.to_3d(Vector2.ZERO))
	if _t < 90:
		return false
	_settle += delta
	if _settle < 0.8:
		return false
	print("spell_fields: %d zones in the world" % _world.spell_zone_kind.size())
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := _out + "spell_fields_%s_%s.png" % [_biome_id, _tag]
	img.save_png(path)
	print("spell_fields: ", path)
	return true
