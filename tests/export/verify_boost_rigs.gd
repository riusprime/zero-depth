extends Node
## Private autoload in a disposable copy of the Boost player. See the release
## checks in docs/roadmap/v0.15.0/QA.md. Excluded from the exported project.
##
## An on-demand bake can look identical to a missing precomputed table. Demand
## the actual compressed file and match its decoded floats to the texture data.

const PropRig := preload("res://src/presentation/world_view/prop_vat.gd")
const Forge := preload("res://src/presentation/world_view/forge_relief.gd")
const Masonry := preload("res://src/presentation/world_view/crack_relief.gd")
const Gate := preload("res://src/presentation/world_view/fold_gate.gd")
const Rim := preload("res://src/presentation/world_view/abyss/rim.gd")
const Relic := preload("res://src/presentation/world_view/abyss/relic.gd")
const Vault := preload("res://src/presentation/world_view/abyss/vault.gd")
const Obelisk := preload("res://src/presentation/world_view/abyss/obelisk.gd")
const Paver := preload("res://src/presentation/world_view/abyss/paver.gd")
const Causeway := preload("res://src/presentation/world_view/abyss/causeway.gd")
const DEVICES := [Forge, Masonry, Gate, Rim, Relic, Vault, Obelisk, Paver, Causeway]
const Figures := preload("res://src/presentation/world_view/attack_forms/power_figures.gd")
const FOLD := [
	WorldReader.KIND_VOID_STALKER,
	WorldReader.KIND_VOID_SENTRY,
	WorldReader.KIND_VOID_RAY,
	WorldReader.KIND_VOID_BLOOM,
	WorldReader.KIND_VOID_WEAVER,
	WorldReader.KIND_VOID_KNIGHT,
	WorldReader.KIND_FAULT_REGENT,
]
const REPORT := "user://packed_rigs.json"
var _errors: Array[String] = []
var _tables := {}
var _models := {}


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--verify-boost-rigs"):
		process_mode = Node.PROCESS_MODE_ALWAYS
		print("PACKED RIGS boot")
		_verify.call_deferred()


var _age := 0


func _process(_delta: float) -> void:
	_age += 1
	if _age not in [1, 150, 1000, 4000, 9500, 25000]:
		return
	var current := get_tree().current_scene
	var info := []
	for child in get_tree().root.get_children():
		if child is BootSplash:
			info.append([child.phase, child.is_processing_input(), child.lifted()])
		elif child is Main:
			info.append([child.name, child._menu, child.hub != null, child.view != null])
	print("PACKED RIGS frame ", _age, " ", current, " ", info)


func _verify() -> void:
	while get_tree().current_scene == null:
		await get_tree().process_frame
	var splash := get_tree().current_scene
	while is_instance_valid(splash) and splash is BootSplash and splash.is_processing_input():
		await get_tree().process_frame
	while not get_tree().current_scene is Main:
		await get_tree().process_frame
	var main := get_tree().current_scene as Main
	while not main._menu is MainMenu:
		await get_tree().process_frame
	print("PACKED RIGS menu")
	await get_tree().process_frame
	(main._menu as MainMenu).play_pressed.emit()
	while main.loads.busy() or main.loads.cover.showing() or main.hub == null:
		await get_tree().process_frame
	print("PACKED RIGS hall")
	main.show_build_picker()
	while not main._menu is BuildPicker:
		await get_tree().process_frame
	print("PACKED RIGS roster")
	for tick in 30:
		await get_tree().process_frame
	(main._menu as BuildPicker).picked.emit(&"gun")
	while main.view == null or main.loads.busy() or main.loads.cover.showing():
		await get_tree().process_frame
	print("PACKED RIGS first floor")
	while main.driver.reader.arriving() or not ViewWarmup.common_done():
		await get_tree().process_frame
	main.driver.paused = true
	await RenderingServer.frame_post_draw
	if not OS.has_feature("release") or not ViewPrefs.enemy_vat:
		_errors.append("The release player must have enemy VAT enabled.")
	print("PACKED RIGS warmed")
	_check_actors()
	for rig in DEVICES + Figures.RIGS:
		var model := PropRig.prepare(rig.KEY, rig.build)
		_check_model(model.mesh, model.pose)
	if _models.size() != FOLD.size() + DEVICES.size() + Figures.RIGS.size():
		_errors.append("Duplicated or missing model registration.")
	var report := {
		"version": ProjectSettings.get_setting("application/config/version"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"packed": OS.has_feature("release"),
		"vat_enabled": ViewPrefs.enemy_vat,
		"tables": _tables,
		"models": _models,
		"errors": _errors,
	}
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	if file == null:
		_errors.append("Could not save report")
	else:
		file.store_string(JSON.stringify(report, "  "))
		file.close()
	print("PACKED RIGS tables=", _tables.size(), " models=", _models.size(), " errors=", _errors)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


func _check_actors() -> void:
	var other := [WorldReader.KIND_CHARGER, WorldReader.KIND_HATCHLING]
	for kind: int in ShaderWarmup.HORDE_KINDS + other + SoloVat.KINDS:
		if not VatCrowd.supports(kind):
			continue
		var pose := VatBake.pose_for(kind)
		if kind in FOLD:
			_check_model(VatBake.mesh_for(kind, Color.TRANSPARENT, 0.0, Color.BLACK), pose)
		else:
			_check_table(pose)


func _check_table(pose: Dictionary) -> void:
	var key: String = pose.key
	if _tables.has(key):
		return
	var values: PackedFloat32Array = pose.data
	var saved := VatBake.read_rows(VatBake.POSE_PATH, key, values.size())
	if saved.is_empty() or saved.to_byte_array() != values.to_byte_array():
		_errors.append("Missing or different data for " + key)
	var image: Image = pose.image
	var texture: Texture2D = pose.texture
	if texture == null or texture.get_size() != Vector2(image.get_size()):
		_errors.append("Incorrect texture size for " + key)
	if image.get_data() != values.to_byte_array():
		_errors.append("The source image differs for " + key)
	_tables[key] = [values.size(), pose.joints.size(), image.get_width(), image.get_height()]


func _check_model(mesh: ArrayMesh, pose: Dictionary) -> void:
	_check_table(pose)
	var key: String = pose.key
	if mesh == null or mesh.get_surface_count() != 1:
		_errors.append("Missing combined surface for " + key)
		return
	var vertices := mesh.surface_get_array_len(0)
	var indices := mesh.surface_get_array_index_len(0)
	var triangles := (indices if indices > 0 else vertices) / 3
	var bounds := mesh.get_aabb()
	if vertices < 3 or triangles < 1 or not bounds.has_volume():
		_errors.append("Empty geometry for " + key)
	_models[key] = {
		"vertices": vertices,
		"triangles": triangles,
		"joints": pose.joints.size(),
		"animation_drives": pose.drives,
		"bounds_m": str(bounds),
	}
