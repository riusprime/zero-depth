class_name AbyssCues
extends RefCounted
## Only the combat timeline starts a tell, a launch or a crystal. Attach and
## Continue restore the pitch of the next note without replaying the old ones.

const DRAW: Array[StringName] = [
	&"abyss_pulse_draw",
	&"abyss_well_crack",
	&"abyss_ray_draw",
	&"abyss_columns",
	&"abyss_spiral_draw"
]
const FIRE: Array[StringName] = [
	&"abyss_pulse", &"", &"abyss_ray", &"abyss_barrage", &"abyss_spiral"
]
const NOTES := [1.0, 1.25992, 1.49831, 2.0]
const HEART := &"abyss_heart"
const PULL := &"abyss_pull"
const FOCUS := &"abyss_focus"
const STREAM := &"abyss_stream"
const BEDS: Array[StringName] = [HEART, PULL, FOCUS, STREAM]

var _broken := 0
var _eaten := 0


func prime(reader: WorldReader) -> void:
	var a := reader.abyss_sound()
	_broken = _count(a.get("broken", 0))
	_eaten = _count(a.get("consumed", 0))


static func _count(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1) + ((mask >> 3) & 1)


func add(e: SimEvent, out: Array) -> bool:
	match e.effect_id:
		&"abyss_charge", &"abyss_fire":
			var choices := DRAW if e.effect_id == &"abyss_charge" else FIRE
			if e.amount >= 0 and e.amount < choices.size() and choices[e.amount] != &"":
				out.append([choices[e.amount], null, 1.0])
		&"abyss_lock":
			out.append([&"abyss_ray_lock", null, 1.0])
		&"abyss_rise", &"abyss_timeout", &"abyss_burst":
			out.append([e.effect_id, null, 1.0])
		&"abyss_consume":
			_broken = 0
			_eaten = 0
			out.append([e.effect_id, null, 1.0])
		&"abyss_absorb", &"abyss_well":
			out.append([e.effect_id, e.pos, 1.0])
		&"abyss_anchor":
			out.append([e.effect_id, null, NOTES[mini(3, _broken)]])
			_broken += 1
		&"abyss_core":
			out.append([e.effect_id, null, NOTES[mini(3, _eaten)]])
			_eaten += 1
		&"abyss_countdown":
			out.append([e.effect_id, null, 1.0 + 0.125 * (3 - e.amount)])
		&"abyss_rift":
			# These voices have no captions for unrelated attacks. The objective,
			# compass and integrity gems carry the visible warning.
			out.append([&"abyss_well", e.pos, 0.68])
		&"abyss_threat":
			out.append([&"abyss_countdown", e.pos, 0.75])
		&"abyss_crack", &"abyss_shatter":
			out.append([&"abyss_core", e.pos, 0.85 if e.effect_id == &"abyss_crack" else 0.53])
		&"abyss_reform":
			out.append([&"abyss_rise", null, 0.81])
		&"abyss_doom":
			out.append([&"abyss_collapse", null, 0.78])
		&"abyss_swallow":
			out.append([&"abyss_fold", null, 0.65])
		&"abyss_rupture":
			out.append([e.effect_id, null, 0.92 if e.amount == 2 else 1.0])
		&"abyss_victory":
			out.append([&"abyss_collapse" if e.amount > 0 else &"abyss_fold", null, 1.0])
		&"abyss_gift":
			if e.amount > 0:
				out.append([e.effect_id, null, 1.0])
		_:
			return false
	return true


## Gain and pitch for the four preallocated voices. The windup can be cancelled
## before aim locks. No two-second beam tail survives into anchor traversal.
static func bed(a: Dictionary, key: StringName) -> Vector2:
	if not a.get("active", false) or a.state == &"victory":
		return Vector2.ZERO
	if a.state == &"rupture" and a.get("cycle", 0) > 0:
		return Vector2.ZERO
	if a.state == &"collapse":
		var u := clampf(float(a.age) / 142.0, 0.0, 1.0)
		if key == PULL and u < 1.0:
			return Vector2(-4.0 + 5.0 * u, 0.7 + 1.13 * u * u)
		if key == HEART and u < 0.87:
			return Vector2(0.0, 1.23 + 0.82 * u * u)
		return Vector2.ZERO
	var draw: bool = a.state == &"consume"
	var ray: bool = a.attack == &"ray"
	var cast: StringName = a.get("cast_state", a.state)
	match key:
		HEART:
			var pace := 0.94 + int(a.phase) * 0.14
			if draw:
				pace += 0.11 + 0.19 * (1.0 - clampf(a.remaining / 240.0, 0.0, 1.0))
			return Vector2(-4.0 if a.state == &"rupture" else 0.0, pace)
		PULL:
			var lift := float(a.get("lift", 0.0))
			var gravity := float(a.get("gravity", 0.0))
			if lift > 0.0:
				return Vector2(-24.0 + 13.0 * lift + 6.0 * gravity, 0.71 + 0.48 * gravity)
			if draw and not a.has("gravity"):
				var count := _count(a.consumed)
				return Vector2(-3.0 * count, 1.0 - 0.085 * count)
		FOCUS:
			if ray and cast in [&"charge", &"target", &"lock"]:
				var rise := 1.0
				if cast == &"charge":
					rise = 0.6 * clampf(float(a.age) / maxi(1, a.length), 0.0, 1.0)
				elif cast == &"target":
					rise = 0.6 + 0.4 * clampf(float(a.age) / maxi(1, a.length), 0.0, 1.0)
				return Vector2(-6.0 + 8.0 * rise, 0.7 + 1.15 * rise * rise)
		STREAM:
			if ray and cast == &"fire":
				return Vector2(-1.0, 0.98 + 0.035 * int(a.phase))
	return Vector2.ZERO
