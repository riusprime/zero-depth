class_name BoundSoul
extends RefCounted
## A run owns one blessing even after Fallen is spent. The light is presentation
## only. No actor, targeting, collision, profile unlock or pickup is involved.

const FALLEN := &"fallen"
const COLLECTOR := &"collector"
const FORSAKEN := &"forsaken"
const DEVOURER := &"devourer"
const CARTOGRAPHER := &"cartographer"
const IDS: Array[StringName] = [FALLEN, COLLECTOR, FORSAKEN, DEVOURER, CARTOGRAPHER]
const KEEP := 750
const SURVIVE := 350
const GRACE := SimTick.TICKS_PER_SECOND

var id := &""
var spent := false
var last_devour := -1
# Only the three fields above travel to the next floor.
var bound_tick := -1
var sacrifice_tick := -1
var devour_tick := -1
var credit := 0
var healed := 0


static func roll(run_seed: int, floor_number: int) -> StringName:
	var rng := RngStream.derive(run_seed, "forgotten:soul:%d" % floor_number)
	return IDS[rng.range_int(0, IDS.size() - 1)]


static func bind(w: World, winner: StringName) -> void:
	if w.soul != null or winner not in IDS or w.player_dead():
		return
	w.soul = BoundSoul.new()
	w.soul.id = winner
	w.soul.bound_tick = w.tick


func carry() -> Dictionary:
	return {"id": id, "spent": spent, "last_devour": last_devour}


static func restore(data: Dictionary) -> BoundSoul:
	if data.get("id", &"") not in IDS:
		return null
	var s := BoundSoul.new()
	s.id = data.id
	s.spent = s.id == FALLEN and data.get("spent", false)
	s.last_devour = int(data.get("last_devour", -1))
	return s


## Only regular floor transitions qualify. FloorPlan calls this after the new
## max health, including curse adjustments, has settled, never on Continue.
static func recover(w: World) -> void:
	if (
		w.soul == null
		or w.soul.id != FORSAKEN
		or w.player_dead()
		or w.challenge_id == &"last_breath"
	):
		return
	var a := w.actors
	var missing := maxi(0, a.max_hp[0] - a.hp[0])
	w.soul.healed = (missing + 1) / 2
	a.hp[0] += w.soul.healed


## Losing the Heart's defence starts a scripted end. The timed anchor
## penalty during an active fight is still a hit and may be survived.
func can_sacrifice(w: World) -> bool:
	var abyss := w.boss_fight.abyss
	return (
		id == FALLEN
		and not spent
		and w.player_hp_floor == 0
		and (abyss == null or abyss.trial != AbyssState.Trial.COLLAPSE)
	)


func sacrifice(w: World) -> int:
	spent = true
	sacrifice_tick = w.tick
	return maxi(1, w.actors.max_hp[0] * SURVIVE / 1000)


func hash_into(h: StateHasher) -> void:
	h.add_string(id)
	h.add_int(int(spent))
	for v in [last_devour, bound_tick, sacrifice_tick, devour_tick, credit, healed]:
		h.add_int(v)


func read(w: World) -> Dictionary:
	return {
		"id": id,
		"spent": spent,
		"ready": id == DEVOURER and last_devour != w.run_floor_index(),
		"bound_tick": bound_tick,
		"sacrifice_tick": sacrifice_tick,
		"devour_tick": devour_tick,
		"credit": credit,
		"healed": healed,
	}
