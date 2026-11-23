extends GutTest
## A Rock Lurker still waiting as a boulder gives itself away when it is the last living enemy of a sealed room: 7 s
## after it became the last one it walks out (awake, no slam). Another enemy alive, or the room not sealed, leaves it
## waiting.

const KIND := ActorStore.Kind
const HUNT_TICKS := 420

var _tables: Array[EnemyTable] = []


func before_all() -> void:
	_tables = CombatLab.tables()


## A wall-less world, the invulnerable hero at the origin, a Lurker at 6 m settled as a boulder; `sealed` marks a
## sealed arena.
func _world(sealed: bool) -> World:
	var w := World.new(11, PlayerTable.starting_values())
	w.set_enemy_tables(_tables)
	w.actors.invuln[0] = 1 << 24
	if sealed:
		w.arenas.room = 0
	w.add_enemy(KIND.ROCK_LURKER, Vector2(6, 0))
	_steps(w, SimTick.SPAWN_IN_TICKS + 2)
	return w


func _steps(w: World, n: int) -> void:
	for t in n:
		w.step(InputFrame.new())


func _lurker(w: World) -> int:
	for i in range(1, w.actors.size()):
		if w.actors.kinds[i] == KIND.ROCK_LURKER:
			return i
	return -1


func test_the_hunt_time_comes_from_the_content() -> void:
	assert_eq(CombatLab.world().enemy_table(KIND.ROCK_LURKER).hunt_ticks, HUNT_TICKS)


func test_the_last_enemy_of_a_sealed_room_walks_out_after_7_seconds() -> void:
	var w := _world(true)
	var i := _lurker(w)
	assert_true(RuinsRocks.hidden(w, i), "waiting as a boulder")
	var start := w.ruins_rocks.hide_alone[0]
	assert_gte(start, 0, "counting from the first tick it was alone")
	var out := -1
	for n in HUNT_TICKS + 60:
		if not RuinsRocks.hidden(w, _lurker(w)):
			out = w.tick - start
			break
		_steps(w, 1)
	# the tick that is 420 ticks after the first alone tick walks it out; the world clock reads one more after it
	assert_eq(out, HUNT_TICKS + 1, "out 7 s after it became the last one, not before")
	i = _lurker(w)
	assert_false(RuinsRocks.hidden(w, i), "out at 7 s")
	assert_eq(w.ruins_rocks.hide_count(), 0, "its boulder is gone")
	assert_eq(w.actors.state[i], EnemyAi.State.MOVE, "awake and walking, no slam")
	var from := w.actors.pos(i)
	_steps(w, 30)
	assert_lt(
		w.actors.pos(_lurker(w)).distance_to(w.player_pos()),
		from.distance_to(w.player_pos()),
		"it hunts"
	)


func test_another_living_enemy_keeps_it_waiting() -> void:
	var w := _world(true)
	w.add_enemy(KIND.ROCK_LURKER, Vector2(0, -15))  # a second boulder is a living enemy too
	_steps(w, HUNT_TICKS + 120)
	assert_true(RuinsRocks.hidden(w, _lurker(w)), "not the last one: it stays")
	assert_eq(w.ruins_rocks.hide_alone[0], -1)


func test_an_open_room_keeps_it_waiting() -> void:
	var w := _world(false)
	_steps(w, HUNT_TICKS + 120)
	assert_true(RuinsRocks.hidden(w, _lurker(w)), "no sealed room: it stays")
