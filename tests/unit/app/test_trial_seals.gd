extends GutTest

const Seal := preload("res://src/app/the_trials/turning_seal.gd")
const Band := preload("res://src/app/the_trials/seal_view.gd")
const RADIUS := 15.0
var repo: ContentRepository


func before_all() -> void:
	repo = ContentRepository.load_all()


func _world() -> World:
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"starfall")
	var w := PlaygroundScenario.build(repo, &"gun", biome, Vector2i(3, 3), false)
	w.elite_rules = EliteCompiler.compile_rules(repo.get_def(&"elite_rules", &"rules"))
	w.actors.invuln[0] = 0
	return w


func _advance(w: World, s: Seal, ticks: int) -> void:
	for i in ticks:
		w.tick += 1
		s.advance(w)


func test_starfall_tells_lock_in_sim_space_and_damage_only_the_marked_floor() -> void:
	var w := _world()
	var s := Seal.new()
	var at := w.player_pos() + Vector2(1.7, -3.2)
	w.actors.set_pos(0, at)
	s.start(w, RADIUS, 3584, 0, Seal.STARFALL)
	assert_false(s.safe(at))
	assert_false(s.safe(at - s.axis * Seal.STAR_SPACING))
	assert_false(s.safe(at + s.across * Seal.STAR_SPACING))
	assert_true(s.safe(at + s.across * (Seal.STAR_RADIUS + 0.02)))
	assert_true(s.safe(at + s.axis * 3 + s.across * 3))
	assert_false(s.threatening(at))
	_advance(w, s, Seal.WARNING - 1)
	assert_eq(w.actors.hp[0], w.player.hp)
	assert_true(s.threatening(at))
	var free := at - s.axis * 3
	w.actors.set_pos(0, free)
	_advance(w, s, 1)
	assert_true(s.striking())
	assert_eq(w.actors.hp[0], w.player.hp)
	w.actors.set_pos(0, at)
	_advance(w, s, Seal.BURST)
	assert_eq(w.actors.hp[0], w.player.hp - Seal.PLAYER_DAMAGE)
	assert_false(s.striking())
	assert_false(s.threatening(at))
	assert_eq(s.updated_at, w.tick)


func test_orbits_leave_routes_inward_outward_and_between() -> void:
	var w := _world()
	var s := Seal.new()
	var at := w.player_pos()
	for start in [0.0, 3.5, 6.0, 7.5, 11.5, 14.5]:
		w.actors.set_pos(0, at + Vector2(start, 0))
		s.start(w, RADIUS, 0, 3.25, Seal.ORBIT)
		assert_true(s.safe(at))
		assert_true(s.safe(at + Vector2(14.5, 0)))
		assert_true(s.safe(at + Vector2(0, (s.rings.x + s.rings.y) * 0.5)))
		assert_false(s.safe(at + Vector2(s.rings.x, 0)))
		assert_false(s.safe(at - Vector2(0, s.rings.y)))
	w.actors.set_pos(0, at + Vector2(s.rings.x, 0))
	s.enemy_scale = 3.0
	_advance(w, s, s.end_tick())
	assert_eq(w.actors.hp[0], w.player.hp - Seal.PLAYER_DAMAGE)
	assert_false(s.active)


func test_lanes_swap_after_a_full_second_tell_and_never_repeat_damage() -> void:
	var w := _world()
	var s := Seal.new()
	var at := w.player_pos()
	s.start(w, RADIUS, 512, 0, Seal.LANES)
	var left := at + s.across * Seal.LANE_PITCH * 0.5
	assert_true(s.safe(left))
	assert_false(s.safe(at))
	w.actors.set_pos(0, left)
	_advance(w, s, Seal.WARNING + Seal.BURST)
	assert_true(s.safe(at))
	assert_false(s.safe(left))
	assert_eq(s.impact_tick(), Seal.SECOND_STRIKE)
	assert_eq(s.warning_fraction(), 0.0)
	assert_eq(w.actors.hp[0], w.player.hp)
	_advance(w, s, Seal.SWITCH_WARNING - 1)
	assert_false(s.striking())
	assert_eq(w.actors.hp[0], w.player.hp)
	_advance(w, s, 1)
	assert_true(s.striking())
	assert_eq(w.actors.hp[0], w.player.hp - Seal.PLAYER_DAMAGE)
	# Reset i-frames. The per-event guard still excludes another contact.
	w.actors.invuln[0] = 0
	_advance(w, s, Seal.BURST)
	assert_eq(w.actors.hp[0], w.player.hp - Seal.PLAYER_DAMAGE)


func test_dashing_through_the_first_lane_protects_the_whole_event() -> void:
	var w := _world()
	var s := Seal.new()
	var at := w.player_pos()
	s.start(w, RADIUS, 0, 0, Seal.LANES)
	_advance(w, s, Seal.WARNING - 1)
	w.dash_ticks_left = w.player.dash_ticks
	_advance(w, s, 1)
	assert_true(s.dodged)
	w.dash_ticks_left = 0
	w.actors.set_pos(0, at + s.across * Seal.LANE_PITCH * 0.5)
	_advance(w, s, s.end_tick() - s.age)
	assert_false(s.dodged)
	assert_false(s.active)
	assert_eq(w.actors.hp[0], w.player.hp)


func test_elite_damage_scales_and_resets_after_one_credited_contact() -> void:
	var w := _world()
	var s := Seal.new()
	var e := Elites.spawn(w, ActorStore.Kind.BREAKER, w.player_pos(), Elites.Source.DEV)
	var i := w.actors.index_of(e)
	w.actors.hp[i] = 1000
	w.actors.max_hp[i] = 1000
	w.actors.invuln[i] = 0
	s.enemy_scale = 2.0
	s.start(w, RADIUS, 0, 0, Seal.STARFALL)
	_advance(w, s, Seal.WARNING)
	assert_true(s.elite_hit)
	assert_eq(w.actors.hp[i], 690)
	assert_eq(w.actors.hp[0], w.player.hp - Seal.PLAYER_DAMAGE)
	_advance(w, s, Seal.BURST)
	assert_false(s.elite_hit)
	assert_eq(w.actors.hp[i], 690)


func test_view_reuses_the_plane_and_matches_live_geometry_and_timers() -> void:
	var w := _world()
	var s := Seal.new()
	var band := Band.new()
	add_child_autofree(band)
	band.setup(w.floor_layout.start_pos, RADIUS)
	var ink := band.material_override as ShaderMaterial
	var plane := band.mesh
	for k in Seal.COUNT:
		s.start(w, RADIUS, 3584, -3.25, k)
		band.sync(s)
		assert_true(band.visible)
		assert_same(band.mesh, plane)
		assert_eq(ink.get_shader_parameter("pattern"), k)
		assert_eq(ink.get_shader_parameter("axis"), s.axis)
		assert_eq(ink.get_shader_parameter("rings"), s.rings)
		assert_eq(ink.get_shader_parameter("origin"), s.origin)
		assert_false(ink.get_shader_parameter("moving"))
		_advance(w, s, s.impact_tick())
		band.sync(s)
		assert_true(ink.get_shader_parameter("moving"))
		assert_eq(ink.get_shader_parameter("warning"), 1.0)
		_advance(w, s, s.end_tick() - s.age)
		band.sync(s)
		assert_false(band.visible)
		assert_false(s.threatening(w.player_pos()))
