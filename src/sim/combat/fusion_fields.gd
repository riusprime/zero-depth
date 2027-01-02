class_name FusionFields
extends RefCounted
## Deterministic field reactions. All travel is evaluated against the current floor walls.
## Auxiliary hits never re-enter the weapon or any of its triggers.

const R := FusionRecipes.Recipe
const CAPTURE_LIMIT := 8
const SHARD_RANGE := 5.2
const FIN_LIFE := 208
const FIN_GAP := 1.14
const FIN_LIMIT := 80
const SEAL_LIFE := 300
const SEAL_LIMIT := 72


## Only plain fire from an identifiable non-boss enemy. BossDodge includes cause-less shots, so
## checking the cause column by itself would silently eat protected boss patterns.
static func ordinary(w: World, i: int) -> bool:
	var p := w.projectiles
	if p.team[i] != ActorStore.TEAM_ENEMY or p.tags[i] != SimEvent.TAG_PROJECTILE:
		return false
	if p.cause_of(i) >= 0 or p.owner[i] == w.boss_id or w.bosses.index_of(p.owner[i]) >= 0:
		return false
	var k := w.actors.index_of(p.owner[i])
	if k <= 0 or w.actors.teams[k] != ActorStore.TEAM_ENEMY:
		return false
	var kind := w.actors.kinds[k]
	if BossAi.is_boss_kind(kind):
		return false
	return kind == ActorStore.Kind.DUMMY or EnemyAi.is_enemy_kind(kind)


## Executed before NativeShots takes its index snapshot. The enemy shot may cross the well
## between samples, but cannot be pulled through a wall or captured after hitting the player.
static func swallow(w: World, m: Dictionary, pi: int, center: Vector2) -> void:
	var p := w.projectiles
	var removed := PackedInt32Array()
	var player := w.player_pos()
	var spec := Attacks.projectile_spec(w, pi)
	if spec == null:
		return
	var radius := VoidShots.aura_of(w, spec, p.ids[pi])
	var meta := KeeperVolley.lane(w, pi)
	var pool := KeeperVolley.pool(w, meta)
	var captured := int(pool.get("swallowed", m.n))
	m.radius = radius
	for k in p.size():
		if captured >= CAPTURE_LIMIT:
			break
		if not meta.is_empty() and m.n == 0 and pool.get("owners", 0) >= pool.spare:
			break
		if p.team[k] != ActorStore.TEAM_ENEMY:
			continue
		var point := Vector2(p.pos_x[k], p.pos_y[k])
		var vel := Vector2(p.vel_x[k], p.vel_y[k])
		var closest := FusionStrike.closest(point, point + vel, center)
		var reach := radius + p.radius[k]
		if (closest - center).length_squared() > reach * reach or not ordinary(w, k):
			continue
		if not w.sees(center, closest) or not w.sees(point, closest):
			continue
		var body := FusionStrike.closest(point, closest, player)
		if (
			Kin.length(body - player) <= w.player.radius_m + p.radius[k]
			and Kin.length(point - center) > reach
		):
			continue
		removed.append(k)
		if not meta.is_empty() and m.n == 0:
			pool.owners = int(pool.get("owners", 0)) + 1
		captured += 1
		m.n += 1
		m.points.append(-vel)
		w.forge.add(R.EVENT_HORIZON, &"swallow", point, center, 11, 0, radius)
	if not removed.is_empty():
		if not meta.is_empty():
			pool.swallowed = captured
		p.remove_sorted(removed)


## The Split investment provides independent shards even in a room with no projectiles. Each
## swallowed shot also sends a shard back against its original heading.
static func collapse(w: World, m: Dictionary, center: Vector2, meta := {}) -> void:
	var count := 2 + int(m.hits[0]) + 2 * int(m.hits[1])
	if not meta.is_empty() and not WandAllowance.once(w, meta, "eclipse"):
		count = 0
		if m.n == 0:
			return
	var shard := w.forge.add(R.EVENT_HORIZON, &"eclipse", center, center, 19, 0, 1.38)
	shard.n = m.n
	var power := maxi(1, int(m.dmg) * 295 / 1000)
	var spin := Kin.angle_of(center - m.b)
	var distance := SHARD_RANGE
	for i in w.aoe_candidates(center, SHARD_RANGE):
		if not FusionStrike.eligible(w, i):
			continue
		var d := w.actors.pos(i) - center
		var reach := Kin.length(d)
		if reach > 0.001 and reach < distance and w.sees(center, w.actors.pos(i)):
			spin = Kin.angle_of(d)
			distance = reach
	var wanted := count + int(m.n)
	var fit := wanted
	if not meta.is_empty():
		# Preserve at least one launch for each other well with swallowed fire.
		var pool := KeeperVolley.pool(w, meta)
		var reserve := maxi(0, int(pool.get("owners", 0)) - int(m.n > 0))
		pool.owners = reserve
		var room := maxi(0, int(pool.get("spare", 0)) - reserve)
		fit = KeeperVolley.spend(w, meta, mini(wanted, room))
	for j in fit:
		var k := j * wanted / fit
		var weight := (j + 1) * wanted / fit - k
		var angle := (spin + k * 4096 / maxi(1, count)) & 4095
		if k >= count:
			angle = Kin.angle_of(m.points[k - count])
		var end := FusionStrike.clip(w, center, center + Kin.dir(angle) * SHARD_RANGE)
		var free := Kin.length(end - center)
		if free <= 0.1:
			continue
		var from := center + Kin.dir(angle) * minf(free * 0.5, 0.31)
		var ticks := maxi(1, ceili(Kin.length(end - from) / 0.235))
		var ray := w.forge.add(R.EVENT_HORIZON, &"shard", from, end, ticks, power * weight, 0.146)
		ray.n = 1 if k >= count else 0


## A starboard / port stagger along the current lip. Each fin belongs to a cast, keeping Twin
## lanes and reflected waves from picking up their own fresh ice.
static func tide(w: World, m: Dictionary, pi: int, here: Vector2) -> void:
	var dir := WaveMods.heading(w, pi)
	if dir == Vector2.ZERO:
		return
	var side := Vector2(-dir.y, dir.x)
	var half := WaveShots.half_of(w, pi)
	var born := w.tick - int(m.span - m.left)
	var meta := KeeperVolley.lane(w, pi)
	if not meta.is_empty():
		born = meta.start
	var travel: Vector2 = m.points[0]
	travel.x += Kin.length(m.a - here)
	if travel.x >= FIN_GAP * (travel.y + 0.58):
		var off := half * (0.54 if int(travel.y) % 2 == 0 else -0.54)
		var point := FusionStrike.clip(w, here, here + side * off)
		if WandAllowance.trail(meta, int(travel.y)):
			_plant_fin(w, m, point, dir, born)
		travel.y += 1
	m.points[0] = travel
	if int(m.n) >= 2 + int(m.hits[1]):
		return
	for fin in w.forge.marks:
		if fin.kind != &"fin" or int(fin.n) >= born:
			continue
		var offset: Vector2 = fin.a - here
		if absf(offset.dot(dir)) > WaveShots.DEPTH_M * 0.5 + 0.18:
			continue
		if absf(offset.dot(side)) > half + 0.12 or not w.sees(here, fin.a):
			continue
		fin.kind = &"surge"
		fin.target = m.target
		fin.span = w.projectiles.life[pi] + 1
		fin.left = fin.span
		fin.n = m.n
		fin.radius = minf(0.75, half * 0.43)
		m.n += 1
		if int(m.n) >= 2 + int(m.hits[1]):
			break


static func _plant_fin(w: World, m: Dictionary, point: Vector2, dir: Vector2, born: int) -> void:
	var oldest: Dictionary = {}
	var count := 0
	for other in w.forge.marks:
		if other.kind != &"fin":
			continue
		# A stationary or packed front should show one readable fin per spot, not z-fighting stacks.
		if other.n == born and Kin.length(other.a - point) < 0.26:
			return
		if oldest.is_empty():
			oldest = other
		count += 1
	if count >= FIN_LIMIT:
		oldest.left = 0
	var share := 340 + 35 * maxi(0, int(m.hits[0]) - 1)
	var damage := maxi(1, int(m.dmg) * share / 1000)
	var fin := w.forge.add(R.CALVING_TIDE, &"fin", point, point + dir, FIN_LIFE, damage, 0.36)
	fin.n = born
	fin.target = m.target


static func surge(w: World, m: Dictionary) -> void:
	var p := w.projectiles
	var pi := p.ids.bsearch(m.target)
	if pi >= p.size() or p.ids[pi] != m.target or m.left <= 0:
		m.kind = &"ice_break"
		m.b = m.a
		m.span = 14
		m.left = 14
		return
	var dir := WaveMods.heading(w, pi)
	if dir == Vector2.ZERO:
		return
	var side := Vector2(-dir.y, dir.x)
	var center := Vector2(p.pos_x[pi], p.pos_y[pi])
	var track := 0.37 if int(m.n) % 2 == 0 else -0.37
	var ahead := dir * (0.37 + 0.27 * (int(m.n) / 2))
	var aim := center + side * track * WaveShots.half_of(w, pi) + ahead
	var to := FusionStrike.clip(w, center, aim)
	if w.sees(m.a, to):
		FusionStrike.strip(w, m, m.a, to, m.hits)
	m.a = to
	m.b = to + dir


## Track the UID actually allocated by RuneExplosion. The outer ring follows Homing's fixed
## point or the moving player, whichever is driving the real burst.
static func rune_cast(w: World, ctx: AttackContext, k: int, pulse: int, ticks: int) -> void:
	if w.fusions.is_empty() or ctx.secondary or ctx.depth != 0 or ctx.repeat or ctx.back:
		return
	var at := Fusions.active(w, R.SEAL_OF_RUIN)
	if at < 0:
		return
	var meta := ctx.wand
	if not meta.is_empty() and (not WandAllowance.lead(meta) or meta.beat != 0):
		return
	var s := w.mx
	var uid := s.rune_uid[k]
	var center := RuneMods.centre_of(s, uid, w.player_pos())
	var count := 5 + w.fusions[at + Fusions.UPGRADES]
	var bonus := maxi(0, w.fusions[at + Fusions.SECONDARY_LEVEL] - 1)
	var damage := maxi(1, s.rune_damage[k] * (370 + 45 * bonus) / 1000)
	if pulse == 0:
		var gathered := _gather(w, center, ticks, s.rune_radius[k])
		s.rune_damage[k] += s.rune_damage[k] * mini(500, gathered * 80) / 1000
	var delay := maxi(0, s.rune_born[k] - w.tick)
	var m := w.forge.add(
		R.SEAL_OF_RUIN, &"rune_front", center, center, delay + ticks + 3, damage, 0.55
	)
	m.target = uid
	m.n = (ctx.angle + pulse * 341) & 4095
	m.hits = PackedInt32Array([count])
	if not meta.is_empty() and meta.shotgun:
		m.n = meta.angle
		m.hits.append(meta.arc)


static func _gather(w: World, center: Vector2, ticks: int, radius: float) -> int:
	var absorbed := 0
	for old in w.forge.marks:
		if old.kind != &"seal" or old.left <= 0:
			continue
		var d: Vector2 = old.a - center
		if Kin.length(d) > radius + 3.8 or not w.sees(old.a, center):
			continue
		old.kind = &"rune_gather"
		old.span = maxi(4, ticks / 2)
		old.left = old.span
		old.b = center + Kin.dir(Kin.angle_of(d)) * radius * 0.5
		absorbed += 1
	return absorbed


static func rune_full(w: World, uid: int, center: Vector2, radius: float) -> void:
	var pending: Dictionary = {}
	var current := 0
	for m in w.forge.marks:
		if m.kind == &"rune_front" and m.target == uid:
			pending = m
		elif m.kind == &"seal":
			current += 1
	if pending.is_empty():
		return
	pending.left = 0
	var count := int(pending.hits[0])
	for k in count:
		var turn := k * 4096 / count
		if pending.hits.size() > 1:
			turn = int(pending.hits[1]) * k / maxi(1, count - 1) - int(pending.hits[1]) / 2
		var dir := Kin.dir((pending.n + turn) & 4095)
		var point := FusionStrike.clip(w, center, center + dir * radius)
		if Kin.length(point - center) < radius * 0.58:
			continue
		if current >= SEAL_LIMIT:
			# Apex Twin volleys merge matching seals into the nearest existing seal.
			_reinforce(w, point, pending.dmg)
			continue
		var seal := w.forge.add(
			R.SEAL_OF_RUIN, &"seal", point, center, SEAL_LIFE, pending.dmg, 0.56
		)
		seal.target = uid
		current += 1


static func _reinforce(w: World, point: Vector2, power: int) -> void:
	var near: Dictionary = {}
	var best := 100.0
	for other in w.forge.marks:
		if other.kind != &"seal":
			continue
		var dist := Kin.length(point - other.a)
		if dist < best and w.sees(point, other.a):
			near = other
			best = dist
	if not near.is_empty():
		near.dmg += power
		near.left = SEAL_LIFE


static func seal(w: World, m: Dictionary) -> void:
	if int(m.span - m.left) < 7 or m.left <= 0:
		return
	for i in w.aoe_candidates(m.a, m.radius):
		if not FusionStrike.eligible(w, i):
			continue
		var p := w.actors.pos(i)
		if Kin.length(m.a - p) > float(m.radius) + w.actors.radius[i] or not w.sees(m.a, p):
			continue
		m.kind = &"seal_break"
		m.left = 20
		m.span = 20
		m.radius = 0.91
		var end := (m.a as Vector2).lerp(m.b, 0.74)
		FusionStrike.launch(w, m, &"inward", m.a, FusionStrike.clip(w, m.a, end), 0.23)
		return
