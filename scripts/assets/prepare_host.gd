extends SceneTree
## Convert the supplied, static GLBs offline. Pass their folder after --.
## Models stay in bind space. Each view chooses its own world-space size.
const OUTPUT := "res://assets/models/summons/"
const Workshop := preload("prepare_workshop.gd")
const FILES := {
	"cat": "saber cat.glb",
	"medic": "medical drone 3d model.glb",
	"prism": "purple crystal 3d model.glb",
	"bomber": "sci-fi drone 3d model.glb",
	"mine": "mystic gem artifact 3d model.glb",
	"orb": "mystical crystal pedestal 3d model.glb",
	"pulse": "sci-fi portal 3d model.glb",
	"mortar": "laser cannon 3d model.glb",
	"wolf": "bd8b366f-4965-46e6-846c-739be8b0b0d6.glb",
	"fox": "white fox 3d model.glb",
	"sentinel": "stone golem 3d model.glb",
	"hound": "471e1d52-1ad8-4758-acbc-4fc70c9d6956.glb",
	"bolt": "33f0284b-0aa9-4b00-9860-6ef2a62afd85.glb",
	"seeker": "magic crystal cube 3d model.glb",
	"moth": "0298857d-21c2-4f1f-ab37-e6e689904609.glb",
	"spider": "bf8d2ef9-ecca-4c56-997d-aba7b4d4f029.glb",
	"shade": "01ee6559-2e35-4a3f-bb53-26afb022d2fd.glb",
}
const CENTRES := {
	"cat": Vector3.ZERO,
	"wolf": Vector3(0.09, 0, 0),
	"fox": Vector3(0.08, 0, 0.135),
	"sentinel": Vector3(0.0, 0, 0),
	"hound": Vector3(0.015, 0, 0),
	"bolt": Vector3(0, 0.185, 0),
	"seeker": Vector3(0, 0.5, 0),
	"moth": Vector3(0, 0.31, 0),
	"spider": Vector3(0, 0, 0),
	"shade": Vector3(0, 0.42, 0)
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	for id: String in FILES:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(args[0].path_join(FILES[id]), state) != OK:
			quit(1)
			return
		var scene := doc.generate_scene(state)
		var instance := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var arrays := instance.mesh.surface_get_arrays(0)
		scene.free()
		var json := state.get_json()
		var image: Dictionary = json.bufferViews[json.images[0].bufferView]
		var start := int(image.get("byteOffset", 0))
		var jpg := FileAccess.open(OUTPUT + id + ".jpg", FileAccess.WRITE)
		jpg.store_buffer(state.get_buffers()[0].slice(start, start + int(image.byteLength)))
		jpg.close()
		var pieces := {id: _build(arrays, id)} if CENTRES.has(id) else Workshop.build(arrays, id)
		for key: String in pieces:
			if (
				ResourceSaver.save(pieces[key], OUTPUT + key + ".res", ResourceSaver.FLAG_COMPRESS)
				!= OK
			):
				quit(1)
				return
			print(key, " ", pieces[key].get_aabb())
	quit()


func _build(arrays: Array, id: String) -> ArrayMesh:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var arm_mask := _shoulders(vertices, arrays[Mesh.ARRAY_INDEX]) if id == "sentinel" else {}
	var weights := PackedFloat32Array()
	var bones := PackedInt32Array()
	for i in vertices.size():
		var p: Vector3 = vertices[i] - CENTRES[id]
		if id == "cat":
			p = Vector3(p.z, p.y, -p.x)
			var n := normals[i]
			normals[i] = Vector3(n.z, n.y, -n.x)
		vertices[i] = p
		if id == "seeker":
			continue
		var side := 0 if p.z > 0 else 1
		var bone := 1 + side
		var amount := 0.0
		var end := 0
		var mix := 0.0
		match id:
			"moth":
				amount = smoothstep(0.048, 0.127, absf(p.z))
				end = 3 + side
				mix = smoothstep(0.17, 0.44, absf(p.z))
			"shade":
				# Cross-fade sleeves into seven strips of cloth below the collar.
				var sleeve := smoothstep(0.08, 0.28, absf(p.z))
				var hem := (1.0 - smoothstep(-0.34, 0.12, p.y)) * (1.0 - 0.72 * sleeve)
				var strip := clampf(3.0 + 8.0 * p.z, 0.0, 5.999)
				var k := floori(strip)
				var f := strip - k
				bones.append_array(PackedInt32Array([0, bone, 3 + k, 4 + k]))
				weights.append_array(
					PackedFloat32Array(
						[
							(1.0 - sleeve) * (1.0 - hem),
							sleeve * (1.0 - hem),
							hem * (1.0 - f),
							hem * f
						]
					)
				)
				continue
			"bolt":
				amount = smoothstep(0.138, 0.19, absf(p.z))
			"spider":
				# The supplied mesh has three legs on each side.
				var leg := 0 if p.x > 0.145 else (2 if p.x < -0.16 else 1)
				bone = 1 + 3 * side + leg
				amount = maxf(
					1.0 - smoothstep(0.40, 0.52, p.y), smoothstep(0.075, 0.235, absf(p.z))
				)
				if p.x > 0.24 and p.y > 0.41:
					amount *= smoothstep(0.065, 0.18, absf(p.z))
			"sentinel":
				bone = 3 + side
				amount = arm_mask[p]
				if amount == 0.0:
					if p.y < 0.24:
						bone = 5 + side
						amount = 1.0 - smoothstep(0.105, 0.24, p.y)
					elif p.x > 0.1 and p.y > 0.32:
						bone = 1
						amount = smoothstep(0.1, 0.28, p.x)
			"cat":
				bone = 3 + side + (0 if p.x > 0.0 else 2)
				amount = (1.0 - smoothstep(0.14, 0.38, p.y)) * smoothstep(0.06, 0.16, absf(p.x))
				if p.x > 0.21 and absf(p.z) < 0.128 and p.y > 0.14:
					bone = 1
					amount = smoothstep(0.21, 0.34, p.x) * smoothstep(0.14, 0.23, p.y)
				elif p.x < -0.29 and p.y > 0.37:
					bone = 2
					amount = smoothstep(0.37, 0.46, p.y)
			_:
				var tall := id == "hound"
				var low := id == "fox"
				var flank := 0.13 if low else (0.23 if tall else 0.19)
				var shoulder := 0.30 if low else (0.51 if tall else 0.36)
				bone = 3 + side + (0 if p.x > 0.0 else 2)
				amount = (
					(1.0 - smoothstep(shoulder * 0.43, shoulder, p.y))
					* smoothstep(0.02, 0.116, absf(p.x))
				)
				if p.x < -flank and p.y > shoulder * 0.55:
					bone = 2
					amount = (
						smoothstep(flank, flank + 0.12, -p.x)
						* smoothstep(shoulder * 0.55, shoulder, p.y)
					)
					if low:
						amount = maxf(amount, smoothstep(0.29, 0.435, p.y))
						end = 7
						mix = smoothstep(0.33, 0.6, p.y)
				elif p.x > 0.052 and p.y >= shoulder * 0.75:
					bone = 1
					amount = (
						smoothstep(0.05, 0.22, p.x)
						* smoothstep(shoulder * 0.75, shoulder + 0.066, p.y)
					)
		bones.append_array(PackedInt32Array([0, bone, end, 0]))
		weights.append_array(
			PackedFloat32Array([1.0 - amount, amount * (1.0 - mix), amount * mix, 0])
		)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	if id != "seeker":
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Fists overlap the legs and breastplate in projection. Walk the surface
# from each fist to the shoulder so the inner knuckles stay rigid on lift.
func _shoulders(v: PackedVector3Array, indices: PackedInt32Array) -> Dictionary:
	var edges := {}
	var weights := {}
	var stack: Array[Vector3] = []
	for i in indices.size():
		var p := v[indices[i]]
		if not edges.has(p):
			edges[p] = []
			weights[p] = 0.0
			if p.x > 0.22 and p.y < 0.18:
				stack.append(p)
		edges[p].append(v[indices[i - 2 if i % 3 == 2 else i + 1]])
	while not stack.is_empty():
		var p: Vector3 = stack.pop_back()
		var inner_fist := p.x > 0 and p.y < 0.325 and absf(p.z) > 0.125
		if weights[p] > 0 or p.y > 0.36 or (absf(p.z) < 0.17 and p.y > 0.245 and not inner_fist):
			continue
		weights[p] = 1.0
		stack.append_array(edges[p])
	for p: Vector3 in edges:
		if p.y > 0.32:
			weights[p] = maxf(
				weights[p], smoothstep(0.17, 0.3, absf(p.z)) * (1.0 - smoothstep(0.49, 0.62, p.y))
			)
	for iteration in 8:
		var next := weights.duplicate()
		for p: Vector3 in edges:
			if p.y < 0.265:
				continue
			var total := 0.0
			for neighbor: Vector3 in edges[p]:
				total += weights[neighbor]
			next[p] = lerpf(weights[p], total / edges[p].size(), 0.55)
		weights = next
	return weights
