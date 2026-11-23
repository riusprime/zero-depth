extends SceneTree
## A still of a hit on the hero a moment after it lands, on a biome's real game view with the HUD over it: the red
## edge flash (LowHpVignette.hit), the hero's hit flash and blink (HurtBlink). The hit is dealt to a world that is
## never stepped (nothing here changes the game).
##   godot --path . --audio-driver Dummy --resolution 1600x900 --position -10000,-10000
##     -s scripts/shots/hit_flash.gd -- biome=ruins tag=new [out=<absolute dir>] [share=0.1]
## Writes <out>/hit_flash_<biome>_<tag>.png (default out: build/hit_flash/).

const CELL := Vector2i(1600, 900)
## Seconds after the hit the still is taken.
const AFTER_S := 0.06

var _out := ""
var _vp: SubViewport
var _view: WorldViewRoot
var _world: World
var _biome_id: StringName = &"ruins"
var _tag := "new"
var _ids: Array[int] = []
var _t := 0
var _settle := 0.0
var _hud := Hud.new()
var _share := 0.1


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_biome_id = StringName(args.get("biome", _biome_id))
	_tag = String(args.get("tag", _tag))
	_share = float(args.get("share", _share))
	_out = String(args.get("out", ProjectSettings.globalize_path("res://build/hit_flash/")))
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
	_vp.add_child(_hud)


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
	if _t == 90:  # The hit lands: a share of max HP
		_world.actors.invuln[0] = 0
		var mx := _world.actors.max_hp[0]
		Damage.hit(_world, 0, maxi(1, roundi(mx * _share)), 9, 9, 9, 0, Vector2(3, 0), Vector2.ZERO)
	_hud.sync(WorldReader.new(_world))
	if _t < 90:
		return false
	_settle += delta
	if _settle < AFTER_S:
		return false
	print(
		(
			"hit_flash: edge alpha %.2f, flashing %s"
			% [_hud.vignette().shown_alpha(), _hud.vignette().flashing()]
		)
	)
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := _out + "hit_flash_%s_%s.png" % [_biome_id, _tag]
	img.save_png(path)
	print("hit_flash: ", path)
	return true
