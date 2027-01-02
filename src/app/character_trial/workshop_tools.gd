extends RefCounted
## Sim-only. All active tool and hazard data lives on the rig, including
## contacted actor IDs, so a save during a throw resumes the same throw.
const Parts := preload("workshop.gd")
const F := Parts.Form
const BOMB_CD := 14 * SimTick.TICKS_PER_SECOND
const CRANE_CD := 5 * SimTick.TICKS_PER_SECOND
const FUSE := 78
const LIFT := 65
const ZIP := 15
const BLAST := 4.25
const SLAM := 2.45
const SPEED := 0.175


static func window(m, tick: int) -> float:
	var t: Dictionary = m.tool
	if t.is_empty() or t.kind == &"zip":
		return 0.0
	return clampf(1.0 - float(tick - t.start) / t.duration, 0.0, 1.0)


static func step(w, m) -> void:
	m.tool_cd = maxi(0, m.tool_cd - 1)
	_hazards(w, m)
	var pressed: bool = (w.order.pressed & InputFrame.INTERACT) != 0
	if not m.tool.is_empty():
		var t: Dictionary = m.tool
		var elapsed: int = w.tick - t.start
		match t.kind:
			&"bomb":
				_roll(w, m, t, elapsed)
				if pressed or elapsed >= FUSE:
					_explode(w, m, t)
			&"lift":
				_carry(w, t, elapsed, pressed)
			&"zip":
				_reel(w, t, elapsed)
		return
	if not pressed or m.tool_cd > 0:
		return
	if m.crane:
		if not _hook(w, m):
			w.say("crane_miss")
			return
	else:
		var p: Vector2 = w.player_pos()
		# Commit the throw to the last movement facing, even when strafing.
		# Keep the requested roll distance and solve cover along the actual throw.
		var facing := PlayerBuild.melee_angle(w)
		m.tool = {
			"kind": &"bomb",
			"start": w.tick,
			"duration": FUSE,
			"pos": p,
			"facing": facing,
			"end": w.destination(10.0, facing),
			"turn": 0.0,
			"loads": 0,
			"form": -1,
			"hit": {},
			"trail": 0,
			"next_mine": 0,
			"root": w.take_root()
		}
		w.flash(p, 0.62, &"launch")
	w.cast_tick = w.tick
	m.tool_total = Stats.cooldown(w, CRANE_CD if m.crane else BOMB_CD)
	m.tool_cd = m.tool_total


static func _roll(w, m, t: Dictionary, age: int) -> void:
	var p: Vector2 = t.pos
	if t.form == F.ROVER:
		var prey: int = m._prey(w, p, 6.5)
		if prey >= 0:
			t.end = w.actors.pos(prey)
	var speed := SPEED * (1.45 if t.form == F.ROVER else 1.0)
	t.pos = w.clip_path(p, p.move_toward(t.end, speed), 0.22)
	t.turn += p.distance_to(t.pos) / 0.32
	for unit in m.devices:
		var at: Vector2 = unit.pos
		if m.form == F.SAW:
			at = Geometry2D.get_closest_point_to_segment(t.pos, unit.pos, unit.end)
		if unit.bomb_id == t.root or at.distance_to(t.pos) > 0.93 or not w.sees(at, t.pos):
			continue
		unit.bomb_id = t.root
		t.loads = mini(3, t.loads + 1)
		t.form = m.form
		w.flash(at, 0.72, &"charge")
		w.flash(at, 0.08, &"drive", t.pos)
	match t.form:
		Parts.BASE:
			if age % 10 == 0:
				var prey: int = m._prey(w, t.pos, 6.0)
				if prey >= 0:
					w.flash(t.pos, 0.08, &"rivet", w.actors.pos(prey))
					w.strike(prey, 10, t.pos, t.root, -1, true)
		F.SAW, F.PRESS:
			var crush: bool = t.form == F.PRESS
			for i in Parts._targets(w, t.pos, Stats.area(w, 1.3 if crush else 0.89)):
				var id: int = w.actors.ids[i]
				if w.tick < t.hit.get(id, 0):
					continue
				t.hit[id] = w.tick + (FUSE if crush else 10)
				w.strike(i, 30 if crush else 11, t.pos, t.root, -1, true)
				if crush and not BossAi.is_boss_kind(w.actors.kinds[i]):
					w.actors.frozen_t[i] = maxi(w.actors.frozen_t[i], 26)
		F.PRISM:
			if age % 8 == 0:
				for side in [-1, 1]:
					var tip: Vector2 = w.clip_path(
						t.pos, t.pos + Vector2.from_angle(age * 0.09) * 3.8 * side, 0.07
					)
					w.flash(t.pos, 0.12, &"arc", tip)
					for i in Parts._targets(w, t.pos, Stats.area(w, 0.32), tip):
						w.strike(i, 9, t.pos, t.root, -1, true)
		F.MINE:
			if t.trail < 3 and age >= t.next_mine and p.distance_to(t.pos) > 0.01:
				t.trail += 1
				t.next_mine = age + 9
				m.hazards.append({"pos": p, "due": w.tick + 180, "mine": true, "root": t.root})


static func _explode(w, m, t: Dictionary) -> void:
	var r := Stats.area(w, BLAST + 0.3 * t.loads)
	w.burst(t.pos, r, 92 + t.loads * 12, &"detonate", true, -1, t.root)
	# One pulse, with the same cover rules as the blast. Never erase friendly shots.
	var shots: ProjectileStore = w.projectiles
	var gone := PackedInt32Array()
	for i in shots.size():
		if shots.team[i] != ActorStore.TEAM_ENEMY:
			continue
		var p := Vector2(shots.pos_x[i], shots.pos_y[i])
		if p.distance_to(t.pos) <= r + shots.radius[i] and w.sees(t.pos, p):
			gone.append(i)
	if not gone.is_empty():
		shots.remove_sorted(gone)
	if t.form == F.MORTAR:
		for i in 5:
			var point: Vector2 = w.clip_path(
				t.pos, t.pos + Vector2.from_angle(TAU * i / 5) * 2.8, 0.12
			)
			m.hazards.append(
				{"pos": point, "due": w.tick + 17 + 2 * i, "mine": false, "root": t.root}
			)
	m.tool = {}
	w.cast_tick = w.tick


static func _hazards(w, m) -> void:
	for i in range(m.hazards.size() - 1, -1, -1):
		var h: Dictionary = m.hazards[i]
		if h.due > w.tick and (not h.mine or m._prey(w, h.pos, 1.15) < 0):
			continue
		w.burst(h.pos, Stats.area(w, 1.68), 24, &"scrap", true, -1, h.root)
		m.hazards.remove_at(i)


## Grab the front of a pack, or pull the hero toward a boss or solid wall.
## Empty shots don't consume the cooldown.
static func _hook(w, m) -> bool:
	var start: Vector2 = w.player_pos()
	var dir := Kin.dir(w.aim_angle)
	var to: Vector2 = w.clip_path(start, start + dir * 9.0, 0.1)
	var a: ActorStore = w.actors
	var picked := -1
	var best := start.distance_to(to)
	for i in Parts._targets(w, start, 0.54, to):
		var delta := a.pos(i) - start
		var along := delta.dot(dir)
		if along >= 0 and along <= best and w.sees(start, a.pos(i)):
			picked = i
			best = along
	if picked < 0 or BossAi.is_boss_kind(a.kinds[picked]):
		if picked < 0 and best > 8.98:
			return false
		var hook := a.pos(picked) if picked >= 0 else to
		var gap := a.radius[0] + (a.radius[picked] if picked >= 0 else 0.0) + 0.24
		var dest: Vector2 = w.clip_path(start, hook.move_toward(start, gap), a.radius[0])
		if start.distance_to(dest) < 0.5:
			return false
		m.tool = {"kind": &"zip", "start": w.tick, "duration": ZIP, "pos": hook, "end": dest}
		a.invuln[0] = maxi(a.invuln[0], ZIP)
	else:
		var center := a.pos(picked)
		var cargo := {}
		for i in Parts._targets(w, center, Stats.area(w, 1.72)):
			if BossAi.is_boss_kind(a.kinds[i]) or not w.sees(start, a.pos(i)):
				continue
			cargo[a.ids[i]] = (a.pos(i) - center) * 0.45
			if cargo.size() == 5:
				break
		m.tool = {"kind": &"lift", "start": w.tick, "duration": LIFT, "pos": center, "cargo": cargo}
		_carry(w, m.tool, 0, false)
	w.flash(start, 0.08, &"hook", m.tool.pos)
	return true


static func _carry(w, t: Dictionary, age: int, release: bool) -> void:
	var a: ActorStore = w.actors
	var goal: Vector2 = w.destination(7.5)
	var at: Vector2 = t.pos
	t.pos = w.clip_path(at, at.move_toward(goal, 0.38), 0.42)
	for id in t.cargo:
		var i := a.index_of(id)
		if i <= 0 or a.dead[i]:
			continue
		var pos := a.pos(i)
		a.set_pos(i, w.clip_path(pos, pos.move_toward(t.pos + t.cargo[id], 0.45), a.radius[i]))
		a.frozen_t[i] = maxi(a.frozen_t[i], 3)
	if release or age >= LIFT:
		w.burst(t.pos, Stats.area(w, SLAM), 42, &"slam", true, -1, w.take_root())
		w.machine.tool = {}
		w.cast_tick = w.tick


static func _reel(w, t: Dictionary, age: int) -> void:
	var p: Vector2 = w.player_pos()
	w.vel = Vector2.ZERO
	w.dash_ticks_left = 0
	var next := p.lerp(t.end, 1.0 / maxi(1, ZIP - age + 1))
	w.actors.set_pos(0, w.clip_path(p, next, w.actors.radius[0]))
	if age >= ZIP:
		w.machine.tool = {}
		w.flash(w.player_pos(), 1.04, &"charge")
