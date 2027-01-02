class_name NativeShots
extends RefCounted
## The projectile phase (World._projectile_hits) with its sweep run by the native side (World.native;
## native/src/zd_shots.cpp): each projectile's segment this tick against the walls and the bodies of the other team,
## the earliest contact first, a tie going to the wall and then to the lower body; Void and Wave shots meet walls
## only; Big Shot's lance crosses the walls and ends where it would leave its room; a Mine disc holding is not swept.
## Three passes:
## 1. the steering, in GDScript (ProjectileMoves.steer for every projectile when any has a behaviour, then a Gravity
##    Node's bend), before the sweep instead of interleaved with the hits;
## 2. one native call: projectiles that meet nothing are advanced there (pos_x, pos_y and life come back as new
##    arrays), and the rest come back as a list of events, at most one a projectile, in ascending projectile order;
## 3. the events in that order, in GDScript: a Mine's pulse (GlaiveMods.hold), the end of range, or the contact run
##    through ProjectileContacts (the hit rules: damage, procs, pierce, bounce, the end hooks). A contact whose body
##    died earlier in this phase is swept again (sweep_one), so a dead body is never hit. Then a wall-crossing lance
##    whose centre left its room ends at the room's edge (the walls carry no kind, so the room's interior bounds it).
## The bodies are swept where they stood when the phase began, so a body pushed by an earlier hit of the same tick is
## met at its old place. A boss's shot fields (BossShotFields) cut a hero's shot's velocity for the sweep only: after
## the steering, back after the contacts. Deterministic: the native side keeps nothing between calls.

## The events sweep_shots lists (ShotsScratch::HOLD, CONTACT, END).
const HOLD := 0
const CONTACT := 1
const END := 2
## Sweep flags (ShotsScratch::MODE_*). Lance adds a body margin independently of wall crossing.
const MODE_PLAIN := 0
const MODE_WALLS_ONLY := 1
const MODE_CROSS_WALLS := 2
const MODE_LANCE := 4
const LANCE_MARGIN_M := 0.04  # ShotsScratch::sweep, against bodies only.


static func sweep(w: World) -> void:
	var pp := w.phase_probe
	var p := w.projectiles
	var n := p.size()
	if n == 0:
		return
	if pp != null:
		pp.begin(&"proj.steer")
	var pull := StarfallKinds.nodes(w) if not w.enemy_tables.is_empty() else PackedFloat32Array()
	if p.moves or not pull.is_empty():
		w.seek_memo.clear()
		w.seek_memo_on = true  # The darts of one rank share their target while the shots steer
		var turned := _turn_direct(w)
		for i in n:
			var held := false
			if not w.wand_lanes.is_empty() and w.wand_lanes.has(p.ids[i]):
				held = KeeperFlight.steer(w, i, w.wand_lanes[p.ids[i]])
			else:
				held = (turned.is_empty() or turned[i] < 0) and ProjectileMoves.steer(w, i)
			if not pull.is_empty() and not held:  # A Gravity Node bends it (after its form's steering)
				StarfallKinds.bend_projectile(w, i, pull)
		w.seek_memo_on = false
		w.seek_memo.clear()
	if w.boss_fight.abyss != null and w.boss_fight.abyss.absorbing():
		AbyssGuard.bend(w)
	var skip := PackedByteArray()
	if not w.mx.gm_kind.is_empty():
		skip.resize(n)
		for i in n:
			skip[i] = 1 if GlaiveMods.held(w, i) else 0
	if not w.wand_lanes.is_empty():
		skip.resize(n)
		for i in n:
			var meta: Dictionary = w.wand_lanes.get(p.ids[i], {})
			if not meta.is_empty() and meta.returning and not meta.disc:
				skip[i] = 1
	var crawl := BossShotFields.slow(w, skip)  # A boss's fields slow the hero's shots inside them
	var rooms := {}
	var modes := _modes(w, rooms)
	if pp != null:
		pp.end(&"proj.steer")
		pp.begin(&"proj.sweep")
	NativeWorld.sync_walls(w)
	var count: int = w.native.sweep_shots(p, w.actors, skip, modes)
	if pp != null:
		pp.end(&"proj.sweep")
	if count < 0:
		push_error("NativeShots: the native sweep refused the projectile columns")
		BossShotFields.restore(w, crawl)
		return
	var ev: PackedInt32Array = w.native.shot_events()
	var et: PackedFloat32Array = w.native.shot_t()
	var dead := PackedInt32Array()
	for e in count:
		var code := ev[e * 4]
		var i := ev[e * 4 + 1]
		if code == HOLD:
			var meta: Dictionary = w.wand_lanes.get(p.ids[i], {})
			if not meta.is_empty() and meta.returning and not meta.disc:
				if KeeperFlight.retrace(w, i, meta):
					dead.append(i)
			else:
				GlaiveMods.hold(w, i)
			continue
		var at := Vector2(p.pos_x[i], p.pos_y[i])
		if code == END:
			if rooms.has(i):  # Out of range past its room's edge: it ends at the edge
				continue
			if KeeperFlight.turn(w, i, at):
				continue
			ProjectileContacts.range_end(w, i, at)
			dead.append(i)
			continue
		var actor := ev[e * 4 + 2]
		var wall := ev[e * 4 + 3]
		var t := et[e]
		if actor >= 0 and w.actors.dead[actor] == 1:  # Killed by an earlier hit this phase
			var again: PackedFloat32Array = w.native.sweep_one(
				p, w.actors, i, modes[i] if not modes.is_empty() else MODE_PLAIN
			)
			t = again[0]
			actor = int(again[1])
			wall = int(again[2])
		if ProjectileContacts.apply(w, i, at, Vector2(p.vel_x[i], p.vel_y[i]), t, actor, wall):
			dead.append(i)
	if not rooms.is_empty():
		dead = _end_at_room_edge(w, rooms, dead)
	BossShotFields.restore(w, crawl)  # Before the dead leave: the indices are still the sweep's
	if pp != null:
		pp.begin(&"proj.remove")
	p.remove_sorted(dead)
	if pp != null:
		pp.end(&"proj.remove")


## Resolve the common homing rows once per volley specification. Special
## movement, personal hit lists and Split children keep their own selectors.
## Steering reads positions, never another projectile's new velocity.
static func _turn_direct(w: World) -> PackedInt32Array:
	var p := w.projectiles
	var targets := PackedInt32Array()
	var n := p.size()
	if (
		n < 4
		or not w.wand_lanes.is_empty()
		or w.native == null
		or not p.moves
		or not w.native_dart_search
		or not w.native.has_method(&"turn_darts")
		or not w.mx.vm_kind.is_empty()
		or not w.mx.lm_kind.is_empty()
		or not w.mx.gm_kind.is_empty()
		or not w.mx.sk_hit_row.is_empty()
		or p.ret.size() != n
		or p.spiral.size() != n
		or p.mine_t.size() != n
	):
		return targets
	var volleys := {}
	for i in n:
		if (
			p.home[i] <= 0
			or p.team[i] != ActorStore.TEAM_PLAYER
			or p.ret[i] != 0
			or p.orbit_n[i] != 0
			or p.spiral[i] != 0
			or p.mine_t[i] != 0
		):
			continue
		var key := p.spec_key[i]
		if key == "":
			continue
		if not volleys.has(key):
			var spec := Attacks.projectile_spec(w, i)
			var m := SeekerMods.mask(spec)
			volleys[key] = (
				SeekerMods.count(w, spec, m)
				if (
					Seekers.is_seekers(spec)
					and not (m & (SeekerMods.MINE | SeekerMods.ORBIT | SeekerMods.HALO))
				)
				else 0
			)
		var count: int = volleys[key]
		if count <= 0:
			continue
		var row := SeekerMods.row_of(w.mx, p.ids[i])
		if row >= 0 and w.mx.sk_kind[row] & SeekerMods.F_CHILD:
			continue
		var rank := p.ids[i] % count
		if not w.seek_memo.has(rank):
			Seekers._ranked(w, count - 1, true)
		var target: int = w.seek_memo[rank]
		if target >= 0:
			if targets.is_empty():
				targets.resize(n)
				targets.fill(-1)
			targets[i] = target
	if not targets.is_empty() and not w.native.turn_darts(p, w.actors, targets):
		targets.clear()
	return targets


## Both regular and Heat pierces must clear the circle the native sweep entered.
## Leave only 5 mm beyond Lance's margin to limit the extra distance travelled per hit.
static func pierce_clearance(w: World, i: int, usual: float) -> float:
	var keys := w.projectiles.spec_key
	if i < keys.size() and keys[i] != "" and Lance.is_lance(Attacks.projectile_spec(w, i)):
		return LANCE_MARGIN_M + 0.005
	return usual


## One mode byte a projectile, or empty when every shot is a plain one: MODE_WALLS_ONLY a Void or Wave shot (it
## passes through bodies; only walls end it), MODE_CROSS_WALLS a Big Shot lance in a known room (`rooms` gets its
## row -> [the room's Rect2, its place before the sweep]). A lance in no room (a doorway, a floorless world) meets
## walls as any shot. The spec part of the answer is asked once a spec.
static func _modes(w: World, rooms: Dictionary) -> PackedByteArray:
	var p := w.projectiles
	var out := PackedByteArray()
	var seen := {}
	for i in p.size():
		if p.team[i] != ActorStore.TEAM_PLAYER or i >= p.spec_key.size() or p.spec_key[i] == "":
			continue
		var key := p.spec_key[i]
		var mode: Variant = seen.get(key)
		if mode == null:
			mode = MODE_PLAIN
			if VoidShots.is_void_projectile(w, i) or WaveShots.is_wave_projectile(w, i):
				mode = MODE_WALLS_ONLY
			else:
				var spec := Attacks.projectile_spec(w, i)
				if Lance.is_lance(spec):
					mode = MODE_LANCE
					if LanceMods.crosses_walls(spec):
						mode |= MODE_CROSS_WALLS
			seen[key] = mode
		if mode & MODE_CROSS_WALLS and w.wand_lanes.get(p.ids[i], {}).get("returning", false):
			continue
		if mode == MODE_PLAIN:
			continue
		if mode & MODE_CROSS_WALLS:
			var at := Vector2(p.pos_x[i], p.pos_y[i])
			var room := LanceMods.bounds_at(w, at)
			if room.has_area():
				rooms[i] = [room, at]
			else:
				mode &= ~MODE_CROSS_WALLS
		if out.is_empty():
			out.resize(p.size())
			out.fill(MODE_PLAIN)
		out[i] = mode
	return out


## Ends each wall-crossing lance of `rooms` still alive (not in `dead`) whose centre left its room this tick, at the
## point where it touched the room's edge; returns `dead` with them, ascending.
static func _end_at_room_edge(
	w: World, rooms: Dictionary, dead: PackedInt32Array
) -> PackedInt32Array:
	var p := w.projectiles
	var ended := false
	var keys := rooms.keys()
	keys.sort()
	for i: int in keys:
		if dead.has(i):
			continue
		var room: Rect2 = rooms[i][0]
		var a: Vector2 = rooms[i][1]
		var b := Vector2(p.pos_x[i], p.pos_y[i])
		var at := LanceMods.clip_to(room, a, b, p.radius[i])
		if at == b and p.life[i] > 0:
			continue
		p.pos_x[i] = at.x
		p.pos_y[i] = at.y
		if KeeperFlight.turn(w, i, at):
			continue
		ProjectileContacts.range_end(w, i, at)
		dead.append(i)
		ended = true
	if ended:
		dead.sort()
	return dead
