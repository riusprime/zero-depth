class_name BiomeAttacks
extends RefCounted
## Read-only previews of the native strikes in zd_strike.cpp. Native think and strike own
## targeting, the attack clocks, line of sight, damage shapes and second-beat decisions.

const K := ActorStore.Kind


static func owns(kind: int) -> bool:
	return (
		kind
		in [
			K.ROOTBINDER,
			K.THORNBACK,
			K.BELL_KEEPER,
			K.CHAIN_WRAITH,
			K.GLASSBLOWER,
			K.ECHO_WARDEN,
			K.SLING_NEEDLE,
			K.VOID_SENTRY
		]
	)


## The roots start beside the caster and meet where the player stood at the lock.
## Clip both the sideways growth and the outward strike against the room.
static func roots(w: World, i: int, t: EnemyTable) -> Array[Obb]:
	var a := w.actors
	var origin := Vector2(a.lock_x[i], a.lock_y[i])
	var aim := a.lock_a[i]
	var mark := origin + Kin.dir(aim) * a.lock_len[i]
	var out: Array[Obb] = []
	for sign_side: int in [-1, 1]:
		var side := (aim + sign_side * 1024) & 4095
		var step := EnemyAi.clear_run(w, origin, side, t.root_spread_m, t.lane_half_m)
		var start := origin + Kin.dir(side) * maxf(0.0, step - 0.02)
		var angle := Kin.angle_of(mark - start)
		var length := EnemyAi.clear_run(w, start, angle, t.reach_m, t.lane_half_m)
		out.append(AttackShapes.lane(start, angle, maxf(0.01, length), t.lane_half_m))
	return out


static func hook(w: World, i: int, t: EnemyTable) -> Obb:
	var a := w.actors
	var start := Vector2(a.lock_x[i], a.lock_y[i])
	var aim := a.lock_a[i]
	var length := EnemyAi.clear_run(w, start, aim, t.reach_m, t.lane_half_m)
	return AttackShapes.lane(start, aim, maxf(0.01, length), t.lane_half_m)


static func swing(a: ActorStore, i: int, t: EnemyTable) -> int:
	var turn := t.toll_turn if a.pick[i] == 1 else -t.toll_turn
	return (a.lock_a[i] + turn) & 4095


static func warning(w: World, i: int, t: EnemyTable, progress: int, with_lanes: bool) -> Dictionary:
	var a := w.actors
	var at := Vector2(a.lock_x[i], a.lock_y[i])
	var out := {"progress": progress, "ground": true}
	match a.kinds[i]:
		K.ROOTBINDER:
			out.merge({"shape": &"lanes", "obbs": roots(w, i, t)})
		K.CHAIN_WRAITH:
			out.merge({"shape": &"lane", "obb": hook(w, i, t)})
		K.ECHO_WARDEN:
			if a.pick[i] == 0:
				out.merge({"shape": &"disc", "center": at, "radius": t.slam_radius_m})
			else:
				out.merge(
					{
						"shape": &"ring",
						"center": at,
						"inner": t.slam_radius_m,
						"outer": t.echo_outer_m
					}
				)
		K.BELL_KEEPER:
			out.merge(
				{
					"shape": &"arc",
					"center": at,
					"own_r": a.radius[i],
					"angle": swing(a, i, t),
					"half_arc": t.toll_half_arc,
					"reach": t.reach_m
				}
			)
		_:  # Three different fans. The body tells the windup, as for the Needle.
			out["shape"] = &"lanes"
			out["ground"] = false
			if with_lanes:
				out["obbs"] = EnemyAi.burst_lines(w, i)
	return out
