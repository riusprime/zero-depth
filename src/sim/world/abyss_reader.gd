class_name AbyssReader
extends RefCounted
## Pure, detached display data in simulation metres, ticks, and 1/4096 turns.
## The whole arena, including its initial paving and the open exits, has one contract.

const S := AbyssState.Mode
const M := AbyssState.Move


## Audio runs at frame rate and never needs the shot or anchor geometry.
static func sound(w: World) -> Dictionary:
	var z := w.boss_fight.abyss
	if z == null:
		return {}
	var data := {
		"active": z.active(),
		"state": z.display_state(),
		"cycle": z.cycle,
		"phase": z.phase,
		"attack": AbyssState.ATTACKS[z.attack] if z.attack >= 0 else &"",
		"age": z.age,
		"length": z.length,
		"broken": z.broken,
		"consumed": z.consumed,
		"remaining": z.remaining,
		"burst_tick": z.burst_tick(),
		"actor_id": z.actor_id
	}
	if z.defending() or z.traversing():
		data.cast_state = AbyssState.STATES[z.state]
		data.gravity = AbyssWaves.force(z)
		data.lift = AbyssWaves.lift(z)
	return data


static func read(w: World) -> Dictionary:
	var z := w.boss_fight.abyss
	if z == null:
		return {}
	var f := w.floor_layout
	var room := f.boss_room if f != null else -1
	var extent := Vector2.ONE * z.arena_radius
	var rect := f.rooms[room] if room >= 0 else Rect2(z.center - extent, extent * 2.0)
	var focused := AbyssSiege.focused(z)
	var timed := z.defending()
	var side := AbyssSiege.point(z, z.cursor) if focused else -1
	var following := AbyssSiege.point(z, z.cursor + 1) if focused and z.cursor < 3 else -1
	var age := z.age if focused else 0
	var tell := AbyssSiege.TELL if focused else 0
	if timed:
		side = z.lane
		following = AbyssWaves.next_side(z)
		age = z.defense_ticks % AbyssWaves.WAVE
		tell = AbyssWaves.TELL
	var anchors := PackedVector2Array()
	var crystals := []
	var rules := z.rules(w)
	for i in 4:
		var at := z.anchor(w, i)
		anchors.append(at)
		if z.flights[i] >= 0 and not (z.consumed & (1 << i)):
			crystals.append(
				{
					"index": i,
					"from": at,
					"pos": z.crystal(w, i),
					"age": z.clock - z.flights[i],
					"length": rules.active_ticks
				}
			)
	return {
		"center": z.center,
		"radius": z.data(w).radius_m,
		"arena_radius": z.arena_radius,
		"active": z.active(),
		"sealed": z.sealed(),
		"actor_id": z.actor_id,
		"altar_id": w.legendary_id,
		"phase": z.phase,
		"state": z.display_state(),
		"cycle": z.cycle,
		"absorbing": z.absorbing(),
		"clock": z.clock,
		"defense_side": side,
		"lane_clear": timed and age >= tell and w.actors.index_of(z.invaders[side]) < 0,
		"next_side": following,
		"cast_state": AbyssState.STATES[z.state] if timed else z.display_state(),
		"defense_left": AbyssWaves.DURATION - z.defense_ticks if timed else 0,
		"gravity": AbyssWaves.force(z),
		"drift": _drift(z),
		"lift": AbyssWaves.lift(z),
		"wave_index": z.defense_ticks / AbyssWaves.WAVE if timed else (z.cursor if focused else -1),
		"wave_age": age,
		"wave_left":
		AbyssWaves.WAVE - age if timed else (maxi(0, z.length - z.age) if focused else 0),
		"warning_left": maxi(0, tell - age),
		"wave_tell": tell,
		"age": z.age,
		"length": z.length,
		"attack": AbyssState.ATTACKS[z.attack] if z.attack >= 0 else &"",
		"room": room,
		"rect": rect,
		"anchors": anchors,
		"intact": 4 - AbyssAnchors.count(z.shattered),
		"shattered": z.shattered,
		"cracked": z.cracked,
		"incursions": _incursions(w, z),
		"anchor_radius": rules.inner_radius_m,
		"broken": z.broken,
		"consumed": z.consumed,
		"crystals": crystals,
		"need": z.need,
		"remaining": z.remaining,
		"duration": z.duration,
		"exposed": z.exposed,
		"broken_shell": AbyssWaves.broken_shell(z),
		"first_clear": z.first_clear,
		"bonus_pick": z.state == S.VICTORY and BossReward.heart_bonus(w),
		"retry_remaining":
		maxi(0, z.retry_tick + 120 - z.clock) if z.state == S.CONSUME and z.retry_tick >= 0 else 0,
		"failures": z.failures,
		"timeout_damage": AbyssAnchors.timeout_damage(w, z),
		"deadline_live": z.state == S.CONSUME and AbyssAnchors.count(z.broken) < z.need,
		"refund": z.refund,
		"dash_remaining": w.dash_cooldown_left,
		"can_skip": z.state == S.VICTORY and z.age >= AbyssState.SKIP_AFTER,
		"burst_tick": z.burst_tick(),
		"gift_tick": z.gift_tick(),
		"wells": _wells(w, z),
		"ray": _ray(w, z),
		"launches": _launches(w, z)
	}


static func _wells(w: World, z: AbyssState) -> Array:
	var out := []
	var a := z.data(w).attacks[M.WELLS]
	for i in z.well_pos.size():
		out.append(
			{
				"pos": z.well_pos[i],
				"age": z.clock - z.well_born[i],
				"length": a.windup_ticks + a.active_ticks,
				"warning": a.windup_ticks,
				"radius": a.radius_m,
				"core": a.inner_radius_m
			}
		)
	return out


static func _ray(w: World, z: AbyssState) -> Dictionary:
	if z.attack != M.RAY:
		return {}
	var a := z.data(w).attacks[M.RAY]
	return {
		"from": z.center,
		"angle": z.ray_angle(),
		"length": a.length_m,
		"half": a.half_width_m,
		"sweep": z.sweep,
		"turn": signi(z.sweep)
	}


static func _launches(w: World, z: AbyssState) -> Array:
	var out := []
	if z.next_launch >= z.launch_at.size():
		return out
	var a := z.data(w).attacks[z.attack]
	for i in range(z.next_launch, z.launch_at.size()):
		out.append(
			{
				"from": z.launch_pos[i],
				"angle": z.launch_angles[i],
				"length": a.length_m,
				"radius": a.radius_m,
				"in_ticks": z.launch_at[i] - z.clock,
				"kind": AbyssState.ATTACKS[z.attack]
			}
		)
	return out


## Hold the mouth for a short time after the creature appears. Keep the struck
## pillar marked even when a push interrupts the attack.
static func _incursions(w: World, z: AbyssState) -> Array:
	var out := []
	if z.defending() or z.traversing():
		return _waves(w, z)
	if z.trial != AbyssState.Trial.DEFENSE:
		return out
	if AbyssSiege.focused(z):
		var side := AbyssSiege.point(z, z.cursor)
		var last := AbyssSiege.TELL + AbyssSiege.FOLLOW
		for k in 2:
			var i := w.actors.index_of(z.invaders[side + 4 * k])
			var portal := k == 0 and z.age < last + 28
			if i <= 0 and not portal:
				continue
			var data := _incursion(w, z, side, i, z.age, AbyssSiege.TELL if k == 0 else last)
			data.portal = portal
			data.portal_end = last
			out.append(data)
		return out
	for n in 4:
		var age := z.age - n * AbyssSiege.gap(w, z)
		if age < 0:
			break
		var side := AbyssSiege.point(z, n)
		var i := w.actors.index_of(z.invaders[side])
		var tell := AbyssSiege.LEGACY_TELL
		if i <= 0 and age >= tell + 28:
			continue
		var data := _incursion(w, z, side, i, age, tell)
		data.hunter = AbyssSiege.mouth(z, side, true)
		data.pair = n % 2 == 0
		out.append(data)
	return out


static func _waves(w: World, z: AbyssState) -> Array:
	var entries := []
	var age := z.defense_ticks % AbyssWaves.WAVE
	var tell := AbyssWaves.TELL
	if z.defending():
		var i := w.actors.index_of(z.invaders[z.lane])
		if i > 0 or age < tell + 28:
			entries.append(_incursion(w, z, z.lane, i, age, tell))
	age = AbyssHunters.age(z)
	if age >= tell or z.hunter_bearing < 0:
		return entries
	var missing := AbyssHunters.count(z)
	var front := AbyssHunters.first_group(z, missing)
	for flank in 2:
		var amount := front if flank == 0 else missing - front
		if amount > 0:
			var warning := _incursion(w, z, z.lane, -1, age, tell)
			warning.mouth = AbyssHunters.mouth(z, flank)
			warning.hunters = amount
			entries.append(warning)
	return entries


static func _incursion(
	w: World, z: AbyssState, side: int, i: int, age: int, tell: int
) -> Dictionary:
	var casting := i > 0 and w.actors.state[i] == AbyssSiege.STRIKE
	var mouth := AbyssSiege.mouth(z, side, false)
	return {
		"side": side,
		"age": age,
		"tell": tell,
		"mouth": mouth,
		"hunter": mouth,
		"pair": false,
		"portal": age < tell + 28,
		"portal_end": tell,
		"alive": i > 0,
		"pos": w.actors.pos(i) if i > 0 else mouth,
		"windup": float(w.actors.state_t[i]) / AbyssSiege.HAMMER if casting else 0.0
	}


## Integral of the force envelope, in ticks at full pull. Debris follows
## this even when the frame rate varies or Continue skips the initial lift.
static func _drift(z: AbyssState) -> float:
	var age := clampi(
		AbyssWaves.beat(z) - AbyssWaves.WARN,
		0,
		AbyssWaves.RAMP + AbyssWaves.HOLD + AbyssWaves.RELEASE
	)
	var ramp := minf(AbyssWaves.RAMP, age)
	var release := maxf(0.0, age - AbyssWaves.RAMP - AbyssWaves.HOLD)
	return (
		ramp * ramp / (2.0 * AbyssWaves.RAMP)
		+ maxf(age - AbyssWaves.RAMP, 0.0)
		- release * release / (2.0 * AbyssWaves.RELEASE)
	)
