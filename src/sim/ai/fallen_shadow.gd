class_name FallenShadow
extends RefCounted
## The Fallen reads the path already recorded for its echo. Its two own casts alternate.
## No extra draws from the AI stream, and no new cast on top of a memory or mimic window.

const M := BossAttackTable.Move
const OPEN_TICKS := 3 * SimTick.TICKS_PER_SECOND
const REACTION_TICKS := 24
const TRAIL_TICKS := 18


static func is_cast(move: int) -> bool:
	return move == M.SHADOW_CROSS or move == M.SHADOW_RETURN


static func due(w: World, table: BossTable) -> int:
	var f := w.final_fight
	if (
		f == null
		or table.window_ticks <= 0
		or w.tick < maxi(f.phase_tick + OPEN_TICKS, f.shadow_next)
	):
		return -1
	if BossRemembered.holds_window(w) or FinalPace.window(w) != FinalPace.Mimic.OFF:
		return -1
	var id := &"fallen_return" if f.shadow_casts % 2 else &"fallen_severance"
	var k := table.attack_index(id)
	if (
		k < 0
		or FinalPace.window_at(w, w.tick + table.attacks[k].windup_ticks) != FinalPace.Mimic.OFF
	):
		return -1
	return k


## Severance and Return have a fixed, readable follow-up. The Fallen backs
## off and fires a line which locks in place, so sidestepping works even if
## the one available dash was used at the last instant. Preserve mimic windows.
static func follow_up(w: World, b: int, table: BossTable, distance: float) -> int:
	var last := w.bosses.last_attack[b]
	if last < 0 or not is_cast(table.attacks[last].move) or FinalPace.copies(w):
		return -1
	var id := &"nemesis_point_blank" if distance < 3.0 else &"nemesis_volley"
	var k := table.attack_index(id)
	if k < 0 or not table.phase_attacks[w.bosses.phase[b]].has(k):
		return -1
	return k


static func begin(w: World, i: int, b: int, atk: BossAttackTable) -> void:
	if w.final_fight != null:
		# Measure from the actual strike, not from its warning. Never require a
		# cooldown reduction, a second charge, or the separate utility Blink.
		var recharge := maxi(w.player.dash_cooldown_ticks, ItemProcs.dash_cooldown_ticks(w))
		w.final_fight.shadow_next = w.tick + atk.windup_ticks + recharge + REACTION_TICKS
		w.final_fight.shadow_casts += 1
	track(w, i, b, atk)


static func track(w: World, i: int, b: int, atk: BossAttackTable) -> void:
	var here := w.player_pos()
	var past := w.final_fight.echo_at(TRAIL_TICKS, here) if w.final_fight != null else here
	w.bosses.set_pt(b, 0, past if atk.move == M.SHADOW_RETURN else here)
	var trail := here - past
	w.actors.lock_a[i] = Kin.angle_of(
		trail if trail.length_squared() > 0.01 else here - w.actors.pos(i)
	)
	w.actors.facing[i] = Kin.angle_of(here - w.actors.pos(i))


static func cuts(w: World, i: int, b: int, atk: BossAttackTable) -> Array[Obb]:
	var center := w.bosses.pt(b, 0)
	var angle := w.actors.lock_a[i]
	var half := Vector2(atk.length_m * 0.5, atk.half_width_m)
	return [Obb.make(center, half, angle), Obb.make(center, half, (angle + 1024) % 4096)]


static func touches(w: World, i: int, b: int, atk: BossAttackTable) -> bool:
	var p := w.player_pos()
	var r := w.player.radius_m
	if atk.move == M.SHADOW_RETURN:
		return AttackShapes.ring_touches(w.bosses.pt(b, 0), atk.inner_radius_m, atk.radius_m, p, r)
	for cut in cuts(w, i, b, atk):
		if Collide.circle_vs_obb(p, r, cut) != Vector2.ZERO:
			return true
	return false


static func telegraph(w: World, i: int, b: int, atk: BossAttackTable, t: int) -> Dictionary:
	var mark := {
		"move": atk.move,
		"progress": clampi(t * 1000 / maxi(1, atk.windup_ticks), 0, 1000),
		"tracked": true,
		"locked": t >= atk.windup_ticks - atk.lock_ticks,
		"striking": t == atk.windup_ticks,
		"center": w.bosses.pt(b, 0),
	}
	if atk.move == M.SHADOW_RETURN:
		mark.merge({"shape": &"ring", "inner": atk.inner_radius_m, "outer": atk.radius_m})
	else:
		mark.merge({"shape": &"lanes", "obbs": cuts(w, i, b, atk)})
	return mark
