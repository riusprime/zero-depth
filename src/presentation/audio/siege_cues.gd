class_name SiegeCues
extends RefCounted
## Siege Engine STATUS_APPLY events, including shell and cart detonations.
## The rolling cart's loop (AudioDirector.hold): its cue, how much louder than the cue's own volume (dB), its pitch.
const ROLL_CUE := &"barrel_fuse"
const ROLL_GAIN_DB := 6.0
const ROLL_PITCH := 0.8
## effect id -> [cue, pitch, whether it sounds at the event's place].
const CUES := {
	&"siege_lock": [&"siege_cannon", 0.82, false],
	&"siege_shell": [&"siege_explosion", 1.0, true],
	&"siege_boulder": [&"boss_floor_burst", 0.85, true],
	&"siege_boulder_down": [&"wall_break", 1.0, true],
	&"siege_turret_destroyed": [&"barrel_blast", 1.15, true],
	&"siege_cart": [&"barrel_fuse", 0.8, true],
	&"siege_cart_arrived": [&"elite_charge", 0.7, false],
	&"siege_cart_destroyed": [&"siege_explosion", 0.83, true],
	&"siege_armour_stripped": [&"boss_stagger", 1.2, false],
}


## Appends the cue of event `e` to `out` ([cue, place or null, pitch]); false when the event is not one of these.
static func add(e: SimEvent, out: Array) -> bool:
	if not CUES.has(e.effect_id):
		return false
	var cue: Array = CUES[e.effect_id]
	out.append([cue[0], e.pos if cue[2] else null, cue[1]])
	return true


## True while the ammo cart rolls: its fuse loops (AudioDirector.sync).
static func rolling(reader: WorldReader) -> bool:
	return reader != null and reader.siege_cart_rolling()
