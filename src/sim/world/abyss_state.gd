class_name AbyssState
extends RefCounted
## Only a Heart arena owns this block. Timings use live simulation ticks, including
## crystal flight and shot schedules, so menus and hit-stop cannot spend the deadline.

enum Mode {
	APPROACH, RISE, IDLE, CHARGE, TARGET, LOCK, FIRE, RECOVER, CONSUME, RUPTURE, VICTORY, CLEARED
}
enum Trial { PATTERNS, DEFENSE, COLLAPSE }
enum Move { PULSE, WELLS, RAY, BARRAGE, SPIRAL, CONSUMPTION }
const STATES: Array[StringName] = [
	&"approach",
	&"rise",
	&"idle",
	&"charge",
	&"target",
	&"lock",
	&"fire",
	&"recover",
	&"consume",
	&"rupture",
	&"victory",
	&"cleared"
]
const ATTACKS: Array[StringName] = [&"pulse", &"wells", &"ray", &"barrage", &"spiral", &""]
const LOOKS: Array[StringName] = [&"abyss_pulse", &"", &"", &"abyss_barrage", &"abyss_spiral"]
const SKIP_AFTER := 15
const WEAK_PM := 1500
const DEFENSE_WEAK_PM := 1800
const INT_FIELDS: Array[StringName] = [
	&"table",
	&"actor_id",
	&"phase",
	&"state",
	&"age",
	&"length",
	&"clock",
	&"attack",
	&"cursor",
	&"series",
	&"heading",
	&"sweep",
	&"first_launch",
	&"next_launch",
	&"next_well_hit",
	&"next_ray_hit",
	&"pull_break",
	&"need",
	&"broken",
	&"consumed",
	&"remaining",
	&"duration",
	&"failures",
	&"exposed",
	&"absorb_tick",
	&"checkpoint_tick",
	&"last_dash_tick",
	&"retry_tick",
]

## Cycle zero belongs to saves from before the core defense. Avoid renumbering
## Mode (especially VICTORY) since older runs may be mid-cinematic.
const NEW_FIELDS := [&"cycle", &"trial", &"shattered", &"cracked", &"invaders", &"fall_from"]
# A missing clock keeps old saves on their original pattern / siege sequence.
# New courts count from the end of rise through the traversal, independently of casts.
var defense_ticks := -1
var lane := 0
# Bits 0–10 reserve slots 4–14. The saved direction stays fixed until
# the next rift so a move or Continue cannot relocate a warning.
var hunter_mask := 0
var hunter_bearing := -1
# The second opening can move earlier when the player clears the room.
var hunter_since := -1
var cycle := 0
var trial := Trial.PATTERNS
var shattered := 0
var cracked := 0
var invaders := PackedInt32Array()
var fall_from := Vector2.ZERO

var table := 0
var actor_id := 0
var center := Vector2.ZERO
var arena_radius := 18.0
var phase := 0
var state := Mode.APPROACH
var age := 0
var length := 0
var clock := 0
var first_clear := true
var refund := false
var attack := -1
var cursor := 0
var series := 0
var heading := 0
var sweep := 0
var first_launch := -1
var next_launch := 0
var launch_pos := PackedVector2Array()
var launch_angles := PackedInt32Array()
var launch_at := PackedInt32Array()
var well_pos := PackedVector2Array()
var well_born := PackedInt32Array()
var next_well_hit := 0
var next_ray_hit := 0
var pull_break := 0
var need := 0
var broken := 0
var consumed := 0
var flights := PackedInt32Array([-1, -1, -1, -1])
var remaining := 0
var duration := 0
var failures := 0
var exposed := 0
var absorb_tick := -100
var checkpoint_tick := -1
var last_dash_tick := -1
var retry_tick := -1


static func prepare(w: World, index: int, location: Vector2) -> void:
	var z := AbyssState.new()
	z.table = index
	z.cycle = 1
	z.defense_ticks = 0
	z.center = location
	z.arena_radius = z.rules(w).radius_m
	w.boss_fight.abyss = z


## FloorPlan compiles fresh BossTable and BossAttackTable instances for each
## world. Only those private instances change here. A pre-expansion Continue
## must reconstruct its original wall grid, projectile paths and crystal routes.
static func restore_geometry(t: BossTable, saved: Variant) -> bool:
	if not saved is Dictionary or saved.get(&"arena_radius") != 13.0:
		return false
	if t.kind != ActorStore.Kind.HEART_OF_THE_ABYSS:
		return false
	t.arena_cells = Vector2i(3, 3)
	t.radius_m = 1.55
	t.attacks[Move.PULSE].length_m = 12.0
	t.attacks[Move.BARRAGE].length_m = 16.0
	t.attacks[Move.SPIRAL].length_m = 12.0
	t.attacks[Move.RAY].length_m = 13.0
	var rules := t.attacks[Move.CONSUMPTION]
	rules.radius_m = 13.0
	rules.distance_m = 9.0
	rules.inner_radius_m = 1.15
	return true


## A summoner's lure may attract the attack. The walk check and entry rim
## still use the real hero while the decoy is substituted for enemy planning.
func walker(w: World) -> Vector2:
	return w.step_cache.get(&"abyss_walker", w.player_pos())


func active() -> bool:
	return actor_id > 0 and state < Mode.CLEARED


func sealed() -> bool:
	return state >= Mode.RISE and state < Mode.VICTORY


func defending() -> bool:
	return trial == Trial.DEFENSE and defense_ticks >= 0


func traversing() -> bool:
	return state == Mode.CONSUME and defense_ticks >= AbyssWaves.DURATION


func display_state() -> StringName:
	if trial == Trial.DEFENSE:
		return &"defense"
	if trial == Trial.COLLAPSE:
		return &"collapse"
	return STATES[state]


func absorbing() -> bool:
	return state == Mode.CONSUME or (cycle > 0 and sealed() and state != Mode.RUPTURE)


func protected() -> bool:
	if cycle > 0:
		return state != Mode.RUPTURE
	return state <= Mode.RISE or state == Mode.CONSUME or state >= Mode.VICTORY


func shift(next: Mode, ticks: int) -> void:
	if next >= Mode.CONSUME:
		trial = Trial.PATTERNS
	state = next
	age = 0
	length = ticks


func data(w: World) -> BossTable:
	return w.boss_tables[table]


func rules(w: World) -> BossAttackTable:
	return data(w).attacks[Move.CONSUMPTION]


func anchor(w: World, i: int) -> Vector2:
	return center + Kin.dir(i * 1024) * rules(w).distance_m


func crystal(w: World, i: int) -> Vector2:
	var t := clampf(float(clock - flights[i]) / rules(w).active_ticks, 0.0, 1.0)
	return anchor(w, i).lerp(center, t * t)


func ray_angle() -> int:
	if state == Mode.RECOVER:
		return (heading + sweep) & 4095
	if state != Mode.FIRE:
		return heading
	return (heading + sweep * age / maxi(1, length - 1)) & 4095


func burst_tick() -> int:
	return 108 if first_clear else 45


func gift_tick() -> int:
	return 156 if first_clear else 65


func clear_launches() -> void:
	launch_pos.clear()
	launch_angles.clear()
	launch_at.clear()
	next_launch = 0
	first_launch = -1


func quiet() -> void:
	clear_launches()
	well_pos.clear()
	well_born.clear()
	attack = -1
	sweep = 0
	exposed = 0


func cue(w: World, key: StringName, p: Vector2, value := 0) -> void:
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, actor_id, actor_id, 0, p)
	e.effect_id = key
	e.amount = value


func hash_into(h: StateHasher) -> void:
	if cycle > 0:
		if defense_ticks >= 0:
			h.add_int(-91)
			h.add_int(defense_ticks)
			h.add_int(lane)
			if hunter_mask != 0:
				h.add_int(-92)
				h.add_int(hunter_mask)
			if hunter_bearing >= 0:
				h.add_int(-93)
				h.add_int(hunter_bearing)
			if hunter_since >= 0:
				h.add_int(-94)
				h.add_int(hunter_since)
		h.add_int(-63)
		for value: int in [cycle, trial, shattered, cracked]:
			h.add_int(value)
		h.add_ints(invaders)
		h.add_f32(fall_from.x)
		h.add_f32(fall_from.y)
	h.add_int(-32)
	for field: StringName in INT_FIELDS:
		h.add_int(get(field))
	h.add_int(int(first_clear))
	h.add_int(int(refund))
	h.add_f32(center.x)
	h.add_f32(center.y)
	h.add_f32(arena_radius)
	h.add_ints(flights)
	h.add_ints(launch_angles)
	h.add_ints(launch_at)
	h.add_ints(well_born)
	for p in launch_pos:
		h.add_f32(p.x)
		h.add_f32(p.y)
	for p in well_pos:
		h.add_f32(p.x)
		h.add_f32(p.y)
