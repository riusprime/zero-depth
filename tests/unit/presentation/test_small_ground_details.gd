extends GutTest

const Contact := preload("res://src/presentation/world_view/scatter_contact.gd")


func test_kit_contact_follows_placed_pieces_and_only_shifts_noncasters() -> void:
	var mood := (load("res://data/biomes/ruins.tres") as BiomeDefinition).mood
	var marks := Contact.new(mood)
	var at := Vector3(-2, 3, 7)
	var xf := Transform3D(Basis(Vector3.UP, PI * .46).scaled(Vector3.ONE * 1.35), at)
	marks.add(&"rubble_small", xf, false)
	marks.add(&"boulder_small", xf, true)
	marks.add(&"unknown", xf, false)
	marks.add(&"grass_tuft", Transform3D(Basis().scaled(Vector3.ZERO), at), false)
	assert_eq(marks.positions.size(), 8, "no degenerate pieces")
	assert_eq(marks.indices.size(), 12)
	assert_eq(marks.settings[0].a, 1.0, "noncasters borrow a shadow")
	assert_eq(marks.settings[4].a, 0.0, "a true caster only receives the contact footprint")
	assert_ne(marks.cells[0], marks.cells[4], "each reuses its own model's imprint")
	for i in marks.positions.size():
		var uv := marks.coords[i]
		var point := xf * Vector3(uv.x, 0, uv.y)
		assert_almost_eq(marks.positions[i], Vector3(point.x, .009, point.z), Vector3.ONE * .0001)
	var host := StageKit.new()
	add_child_autofree(host)
	host.set_process(false)
	var before := GraphicsSettings.shadows
	marks.mount(host)
	assert_eq(host.get_child_count(), 1)
	var node := host.get_node("ScatterContact") as MeshInstance3D
	var mat := node.material_override as ShaderMaterial
	assert_eq(node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_not_null(mat.get_shader_parameter(&"profile"))
	GraphicsSettings.shadows = "off"
	host.set_shadows(false)
	assert_eq(mat.get_shader_parameter(&"projected"), 0.0)
	GraphicsSettings.shadows = "high"
	host.set_shadows(false)
	assert_eq(
		mat.get_shader_parameter(&"projected"), 1.0, "torch budget can be off with the sun still on"
	)
	GraphicsSettings.shadows = before


func test_scatter_atlas_has_a_distinct_nonempty_imprint_for_every_prop() -> void:
	var atlas := load(Contact.MAP) as Texture2D
	assert_not_null(atlas)
	var cpu := atlas.get_image()
	var cell := int(cpu.get_width() / 4)
	assert_eq(cpu.get_height(), cell * 4)
	for index in Contact.KIT.size():
		var occupied := 0
		var sole := 0
		for x in range(0, cell, 3):
			for y in range(0, cell, 3):
				var color := cpu.get_pixel((index % 4) * cell + x, int(index / 4) * cell + y)
				if color.g + color.b > .1:
					occupied += 1
				if color.r + color.a > .1:
					sole += 1
		assert_gt(occupied, 0, String(Contact.KIT[index]))
		assert_gt(sole, 0, String(Contact.KIT[index]))


func test_team_band_keeps_the_old_center_and_is_shared_with_crowds() -> void:
	var parts := ActorParts.new()
	for r: float in [.22, .52, .9, 2.4]:
		var mesh := parts.ring_mesh(r)
		assert_same(mesh, parts.ring_mesh(r))
		var batch := parts.batch_ring(r)
		assert_same(batch, parts.batch_ring(r))
		assert_eq(mesh.get_aabb().size, batch.get_aabb().size)
		var data := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var max_delta := 0.0
		for i in v.size():
			max_delta = maxf(max_delta, absf(v[i].length() - uv[i].x - (r + .20)))
		assert_lt(max_delta, .0001)
		assert_lt((data[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, 200)
	var hero := ThemePalette.color(&"player_core")
	var foe := ThemePalette.color(&"enemy_body")
	var lamp := parts.ring_material(hero) as ShaderMaterial
	assert_true(lamp.get_shader_parameter(&"keeper"))
	assert_false((parts.ring_material(foe) as ShaderMaterial).get_shader_parameter(&"keeper"))
	parts.footlight = true
	assert_ne(lamp, parts.ring_material(hero))
	assert_true(parts.ring_mesh(.7) is PlaneMesh)
