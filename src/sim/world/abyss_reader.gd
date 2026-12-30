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
	return {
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


static func read(w: World) -> Dictionary:
	var z := w.boss_fight.abyss
	if z == null:
		return {}
	var f := w.floor_layout
	var room := f.boss_room if f != null else -1
	var extent := Vector2.ONE * z.arena_radius
	var rect := f.rooms[room] if room >= 0 else Rect2(z.center - extent, extent * 2.0)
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
		"first_clear": z.first_clear,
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
	if z.trial != AbyssState.Trial.DEFENSE:
		return out
	for n in 4:
		var age := z.age - n * AbyssSiege.gap(w, z)
		if age < 0:
			break
		var side := AbyssSiege.point(z, n)
		var i := w.actors.index_of(z.invaders[side])
		var portal := age < AbyssSiege.TELL + 28
		if i <= 0 and not portal:
			continue
		var casting := i > 0 and w.actors.state[i] == AbyssSiege.STRIKE
		out.append(
			{
				"side": side,
				"age": age,
				"tell": AbyssSiege.TELL,
				"mouth": AbyssSiege.mouth(z, side, false),
				"hunter": AbyssSiege.mouth(z, side, true),
				"pair": n % 2 == 0,
				"portal": portal,
				"alive": i > 0,
				"pos": w.actors.pos(i) if i > 0 else AbyssSiege.mouth(z, side, false),
				"windup": float(w.actors.state_t[i]) / AbyssSiege.HAMMER if casting else 0.0
			}
		)
	return out
