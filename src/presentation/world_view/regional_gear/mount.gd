extends RefCounted
## Fittings are made once per kind in the current district. Share both the
## mesh on live actors and its CPU arrays during asynchronous VAT preparation.
## The cache holds no actors, source materials or skeletons.
const Pieces := preload("pieces.gd")
const Vault := preload("vault.gd")
const ARRAYS := &"regional_arrays"
const PROFILE := &"regional_profile"

static var _district: StringName
static var _kits := {}
static var _metal: StandardMaterial3D


static func clear_cache() -> void:
	_district = &""
	_kits.clear()
	_metal = null


static func live(root: Node3D, kind: int) -> void:
	if root.has_meta(&"enemy_avatar"):
		mount(root.get_meta(&"enemy_avatar") as AvatarBase, kind)


static func mount(avatar: AvatarBase, kind: int) -> void:
	if avatar == null or avatar.has_meta(PROFILE) or avatar.has_meta(&"vault_variant"):
		return
	var key := EnemyPalettes.Swatch.region(avatar.enemy_tint)
	if avatar is WardenAvatar:
		if not avatar.has_model or avatar.vat:
			return
		key = Vault.style(avatar.look_kind, avatar.enemy_tint)
		kind = WorldReader.KIND_WARDEN
	elif not EnemyPalettes.KIND_IDS.has(kind):
		return
	if key == &"":
		return
	if _district != key:
		_kits.clear()
		_district = key
	if not _kits.has(kind):
		_kits[kind] = _make(EnemyPalettes.KIND_IDS[kind], key)
	# Rubble and Echo fittings belong to the variant itself, not the floor's overlay.
	avatar.set_meta(&"vault_variant" if key in [&"crust", &"echo"] else PROFILE, key)
	var kit: Dictionary = _kits[kind]
	for slot: StringName in kit:
		var parent := _joint(avatar, kind, slot)
		if parent == null:  # An optional source model is missing in a development checkout.
			continue
		var part := MeshInstance3D.new()
		part.name = "Fitting_%s" % slot
		part.mesh = kit[slot]
		part.material_override = _metal
		part.extra_cull_margin = .5
		parent.add_child(part)


static func _make(id: StringName, district: StringName) -> Dictionary:
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.vertex_color_use_as_albedo = true
		_metal.roughness = .91
		# A nonemissive accent uses linear vertex albedo, never the atlas UV at (0,0).
		_metal.set_meta(SoloVat.LOOK, &"accent")
	var kit := {}
	var parts := (
		Vault.pieces(district)
		if id == &"warden"
		else Pieces.new().fit(id, district, EnemyPalettes.ROLES[id])
	)
	for slot: StringName in parts:
		var arrays: Array = parts[slot].vertex_arrays()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.set_meta(ARRAYS, arrays)
		kit[slot] = mesh
	return kit


## Parent directly to each rig's existing piece frame. VAT walks up from the
## piece to its nearest joint. No joint tables, drive ranges or clips change.
static func _joint(rig: Variant, kind: int, slot: StringName) -> Node3D:
	var joint: Node3D
	match kind:
		WorldReader.KIND_CHARGER:
			joint = rig.body if slot == &"body" else rig._femurs[0 if slot == &"femur_r" else 1]
		WorldReader.KIND_HATCHLING:
			if rig.has_model:
				joint = rig._joints[4 if slot == &"breath" else 2][2]
		WorldReader.KIND_NEEDLE, WorldReader.KIND_SNIPER:
			joint = rig.shell if slot == &"shell" else rig.barrel
		WorldReader.KIND_WARDEN:
			joint = rig.rig if slot == &"rig" else rig.fists[0 if slot == &"knuckle_r" else 1]
		WorldReader.KIND_LENS_DRONE:
			joint = rig.pod.get_node_or_null("Model/body") if slot == &"pod_body" else rig.ring
		_:
			joint = rig.parts.get(String(slot))
	return joint
