class_name VoidShots
extends RefCounted
## v0.9.0 VP (owner C §6.4: "The player fires miniature black-hole projectiles. These projectiles travel in the aiming
## direction … nearby enemies experience a weak gravitational pull toward its trajectory. The projectile causes damage
## in a small area around itself. The gravitational effect is subtle … Enemies can still pursue and attack normally";
## §8 "a subtle pull that changes slightly the trajectory of enemies"; Q10 "No pull on them"; PLAN C54–C58, C70;
## ATTACK_FORMS.md F4): the Void form, the Gun's shot as a slow black hole (AttackSpec.void_mm, set by the Void card,
## data/modifiers/gun_void.tres). It replaces the v0.8.0 floor black hole (BlackHoles, deleted with it).
## - The shot: one bolt every 0.8 s at a third of an orb's speed, with the same range. It passes through
##   enemies (World's projectile pass skips them: is_void_projectile); a wall or the end of its flight ends it.
## - The aura: every enemy within void_mm (1.0 m; the area stat scales it; centre to the enemy's edge) takes the shot's
##   damage the tick it comes in, then every void_tick_ticks (0.3 s) while it stays in. The wait is per
##   shot and enemy (ModifierState.void_*), so a Twin's two shots each hit, and a shot passing by hits a standing enemy
##   twice. The hit is the shot's own (Attacks.land: its elements, its On Hit and On Kill hooks), each tick of a shot
##   its own root (as the Laser's ticks), fed on the "feeding" hits only (Laser's fair rule: the aura's tick over the
##   Gun's own orb period, at most every hit: 18 / 9, so every hit feeds, under the
##   orbs' 6.7).
## - The pull: each tick an enemy within void_pull_mm (3 m) of a shot is drawn toward the shot's path (the line it
##   flies along, never a point) at up to void_pull_mmps (1.0 m/s), weaker with distance (none at the reach). It never
##   stacks: the pulls of every shot on one enemy add, then the sum is capped at the strongest one's top speed. Heavies
##   (a body of HEAVY_RADIUS_M or more) get HEAVY_PERMILLE of it; bosses, elites and enemies still spawning in none.
##   The separation push: the pull never draws an enemy toward a neighbour within SEP_M of its edge, and pushes them
##   apart as they close, so a crowd lines up along the path instead of bunching. The step is small (≤ 1/60 m), so
##   the walls' push in the next collision pass keeps every body out of them; the AI moves and attacks as before.
## Pure (EI-02): integer and float maths, no randomness (EI-05), the one clock (EI-03).

## A body this big or bigger is a heavy (Shield Bearer, Warden, Splitter): half the pull.
const HEAVY_RADIUS_M := 0.5
const HEAVY_PERMILLE := 500
## The pull stops this close to the path (m).
const PATH_GAP_M := 0.15
## The separation's reach past two bodies' edges (m).
const SEP_M := 0.3
## The aura's hit counter (ModifierRuntime.count): the feeding hits read it.
const COUNT_KEY := "#void"
## A hit that doesn't feed lands as this spec: no statuses, no hooks (made once, never written).
static var _bare: AttackSpec = null


static func _bare_spec() -> AttackSpec:
	if _bare == null:
		_bare = AttackSpec.new()
		_bare.id = &"void_bare"
	return _bare


## `s` is a Void shot (the Void form's).
static func is_void(s: AttackSpec) -> bool:
	return s != null and s.void_mm > 0


## Projectile `pi` is the player's Void shot (its own spec is one).
static func is_void_projectile(w: World, pi: int) -> bool:
	var p := w.projectiles
	if p.team[pi] != ActorStore.TEAM_PLAYER or pi >= p.spec_key.size() or p.spec_key[pi] == "":
		return false
	return is_void(Attacks.projectile_spec(w, pi))


## The run's Gun shot is the Void now.
static func active(w: World) -> bool:
	return PlayerBuild.has_gun(w) and not PlayerBuild.has_blade(w) and is_void(Modifiers.bolt(w))


## The aura's radius of void projectile `sid` now (m): its own (Big Shot's, Rapid Fire's, a mini's), the
## area stat on it.
static func aura_of(w: World, s: AttackSpec, sid: int) -> float:
	return (
		Stats.area(w, VoidMods.aura_mm(w, s, sid) / 1000.0)
		* w.wand_lanes.get(sid, {}).get("size", 1.0)
	)


## The share of the aura's hits that feed statuses and hooks, per mille (Laser.feed_permille's rule on the aura tick).
static func feed_permille(w: World, s: AttackSpec) -> int:
	var orb := maxi(1, w.player.shot_period_ticks)
	return clampi(1000 * maxi(1, s.void_tick_ticks) / orb, 1, 1000)


## How much of the pull enemy `i` takes, per mille: none for a boss, an elite or one spawning in, half for a heavy.
static func pull_permille(w: World, i: int) -> int:
	var a := w.actors
	if a.invuln[i] > 0 or BossAi.is_boss_kind(a.kinds[i]):
		return 0
	if EliteAi.is_elite_kind(a.kinds[i]) or ForgottenState.owns(a.kinds[i]):  # Committed tells
		return 0
	return HEAVY_PERMILLE if a.radius[i] >= HEAVY_RADIUS_M else 1000


## Tick phase 6 (ModifierRuntime.advance): the waits that are over leave; each Void shot's aura hits, then the pull.
static func advance(w: World) -> void:
	w.step_cache.erase(&"void_leans")
	var s := w.mx
	var kept := 0
	for k in s.void_shot.size():
		if s.void_next[k] <= w.tick:
			continue
		if kept != k:
			s.void_shot[kept] = s.void_shot[k]
			s.void_foe[kept] = s.void_foe[k]
			s.void_next[kept] = s.void_next[k]
		kept += 1
	if kept < s.void_shot.size():
		s.void_shot.resize(kept)
		s.void_foe.resize(kept)
		s.void_next.resize(kept)
	if w.player_dead() or not active(w):
		return
	var shots := _shots(w)
	if shots.is_empty():
		return
	var waiting := hit_index(s)
	for pi in shots:
		_aura(w, pi, waiting)
	var moves := steps(w, shots)
	var idx: PackedInt32Array = moves[0]
	var by: PackedVector2Array = moves[1]
	# Capture the displacement actually applied. ActorViews otherwise repeats
	# all pull and separation queries on the same horde after movement.
	var leans := {}
	var a := w.actors
	for k in idx.size():
		a.set_pos(idx[k], a.pos(idx[k]) + by[k])
		leans[a.ids[idx[k]]] = by[k]
	w.step_cache[&"void_leans"] = [w.tick + 1, leans]


## The player's Void shots now (projectile indices, ascending).
static func _shots(w: World) -> PackedInt32Array:
	var out := PackedInt32Array()
	var p := w.projectiles
	var last := ""
	var matched := false
	for pi in mini(p.size(), p.spec_key.size()):
		if p.team[pi] != ActorStore.TEAM_PLAYER or p.spec_key[pi] == "":
			continue
		if p.spec_key[pi] != last:
			last = p.spec_key[pi]
			matched = is_void(Attacks.projectile_spec(w, pi))
		if matched:
			out.append(pi)
	return out


## One index for the pass. Each shot sees a target at most once in the pass.
## The ordered columns remain the only state used for hashing and saves.
static func hit_index(s: ModifierState) -> Dictionary[Vector2i, bool]:
	var pairs: Dictionary[Vector2i, bool] = {}
	for k in s.void_shot.size():
		pairs[Vector2i(s.void_shot[k], s.void_foe[k])] = true
	return pairs


## Shot `pi`'s aura: every enemy in it that isn't waiting on this shot takes its hit (the class doc).
static func _aura(w: World, pi: int, waiting: Dictionary[Vector2i, bool]) -> void:
	var spec := Attacks.projectile_spec(w, pi)
	var p := w.projectiles
	var s := w.mx
	var at := Vector2(p.pos_x[pi], p.pos_y[pi])
	var sid := p.ids[pi]
	var wait := maxi(1, spec.void_tick_ticks)
	var meta := KeeperVolley.lane(w, pi)
	var pm := feed_permille(w, spec)
	var ctx: AttackContext = null
	for i in w.enemies_near(at, aura_of(w, spec, sid)):
		var aid := w.actors.ids[i]
		if not meta.is_empty() and WaveShots._walled(w, at, w.actors.pos(i)):
			continue
		if waiting.has(Vector2i(sid, aid)):
			continue
		s.void_shot.append(sid)
		s.void_foe.append(aid)
		s.void_next.append(w.tick + wait)
		if ctx == null:
			var ang := Kin.angle_of(Vector2(p.vel_x[pi], p.vel_y[pi]))
			var tags := SimEvent.TAG_AREA | SimEvent.TAG_PROJECTILE
			ctx = AttackContext.make(at, ang, p.damage[pi], w.take_root(), tags, &"")
			ctx.sink_id = sid
			ctx.depth = spec.depth
			ctx.proc_pct = maxi(1, 100 >> spec.depth)
			ctx.secondary = (p.second_of(pi) & ProjectileStore.SECONDARY) != 0
		if not meta.is_empty():
			ctx.wand = meta
			meta.window = (w.tick - meta.born) / wait
			ctx.damage = KeeperVolley.damage(w, meta, aid, meta.base)
		var pos := w.actors.pos(i)
		if Laser.feeds(ModifierRuntime.count(w, COUNT_KEY), pm):
			Attacks.land(w, spec, ctx, i, at, pos)
			continue
		var before := w.strike_spec  # A bare hit is still the Void's form (Matchups)
		w.strike_spec = spec
		var got := Attacks.land(w, _bare_spec(), ctx, i, at, pos)
		w.strike_spec = before
		if got > 0 and w.actors.dead[i] == 1:
			Attacks.fire(w, spec, AttackSpec.Trigger.ON_KILL, ctx, pos)


## The pull's step on each enemy this tick from Void shots `shots` (pure: the tick applies it, the view leans by it):
## [actor indices ascending, each one's step (m)].
static func steps(w: World, shots: PackedInt32Array) -> Array:
	var a := w.actors
	var p := w.projectiles
	var sum := {}  # actor index -> the pulls added
	var top := {}  # actor index -> the strongest shot's top step on it (m a tick)
	var weights := PackedInt32Array()
	weights.resize(a.size())
	weights.fill(-1)
	var spec: AttackSpec
	var last := ""
	for pi in shots:
		if spec == null or last != p.spec_key[pi]:
			last = p.spec_key[pi]
			spec = Attacks.projectile_spec(w, pi)
		var at := Vector2(p.pos_x[pi], p.pos_y[pi])
		var v := Vector2(p.vel_x[pi], p.vel_y[pi])
		var speed := Kin.length(v)
		var meta := KeeperVolley.lane(w, pi)
		var reach: float = VoidMods.pull_mm(w, spec, p.ids[pi]) * meta.get("size", 1.0) / 1000.0
		var most := spec.void_pull_mmps / 1000.0 / SimTick.TICKS_PER_SECOND
		if reach <= 0.0 or most <= 0.0:
			continue
		var dir := v / speed if speed > 0.0 else Vector2.ZERO  # A still void pulls toward its point
		for i in w.enemies_near(at, reach):
			if weights[i] < 0:
				weights[i] = pull_permille(w, i)
			var f := weights[i]
			if f <= 0:
				continue
			var off := a.pos(i) - at
			var to_path := (dir * off.dot(dir) - off) if speed > 0.0 else -off  # to the nearest point of the path
			var d := Kin.length(to_path)
			if d <= PATH_GAP_M:
				continue
			var cap := most * f / 1000.0
			var near := clampf(1.0 - Kin.length(off) / (reach + a.radius[i]), 0.0, 1.0)
			if not meta.is_empty():
				near *= minf(1.0, meta.credit / 1000000.0)
			var step := minf(cap * near, d - PATH_GAP_M)
			sum[i] = (sum.get(i, Vector2.ZERO) as Vector2) + to_path * (step / d)
			top[i] = maxf(float(top.get(i, 0.0)), cap)
	var idx := PackedInt32Array(sum.keys())
	idx.sort()
	var by := PackedVector2Array()
	for i in idx:
		by.append(_separate(w, i, sum[i], top[i]))
	return [idx, by]


## Enemy `i`'s pull `step` with the separation push (the class doc), capped at `cap` (m a tick).
static func _separate(w: World, i: int, step: Vector2, cap: float) -> Vector2:
	var a := w.actors
	var me := a.pos(i)
	for j in w.enemies_near(me, a.radius[i] + SEP_M):
		if j == i:
			continue
		var n := me - a.pos(j)
		var dn := Kin.length(n)
		var u := n / dn if dn > 0.0 else (Vector2.RIGHT if i < j else Vector2.LEFT)
		var inward := step.dot(u)
		if inward < 0.0:
			step -= u * inward
		var gap := a.radius[i] + a.radius[j] + SEP_M
		step += u * (cap * clampf((gap - dn) / gap, 0.0, 1.0))
	var size_m := Kin.length(step)
	return step * (cap / size_m) if size_m > cap else step


## The Void shots in flight for the views: [{id, pos, dir, aura (m), pull (m)}], in projectile order.
static func read(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not active(w):
		return out
	# A cooldown is recorded only on contact. Its expiry recovers the hit
	# tick without adding a timer, another event, or any saved state.
	var latest := {}
	var s := w.mx
	for k in s.void_shot.size():
		var sid := s.void_shot[k]
		latest[sid] = maxi(int(latest.get(sid, -1)), s.void_next[k])
	var p := w.projectiles
	var spec: AttackSpec
	var last := ""
	for pi in _shots(w):
		if spec == null or last != p.spec_key[pi]:
			last = p.spec_key[pi]
			spec = Attacks.projectile_spec(w, pi)
		var v := Vector2(p.vel_x[pi], p.vel_y[pi])
		var sp := Kin.length(v)
		var lane := KeeperVolley.lane(w, pi)
		(
			out
			. append(
				{
					"id": p.ids[pi],
					"pos": Vector2(p.pos_x[pi], p.pos_y[pi]),
					"dir": v / sp if sp > 0.0 else Vector2.RIGHT,
					"aura": aura_of(w, spec, p.ids[pi]),
					"hit_age":
					w.tick + maxi(1, spec.void_tick_ticks) - int(latest.get(p.ids[pi], -60)),
					"pull": VoidMods.pull_mm(w, spec, p.ids[pi]) * lane.get("size", 1.0) / 1000.0,
					"size": lane.get("size", 1.0),
					"modified": not lane.is_empty(),
					"returning": lane.get("returning", false),
					"tempo": lane.get("speed", 0.0) if lane.get("accelerator", 0) > 0 else 0.0,
				}
			)
		)
	return out


## Actor id to movement in metres. Predict only for a newly restored world
## or a view sampled before the first step. The cache is never saved or hashed.
static func leans(w: World) -> Dictionary:
	var out := {}
	if not active(w):
		return out
	var applied: Variant = w.step_cache.get(&"void_leans")
	if applied != null and applied[0] == w.tick:
		return (applied[1] as Dictionary).duplicate()
	var moves := steps(w, _shots(w))
	var idx: PackedInt32Array = moves[0]
	var by: PackedVector2Array = moves[1]
	for k in idx.size():
		out[w.actors.ids[idx[k]]] = by[k]
	return out
