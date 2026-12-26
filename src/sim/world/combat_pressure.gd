class_name CombatPressure
extends RefCounted
## A small supplement to hits, close kills and proximity during Build-up.
## All supplements share one allowance per rise. A crowd cannot farm a Quiet on its own
## from secondary signals, and changing equipment or rooms never refills the allowance.

const SAMPLE_TICKS := 6
const SAMPLE_SHOTS := 32
const LOOK_AHEAD := 24  # Two fifths of a second
const NEAR_MISS_M := 0.45
const FAR_KILL_M := 16.0
const VOLLEY_TICKS := 30
const EVADE_TICKS := 45
const FAR_TICKS := 30
const VOLLEY_GAIN := 4000
const EVADE_GAIN := 10000
const FAR_GAIN := 2000


## One pass replaces the separate proximity, local recovery and global slow-kill scans.
## Return (nearby, total alive) by value. Nothing retained points at the actor store.
static func advance(w: World, t: IntensityTable, s: IntensityState, hit: bool) -> Vector2i:
	var a := w.actors
	var p := w.player_pos()
	var x := a.pos_x
	var y := a.pos_y
	var dead := a.dead
	var kinds := a.kinds
	var r2 := t.pull_back_radius_m * t.pull_back_radius_m
	var close2 := t.close_radius_m * t.close_radius_m
	var nearby := 0
	var alive := 0
	var close := 0
	# A hit, a dash save or direct contact already represents this moment. Sample
	# approaching attacks only to fill in danger the direct readings missed.
	var saved := s.evade_ready == w.tick + EVADE_TICKS
	var sample := (
		not hit
		and not saved
		and s.mode == IntensityState.Mode.BUILD_UP
		and s.secondary_gain < t.secondary_limit
		and w.tick % SAMPLE_TICKS == 0
		and w.tick >= s.volley_ready
	)
	var attacker := -1
	for i in range(1, a.size()):
		if dead[i] != 0 or not EnemyAi.is_enemy_kind(kinds[i]):
			continue
		alive += 1
		var d := Vector2(x[i], y[i]) - p
		var d2 := float(d.x) * d.x + float(d.y) * d.y
		if d2 <= close2:
			close += 1
		if d2 > r2:
			continue
		nearby += 1
		if sample and close == 0 and attacker < 0 and _committed(w, i, d):
			attacker = i

	if close > 0:
		s.level += t.close_gain_per_tick
	if close > 1 and s.mode == IntensityState.Mode.BUILD_UP:
		# Each successive body adds less. Cap the extra rate at one sixth of the original.
		var divisor := 12 if close == 2 else (8 if close == 3 else 6)
		_add(s, t, t.close_gain_per_tick / divisor)
	if sample and close == 0 and ((attacker >= 0 and w.sees(a.pos(attacker), p)) or incoming(w)):
		_add(s, t, VOLLEY_GAIN)
		s.volley_ready = w.tick + VOLLEY_TICKS
	# A near miss restarting two seconds of calm would protect up to 120 points from
	# decay, far beyond the shared allowance. Only real contact delays the original drain.
	if hit or close > 0:
		s.calm = 0
	else:
		s.calm += 1
		if s.calm >= t.calm_ticks:
			s.level -= t.drain_per_tick
	return Vector2i(nearby, alive)


## A short, forward-facing windup or live attack. Skip inactive, frozen and support actions.
## Check one line of sight after the scan instead of constructing a telegraph per enemy.
static func _committed(w: World, i: int, from_hero: Vector2) -> bool:
	var a := w.actors
	if a.state[i] == EnemyAi.State.WINDUP:
		if a.windup[i] - a.state_t[i] > LOOK_AHEAD:
			return false
	elif a.state[i] != EnemyAi.State.ACTIVE:
		return false
	if a.frozen_t[i] > 0 or a.kinds[i] == ActorStore.Kind.MENDER:
		return false
	if not w.spell_hold_id.is_empty() and Spells.held_still(w, i):
		return false
	var forward := -from_hero.dot(Kin.dir(a.lock_a[i]))
	return forward > 0.0 and forward * forward * 2.0 >= from_hero.length_squared()


## Sample a rotating slice of the existing columns. The closest point on the remaining
## short flight must cross the player's margin. Only a plausible path gets a wall query.
static func incoming(w: World) -> bool:
	var shots := w.projectiles
	var n := shots.size()
	if n == 0:
		return false
	var p := w.player_pos()
	var start := (w.tick / SAMPLE_TICKS * SAMPLE_SHOTS) % n
	for k in mini(n, SAMPLE_SHOTS):
		var i := (start + k) % n
		if shots.team[i] != ActorStore.TEAM_ENEMY or shots.damage[i] <= 0 or shots.life[i] <= 0:
			continue
		var v := Vector2(shots.vel_x[i], shots.vel_y[i])
		var pos := Vector2(shots.pos_x[i], shots.pos_y[i])
		var delta := p - pos
		var approach := delta.dot(v)
		if approach <= 0.0:
			continue
		var ticks := minf(approach / v.length_squared(), mini(shots.life[i], LOOK_AHEAD))
		var margin := w.actors.radius[0] + shots.radius[i] + NEAR_MISS_M
		if (delta - v * ticks).length_squared() <= margin * margin:
			return w.wall_entry(pos, pos + v * ticks, shots.radius[i]) < 0.0
	return false


## A positive hostile hit that was actually avoided by dash immunity.
static func on_evade(w: World) -> void:
	var s := w.intensity
	if w.tick < s.evade_ready or s.seen_tick < 0 or s.seen_tick != w.tick - 1:
		return
	var t := Intensity.table(w)
	if t == null or s.mode != IntensityState.Mode.BUILD_UP or s.secondary_gain >= t.secondary_limit:
		return
	_add(s, t, EVADE_GAIN)
	s.evade_ready = w.tick + EVADE_TICKS


## A ranged kill needs recent contact. It can never extend that contact on its own.
static func on_far_kill(w: World, t: IntensityTable, distance: float) -> void:
	var s := w.intensity
	if s.mode != IntensityState.Mode.BUILD_UP or s.seen_tick < 0 or w.tick < s.far_ready:
		return
	if distance > FAR_KILL_M or s.secondary_gain >= t.secondary_limit:
		return
	if s.calm > 0 and w.tick >= s.volley_ready and w.tick >= s.evade_ready:
		return
	_add(s, t, FAR_GAIN)
	s.far_ready = w.tick + FAR_TICKS


static func _add(s: IntensityState, t: IntensityTable, amount: int) -> void:
	var gain := clampi(amount, 0, maxi(0, t.secondary_limit - s.secondary_gain))
	s.secondary_gain += gain
	s.level = mini(s.level + gain, IntensityTable.TOP)
