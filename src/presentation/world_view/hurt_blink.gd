class_name HurtBlink
extends RefCounted
## The hero blinks while its hurt i-frames run after a hit (HitFeel starts it on a hit to the hero): a red-white glow
## on and off every HALF_TICKS sim ticks, read from the sim's clock, so the player sees they were hit and that they
## can't be hit again just now. Reduced motion (ViewPrefs.reduced_motion): no strobing, a steady dimmer glow for the
## same time. It ends with the i-frames (WorldReader.actor_invulnerable), at the hero's death, or after MAX_TICKS
## (a dev panel's endless invulnerability). Looks only: the glow is ActorViews' tint, nothing here decides an outcome.

const COLOR := Color(1.0, 0.45, 0.45)
const ON_ENERGY := 1.4
const STEADY_ENERGY := 0.55
const HALF_TICKS := 4
const MAX_TICKS := 90

## Blinking now, and whether the glow is on this frame (tests).
var active := false
var lit := false
var _from := 0


func on_hit(tick: int) -> void:
	active = true
	_from = tick


func sync(reader: WorldReader, actors: ActorViews) -> void:
	if not active:
		return
	var id := reader.actor_id(0)
	var t := reader.tick() - _from
	if reader.player_dead() or not reader.actor_invulnerable(0) or t > MAX_TICKS:
		active = false
		lit = false
		actors.set_tint(id, Color.BLACK, 0.0)
		return
	var calm := ViewPrefs.reduced_motion
	lit = calm or (t / HALF_TICKS) % 2 == 1  # (the hit's white flash covers the first half)
	var energy := 0.0
	if lit:
		energy = STEADY_ENERGY if calm else ON_ENERGY
	actors.set_tint(id, COLOR, energy)
