extends GutTest
## Ordinary floor recovery and the signals that change combat intensity.

const KIND := ActorStore.Kind
const M := IntensityState.Mode


func _world() -> World:
	var w := World.new(11, PlayerTable.starting_values())
	w.set_enemy_tables(CombatLab.tables())
	w.spawner = ContentCompiler.compile_floor_spawning(SharedContent.repo(), 1)
	return w


func _tick(w: World, n: int = 1) -> void:
	for k in n:
		Intensity.advance(w)
		w.tick += 1


func test_only_a_crowded_return_eases_the_first_six_seconds() -> void:
	var w := _world()
	var t := w.spawner.intensity
	assert_eq([t.refill_ticks, t.refill_interval_permille], [360, 700])
	for k in t.pull_back_enemies:
		w.add_enemy(KIND.CHARGER, Vector2(5, k))
	w.intensity.mode = M.QUIET
	w.intensity.timer = 1
	_tick(w)
	assert_eq(Intensity.interval(w, 100), 40, "a clear return gets the full ramp")
	w.add_enemy(KIND.CHARGER, Vector2(6, 0))
	assert_eq(Intensity.interval(w, 100), 40, "an ongoing fight never starts a refill")
	w.intensity.mode = M.QUIET
	w.intensity.timer = 1
	w.spawn_cd = 0
	_tick(w)
	assert_eq(Intensity.interval(w, 100), 70)
	assert_eq(w.spawn_cd, SpawnTable.scale(w.spawner.interval_now(0), 700))
	_tick(w, 180)
	assert_eq(Intensity.interval(w, 100), 55)
	_tick(w, 180)
	assert_eq(Intensity.interval(w, 100), 40)
	w.surge_t = 0
	assert_eq(Intensity.interval(w, 100), 55, "a crowded live surge shares the load")
	w.intensity.mode = M.PEAK
	assert_eq(Intensity.interval(w, 100), 100)


func test_refill_round_trips_and_older_runs_resume_at_full_pace() -> void:
	var w := SaveLab.floor_world(3, 1)
	var old_hash := w.state_hash()
	w.intensity.refill_left = 127
	assert_ne(w.state_hash(), old_hash)
	var snap := w.to_snapshot()
	var base := SaveLab.floor_world(3, 1)
	assert_eq(WorldSnapshot.apply(base, snap), "")
	assert_eq(base.state_hash(), w.state_hash())
	assert_true(snap["world"][&"intensity"].erase(&"refill_left"))
	assert_eq(WorldSnapshot.apply(base, snap), "")
	assert_eq(base.intensity.refill_left, 0)
	assert_eq(base.state_hash(), old_hash)
	assert_true(snap["world"][&"intensity"].erase(&"level"))
	assert_ne(WorldSnapshot.apply(base, snap), "", "unrelated missing fields are still errors")
