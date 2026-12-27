extends GutTest
## v0.8.0 Step FS (owner O86; perf review Part 2 item 4): the stage's ground is one MultiMeshInstance3D per material
## (the checker's two colours; one for the textured ground), each instance a unit plane scaled to its tile, clipped to
## the room, at the same place and with the same colour as the old one-node-per-tile ground. No shadow cast.
## (Headless, the RenderingServer doesn't keep a MultiMesh's transforms, so the tiles' geometry is read from
## StageView.room_ground_cells, the function the build uses, and the nodes are checked by count and colour.)

const PALETTE := {"ground": Color(0.2, 0.2, 0.2), "ground_alt": Color(0.3, 0.3, 0.3)}


func _stage() -> StageView:
	var stage := StageView.new()
	stage.palette = PALETTE
	add_child_autofree(stage)
	return stage


## The ground nodes: [colour, instance count] each.
func _grounds(stage: StageView) -> Array:
	var out: Array = []
	for c in stage.get_children():
		assert_false(c is MeshInstance3D, "no node per tile")
		if c is MultiMeshInstance3D:
			var g := c as MultiMeshInstance3D
			assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var col: Color = (g.material_override as StandardMaterial3D).albedo_color
			out.append([col, g.multimesh.instance_count])
	return out


func test_room_ground_is_the_clipped_checker_in_two_multimeshes() -> void:
	var room := Rect2(1.0, -3.0, 9.0, 6.5)  # not on the tile grid: clipped edge tiles
	var rects: Array[Rect2] = [room]
	var cells := StageView.room_ground_cells(rects)
	var tm := StageView.TILE_M
	var area := 0.0
	for k in 2:
		for x: Transform3D in cells[k]:
			var size := Vector2(x.basis.x.length(), x.basis.z.length())
			var r := Rect2(SimPlane.to_sim(x.origin) - size * 0.5, size)
			assert_true(room.grow(0.001).encloses(r), "clipped to the room")
			area += r.get_area()
			var i := int(floor((r.position.x + 0.001) / tm))
			var j := int(floor((r.position.y + 0.001) / tm))
			assert_eq(posmod(i + j, 2), k, "in its grid cell's checker colour")
	assert_almost_eq(area, room.get_area(), 0.01, "the tiles cover the room exactly")
	var stage := _stage()
	stage._ground_rects = rects
	stage._build_room_ground()
	var grounds := _grounds(stage)
	assert_eq(grounds.size(), 2, "one per checker colour")
	assert_eq(grounds[0], [PALETTE["ground"], cells[0].size()])
	assert_eq(grounds[1], [PALETTE["ground_alt"], cells[1].size()])


func test_arena_ground_is_the_square_checker() -> void:
	var stage := _stage()
	stage._build_ground(15.0)
	var tiles := int(ceil(30.0 / StageView.TILE_M)) + 2
	var grounds := _grounds(stage)
	assert_eq(grounds.size(), 2)
	assert_eq(grounds[0][1] + grounds[1][1], tiles * tiles, "every tile kept")


func test_textured_room_shares_its_world_projection_with_hidden_tiles() -> void:
	var stage := _stage()
	stage.mood = BiomeMood.new()
	stage.prop_style = &"frozen_shore"
	stage._ground_rects = [Rect2(-7.23, -6.62, 13.4, 11.58)]
	var hidden: Array[Rect2] = [Rect2(10.0, -3.0, 3.0, 5.0)]
	stage._hidden_ground[1] = hidden
	stage._build_room_ground()
	var ground := stage.get_node("Ground0") as MultiMeshInstance3D
	var other := stage.get_node("HiddenGround1_0") as MultiMeshInstance3D
	var mat := ground.material_override as ShaderMaterial
	assert_same(other.material_override, mat)
	assert_eq(mat.get_shader_parameter(&"tint"), PALETTE["ground"])
	assert_eq(mat.get_shader_parameter(&"repeats_per_metre"), 1.0 / StageView.GROUND_TEXTURE_M)
	assert_same(
		mat.get_shader_parameter(&"ground_texture"),
		load(StageView.GROUND_TEXTURES[stage.prop_style])
	)
	assert_false(other.visible)
	stage.reveal_hidden(1)
	assert_true(other.visible)


func test_cut_stone_follows_the_floor_into_solid_and_faded_walls() -> void:
	var styles := {&"night_rocks": -2, &"ruins": -3, &"red_canyon": -4, &"starfall": -5}
	for id: StringName in styles:
		var path := StageView.District.STONE_FIELDS
		if id == &"red_canyon" or id == &"starfall":
			path = StageView.District.FRONTIER_FIELDS
		var fields := load(path) as Texture2D
		assert_not_null(fields)
		var stage := _stage()
		stage.mood = BiomeMood.new()
		stage.prop_style = id
		var ground := stage._ground_material()
		assert_eq(ground.get_shader_parameter(&"region"), styles[id])
		assert_same(ground.get_shader_parameter(&"ground_texture"), fields)
		var tex := StageView.wall_textures(id)
		for faded: bool in [false, true]:
			var wall := ProceduralWall.material(tex.face, tex.top, faded, tex)
			assert_same(wall.get_shader_parameter(&"stone_fields"), fields)
			assert_eq(wall.get_shader_parameter(&"stone_style"), styles[id])


func test_stone_lighting_does_not_replace_other_ground_modes() -> void:
	for id: StringName in [&"", &"frozen_shore", &"wispwood", &"belfry", &"hanging_market"]:
		var stage := _stage()
		stage.mood = BiomeMood.new()
		stage.prop_style = id
		var ground := stage._ground_material()
		assert_ne(
			ground.get_shader_parameter(&"ground_texture").resource_path,
			StageView.District.STONE_FIELDS
		)
		assert_ne(
			ground.get_shader_parameter(&"ground_texture").resource_path,
			StageView.District.FRONTIER_FIELDS
		)
		assert_false(StageView.wall_textures(id).has("stone_fields"))
		if id in StageView.COURSES:
			assert_eq(ground.get_shader_parameter(&"region"), BiomeBackdrop.VISTAS.find(id) + 1)
		elif id == &"frozen_shore":
			assert_eq(ground.get_shader_parameter(&"region"), -1)


func test_cut_cover_keeps_its_mesh_and_light_field_through_occlusion() -> void:
	var pieces := {
		&"ruins": &"slab_concrete",
		&"night_rocks": &"rock_large",
		&"red_canyon": &"mesa_chunk",
		&"starfall": &"star_monolith"
	}
	for id: StringName in pieces:
		var kit := StageKit.new()
		add_child_autofree(kit)
		var tex := StageView.wall_textures(id)
		var piece := {
			"piece": pieces[id], "kind": &"cover", "wall": 0, "xform": Transform3D.IDENTITY
		}
		var crate := {
			"piece": &"crate_stack", "kind": &"cover", "wall": 1, "xform": Transform3D.IDENTITY
		}
		kit.build([piece, piece, crate], 2, Color.GRAY, BiomeMood.new(), {}, tex)
		assert_eq(kit.wall_pieces[0].size(), 2)
		assert_eq(kit.wall_pieces[1].size(), 1)
		var node := kit.wall_pieces[0][0] as MeshInstance3D
		var mesh := node.mesh
		var solid := node.material_override as ShaderMaterial
		assert_same(kit.wall_pieces[0][1].material_override, solid)
		var painted: Material = kit.wall_pieces[1][0].material_override
		if id == &"ruins":
			assert_eq((painted as ShaderMaterial).get_shader_parameter(&"prop_finish"), 3)
		else:
			assert_true(painted is StandardMaterial3D)
		kit.set_faded(PackedInt32Array([0]))
		var faded := node.material_override as ShaderMaterial
		assert_not_same(solid, faded)
		for mat: ShaderMaterial in [solid, faded]:
			assert_eq(
				mat.get_shader_parameter(&"prop_finish"), 3 if node.has_meta(&"art_variant") else 1
			)
			assert_same(mat.get_shader_parameter(&"stone_fields"), tex.stone_fields)
			assert_eq(mat.get_shader_parameter(&"stone_style"), tex.stone_style)
		kit.set_faded(PackedInt32Array())
		assert_same(node.material_override, solid)
		assert_same(node.mesh, mesh)
