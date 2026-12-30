extends GutTest

const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")
const Cloth := preload("res://src/presentation/world_view/heroes/combat_cloth.gd")


func _crowd() -> World:
	var points := []
	for i in 6:
		points.append([Vector2.RIGHT.rotated(TAU * i / 6) * 1.65, 900])
	return Mx4World.world(&"gun", [], points)


func _views(rig: GDScript = Heroes.Keeper) -> ActorViews:
	var actors := ActorViews.new()
	add_child_autofree(actors)
	actors.hero_rig = rig
	return actors


func _avatar(actors: ActorViews, reader: WorldReader) -> PlayerAvatar:
	return actors.actor_node(reader.actor_id(0)).get_meta(&"avatar")


func test_all_four_rigs_use_the_true_cloth_and_hood_with_no_extra_quiet_draw() -> void:
	for rig: GDScript in Heroes.LINEUP:
		var w := Mx4World.world(&"gun", [], [[Vector2(1, 0), 900]])
		var reader := WorldReader.new(w)
		var actors := _views(rig)
		actors.sync(reader)
		var hero := _avatar(actors, reader)
		assert_eq(hero.get_script(), rig)
		var hat := hero.hood.get_child(0) as MeshInstance3D
		var shell := hat.mesh
		var cloth := hero.cloak.mesh
		var material := hat.material_override
		assert_null(hat.material_overlay)
		assert_null(hero.cloak.material_overlay)
		for i in 5:
			w.add_dummy(Vector2(0, 1 + i * 0.1), 0.35, 900)
		for t in range(1, 5):
			w.tick = t
			actors.sync(reader)
		assert_eq(hat.mesh, shell)
		assert_eq(hero.cloak.mesh, cloth)
		assert_eq(hat.material_override, material)
		assert_null(hero.face.material_overlay)
		assert_null(hero.visor.material_overlay)
		var top := hat.material_overlay as ShaderMaterial
		var cape := hero.cloak.material_overlay as ShaderMaterial
		assert_not_null(top)
		assert_not_null(cape)
		assert_eq(top.shader, Cloth.sample().shader)
		assert_eq(cape.shader, top.shader)
		assert_eq(top.render_priority, Cloth.sample().render_priority)
		assert_true(top.render_priority < ActorParts.BAR_PRIORITY)
		assert_true(cape.get_shader_parameter(&"mantle"))
		assert_eq(top.get_shader_parameter(&"strength"), 1.0)
		w.tick += 12
		w.actors.set_pos(0, Vector2(9, 0))
		actors.sync(reader)
		assert_null(hat.material_overlay)
		assert_null(hero.cloak.material_overlay)


func test_ordinary_and_custom_hostile_shots_both_win_the_crossing() -> void:
	var w := _crowd()
	var reader := WorldReader.new(w)
	var actors := _views()
	actors.sync(reader)
	var hero := _avatar(actors, reader)
	var mat := hero.cloak.material_overlay as ShaderMaterial
	w.projectiles.add(21, 1, 0, Vector2.ZERO, Vector2.RIGHT, 0.10, 4)
	w.projectiles.add(22, 2, 1, Vector2(5, 0), Vector2.LEFT, 0.10, 4)
	actors.sync(reader)
	assert_eq(mat.get_shader_parameter(&"strength"), 0.25, "pause cannot ramp the overlay")
	assert_eq(hero.cloak.material_overlay, mat)
	for i in 4:
		w.projectiles.add(23 + i, 2, 1, Vector2(0.1, 0), Vector2(0.2, 0), 0.10, 4)
		if i == 1:
			w.projectiles.set_look(3, &"arc_plasma")
		w.tick += 1
		actors.sync(reader)
		if i < 3:
			assert_eq(hero.cloak.material_overlay, mat)
			var cut: Vector4 = mat.get_shader_parameter(Cloth.SLOTS[i])
			assert_almost_eq(cut.x, 0.0, 0.001)
			assert_almost_eq(cut.y, SimPlane.CORE_HEIGHT, 0.001)
			assert_gt(cut.w, 0.40, "protect both ends of a streak during interpolation")
		else:
			assert_null(hero.cloak.material_overlay, "a fourth crossing yields to the shots")
	assert_not_null(actors.projectile_node(23))
	w.projectiles.remove_sorted(PackedInt32Array([2, 3, 4, 5]))
	w.tick += 1
	actors.sync(reader)
	assert_eq(hero.cloak.material_overlay, mat)
	for key: StringName in Cloth.SLOTS:
		assert_eq(mat.get_shader_parameter(key), Cloth.CLEAR)


func test_changed_dyes_and_epic_capes_follow_the_hero_then_clear_on_death() -> void:
	var w := _crowd()
	var reader := WorldReader.new(w)
	var actors := _views()
	actors.sync(reader)
	var hero := _avatar(actors, reader)
	hero.sets_energy = false
	for style: StringName in EpicRobeView.STYLES:
		var dye := Color("#304762") if style == &"fallen" else Color("#e8bf83")
		hero.set_look({"cloak": dye, "under": dye, "glyph": 0, "rune": Color.WHITE, "style": style})
		w.tick += 5
		actors.sync(reader)
		var cape := hero.epic.cape.material_overlay as ShaderMaterial
		assert_not_null(cape)
		assert_eq(cape, hero.cloak.material_overlay)
		assert_eq(cape.get_shader_parameter(&"dye"), dye)
	w.actors.hp[0] = 0
	actors.sync(reader)
	assert_null(hero.cloak.material_overlay)
	assert_null(hero.epic.cape.material_overlay)
	assert_null(hero.epic.trim.material_overlay)


func test_trials_keep_their_own_silhouette_and_bars() -> void:
	var w := _crowd()
	var reader := WorldReader.new(w)
	var actors := _views()
	actors.shared_parts.footlight = true
	actors.sync(reader)
	var hero := _avatar(actors, reader)
	var mat := hero.cloak.material_overlay as ShaderMaterial
	assert_eq(mat.shader, preload("res://src/presentation/world_view/keeper_silhouette.gdshader"))
	w.tick += 5
	actors.sync(reader)
	assert_eq(hero.cloak.material_overlay, mat)
	assert_eq(mat.render_priority, 6)
