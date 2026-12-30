extends "res://tests/support/starbound_fixture.gd"
## The two independent chains run on combat ticks across rooms and save boundaries.


func test_corridor_transition_and_a_paused_pick_keep_independent_timers() -> void:
	var w := _world()
	var lay := FloorLayout.new()
	lay.rooms.append(Rect2(-20, -5, 30, 10))
	lay.rooms.append(Rect2(30, -5, 10, 10))
	w.floor_layout = lay
	_take(w, Starbound.RISING_EDGE, 2)
	_take(w, Starbound.FERVOUR, 2)
	var d := w.add_dummy(Vector2(35, 0), 0.3, 1000)
	Starbound.on_player_hit(w, w.actors.index_of(d), 10, SimEvent.TAG_CRIT, &"", 100, 1)
	Starbound.advance(w)
	assert_eq(w.starbound_crit_ticks, 180)
	w.actors.set_pos(0, Vector2(20, 0))
	for tick in 119:
		Starbound.advance(w)
	_hit(w, w.add_dummy(Vector2(20, 1), 0.3, 10), 100, SimEvent.TAG_DOT)
	Starbound.advance(w)
	assert_eq(w.starbound_crit_ticks, 60, "the delayed kill did not refresh a crit")
	assert_eq(w.starbound_kill_ticks, 180)
	assert_eq(Starbound.haste_bonus(w), 40, "two copies, one kill")
	w.constellation_offer.append(Constellations.SUPERNOVA)
	for tick in 210:
		w.step(InputFrame.new())
	assert_eq(w.starbound_crit_ticks, 60, "a paused choice consumes no combat time")
	assert_eq(w.starbound_kill_ticks, 180)
	w.constellation_offer.clear()
	for tick in 60:
		Starbound.advance(w)
	assert_eq(w.starbound_crits, 0)
	assert_eq(w.starbound_kill_ticks, 120)
	assert_eq(w.starbound_kills, 1)
	w.actors.dead[0] = 1
	Starbound.advance(w)
	assert_eq(w.starbound_kills, 0, "death ends the chain")
	assert_eq(w.starbound_kill_ticks, 0)
	assert_eq(Starbound.stacks(w, Starbound.FERVOUR), 2, "ownership persists")


func test_laser_cadence_can_refresh_on_the_last_tick_then_expires_without_a_crit() -> void:
	var w := _world(&"gun")
	var d := w.add_dummy(Vector2(2, 0), 0.3, 1000)
	var i := w.actors.index_of(d)
	var base := Stats.crit_mult(w)
	_take(w, Starbound.RISING_EDGE, 2)
	_take(w, Starbound.FERVOUR)
	for shot in 3:
		Starbound.on_player_hit(w, i, 10, SimEvent.TAG_PROJECTILE | SimEvent.TAG_CRIT, &"", 100, 1)
		Starbound.advance(w)
		assert_eq(w.starbound_crit_ticks, 180)
		assert_eq(Stats.crit_mult(w), base + (shot + 1) * 60, "each crit refreshes both copies")
		for tick in 179:
			Starbound.advance(w)
		assert_eq(w.starbound_crit_ticks, 1)
		assert_eq(w.starbound_kill_ticks, 0, "a boss fight without a kill gives no haste")
	Starbound.advance(w)
	assert_eq(Stats.crit_mult(w), base, "a missed shot breaks the chain")


func test_remaining_time_round_trips_hashes_and_migrates_a_legacy_chain() -> void:
	var w := _world()
	_take(w, Starbound.RISING_EDGE)
	_take(w, Starbound.FERVOUR)
	var d := w.add_dummy(Vector2(2, 0), 0.3, 1000)
	Starbound.on_player_hit(w, w.actors.index_of(d), 10, SimEvent.TAG_CRIT, &"", 100, 1)
	for tick in 31:
		Starbound.advance(w)
	_hit(w, w.add_dummy(Vector2(2, 0), 0.3, 10), 100)
	Starbound.advance(w)
	var snap := WorldSnapshot.take(w)
	var other := _world()
	assert_eq(WorldSnapshot.apply(other, snap), "")
	assert_eq(other.state_hash(), w.state_hash())
	assert_eq(other.starbound_crit_ticks, 149)
	assert_eq(other.starbound_kill_ticks, 180)
	Starbound.advance(other)
	assert_ne(other.state_hash(), w.state_hash(), "remaining time changes the hash")
	var data: Dictionary = snap["world"]
	data.erase(&"starbound_crit_ticks")
	data.erase(&"starbound_kill_ticks")
	var old := _world()
	assert_eq(WorldSnapshot.apply(old, snap), "")
	assert_eq(old.starbound_crit_ticks, 180, "an older save gets a full refresh")
	assert_eq(old.starbound_kill_ticks, 180)
