extends RefCounted
## Only room furniture can cut away. Wall geometry, cover made of slabs,
## niches, arches, cracked doors and the perimeter never enter the index.
const MIN_HEIGHT := 1.65
const EDGE_MARGIN := 0.6
const EXCLUDED := [
	&"slab_concrete",
	&"slab_wide",
	&"building_corner",
	&"root_masonry",
	&"barricade",
	&"root_buttress",
	&"fallen_arch",
	&"canopy_arch",
	&"stone_arch",
	&"grand_arch"
]

var boxes: Array = []
var owners := PackedInt32Array()
var _nodes: Array[MeshInstance3D] = []
var _shapes: Array[TriangleMesh] = []
var _inverse: Array[Transform3D] = []


func build(kit: StageKit, kinds: Array[int], rooms: Array) -> void:
	var shapes := {}
	for i in mini(kit.wall_pieces.size(), kinds.size()):
		if kinds[i] != 1 or kit.wall_pieces[i].size() != 1 or kit.fade_with.has(i):
			continue
		var node: MeshInstance3D = kit.wall_pieces[i][0]
		var piece: StringName = node.get_meta(&"piece", &"")
		var spec: Dictionary = KitModels.SPECS.get(piece, {})
		if piece in EXCLUDED or spec.get("role") not in [&"biome", &"room", &"landmark", &"cover"]:
			continue
		var bounds := node.transform * node.mesh.get_aabb()
		var center := SimPlane.to_sim(bounds.get_center())
		var half := Vector2(bounds.size.x, bounds.size.z) * 0.5
		if not freestanding(center, half, bounds.size.y, rooms):
			continue
		# One acceleration structure per distinct eligible mesh, built under
		# the loading cover. Test the actual silhouette after the grid query.
		if not shapes.has(node.mesh):
			shapes[node.mesh] = node.mesh.generate_triangle_mesh()
		if shapes[node.mesh] == null:
			continue
		_shapes.append(shapes[node.mesh])
		_inverse.append(node.transform.affine_inverse())
		_nodes.append(node)
		owners.append(i)
		boxes.append([center, half, 0.0, bounds.end.y])


static func freestanding(center: Vector2, half: Vector2, height: float, rooms: Array) -> bool:
	if height < MIN_HEIGHT or minf(half.x, half.y) < 0.38:
		return false
	var footprint := Rect2(center - half, 2.0 * half).grow(EDGE_MARGIN)
	for room: Rect2 in rooms:
		if room.encloses(footprint):
			return true
	return false


func blocked(index: Dictionary, camera: Vector2, hero: Vector2) -> PackedInt32Array:
	var out := PackedInt32Array()
	if boxes.is_empty():
		return out
	var hits := Occlusion.select_in(camera, index, [hero], boxes)
	if hits.is_empty():
		return out
	var start := SimPlane.to_3d(hero, SimPlane.CORE_HEIGHT)
	var end := start + SimPlane.to_3d(camera, tan(deg_to_rad(index.pitch))) * 30.0
	for k in hits:
		if not _nodes[k].is_visible_in_tree():
			continue
		var inv := _inverse[k]
		if not _shapes[k].intersect_segment(inv * start, inv * end).is_empty():
			out.append(owners[k])
	return out
