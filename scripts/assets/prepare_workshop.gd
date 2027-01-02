extends RefCounted
## Offline only. Keep the original painted normals and UV seams.
const SWIVEL := 0.255
const POD := Vector3(0.125, 0.125, 0)


static func build(arrays: Array, id: String) -> Dictionary:
	if id in ["orb", "prism"]:
		return _crystal(arrays, id)
	var result := {}
	if id == "bomber":
		result["payload"] = _cut(arrays, false)
		arrays = _cut(arrays, true).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights := PackedFloat32Array()
	var bones := PackedInt32Array()
	for i in vertices.size():
		var p := vertices[i]
		var bone := 1
		var amount := 0.0
		match id:
			"medic":
				p.y -= 0.41
				if p.y > 0.27:
					bone = 3
					amount = 1.0
				elif p.y < 0:
					bone = 1 if p.z > 0 else 2
					amount = smoothstep(0.22, 0.34, absf(p.z))
			"bomber":
				p.y -= 0.44
				bone = 1 if p.z > 0 else 2
				amount = smoothstep(0.13, 0.25, absf(p.z))
			"pulse":
				var r := Vector2(p.x, p.z).length()
				amount = 1.0 - smoothstep(0.12, 0.29, r)
			"mortar":
				amount = smoothstep(0.31, 0.61, p.y) * (1.0 - smoothstep(0.19, 0.32, absf(p.z)))
			"mine":
				p.x += 0.13
				var r := Vector2(p.x, p.z)
				if r.length() < 0.14:
					amount = smoothstep(0.14, 0.245, p.y)
				else:
					bone = 2 + posmod(roundi(r.angle() * 3.0 / TAU), 3)
					amount = smoothstep(0.18, 0.32, r.length())
		vertices[i] = p
		bones.append_array(PackedInt32Array([0, bone, 0, 0]))
		weights.append_array(PackedFloat32Array([1.0 - amount, amount, 0, 0]))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result[id] = mesh
	return result


# The fork tips overlap the gem vertically. Flood from the highest vertex
# through coincident points to extract the gem without cutting the fork.
static func _crystal(arrays: Array, id: String) -> Dictionary:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var edges := {}
	var top := v[0]
	for i in indices.size():
		var p := v[indices[i]]
		if p.y > top.y:
			top = p
		if not edges.has(p):
			edges[p] = []
		edges[p].append(v[indices[i - 2 if i % 3 == 2 else i + 1]])
	var core := {}
	var stack: Array[Vector3] = [top]
	while not stack.is_empty():
		var p: Vector3 = stack.pop_back()
		if core.has(p):
			continue
		core[p] = true
		stack.append_array(edges[p])
	var result := {}
	for gem: bool in [false, true]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for index in indices:
			var p := v[index]
			if core.has(p) != gem:
				continue
			tool.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
			tool.set_uv(arrays[Mesh.ARRAY_TEX_UV][index])
			if gem:
				p = (p - Vector3(-0.01, 0.88, 0)) * 3.08 if id == "orb" else p - Vector3.UP * 0.68
			tool.add_vertex(p)
		tool.index()
		result[id + "_gem" if gem else id] = tool.commit()
	return result


# Separate the projectile where the two thin suspension links meet the housing.


static func _cut(arrays: Array, upper: bool) -> ArrayMesh:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		var poly := []
		for edge in 3:
			var a := indices[i + edge]
			var b := indices[i + (edge + 1) % 3]
			var inside := vertices[a].y >= SWIVEL
			if inside == upper:
				poly.append([vertices[a], normals[a], uv[a]])
			if inside != (vertices[b].y >= SWIVEL):
				var t := inverse_lerp(vertices[a].y, vertices[b].y, SWIVEL)
				poly.append(
					[
						vertices[a].lerp(vertices[b], t),
						normals[a].lerp(normals[b], t).normalized(),
						uv[a].lerp(uv[b], t)
					]
				)
		for j in range(2, poly.size()):
			for v: Array in [poly[0], poly[j - 1], poly[j]]:
				tool.set_normal(v[1])
				tool.set_uv(v[2])
				tool.add_vertex(v[0] if upper else v[0] - POD)
	tool.index()
	return tool.commit()
