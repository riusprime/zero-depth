class_name ForgottenState
extends RefCounted
## One optional room, independent of the floor's boss, waves and reward counters.
## No presentation objects or cosmetic decisions enter this snapshot.

enum Phase { WAIT, INTRO, DUEL, REVEAL, CLEAR }
enum Move { REST, STEP, VOLLEY, ORB, BEAM, CUT, RECALL, MINE }
const INTRO_TICKS := 150
const REVEAL_TICKS := 150
const RISE := 42
const IGNITE := 96
const BANNER_TICKS := 150

var room := -1
var run_seed := 0
var hero := &""
var phase := Phase.WAIT
var phase_tick := -1
var checkpoint_tick := -1
var must_leave := false
var barriers: Array[Obb] = []
var actor_id := -1
var spawn := Vector2.ZERO
var fall := Vector2.ZERO
var pending := &""
var winner := -1

# Only safe presentation and attack descriptors cross from the player's build.
var form := &""
var accent := &""
var move := Move.REST
var age := 0
var cycle := 0
var aim := 0
var damage := 0
var hit := false
var start := Vector2.ZERO
var end := Vector2.ZERO
var echoes := PackedInt32Array()
var anchors := PackedVector2Array()


static func create(run: RunState, w: World) -> ForgottenState:
	var z := ForgottenState.new()
	z.room = w.floor_layout.forgotten_room
	z.run_seed = run.run_seed
	z.hero = run.build_id
	z.spawn = ForgottenRoom.focus(w.floor_layout, z.room, w.player_pos())
	if w.soul != null:
		z.phase = Phase.CLEAR
	return z


static func owns(kind: int) -> bool:
	return kind == ActorStore.Kind.FORGOTTEN_SELF or kind == ActorStore.Kind.FORGOTTEN_ECHO


func sealed() -> bool:
	return phase == Phase.INTRO or phase == Phase.DUEL or phase == Phase.REVEAL


func cinematic() -> bool:
	return phase == Phase.INTRO or phase == Phase.REVEAL


func enter(w: World, next: Phase) -> void:
	phase = next
	phase_tick = w.tick
	checkpoint_tick = w.tick


func cue(w: World, key: StringName, p: Vector2) -> void:
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, actor_id, actor_id, 0, p)
	e.effect_id = key


func hash_into(h: StateHasher) -> void:
	for v in [
		room,
		run_seed,
		phase,
		phase_tick,
		checkpoint_tick,
		int(must_leave),
		actor_id,
		winner,
		move,
		age,
		cycle,
		aim,
		damage,
		int(hit)
	]:
		h.add_int(v)
	for s in [hero, form, accent, pending]:
		h.add_string(s)
	for p in [spawn, fall, start, end]:
		h.add_f32(p.x)
		h.add_f32(p.y)
	h.add_ints(echoes)
	h.add_int(anchors.size())
	for p in anchors:
		h.add_f32(p.x)
		h.add_f32(p.y)
	h.add_int(barriers.size())
	for o in barriers:
		h.add_f32(o.center.x)
		h.add_f32(o.center.y)
