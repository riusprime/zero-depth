extends SceneTree
## Offline helper. Usage -- path.glb yaw_degrees name1 name2 name3
## The batch is separated by real empty planes. Reject a fused or incomplete sheet.
const DEST := "res://art_raw/biome_enemies/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var src := GLTFDocument.new()
	var state := GLTFState.new()
	var result := src.append_from_file(ProjectSettings.globalize_path(args[0]), state)
	assert(result == OK, "Could not read GLB")
	var scene := src.generate_scene(state)
	var items := scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		items.push_front(scene)
	assert(items.size() == 1, "Expected one textured source mesh")
	var item: MeshInstance3D = items[0]
	var xf := item.transform
	var par := item.get_parent()
	while par is Node3D:
		xf = par.transform * xf
		par = par.get_parent()
	var yaw := Basis(Vector3.UP, deg_to_rad(args[1].to_float()))
	xf = Transform3D(yaw, Vector3.ZERO) * xf
	var mesh := item.mesh
	assert(mesh.get_surface_count() == 1)
	var mat: BaseMaterial3D = mesh.surface_get_material(0)
	var albedo := mat.albedo_texture.get_image()
	if albedo.is_compressed():
		albedo.decompress()
	if albedo.has_mipmaps():
		albedo.clear_mipmaps()
	var ratio := 2048.0 / maxi(albedo.get_width(), albedo.get_height())
	if ratio < 1:
		albedo.resize(
			roundi(albedo.get_width() * ratio),
			roundi(albedo.get_height() * ratio),
			Image.INTERPOLATE_LANCZOS
		)
	albedo.convert(Image.FORMAT_RGB8)
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = ImageTexture.create_from_image(albedo)
	finish.roughness = 0.81
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var data := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = xf * data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var xs := PackedFloat32Array()
	for p in pos:
		xs.append(p.x)
	xs.sort()
	var cuts := PackedFloat32Array()
	var span := xs[-1] - xs[0]
	for k in range(1, 3):
		var largest := 0.0
		var cut := 0.0
		for j in range(1, xs.size()):
			var mid := 0.5 * (xs[j] + xs[j - 1])
			if absf((mid - xs[0]) / span - k / 3.0) > 0.13:
				continue
			var width := xs[j] - xs[j - 1]
			if width > largest:
				largest = width
				cut = mid
		cuts.append(cut)
		print("Gap ", k, " at ", cut, " width ", largest)
	var groups := [[], [], []]
	var crossing := 0
	for t in range(0, index.size(), 3):
		var group := cuts.bsearch(pos[index[t]].x)
		for j in 3:
			var idx := index[t + j]
			if group != cuts.bsearch(pos[idx].x):
				crossing += 1
			groups[group].append(idx)
	print("Indices in groups ", groups.map(func(g): return g.size()), " crossings ", crossing)
	if crossing or groups.any(func(a): return a.size() < 600):
		printerr("No clean separation for three actors")
		scene.free()
		quit(1)
		return
	for k in 3:
		var part := args[k + 2].split(",")
		var id := part[0]
		var turn := Basis(Vector3.UP, deg_to_rad(part[1].to_float() if part.size() > 1 else 0.0))
		var lo := Vector3.INF
		var hi := -lo
		for j in groups[k]:
			lo = lo.min(turn * pos[j])
			hi = hi.max(turn * pos[j])
		var origin := Vector3((hi.x + lo.x) * 0.5, lo.y, (hi.z + lo.z) * 0.5)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var norm_matrix := turn * xf.basis.inverse().transposed()
		for j in groups[k]:
			st.set_normal((norm_matrix * n[j]).normalized())
			st.set_uv(uv[j])
			st.add_vertex((turn * pos[j] - origin) / (hi.y - lo.y))
		st.index()
		var model := st.commit()
		model.surface_set_material(0, finish)
		var parent := Node3D.new()
		parent.name = id
		var mi := MeshInstance3D.new()
		mi.name = id + "_mesh"
		mi.mesh = model
		parent.add_child(mi)
		mi.owner = parent
		var doc := GLTFDocument.new()
		doc.image_format = "JPEG"
		doc.lossy_quality = 0.93
		var output := GLTFState.new()
		var path := ProjectSettings.globalize_path(DEST + id + ".glb")
		result = doc.append_from_scene(parent, output)
		assert(result == OK)
		result = doc.write_to_filesystem(output, path)
		assert(result == OK)
		var verify := GLTFState.new()
		result = doc.append_from_file(path, verify)
		assert(result == OK and verify.get_meshes().size() == 1 and verify.get_images().size() == 1)
		print(
			id,
			"  ",
			groups[k].size() / 3,
			" tris  size ",
			model.get_aabb().size,
			"  atlas ",
			albedo.get_size()
		)
		parent.free()
	scene.free()
	quit()
