class_name CrownRecall
extends RefCounted
## A broken ring. Spoke zero points at the hero. The next three spokes on
## one side stay empty. Windup, flight and recall all read the same lock.
## Like a charge, save the clear distances once, two per spare boss point.

const TEETH := 13
const STEP := 256
const START_M := 1.65


static func lock(w: World, i: int, b: int, atk: BossAttackTable) -> void:
	var a := w.actors
	var c := a.pos(i)
	var aim := Kin.angle_of(w.player_pos() - c)
	a.lock_a[i] = aim
	a.facing[i] = aim
	w.bosses.set_pt(b, 0, c)
	for k in range(0, TEETH, 2):
		var x := _reach(w, c, _angle(w, i, k), atk)
		var y := _reach(w, c, _angle(w, i, k + 1), atk) if k + 1 < TEETH else 0.0
		w.bosses.set_pt(b, 1 + k / 2, Vector2(x, y))


static func _angle(w: World, i: int, k: int) -> int:
	var side := 1 if w.final_fight == null or w.final_fight.shadow_casts % 2 else -1
	return (w.actors.lock_a[i] + side * k * STEP) & 4095


static func _reach(w: World, c: Vector2, angle: int, atk: BossAttackTable) -> float:
	return EnemyAi.clear_run(w, c, angle, atk.length_m, atk.radius_m)


static func _flight(atk: BossAttackTable) -> int:
	return maxi(1, (atk.active_ticks - atk.gap_ticks) / 2)


static func recall_tick(atk: BossAttackTable) -> int:
	return _flight(atk) + atk.gap_ticks


## Fraction of the lane reached after active tick st. Negative ticks are the windup.
static func _fraction(atk: BossAttackTable, st: int) -> float:
	var travel := _flight(atk)
	return clampf(float(mini(st + 1, atk.active_ticks - 1 - st)) / travel, 0.0, 1.0)


static func _lane(w: World, i: int, b: int, k: int) -> PackedVector2Array:
	var length := w.bosses.pt(b, 1 + k / 2)[k % 2]
	if length <= START_M + 0.05:
		return PackedVector2Array()
	var c := w.bosses.pt(b, 0)
	var d := Kin.dir(_angle(w, i, k))
	return PackedVector2Array([c + d * START_M, c + d * length])


static func touches(w: World, i: int, b: int, atk: BossAttackTable, st: int) -> bool:
	var start := _fraction(atk, st - 1)
	var end := _fraction(atk, st)
	if start == end:
		return false
	for k in TEETH:
		var path := _lane(w, i, b, k)
		if path.is_empty():
			continue
		var p := path[0].lerp(path[1], start)
		var q := path[0].lerp(path[1], end)
		if Collide.sweep_vs_circle(p, q, atk.radius_m, w.player_pos(), w.player.radius_m) >= 0.0:
			return true
	return false


static func telegraph(w: World, i: int, b: int, atk: BossAttackTable, t: int) -> Dictionary:
	var lanes := PackedVector2Array()
	for k in TEETH:
		lanes.append_array(_lane(w, i, b, k))
	var st := t - atk.windup_ticks
	var flight := _flight(atk)
	var recall := recall_tick(atk)
	return {
		"shape": &"crown_recall",
		"ground": false,
		"move": atk.move,
		"locked": true,
		"striking": st == 0 or st == recall,
		"progress": clampi(t * 1000 / maxi(1, atk.windup_ticks), 0, 1000),
		"lanes": lanes,
		"center": w.bosses.pt(b, 0),
		"radius": atk.radius_m,
		"fraction": _fraction(atk, st),
		"returning": st >= flight,
		"pause": st >= flight and st < recall,
		"turn": clampf(float(st - flight + 1) / maxi(1, atk.gap_ticks), 0.0, 1.0),
	}
