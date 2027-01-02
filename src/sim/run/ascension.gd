class_name Ascension
extends RefCounted
## On the last floor the boss's reward arrives before the camera moves to
## the final portal. Returning players then see the Loop device form. The
## same tick state drives the view, audio, collision, saves and controls.

## Appended, never inserted: BossFlow.ascend_choice is hashed and saved (an older save's END is the portal, ASCEND the
## loop: the same numbers).
enum Choice { NONE, ASCENSION, LOOP }

## Times relative to the boss going down. A tick of -1 means free play.
const REWARD_BEAT := 43
const PORTAL_AT := REWARD_BEAT + 46
const LOOP_AT := PORTAL_AT + 120
const HOLD := 60
const RETURN := 40
const SKIP_AFTER := 8

## The Loop device takes the hero within this far (m) of its centre.
const LOOP_RADIUS_M := 0.9
## The Loop device's footprint (a 1 m square at its spot, facing as placed) is solid (FloorScenario registers
## it in World.solids), so the hero cannot walk through it; a body within LOOP_TOUCH_M of its surface enters it.
const LOOP_HALF_M := 0.5
const LOOP_TOUCH_M := 0.15
## With no spot beside the portal: this far (m) from where the boss appears, toward the portal (the boss's legendary
## altar stands at boss_spawn). Not met in 60 probed runs (docs/roadmap/v0.8.0/evidence/VOID_AND_PORTALS.md).
const FALLBACK_M := 3.0


## Places the Loop device in f's boss room (setup, on a loop's last floor): in front of the first spot where a Deep gate
## would fit beside the gate (Routes.candidates and Routes.fits, without clearing any piece), at the centre of that
## spot's clear front square, facing out of its wall. If none fits, FALLBACK_M from where the boss appears, toward the
## portal, facing as the gate. No wall is added here (the walls stay those of the floor the generator builds, so a
## saved floor's snapshot still fits it). Returns whether the boss room had a place.
static func place_loop_device(f: FloorLayout, params: FloorParams = null) -> bool:
	f.has_loop_device = false
	if f.boss_room < 0:
		return false
	var p := params if params != null else FloorParams.defaults()
	var r := f.rooms[f.boss_room]
	f.has_loop_device = true
	for c: Array in Routes.candidates(f):
		if Routes.fits(f, p, r, c[0], c[1], false):
			var front := FloorLayout.GATE_HALF_DEPTH + FloorLayout.GATE_FRONT * 0.5
			f.loop_pos = c[0] + Kin.dir(c[1]) * front
			f.loop_angle = c[1]
			return true
	f.loop_pos = f.boss_spawn - Kin.dir(f.portal_angle) * FALLBACK_M  # clear of the boss's altar at boss_spawn
	f.loop_angle = f.portal_angle
	return true


static func loop_footprint(f: FloorLayout) -> Obb:
	return Obb.make(f.loop_pos, Vector2(LOOP_HALF_M, LOOP_HALF_M), f.loop_angle)


## A body of radius `r` at p touches the solid Loop device (its face, or 0.15 m off it).
static func touching_loop_device(f: FloorLayout, p: Vector2, r: float) -> bool:
	if not f.has_loop_device:
		return false
	return Collide.circle_vs_obb(p, r + LOOP_TOUCH_M, loop_footprint(f)) != Vector2.ZERO


## p stands on the Loop device of f.
static func on_loop_device(f: FloorLayout, p: Vector2) -> bool:
	return f.has_loop_device and Kin.length(p - f.loop_pos) <= LOOP_RADIUS_M


static func can_loop(w: World) -> bool:
	return (
		w.boss_flow != null
		and w.boss_flow.ascension
		and w.challenge_id == &""
		and w.boss_flow.loop_unlocked
		and w.floor_layout != null
		and w.floor_layout.has_loop_device
	)


static func length_ticks(two: bool) -> int:
	return (LOOP_AT if two else PORTAL_AT) + HOLD + RETURN


static func begin(w: World) -> void:
	var flow := w.boss_flow
	flow.reveal_tick = 0
	# Old movement or a buffered skill must not fire as control returns.
	w.input_buffer.fill(0)
	w.kit.vent_buffer = 0
	w.kit.skill_buffer = 0
	w.move_intent = Vector2i.ZERO
	w.held_buttons = 0
	if flow.enter_ticks == BossFlow.ENTER_TICKS_CALM:
		finish(w)


static func step_reveal(w: World, frame: InputFrame) -> void:
	var flow := w.boss_flow
	if flow.reveal_tick >= SKIP_AFTER and (frame.pressed & InputFrame.INTERACT) != 0:
		finish(w)
		return
	flow.reveal_tick += 1
	var two := can_loop(w)
	if flow.reveal_tick == PORTAL_AT:
		_announce(w, false)
	elif flow.reveal_tick == LOOP_AT and two:
		_announce(w, true)
	if flow.reveal_tick >= length_ticks(two):
		finish(w)


static func _announce(w: World, loop: bool) -> void:
	var f := w.floor_layout
	var at := f.loop_pos if loop else f.portal_pos
	var e := w.emit_event(SimEvent.Kind.PORTAL_OPENED, 0, 0, 0, at)
	e.effect_id = &"loop_device" if loop else &"ascension"


static func finish(w: World) -> void:
	var flow := w.boss_flow
	if flow.reveal_tick < 0:
		return
	if flow.reveal_tick < PORTAL_AT:
		_announce(w, false)
	elif flow.reveal_tick < LOOP_AT and can_loop(w):
		_announce(w, true)
	flow.reveal_tick = -1
	install_portal(w)
	install_loop(w)
	# If a device forms under the player, require a fresh approach.
	flow.gate_underfoot = choice_at(w)


## The stone backing of the dais occupies the same oriented footprint as its
## model. The travel trigger reaches farther into the room, so a walk into the
## beam still starts transit. Solids defers the wall if it forms under the hero.
static func install_portal(w: World) -> void:
	var f := w.floor_layout
	if f == null or w.boss_flow == null or not w.boss_flow.ascension:
		return
	var half := Vector2(FloorLayout.GATE_HALF_DEPTH, FloorLayout.GATE_WIDTH * 0.5)
	w.solids.add(Solids.Kind.ASCENSION, 0, f.portal_pos, half, f.portal_angle)


static func install_loop(w: World) -> void:
	if can_loop(w):
		var o := loop_footprint(w.floor_layout)
		w.solids.add(Solids.Kind.LOOP_DEVICE, 0, o.center, o.half, o.angle)


static func choice_at(w: World) -> int:
	var f := w.floor_layout
	var p := w.player_pos()
	if BossFlow.in_portal(f, p):
		return Choice.ASCENSION
	if can_loop(w):
		var on_pad := (
			touching_loop_device(f, p, w.actors.radius[0]) if w.solids.on else on_loop_device(f, p)
		)
		if on_pad:
			return Choice.LOOP
	return -1


static func try_enter(w: World) -> void:
	var flow := w.boss_flow
	if flow.reveal_tick >= 0:
		return
	var choice := choice_at(w)
	if choice != flow.gate_underfoot:
		flow.gate_underfoot = -1
	if choice >= 0 and flow.gate_underfoot < 0:
		flow.enter_ascension(w, choice)


## The floor `w` was left by the Loop device (the next floor is the next loop's first).
static func looped(w: World) -> bool:
	return (
		w.boss_flow != null and w.boss_flow.ascension and w.boss_flow.ascend_choice == Choice.LOOP
	)


## The floor `w` was left through the Ascension portal (on to the final boss; the run is won without one).
static func took_portal(w: World) -> bool:
	return (
		w.boss_flow != null
		and w.boss_flow.ascension
		and w.boss_flow.ascend_choice == Choice.ASCENSION
	)
