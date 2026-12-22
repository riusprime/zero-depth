extends SceneTree
## Build the campaign kit from the approved room study. The runtime kit instances a single
## surface per piece. Bake each static assembly's diffuse maps into one padded atlas.
const SOURCE := "res://scripts/shots/biome_trial/"
const MODELS := "res://assets/models/"
const KIT := "res://assets/textures/kit/"
const BG := "res://assets/textures/backgrounds/"
const REGIONS := ["wispwood", "belfry", "hanging_market"]
const TILE := 512
const PAD := 5


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(MODELS + "scenery")
	for id in [
		"wisp_hollow", "shelf_log", "root_masonry", "spice_cart", "spice_stall", "rug_chest"
	]:
		_copy("models/" + id + ".glb", MODELS + "kit/" + id + ".glb")
	for id in ["split_bell", "tower_gear"]:
		_copy("models/" + id + ".glb", MODELS + "scenery/" + id + ".glb")
	for id in ["clay_urn", "rope_winch", "belfry_pier", "dry_basin"]:
		_bake(id)
	var walls := Image.load_from_file(SOURCE + "stonework.png")
	var floors := Image.load_from_file(SOURCE + "materials.png")
	for i in REGIONS.size():
		var id: String = REGIONS[i]
		_copy("depth_" + id + ".png", BG + "bg_" + id + "_deep.png")
		_dust(i).save_png(BG + "bg_" + id + "_mid.png")
		_square(floors, i).save_png(KIT + "ground_" + id + ".png")
		var stone := _square(walls, i)
		stone.save_png(KIT + "tex_wall_" + id + ".png")
		stone.rotate_90(CLOCKWISE)
		stone.adjust_bcs(1.13, 0.94, 0.95)
		stone.save_png(KIT + "tex_wall_top_" + id + ".png")
	_square(walls, 3).save_png(KIT + "market_carpet.png")
	print("Campaign kit baked")
	quit()


func _copy(src: String, dst: String) -> void:
	var err := DirAccess.copy_absolute(SOURCE + src, dst)
	assert(err == OK, src)


func _square(sheet: Image, i: int) -> Image:
	var w := sheet.get_width() >> 1
	return sheet.get_region(Rect2i((i % 2) * w + 1, (i >> 1) * w + 1, w - 2, w - 2))


func _dust(i: int) -> Image:
	var out := Image.create_empty(512, 512, false, Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = 1877 + i
	var col := Color(["ffed80", "ffb154", "fff0cf"][i])
	for dot in [210, 115, 94][i]:
		var radius := random.randf_range(0.65, 3.2)
		var center := Vector2(random.randf_range(0, 512), random.randf_range(0, 512))
		for y in range(-9, 10):
			for x in range(-9, 10):
				var at := Vector2i(center) + Vector2i(x, y)
				var d := center.distance_to(at) / radius
				col.a = exp(-d * d * 1.8) * 0.58 + exp(-d * d * 0.28) * 0.12
				if col.a > out.get_pixel(at.x & 511, at.y & 511).a:
					out.set_pixel(at.x & 511, at.y & 511, col)
	return out


func _bake(id: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var file := SOURCE + "models/" + id + ".glb"
	var result := doc.append_from_file(ProjectSettings.globalize_path(file), state)
	assert(result == OK, file)
	var scene := doc.generate_scene(state)
	var surfaces: Array = []
	var materials: Dictionary = {}
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var transform := part.transform
		var node := part.get_parent()
		while node is Node3D:
			transform = node.transform * transform
			node = node.get_parent()
		for s in part.mesh.get_surface_count():
			var m := part.get_active_material(s) as StandardMaterial3D
			var data := part.mesh.surface_get_arrays(s)
			var extent := Vector2.ONE
			for uv: Vector2 in data[Mesh.ARRAY_TEX_UV]:
				extent = extent.max(uv.ceil())
			if not materials.has(m):
				materials[m] = [materials.size(), extent]
			else:
				materials[m][1] = extent.max(materials[m][1])
			surfaces.append([transform, data, m])
	var side := ceili(sqrt(materials.size()))
	var atlas := Image.create_empty(side * TILE, side * TILE, false, Image.FORMAT_RGB8)
	for m: StandardMaterial3D in materials:
		var slot: int = materials[m][0]
		var at := Vector2i(slot % side, slot / side) * TILE
		var pic := m.albedo_texture.get_image() if m.albedo_texture else null
		var color := m.albedo_color.srgb_to_linear()
		var extent: Vector2 = materials[m][1]
		for y in TILE:
			for x in TILE:
				var p := Vector2i(x, y)
				var c := color
				if pic:
					var uv := _unit(Vector2(p)) * extent
					c *= (
						pic
						. get_pixelv(Vector2i(uv.posmod(1) * Vector2(pic.get_size())))
						. srgb_to_linear()
					)
				atlas.set_pixelv(at + p, c.linear_to_srgb())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry: Array in surfaces:
		var xform: Transform3D = entry[0]
		var normals := xform.basis.inverse().transposed()
		var a: Array = entry[1]
		var mat: Array = materials[entry[2]]
		var origin := Vector2(mat[0] % side, int(mat[0]) / side) * TILE
		var indices = a[Mesh.ARRAY_INDEX]
		for j: int in indices if indices != null else range(a[Mesh.ARRAY_VERTEX].size()):
			st.set_normal((normals * a[Mesh.ARRAY_NORMAL][j]).normalized())
			var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][j] / mat[1]
			st.set_uv((origin + Vector2.ONE * PAD + uv * (TILE - 2 * PAD)) / (TILE * side))
			st.add_vertex(xform * a[Mesh.ARRAY_VERTEX][j])
	st.index()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(atlas)
	material.roughness = 0.73
	st.set_material(material)
	var output := Node3D.new()
	output.name = id
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.name = "Body"
	output.add_child(mi)
	mi.owner = output
	state = GLTFState.new()
	result = doc.append_from_scene(output, state)
	assert(result == OK)
	result = doc.write_to_filesystem(
		state, ProjectSettings.globalize_path(MODELS + "kit/" + id + ".glb")
	)
	assert(result == OK)
	print(id, " ", mi.mesh.get_aabb(), " ", atlas.get_size())
	scene.free()
	output.free()


func _unit(p: Vector2) -> Vector2:
	return (p - Vector2.ONE * PAD) / float(TILE - 2 * PAD)
