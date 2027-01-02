class_name SfxMixer
extends RefCounted
## The voice policy, apart from any audio node so it can be tested headless (ARCHITECTURE §Deathventory reuse,
## written fresh here): a cue may not start again within its cooldown, nor sound more than max_voices copies at
## once (counted per voice_group when the cue has one, v0.3.5 F17). Times are the director's own clock in seconds
## (presentation time, never the sim's tick).

## Distance on the floor, independent of the height of the isometric camera.
## Only local combat sounds recede. Boss tells, the door and interface retain
## their authored levels. Return dB relative to the cue, before the user slider.
const DISTANT_DB := {
	&"warnings": -9.0,
	&"contacts": -7.0,
	&"enemy_down": -11.0,
	&"enemy_strike": -13.0,
	&"enemy_fire": -18.0,
	&"sentry_fire": -14.0,
	&"bomb_lob": -11.0,
	&"bomb_blast": -13.0,
	&"drone_blast": -13.0,
	&"rock_land": -11.0,
	&"rune_erupt": -10.0,
	&"arc_bolt": -12.0,
	&"container_break": -10.0,
	&"barrel_blast": -12.0,
	&"mine_blast": -10.0
}

## Voice key (cue id or voice group) -> end times of the copies still sounding.
var _voices := {}
## Cue id -> the time it last started.
var _last := {}
## Start time of each continuous run of a cue with dedicated repeat takes.
var _burst_start := {}


## Whether `cue` may start at `now`.
func allows(cue: AudioCueDefinition, now: float) -> bool:
	if _last.has(cue.id) and now - float(_last[cue.id]) < cue.cooldown_s:
		return false
	return active(cue.voice_key(), now) < cue.max_voices


## Only an accepted play advances the burst. A pause restores the opening sound.
func is_repeat(cue: AudioCueDefinition, now: float) -> bool:
	return cue.repeat_takes > 0 and now - float(_last.get(cue.id, -1.0)) < 0.26


## Give the first stroke space. Successive notes in a sustained burst
## recede, recovering after a short break. Read before note_play().
func combat_gain(cue: AudioCueDefinition, now: float, distance_m: float) -> float:
	var far_db: float = DISTANT_DB.get(cue.voice_key(), 0.0)
	var gain := far_db * smoothstep(2.5, 16.0, distance_m)
	# Different foes can go down at the same instant. Attenuate each
	# additional body across species, leaving the first contact audible.
	if cue.voice_group == &"enemy_down":
		gain -= 1.5 + 3.5 * active(cue.voice_key(), now)
	elif cue.voice_group == &"enemy_strike":
		gain -= 3.0 * active(cue.voice_key(), now)
	var gap := now - float(_last.get(cue.id, -1.0))
	if cue.id == &"sentry_fire":
		gain -= 5.0 * (1.0 - smoothstep(0.115, 0.36, gap))
	if cue.takes > 1 and cue.id != &"hit_taken":
		# Orbs can fire continuously. Keep the first pulse and tuck the
		# later shots below enemy tells, especially with Rapid Fire.
		var repeat_db := -3.0
		if cue.id == &"bolt_fire":
			repeat_db = -6.0
		elif cue.id == &"bolt_hit":
			repeat_db = -4.5
		gain += lerpf(repeat_db, 2.5, smoothstep(0.055, 0.32, gap))
		if is_repeat(cue, now):
			# Ease held fire down once, independently of the cadence of the shots.
			var elapsed := now - float(_burst_start[cue.id])
			gain -= 3.0 * smoothstep(0.15, 1.0, elapsed)
	return gain


## Records that `cue` started at `now` and sounds for `seconds`.
func note_play(cue: AudioCueDefinition, now: float, seconds: float) -> void:
	if cue.repeat_takes > 0 and not is_repeat(cue, now):
		_burst_start[cue.id] = now
	_last[cue.id] = now
	var ends: Array = _voices.get(cue.voice_key(), [])
	ends.append(now + seconds)
	_voices[cue.voice_key()] = ends


## Copies of cue `id` (or of a voice group's cues) still sounding at `now` (finished ones are forgotten).
func active(id: StringName, now: float) -> int:
	var ends: Array = _voices.get(id, [])
	for k in range(ends.size() - 1, -1, -1):
		if float(ends[k]) <= now:
			ends.remove_at(k)
	return ends.size()


func reset() -> void:
	_voices.clear()
	_last.clear()
	_burst_start.clear()
