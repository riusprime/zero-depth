class_name ChallengeCombat
extends RefCounted
## Only active combat steps advance timers. Actor ids survive compaction, and
## all visual reads use the same positions and distances as the damage checks.
enum Cell { MARK, CREST, CREST_HP, CREST_MAX, RESPITE, CHARGE, BURST, ROOT }

const GUARD := &"kings_guard"
const RANGE := &"close_quarters"
const STILL := &"stillwater"
const CLOSE_M := 3.5
const FAR_M := 7.0
const AURA_M := 6.0
const ACQUIRE_M := 9.0
const CHARGE_TICKS := 45
const BURST_TICKS := 90
const STUN_TICKS := 72
const REST_TICKS := 150


static func advance(w: World) -> void:
	if w.challenge_combat.is_empty():
		w.challenge_combat.resize(Cell.size())
	var cells := w.challenge_combat
	if w.challenge_id == STILL:
		if cells[Cell.BURST] > 0:
			cells[Cell.BURST] -= 1
		elif w.move_intent != Vector2i.ZERO or w.dash_ticks_left > 0:
			if cells[Cell.CHARGE] >= CHARGE_TICKS:
				cells[Cell.BURST] = BURST_TICKS
			cells[Cell.CHARGE] = 0
		else:
			cells[Cell.CHARGE] = mini(cells[Cell.CHARGE] + 1, CHARGE_TICKS)
	elif w.challenge_id == GUARD:
		_guard(w, cells)


static func _guard(w: World, cells: PackedInt32Array) -> void:
	var a := w.actors
	if cells[Cell.RESPITE] > 0:
		cells[Cell.RESPITE] -= 1
		return
	var current := a.index_of(cells[Cell.MARK]) if cells[Cell.MARK] > 0 else -1
	if (
		current > 0
		and not a.dead[current]
		and a.pos(current).distance_squared_to(w.player_pos()) < 144.0
	):
		return
	cells[Cell.MARK] = 0
	# Periodic acquisition avoids scanning a horde every frame. Prefer the
	# nearest living ally, and never reach outside the current room.
	if w.tick % 12 != 0:
		return
	var here := w.player_pos()
	var room := w.floor_layout.room_of(here) if w.floor_layout != null else -1
	var nearest := ACQUIRE_M * ACQUIRE_M
	var boss := -1
	for i in range(1, a.size()):
		if a.dead[i] or a.teams[i] != ActorStore.TEAM_ENEMY:
			continue
		if BossAi.is_boss_kind(a.kinds[i]):
			if boss < 0:
				boss = i
			continue
		var distance := here.distance_squared_to(a.pos(i))
		if distance >= nearest or a.invuln[i] > 0:
			continue
		if room >= 0 and w.floor_layout.room_of(a.pos(i)) != room:
			continue
		cells[Cell.MARK] = a.ids[i]
		nearest = distance
	# One breakable crest per solo boss body, including a final body. Cast
	# shields still run first. A broken crest never refills when adds leave.
	if boss > 0 and cells[Cell.MARK] == 0 and cells[Cell.CREST] != a.ids[boss]:
		cells[Cell.CREST] = a.ids[boss]
		cells[Cell.CREST_MAX] = maxi(1, a.max_hp[boss] / 10)
		cells[Cell.CREST_HP] = cells[Cell.CREST_MAX]


static func on_death(w: World, target: int) -> void:
	var a := w.actors
	var cells := w.challenge_combat
	if cells.is_empty() or cells[Cell.MARK] != a.ids[target]:
		return
	cells[Cell.MARK] = 0
	cells[Cell.RESPITE] = REST_TICKS
	for i in range(1, a.size()):
		if a.dead[i] or a.teams[i] != ActorStore.TEAM_ENEMY or Engines.freeze_immune(w, i):
			continue
		if a.pos(i).distance_squared_to(a.pos(target)) <= AURA_M * AURA_M:
			a.frozen_t[i] = maxi(a.frozen_t[i], STUN_TICKS)


static func rate(w: World, speed: int) -> int:
	if not w.challenge_combat.is_empty() and w.challenge_combat[Cell.BURST] > 0:
		return speed * 2
	return speed


static func damage(w: World, target: int, amount: int, root: int, tags: int) -> int:
	if amount <= 0:
		return amount
	var a := w.actors
	var cells := w.challenge_combat
	var mult := 1000
	if w.challenge_id == RANGE:
		var distance := a.pos(target).distance_squared_to(w.player_pos())
		if distance <= CLOSE_M * CLOSE_M:
			mult = 1600
		elif distance > FAR_M * FAR_M:
			mult = 550
	elif w.challenge_id == STILL and not cells.is_empty():
		mult = 750
		if cells[Cell.BURST] > 0:
			mult = 1000
		elif root > 0 and cells[Cell.ROOT] == root:
			mult = 2500
		elif cells[Cell.CHARGE] >= CHARGE_TICKS and not (tags & SimEvent.TAG_DOT):
			cells[Cell.ROOT] = root
			cells[Cell.CHARGE] = 0
			mult = 2500
	elif w.challenge_id == GUARD and not cells.is_empty():
		var id := cells[Cell.MARK]
		if id > 0 and id != a.ids[target]:
			var mark := a.index_of(id)
			if mark > 0 and a.pos(target).distance_squared_to(a.pos(mark)) <= AURA_M * AURA_M:
				mult = 500
		elif id == 0 and cells[Cell.CREST] == a.ids[target] and cells[Cell.CREST_HP] > 0:
			# Half reaches the boss, so counters, leech and hit effects still
			# trigger. Overflow always reaches HP, including a one-point hit.
			var absorbed := mini(cells[Cell.CREST_HP], (amount + 1) / 2)
			cells[Cell.CREST_HP] -= absorbed
			return amount - absorbed
	return maxi(1, (amount * mult + 500) / 1000)


static func read(w: World) -> Dictionary:
	var cells := w.challenge_combat
	if w.challenge_id == RANGE:
		return {"inner": CLOSE_M, "outer": FAR_M}
	if cells.is_empty():
		return {}
	if w.challenge_id == STILL:
		return {
			"charge": float(cells[Cell.CHARGE]) / CHARGE_TICKS,
			"burst": float(cells[Cell.BURST]) / BURST_TICKS,
		}
	if w.challenge_id == GUARD:
		if cells[Cell.MARK] > 0:
			return {"actor": cells[Cell.MARK], "radius": AURA_M, "fraction": 1.0}
		if cells[Cell.CREST_HP] > 0:
			return {
				"actor": cells[Cell.CREST],
				"radius": 1.8,
				"fraction": float(cells[Cell.CREST_HP]) / cells[Cell.CREST_MAX],
			}
	return {}
