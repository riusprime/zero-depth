extends SceneTree
## One Gun Wave in flight on a biome's real game view (WorldViewRoot), shot from three angles at the same moment: the
## game's iso camera, a low camera beside and behind the band, and a camera in front of it looking back. With
## marker=1 the game camera's still also shows a thin red frame on the ground: the band's true hit area (the sim's
## half width each side, its depth along the flight), so the drawn crest can be checked against it. The game camera
## itself is never moved; the other angles use a second camera. Nothing here changes the game.
##   godot --path . --audio-driver Dummy --resolution 1600x900 --position -10000,-10000
##     -s scripts/shots/wave_angles.gd -- element=ember_core [marker=1] [out=<absolute dir>]
## Writes <out>/wave_<element or none>_<iso|side|front|iso_marker>.png (default out: build/shots/wave_angles/).

const CELL := Vector2i(1600, 900)
## The hero's aim by default (1/4096 turns; aim=<n> to change it): the band rolls down the screen towards the iso
## camera, its width across the screen.
const AIM_DEFAULT := 3584
## Ticks the trigger is held (one wave leaves), and the ticks after the wave appears when the stills are taken.
const FIRE_TICKS := 2
const FLY_TICKS := 30
## Frames each angle waits before its still (the sim is paused; the wave's own effects keep playing).
const SETTLE := 8

var _out := ""
var _vp: SubViewport
var _view: WorldViewRoot
var _world: World
var _cam: Camera3D
var _element := ""
var _marker := false
var _t := 0
var _since := -1
var _shots: Array[String] = []
var _stage := 0
var _aim := AIM_DEFAULT
var _band_at := Vector3.ZERO
var _band_x := Vector3.RIGHT
var _band_z := Vector3.BACK
var _band_half := 1.0


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_element = String(args.get("element", ""))
	_marker = String(args.get("marker", "0")) == "1"
	_aim = int(args.get("aim", str(AIM_DEFAULT)))
	var biome_id := StringName(args.get("biome", "frozen_shore"))
	_out = String(args.get("out", ProjectSettings.globalize_path("res://build/shots/wave_angles/")))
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
	_view.rig.camera.size = _view.rig.view_size * 0.6
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_vp.add_child(_cam)


func _process(_delta: float) -> bool:
	if _since < FLY_TICKS:
		_t += 1
		var held := InputFrame.SHOOT if _t <= FIRE_TICKS else 0
		_world.step(Mx4World.frame(0, held, _aim))
		_view.sync()
		_view.rig.snap_to(SimPlane.to_3d(_world.actors.pos(0)))
		if _since >= 0 or _view.waves.waves > 0:
			_since += 1
		if _since == FLY_TICKS:
			_aim_cameras()
		return false
	# Each angle: the camera set, a few frames to settle (the render lags a frame), then the still.
	_stage += 1
	var k := (_stage - 1) / SETTLE
	if (_stage - 1) % SETTLE == 0:
		_set_view(k)
		return false
	if (_stage - 1) % SETTLE < SETTLE - 1:
		return false
	_save(k)
	return k >= _shots.size() - 1


func _aim_cameras() -> void:
	var s: Dictionary = WorldReader.new(_world).wave_shots()[0]
	_band_half = float(s["half"])
	_band_x = SimPlane.to_3d(s["dir"], 0.0).normalized()
	_band_z = SimPlane.to_3d(Vector2(-s["dir"].y, s["dir"].x), 0.0).normalized()
	_band_at = _view.waves.to_global(SimPlane.to_3d(s["pos"], 0.0))
	print("wave_angles: half width %.2f m, %d waves drawn" % [_band_half, _view.waves.waves])
	_shots = ["iso", "side", "front"]
	if _marker:
		_shots = ["iso_marker"]
		_add_marker(float(s.get("depth", WaveShots.DEPTH_M)))


func _set_view(k: int) -> void:
	var which := _shots[k]
	if which.begins_with("iso"):
		_view.rig.camera.current = true
		return
	_cam.current = true
	var look := _band_at + Vector3.UP * 0.5
	var from: Vector3
	if which == "side":
		from = _band_at - _band_x * 3.5 + _band_z * (_band_half + 1.5) + Vector3.UP * 0.6
	else:
		from = _band_at + _band_x * 5.0 + Vector3.UP * 1.1
	_cam.look_at_from_position(from, look, Vector3.UP)


func _save(k: int) -> void:
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := _out + "wave_%s_%s.png" % [_element if _element != "" else "none", _shots[k]]
	img.save_png(path)
	print("wave_angles: %s" % path)


## A thin red frame on the ground round the band's hit area, and a post at each end of its width.
func _add_marker(depth: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.1, 0.1)
	var t := 0.05
	var base := _band_at + Vector3.UP * 0.03
	var bars := [
		[base + _band_x * depth * 0.5, Vector3(t, t, _band_half * 2.0)],
		[base - _band_x * depth * 0.5, Vector3(t, t, _band_half * 2.0)],
		[base + _band_z * _band_half, Vector3(depth, t, t)],
		[base - _band_z * _band_half, Vector3(depth, t, t)],
		[base + _band_z * _band_half + Vector3.UP * 0.6, Vector3(t, 1.2, t)],
		[base - _band_z * _band_half + Vector3.UP * 0.6, Vector3(t, 1.2, t)],
	]
	for b: Array in bars:
		var box := BoxMesh.new()
		box.size = b[1]
		var n := MeshInstance3D.new()
		n.mesh = box
		n.material_override = mat
		n.transform = Transform3D(Basis(_band_x, Vector3.UP, _band_z), b[0])
		_view.add_child(n)
		n.global_transform = Transform3D(Basis(_band_x, Vector3.UP, _band_z), b[0])
