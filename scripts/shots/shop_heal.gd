extends SceneTree
## A still of the shop heal's green glow on the hero (ShopHealGlow) on a biome's real game view, at the game's camera
## size, a moment after the heal. The heal is set into the shop's state of a world that is never stepped (nothing here
## changes the game).
##   godot --path . --audio-driver Dummy --resolution 1600x900 --position -10000,-10000
##     -s scripts/shots/shop_heal.gd -- biome=ruins tag=new [out=<absolute dir>]
## Writes <out>/shop_heal_<biome>_<tag>.png (default out: build/shop_heal/).

const CELL := Vector2i(1600, 900)
## Seconds after the heal the still is taken.
const AFTER_S := 0.45

var _out := ""
var _vp: SubViewport
var _view: WorldViewRoot
var _world: World
var _biome_id: StringName = &"ruins"
var _tag := "new"
var _ids: Array[int] = []
var _t := 0
var _settle := 0.0
var _glow := ShopHealGlow.new()


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_biome_id = StringName(args.get("biome", _biome_id))
	_tag = String(args.get("tag", _tag))
	_out = String(args.get("out", ProjectSettings.globalize_path("res://build/shop_heal/")))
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
	_view.rig.camera.size = _view.rig.view_size * 0.5
	_world.shop_table = ContentCompiler.compile_shop(repo.get_def(&"shop", &"terminal"))
	_glow.pack_fx = _view.pack_fx
	_view.add_child(_glow)
	_glow.setup(WorldReader.new(_world))


func _place() -> void:
	_world.actors.set_pos(0, Vector2.ZERO)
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
	if _t == 90:  # The heal lands
		_world.shop.last_action = ShopState.Action.HEAL
		_world.shop.last_tick = 90
	_glow.sync(WorldReader.new(_world))
	if _t < 90:
		return false
	_settle += delta
	if _settle < AFTER_S:
		return false
	print("shop_heal: %d heal glows played" % _glow.played)
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := _out + "shop_heal_%s_%s.png" % [_biome_id, _tag]
	img.save_png(path)
	print("shop_heal: ", path)
	return true
