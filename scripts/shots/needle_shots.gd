extends SceneTree
## A still of Needle shots in flight on a biome's real game view (WorldViewRoot: its mood, floor and cast), at the
## game's camera size: plain Needle streaks around the hero, and on Night Rocks the Dim Needle's shots both far (dim)
## and near (lit), beside a Needle and a Dim Needle. Nothing here changes the game.
##   godot --path . --audio-driver Dummy --resolution 1600x900 --position -10000,-10000
##     -s scripts/shots/needle_shots.gd -- biome=frozen_shore tag=new [out=<absolute dir>]
## Writes <out>/needle_shots_<biome>_<tag>.png (default out: build/needle_shots/).

const CELL := Vector2i(1600, 900)
## Plain Needle streaks: [where (m from the hero), flying toward the hero].
const PLAIN := [Vector2(-3.0, 1.6), Vector2(2.6, 2.2), Vector2(4.0, -0.8), Vector2(-1.4, -3.0)]
## Dim Needle shots (Night Rocks): two far off (dark) and one within its lit distance.
const DIM := [Vector2(6.5, 2.5), Vector2(-6.0, -2.0), Vector2(2.0, -1.5)]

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
	_out = String(args.get("out", ProjectSettings.globalize_path("res://build/needle_shots/")))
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
	_view.rig.camera.size = _view.rig.view_size * 0.7


func _place() -> void:
	_world.actors.set_pos(0, Vector2.ZERO)
	_ids.append(_world.add_enemy(ActorStore.Kind.NEEDLE, Vector2(5.0, -2.5)))
	if _biome_id == &"night_rocks":
		_ids.append(_world.add_enemy(ActorStore.Kind.DIM_NEEDLE, Vector2(-5.0, 2.8)))
	for at: Vector2 in PLAIN:
		_shoot(at, &"")
	if _biome_id == &"night_rocks":
		for at: Vector2 in DIM:
			_shoot(at, WorldReader.DIM_LOOK)
	_world.step(InputFrame.new())  # (the queued shots enter the world)
	_view.rig.snap_to(SimPlane.to_3d(Vector2.ZERO))


func _shoot(at: Vector2, look: StringName) -> void:
	var vel := -at.normalized() * 0.001  # pointed at the hero, all but still
	_world.queue_projectile(99, ActorStore.TEAM_ENEMY, at, vel, 1, 0.12, 1 << 20, 0)
	if look != &"":
		_world.set_pending_look(look)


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
	print("needle_shots: %d shots in the world" % _world.projectiles.ids.size())
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := _out + "needle_shots_%s_%s.png" % [_biome_id, _tag]
	img.save_png(path)
	print("needle_shots: ", path)
	return true
