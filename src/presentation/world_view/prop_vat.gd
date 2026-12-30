extends Node3D
## Single-surface VAT for devices and small companions. A rig is created once
## under the loading cover. Instances share a mesh, shader and bone textures.
## Each instance gets four independent controls, including its own clip phase.
const Cut := preload("biome_foes/carving.gd")
const UNIT := [0.0, 1.0, false]
const CYCLE := [0.0, 1.0, true]
const WHITE := Color.WHITE
static var _sets := {}
static var _poses := {}

var _key := ""
var _drives := []
var _grids := []
var _joints := []
var _surface := {}
var _live := []
# The bake records the same depth-first order as the reference model, even
# when its arms, shell plates or toes branch across several nested pivots.
var _collecting := false
var _children := [[]]


func control(samples: int, looping := false) -> int:
	var id := _drives.size()
	assert(id < 4 and samples > 1)
	_grids.append([[id, samples]])
	_drives.append(CYCLE if looping else UNIT)
	return id


## The transform is local to the parent joint. The same callable powers
## the reference animation and the bake, sampled at the control's resolution.
func pivot(label: String, axis: int, op: Callable, parent := -1) -> int:
	var n: Node3D
	if _collecting:
		_children[parent + 1].append(_children.size())
		_children.append([])
	else:
		n = Node3D.new()
		n.name = label
		var base: Node3D = self if parent < 0 else _joints[parent][2]
		base.add_child(n)
		_live.append(n)
	_joints.append([axis, parent, n, op])
	return _joints.size() - 1


func piece(cut: Cut, joint := -1, light := Color.TRANSPARENT) -> void:
	plate(cut.vertex_arrays(), joint, light)


## Prepared plates and locally authored solids enter the same surface sequence.
func plate(arrays: Array, joint := -1, light := Color.TRANSPARENT) -> void:
	if not _surface.has(light):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = WHITE
		m.roughness = 0.94
		m.metallic_specular = 0.26
		m.set_meta(SoloVat.LOOK, &"plate" if light.a <= 0 else &"accent")
		if light.a > 0.0:
			m.emission_enabled = true
			m.emission = light
		_surface[light] = m
	if _collecting:
		(
			_children[joint + 1]
			. append(
				{
					"arrays": arrays,
					"joint": joint,
					"xf": Transform3D.IDENTITY,
					"look": SoloVat.surface_look(_surface[light]),
				}
			)
		)
		return
	var mi := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
	mi.material_override = _surface[light]
	var target: Node3D = self if joint < 0 else _joints[joint][2]
	target.add_child(mi)


func _gather(n: int, into: Array) -> void:
	for child: Variant in _children[n]:
		if child is int:
			_gather(child, into)
		else:
			into.append(child)


func vat_rig() -> Dictionary:
	return SoloVat.rig(_key, _drives, _grids, _joints, true)


func pose(drives: Vector4) -> void:
	for i in _joints.size():
		var rec: Array = _joints[i]
		var n: Node3D = _live[i]
		n.transform = (rec[3] as Callable).call([drives[rec[0]]])


static func make_reference(key: String, make: Callable) -> Node3D:
	var model = new()
	model._key = key
	make.call(model)
	return model


static func prepare(key: String, make: Callable, look := "") -> Dictionary:
	# Several stone palettes can share the same transform table.
	var cache_key := key + "|" + look
	if _sets.has(cache_key):
		return _sets[cache_key]
	var model = new()
	model._key = key
	model._collecting = true
	make.call(model)
	if not _poses.has(key):
		_poses[key] = VatBake.bake(model)
	var clip: Dictionary = _poses[key]
	var parts := []
	model._gather(0, parts)
	var mesh := VatBake.pack_prop(parts)
	# The persistent clip table needs indices, never references to the retired rig.
	for j: Dictionary in clip.joints:
		j.erase("frame")
		j.erase("node")
	model.free()
	_sets[cache_key] = {"mesh": mesh, "pose": clip}
	return _sets[cache_key]


static func prepared(key: String) -> bool:
	return _sets.has(key + "|")


static func clear_cache() -> void:
	_sets.clear()
	_poses.clear()


## The swept bounds include the furthest extent of a loose slab, lid or limb.
static func draw_set(
	key: String, make: Callable, count: int, bounds: AABB, look := "", inlay := false
) -> MultiMeshInstance3D:
	var table := prepare(key, make, look)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = table.mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = bounds
	var node := MultiMeshInstance3D.new()
	node.name = key.to_pascal_case()
	node.multimesh = mm
	var pose: Dictionary = table.pose
	if inlay:
		pose = pose.duplicate()
		pose.inlay = true
	node.material_override = VatLooks.material(pose, mm.mesh.get_meta(&"two_sided", false))
	node.set_meta(&"shader_warm", true)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return node


static func set_pose(
	node: MultiMeshInstance3D, i: int, xf: Transform3D, d: Vector4, glow: float
) -> void:
	var mm := node.multimesh
	mm.set_instance_transform(i, xf)
	mm.set_instance_custom_data(i, Color(d.x, d.y, d.z, d.w))
	mm.set_instance_color(i, VatLooks.instance_color(Vector4.ZERO, glow))
