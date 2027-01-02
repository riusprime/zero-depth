class_name GraftheartEscorts
extends RefCounted
## Graftheart's escorts replace the gate's generic adds. Their only clocks are
## the petal warning and the Rootbinder's actual tell, both in the snapshot.
## Interrupting either (a gate, death or pin) cannot leave a delayed spawn.

const K := ActorStore.Kind
const S := EnemyAi.State
const ESCORTS := [K.THORNBACK, K.ROOTBINDER, K.BRIAR_CHARGER]
const LANE_LEAD := 14
const COUNTER_ROOM := 135


static func fan(w: World, i: int, b: int, arena: Rect2) -> void:
	var a := w.actors
	var age := a.state_t[i]
	var opening := w.bosses.phase[b] == 0
	if age != 1 and (opening or age < LANE_LEAD):
		return
	var kind := K.THORNBACK if opening else K.ROOTBINDER
	var angle := Kin.angle_of(a.pos(i) - w.player_pos())
	var side := 1 if w.bosses.phase[b] != 2 else -1
	var offset := 870 if opening else 660
	if age != 1:
		# A flanking charge crosses the marked lane around the player.
		# Killing the binder before it paints its lane denies the second add.
		var j := _live(w, K.ROOTBINDER, arena)
		if j < 0 or a.state[j] != S.WINDUP or a.state_t[j] != LANE_LEAD:
			return
		var flank := Kin.angle_of(a.pos(j) - w.player_pos())
		side = 1 if ((flank - angle) & 4095) < 2048 else -1
		angle = flank
		offset = 920
		kind = K.BRIAR_CHARGER
	if w.enemy_table(kind) == null or _live(w, kind, arena) >= 0 or w.pending_enemies_of(kind) > 0:
		return
	var radius := 5.7 if kind != K.ROOTBINDER else 6.4
	# Try the intended flank first. A wall can move the group to the other
	# flank, but never put the arrival on top of a player, boss or another add.
	for direction in [side, -side]:
		for bend in [0, -160, 160]:
			var aim: int = (angle + direction * (offset + bend)) & 4095
			var pos := w.player_pos() + Kin.dir(aim) * radius
			if _clear(w, arena, pos):
				w.queue_enemy(kind, pos)
				return


static func _live(w: World, kind: int, arena: Rect2) -> int:
	var a := w.actors
	for j in range(1, a.size()):
		if a.kinds[j] == kind and a.dead[j] == 0 and arena.has_point(a.pos(j)):
			return j
	return -1


static func _clear(w: World, arena: Rect2, pos: Vector2) -> bool:
	if not arena.grow(-0.75).has_point(pos) or not EnemyAi.clear_of_walls(w, pos, 0.75):
		return false
	if not EnemyAi.sees_player(w, pos):
		return false
	var a := w.actors
	for j in range(1, a.size()):
		if a.dead[j] == 0 and Kin.length(a.pos(j) - pos) < a.radius[j] + 1.0:
			return false
	return true


## Existing attacks finish normally. Leave the last stretch of the aim
## window and the locked sidestep free of fresh crossfire from either flank.
## Keep moving so the player still needs to choose an approach.
static func yield_lane(w: World, remaining: int, arena: Rect2) -> void:
	if remaining > COUNTER_ROOM:
		return
	var a := w.actors
	for j in range(1, a.size()):
		if a.kinds[j] in ESCORTS and a.dead[j] == 0 and arena.has_point(a.pos(j)):
			a.cd[j] = maxi(a.cd[j], remaining + 2)
