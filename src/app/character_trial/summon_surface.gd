extends RefCounted


## A small albedo lift keeps the painted values readable in dark rooms.
static func attach(
	parent: Node3D, label: String, mesh: Mesh, texture: Texture2D, brightness := 1.0
) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.albedo_color = Color(brightness, brightness, brightness).linear_to_srgb()
	mat.roughness = 0.78
	mat.metallic_specular = 0.28
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color.WHITE
	mat.emission_texture = texture
	mat.emission_energy_multiplier = 0.18 * brightness
	part.material_override = mat
	parent.add_child(part)
	return part


static func bind(skeleton: Skeleton3D, part: MeshInstance3D, labels: Array) -> void:
	var skin := Skin.new()
	for label: String in labels:
		skin.add_bind(skeleton.add_bone(label), Transform3D.IDENTITY)
	part.skin = skin
	part.skeleton = NodePath("..")
	part.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 3, 2))
