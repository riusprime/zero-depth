extends GutTest
## Reed is a Blade-only presentation change. Drive the actual kit and actor views.

const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")
const DT := 1.0 / 60.0

var _repo: ContentRepository
var _actors: ActorViews


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _world(build: StringName) -> World:
	var table := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(table, _repo.get_def(&"build", build))
	var world := World.new(5, table)
	world.step(InputFrame.new())
	return world


func _hero(w: World, look := {}) -> PlayerAvatar:
	_actors = ActorViews.new()
	_actors.hero_look = look
	add_child_autofree(_actors)
	var r := WorldReader.new(w)
	_actors.sync(r)
	var hero: PlayerAvatar = _actors.actor_node(r.actor_id(0)).get_meta(&"avatar")
	hero.set_process(false)
	return hero


func test_only_a_blade_run_in_a_colour_robe_wears_reed() -> void:
	var w := _world(&"blade")
	var look := {"cloak": Color.SILVER, "under": Color.GRAY, "rune": Color.BLUE, "glyph": 2}
	var a := _hero(w, look)
	assert_eq(a.get_script(), Heroes.Reed)
	var hat := a.hood.get_node("ReedHat") as MeshInstance3D
	assert_true(hat.material_override.vertex_color_use_as_albedo)
	var colors: PackedColorArray = hat.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_true(colors.has(Color.SILVER))
	assert_true(colors.has(Heroes.Reed.GOLD))
	assert_eq(a.runes.glyph, 2)
	assert_eq(_hero(_world(&"gun")).get_script(), Heroes.Keeper)
	look["style"] = &"divine"
	assert_false(_hero(w, look) is DuelistAvatar)


func test_scarf_recovers_its_colour_after_a_hit() -> void:
	var w := _world(&"blade")
	var a := _hero(w)
	var node := _actors.actor_node(WorldReader.new(w).actor_id(0))
	var fabric := a.get_node("Streamers") as MeshInstance3D
	var mat := fabric.material_override as StandardMaterial3D
	_actors._set_flash(node, true)
	assert_eq(mat.emission, Color.WHITE)
	_actors._set_flash(node, false)
	assert_eq(mat.emission, DuelistAvatar.TEAL)
	assert_almost_eq(mat.emission_energy_multiplier, DuelistAvatar.SCARF_LIGHT, 0.001)


func test_dash_streams_the_scarf_and_releases_the_hem() -> void:
	var w := _world(&"blade")
	var a := _hero(w)
	var r := WorldReader.new(w)
	a.advance(DT)
	var scarf := a.get_node("Streamers") as MeshInstance3D
	var rest := scarf.get_aabb()
	assert_true(a.arms.visible)
	assert_ne(a.arms.hand_point(0), a.arms.hand_point(1))
	assert_lt(a.cloak_hem()[1].y, a.cloak_hem()[7].y - 0.12)
	for k in 6:
		var action := InputFrame.DASH if k == 0 else 0
		w.step(InputFrame.make(Vector2i(127, 0), 0, 300, 0, action))
		_actors.sync(r)
		a.advance(DT)
	assert_lt(scarf.get_aabb().position.x, rest.position.x - 0.05)
	assert_gt(a.cloak_offset(), 0.05)
	for k in 150:
		w.step(InputFrame.new())
		_actors.sync(r)
		a.advance(DT)
	assert_lt(a.cloak_offset(), 0.025)
	assert_almost_eq(scarf.get_aabb().position.x, rest.position.x, 0.035)


func test_reed_grips_the_real_sword_and_relaxes_after_the_spin() -> void:
	var w := _world(&"blade")
	var a := _hero(w)
	var r := WorldReader.new(w)
	var kit := KitView.new()
	add_child_autofree(kit)
	a.arms.blade = kit.summoned
	a.arms.interpolated = false
	var steps := {}
	var count := 0
	for k in 120:
		var press := 0
		if w.swing_t == 0 and count < 4:
			press = InputFrame.PRIMARY
			count += 1
		w.step(InputFrame.make(Vector2i.ZERO, 0, 300, 0, press))
		_actors.sync(r)
		kit.sync(r)
		a.advance(DT)
		if kit.summoned.blade_visible():
			steps[r.combo_step()] = true
			assert_true(a.arms.on_grip(0) and a.arms.on_grip(1))
	assert_eq(steps.size(), 4)
	assert_true(a.arms.visible)
	assert_false(a.arms.on_grip(0))
	assert_false(kit.summoned.blade_visible())
