extends RefCounted
## Offline, normalized stage meshes only. Cosine-weighted hemisphere rays in
## model proportions. Tile seams keep distinct normals and identical geometry.
const RAYS := 24
const REACH := 0.30
const OFFSET := 0.0025
const GOLDEN_ANGLE := 2.39996323


static func shade(mesh: ArrayMesh, size: Vector3, painted := false) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if (
		positions.size() != normals.size()
		or indices.is_empty()
		or size[size.min_axis_index()] <= 0.0
	):
		return null
	var scale := (size / size[size.max_axis_index()]).max(Vector3.ONE * 0.01)
	var vertices := PackedVector3Array()
	vertices.resize(indices.size())
	for i in indices.size():
		vertices[i] = positions[indices[i]] * scale
	var bvh := TriangleMesh.new()
	if not bvh.create_from_faces(vertices):
		return null
	var hemisphere := PackedVector3Array()
	for ray in RAYS:
		var radius := sqrt((ray + 0.5) / RAYS)
		var phi := ray * GOLDEN_ANGLE
		hemisphere.append(
			Vector3(radius * cos(phi), sqrt(1.0 - radius * radius), radius * sin(phi))
		)
	var colors := PackedColorArray()
	colors.resize(positions.size())
	for i in positions.size():
		var n := (normals[i] / scale).normalized()
		var start := positions[i] * scale + n * OFFSET
		var frame := Basis(Quaternion(Vector3.UP, n))
		var covered := 0.0
		for ray: Vector3 in hemisphere:
			var hit := bvh.intersect_segment(start, start + frame * ray * REACH)
			if not hit.is_empty():
				var p: Vector3 = hit["position"]
				covered += 1.0 - smoothstep(0.0, REACH, start.distance_to(p))
		# Gentle soil at the foot. Preserve the silhouette of open upper surfaces.
		var foot := (1.0 - smoothstep(0.0, 0.19, positions[i].y)) * (1.0 - maxf(n.y, 0.0))
		var sun := clampf(1.0 - 0.68 * covered / RAYS - 0.17 * foot, 0.38, 1.0)
		colors[i] = Color(sun, sun, lerpf(sun, 1.0, 0.10), 1.0)
		if painted:
			colors[i] *= data[Mesh.ARRAY_COLOR][i]
	data[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return result if painted else _keep_directions(mesh, result)


## Godot decodes normals and tangents from octahedral 16-bit directions.
## A second trip through add_surface_from_arrays can round them down again.
## The 4.7 offline baker copies the untouched position/direction stream and
## lets Godot encode only the new attributes. Abort on a layout change.
static func _keep_directions(source: ArrayMesh, shaded: ArrayMesh) -> ArrayMesh:
	var src: Array = source.get("_surfaces")
	var dst: Array = shaded.get("_surfaces")
	if src.size() != 1 or dst.size() != 1:
		return null
	var before: Dictionary = src[0]
	var after: Dictionary = dst[0]
	if (
		(before.format | Mesh.ARRAY_FORMAT_COLOR) != after.format
		or before.vertex_count != after.vertex_count
		or before.vertex_data.size() != after.vertex_data.size()
		or before.index_data != after.index_data
		or before.aabb != after.aabb
	):
		return null
	after.vertex_data = before.vertex_data
	var result := ArrayMesh.new()
	result.set("_surfaces", dst)
	var original := source.surface_get_arrays(0)
	var baked := result.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]:
		if original[channel] != baked[channel]:
			return null
	return result
