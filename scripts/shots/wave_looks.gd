extends SceneTree
## A still of the Gun's Wave shots in flight on a biome's real game view (WorldViewRoot), at the game's camera size:
## the hero fires Waves held down, turning its aim so the bands cross the screen at several angles. One element (or
## none) per shot. Nothing here changes the game.
##   godot --path . --audio-driver Dummy --resolution 1600x900 --position -10000,-10000
##     -s scripts/shots/wave_looks.gd -- element=frost_core biome=frozen_shore [out=<absolute dir>]
## Writes <out>/wave_<element or none>.png (default out: build/shots/wave_looks/).

const CELL := Vector2i(1600, 900)
## The aims the hero turns through (1/4096 turns), a few ticks each, and the tick the still is taken.
const AIMS := [300, 1300, 2300, 3300]
const AIM_TICKS := 22
const SHOT_TICK := 150

var _out := ""
var _vp: SubViewport
var _view: WorldViewRoot
var _world: World
var _element := ""
var _t := 0
## The still's middle cropped by this factor and scaled back up (a closer look at the bands).
var _zoom := 1.0


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_element = String(args.get("element", ""))
	var biome_id := StringName(args.get("biome", "frozen_shore"))
	_out = String(args.get("out", ProjectSettings.globalize_path("res://build/shots/wave_looks/")))
	if not _out.ends_with("/"):
		_out += "/"
	DirAccess.make_dir_recursive_absolute(_out)
	var repo := SharedContent.repo()
	_vp = SubViewport.new()
	_vp.size = CELL
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	var items: Array = [&"gun_wave"]
	if _element != "":
		items.append(StringName(_element))
	_world = Mx4World.world(&"gun", items)
	_world.actors.invuln[0] = 1 << 24
	var biome: BiomeDefinition = repo.get_def(&"biomes", biome_id)
	_view = WorldViewRoot.new()
	_view.stage.prop_style = biome.id
	_view.stage.mood = biome.mood
	_view.stage.look = biome.look
	_vp.add_child(_view)
	_view.setup(WorldReader.new(_world), biome.palette, 12.0)
	_view.rig.set_process(false)
	_view.rig.camera.current = true
	_view.rig.camera.size = _view.rig.view_size * 0.7
	_zoom = float(args.get("zoom", "1.0"))


func _process(_delta: float) -> bool:
	_t += 1
	var aim: int = AIMS[(_t / AIM_TICKS) % AIMS.size()]
	_world.step(Mx4World.frame(0, InputFrame.SHOOT, aim))
	_view.sync()
	_view.rig.snap_to(SimPlane.to_3d(_world.actors.pos(0)))
	if _t < SHOT_TICK:
		return false
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if _zoom > 1.0:
		var size := Vector2i(Vector2(CELL) / _zoom)
		img = img.get_region(Rect2i((CELL - size) / 2, size))
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	var path := _out + "wave_%s.png" % (_element if _element != "" else "none")
	img.save_png(path)
	print("wave_looks: %d waves drawn; %s" % [_view.waves.waves, path])
	return true
