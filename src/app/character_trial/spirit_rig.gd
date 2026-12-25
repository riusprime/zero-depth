extends RefCounted
## One source mesh per species in this floor's private view. The authored joints,
## pivots and procedural gait still come from SpiritModels and Menagerie.
const Models := preload("spirit_models.gd")
const SURFACE := preload("spirit_surface.gdshader")
const CHAINS := [&"wings", &"thighs", &"shins", &"paws", &"tails"]
const CAPACITY := 24

var joints: Array[Node3D] = []
var parents: PackedInt32Array
var material := ShaderMaterial.new()
var writer: Object


## Build from the original authoring functions off-tree. No GPU readback, live
## actor references, or mutable poses are stored in the shared description.
static func bake(prototype, species: int) -> Dictionary:
	prototype.kind = species
	prototype.set_meta(&"collect_facets", true)
	Models.assemble(prototype)
	var parts: Array[Node] = prototype.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty() or parts.size() > CAPACITY:
		return {}
	var names := PackedStringArray()
	var rest: Array[Transform3D] = []
	var up := PackedInt32Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in parts.size():
		var part := parts[i] as MeshInstance3D
		if not part.has_meta(&"collect_facets"):
			return {}
		var parent := parts.find(part.get_parent())
		if parent >= i or (parent < 0 and part.get_parent() != prototype):
			return {}
		names.append(part.name)
		rest.append(part.transform)
		up.append(parent)
		var data: Array = part.get_meta(&"collect_facets")
		var base := points.size()
		points.append_array(data[Mesh.ARRAY_VERTEX])
		normals.append_array(data[Mesh.ARRAY_NORMAL])
		colors.append_array(data[Mesh.ARRAY_COLOR])
		for coord: Vector2 in data[Mesh.ARRAY_TEX_UV]:
			uv.append(Vector2(coord.x, float(i)))
		for j: int in data[Mesh.ARRAY_INDEX]:
			triangles.append(base + j)
	var combined := []
	combined.resize(Mesh.ARRAY_MAX)
	combined[Mesh.ARRAY_VERTEX] = points
	combined[Mesh.ARRAY_NORMAL] = normals
	combined[Mesh.ARRAY_COLOR] = colors
	combined[Mesh.ARRAY_TEX_UV] = uv
	combined[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, combined)
	var groups := {}
	for key in CHAINS:
		var order := PackedInt32Array()
		for part: Node3D in prototype.get(key):
			order.append(parts.find(part))
		groups[key] = order
	return {
		"mesh": mesh,
		"names": names,
		"up": up,
		"rest": rest,
		"groups": groups,
		"body": parts.find(prototype.body),
		"jaw": parts.find(prototype.jaw),
		"head": parts.find(prototype.head)
	}


func build(pet, data: Dictionary, renderer: Object) -> void:
	writer = renderer
	parents = data.up
	pet.fur = Color(Models.FUR[pet.kind])
	pet.dark = Color(Models.DARK[pet.kind])
	pet.light = Color(Models.LIGHT[pet.kind])
	for i in parents.size():
		var part := Node3D.new()
		part.name = data.names[i]
		part.transform = data.rest[i]
		var parent: Node3D = pet if parents[i] < 0 else joints[parents[i]]
		parent.add_child(part)
		joints.append(part)
	pet.body = joints[data.body]
	if data.jaw >= 0:
		pet.jaw = joints[data.jaw]
	if data.head >= 0:
		pet.head = joints[data.head]
	for key in CHAINS:
		var nodes: Array = pet.get(key)
		for index: int in data.groups[key]:
			nodes.append(joints[index])
	var draw := MeshInstance3D.new()
	draw.name = "Facets"
	draw.mesh = data.mesh
	# All parts including the leaping paws, tails and wings, in pet-local metres.
	draw.custom_aabb = AABB(Vector3(-2.2, -0.75, -2.2), Vector3(4.4, 3.75, 4.4))
	material.shader = SURFACE
	upload()
	draw.material_override = material
	pet.add_child(draw)


func upload() -> void:
	material.set_shader_parameter(&"joints", writer.joint_rows(joints, parents))
