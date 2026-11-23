extends GutTest
## The Blade's finisher (the spin) also throws a slash wave along the facing (the swing's way), with the shipped
## data: about 6 m of range, 1.2 m wide, through every enemy in its way, stopped by a wall, for 60 % of the spin's
## hit. Aim angle 0 = +x.

const P := InputFrame.PRIMARY

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


## A Blade world (no crits) with still dummies of 5000 HP at `enemies` and `walls`.
func _world(enemies: Array, walls: Array[Obb] = []) -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, _repo.get_def(&"build", &"blade"))
	t.crit_chance_permille = 0
	var w := World.new(11, t)
	w.dummy_speed = 0.0
	w.ability_tables = ContentCompiler.compile_abilities(_repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	if not walls.is_empty():
		w.set_walls(walls)
	for at: Vector2 in enemies:
		w.add_dummy(at, 0.35, 5000)
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	return w


func _tick(w: World, pressed := 0) -> void:
	w.actors.set_pos(0, Vector2.ZERO)
	w.step(InputFrame.make(Vector2i.ZERO, 0, 300, 0, pressed))


## Swings the whole combo (its four steps) and lets the finisher's wave fly out. Returns the seq before the spin.
func _combo(w: World) -> int:
	var before := 0
	for k in w.player.combo.size():
		if k == w.player.combo.size() - 1:
			before = w.last_event_seq()
		_tick(w, P)
		while w.swing_t > 0:
			_tick(w)
	for k in 60:
		_tick(w)
	return before


func _damage(w: World, effect: StringName, after: int) -> Dictionary:
	var out := {}
	for e in w.events_since(after):
		if e.kind == SimEvent.Kind.DAMAGE and e.effect_id == effect:
			out[e.target_id] = out.get(e.target_id, 0) + e.amount
	return out


func test_the_data_gives_the_wave_its_starting_values() -> void:
	var w := _world([])
	assert_almost_eq(w.player.finisher_wave_range_m, 6.0, 0.001)
	assert_almost_eq(w.player.finisher_wave_width_m, 1.2, 0.001)
	assert_eq(w.player.finisher_wave_permille, 600)
	var s := Modifiers.book(w).spec(BladeWave.ID)
	assert_not_null(s, "the Blade's book holds the wave")
	assert_eq(s.form, AttackSpec.Form.BOLT)
	assert_gt(s.half_arc, 0, "a flying slash: the views draw it as a crescent")


func test_only_the_finisher_throws_it() -> void:
	var w := _world([])
	for k in w.player.combo.size() - 1:
		_tick(w, P)
		while w.swing_t > 0:
			_tick(w)
		assert_eq(_waves(w), 0, "step %d throws nothing" % (k + 1))
	_tick(w, P)
	while _waves(w) == 0 and w.swing_t > 0:
		_tick(w)
	assert_eq(_waves(w), 1, "the spin throws one wave")


func _waves(w: World) -> int:
	var n := 0
	for i in w.projectiles.size():
		var s := Attacks.projectile_spec(w, i)
		if s != null and s.id == BladeWave.ID:
			n += 1
	return n


func test_it_reaches_about_6_m_and_no_further() -> void:
	var w := _world([Vector2(5.8, 0), Vector2(7.6, 0.0)])
	var a := w.actors
	var hit := _damage(w, BladeWave.ID, _combo(w))
	assert_true(hit.has(a.ids[1]), "5.8 m: reached")
	assert_false(hit.has(a.ids[2]), "7.6 m: past its range, even after going through the first")


func test_it_is_1_2_m_wide() -> void:
	var w := _world([Vector2(4.0, 0.85), Vector2(4.0, -1.3)])
	var a := w.actors
	var hit := _damage(w, BladeWave.ID, _combo(w))
	assert_true(hit.has(a.ids[1]), "0.85 m off its line: its 0.6 m half-width touches the body")
	assert_false(hit.has(a.ids[2]), "1.3 m off: missed")


func test_it_pierces_every_enemy_in_its_way() -> void:
	var w := _world([Vector2(3.0, 0), Vector2(4.0, 0.2), Vector2(5.0, -0.2)])
	var a := w.actors
	var hit := _damage(w, BladeWave.ID, _combo(w))
	for k in [1, 2, 3]:
		assert_true(hit.has(a.ids[k]), "enemy %d hit" % k)
		assert_eq(_count(w, BladeWave.ID, a.ids[k]), 1, "each enemy hit once")


func _count(w: World, effect: StringName, target: int) -> int:
	var n := 0
	for e in w.events_since(0):
		if e.kind == SimEvent.Kind.DAMAGE and e.effect_id == effect and e.target_id == target:
			n += 1
	return n


func test_a_wall_stops_it() -> void:
	var walls: Array[Obb] = [Obb.make(Vector2(3.6, 0), Vector2(0.2, 3.0), 0)]
	var w := _world([Vector2(2.8, 0), Vector2(5.0, 0)], walls)
	var a := w.actors
	var hit := _damage(w, BladeWave.ID, _combo(w))
	assert_true(hit.has(a.ids[1]), "before the wall: hit")
	assert_false(hit.has(a.ids[2]), "behind the wall: safe")


func test_it_deals_60_percent_of_the_spin() -> void:
	# One dummy beside the hero (the spin reaches it, the wave's line doesn't), one down the aim (the wave only).
	var w := _world([Vector2(0.0, -1.3), Vector2(4.0, 0)])
	var a := w.actors
	var before := _combo(w)
	var spin := _damage(w, &"", before)
	var wave := _damage(w, BladeWave.ID, before)
	assert_true(spin.has(a.ids[1]), "the spin hit the side dummy")
	assert_false(wave.has(a.ids[1]), "the wave did not")
	assert_false(spin.has(a.ids[2]), "the spin did not reach 4 m")
	var expect := (int(spin[a.ids[1]]) * 600 + 500) / 1000
	assert_eq(wave.get(a.ids[2], 0), expect, "60 percent of the spin's %d" % spin[a.ids[1]])
