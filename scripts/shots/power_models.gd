extends SceneTree
## Inspect all six powered rigs with their real single-surface VAT materials.
const Figures := preload("res://src/presentation/world_view/attack_forms/power_figures.gd")
const Rig := preload("res://src/presentation/world_view/prop_vat.gd")
const K := Figures.Kind
var _studio := Node3D.new()
var _rig := IsoRig.new()
var _models := Figures.new()
var _out := "res://build/shots/power_models"
var _x := Vector3.RIGHT.rotated(Vector3.UP, PI / 4.0)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _run() -> void:
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	root.add_child(_studio)
	_studio.add_child(_rig)
	_rig.camera.make_current()
	_light()
	for id: StringName in Figures.BY_CARD:
		_models.prepare(_studio, id)
	_models.inlays(Color("#FF731B"), Color("#3ACEFF"))
	for k in Figures.RIGS.size():
		var spacing: float = [1.01, 1.66, 0.88, 1.00, 0.76, 1.22][k]
		var y: float = [0.27, 0.43, 0.27, 0.25, 0.23, 0.46][k]
		_rig.view_size = spacing * (1.19 if k in [K.BEETLE, K.CHEST] else 1.96)
		_rig.snap_to(Vector3.UP * y)
		_models.begin()
		for j in 3:
			var pos := _x * (j - 1) * spacing + Vector3.UP * y
			var heading := Basis(Vector3.UP, [-0.95, 0.17, 1.65][j])
			if k == K.DIE:
				heading = Basis(Vector3.UP, 0.58) * Figures.Die.face_up([2, 4, 6][j])
			if k == K.GUN:
				pos += heading.x * 0.188
			if k in [K.BEETLE, K.CHEST]:
				_rig.snap_to(Vector3.UP * y)
				pos = Vector3.UP * y
				_models.begin()
			var drive := _drive(k, j)
			_models.put(k, Transform3D(heading, pos), drive, 1.08)
			_models.end()
			if k in [K.BEETLE, K.CHEST]:
				await _grab("%s-%d" % [Figures.RIGS[k].KEY, j])
		if k not in [K.BEETLE, K.CHEST]:
			await _grab(Figures.RIGS[k].KEY)
	_models.hide_all()
	_studio.queue_free()
	await process_frame
	Rig.clear_cache()
	VatBake.clear_cache()
	await process_frame
	quit(0)


func _drive(kind: int, step: int) -> Vector4:
	var t := 0.5 * step
	match kind:
		K.BEETLE:
			return Vector4(0.17 if step == 1 else 0.0, 1.0 if step == 1 else 0.0, t, t)
		K.HAND:
			return Vector4(0.58 - t * 0.48, 0.26 + 0.74 * t, 0.75 * t, 0.7 - 0.68 * t)
		K.GUN:
			return Vector4(t, t, t, 0)
		K.CHEST:
			return Vector4(t, t, t, 1.0 - t)
		K.BOLT:
			return Vector4(0.3 * t, t, 0.5, 0)
	return Vector4(0, 0, t, 0.125) if kind == K.DIE else Vector4.ZERO


func _grab(id: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var result := img.save_png(_out.path_join(id + ".png"))
	print("POWER_MODEL ", id, " ", error_string(result))


func _light() -> void:
	var room := WorldEnvironment.new()
	var env := Environment.new()
	room.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#181322")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#D9DEFF")
	env.ambient_light_energy = 0.36
	env.glow_enabled = true
	env.glow_intensity = 0.63
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.78
	_studio.add_child(room)
	for n in 2:
		var lamp := DirectionalLight3D.new()
		lamp.light_color = Color("#FFF5EB") if n == 0 else Color("#BF9AFF")
		lamp.light_energy = 0.91 if n == 0 else 0.44
		lamp.rotation_degrees = Vector3(-54, 18, 0) if n == 0 else Vector3(-22, -128, 0)
		lamp.shadow_enabled = n == 0
		_studio.add_child(lamp)
	var base := MeshInstance3D.new()
	var tile := PlaneMesh.new()
	tile.size = Vector2(70, 70)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#3E3759")
	mat.roughness = 0.94
	tile.material = mat
	base.mesh = tile
	_studio.add_child(base)
