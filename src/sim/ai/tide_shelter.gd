class_name TideShelter
extends RefCounted
## The Tidecaller's spectral breakwaters. They shelter the downstream side without becoming
## collision walls. A hero can always walk through one to follow the reversal. TIDE owns its
## attack's saved step (number of posts) and four pairs of locked points (post, pocket).

const COUNT := 4
const RADIUS := 1.5
const OFFSET := 1.55
const WARN := 72
const COST := 100
const EFFECT := &"tide_surge"
const ANGLES := [1024, 1280, 768, 1536, 512, 1792, 256, 2048, 0]


## Clear leftover ring and crossing waves before the bell. The normal dance already prevents
## new ones until its post-surge recovery. Shots belonging to other enemies or the hero remain.
static func begin(w: World, i: int, b: int, atk: BossAttackTable) -> void:
	var id := w.actors.ids[i]
	var ps := w.projectiles
	var gone := PackedInt32Array()
	for k in ps.size():
		if ps.owner[k] == id and ps.team[k] == ActorStore.TEAM_ENEMY:
			gone.append(k)
	if not gone.is_empty():
		ps.remove_sorted(gone)
	for k in range(w.bosses.wv_boss.size() - 1, -1, -1):
		if w.bosses.wv_boss[k] == id:
			w.bosses.remove_wave(k)
	_place(w, i, b, false, atk.windup_ticks)


## Try to keep the same posts as the current reverses. If a slow hero couldn't walk to
## the new side, bring the nearest pair back within reach before the second warning starts.
static func reverse(w: World, i: int, b: int) -> void:
	var room := BossDance.room_of(w, i)
	var reach := _walk(w, WARN)
	var close := false
	for k in w.bosses.step[b]:
		var post := w.bosses.pt(b, k)
		var safe := _safe(w.actors.pos(i), post, true)
		if not _fits(w, i, room, safe, post):
			_place(w, i, b, true, WARN)
			return
		if _can_reach(w, i, safe, reach):
			close = true
		w.bosses.set_pt(b, COUNT + k, safe)
	if not close:
		_place(w, i, b, true, WARN)


## Reserve nearly half the warning for recognizing the cue, acceleration and braking.
static func _walk(w: World, ticks: int) -> float:
	return BossTide.run_speed(w) * ticks * 0.55


static func _can_reach(w: World, i: int, safe: Vector2, walk: float) -> bool:
	var hero := w.player_pos()
	var delta := safe - hero
	var distance := Kin.length(delta)
	if distance < RADIUS:
		return true
	if distance > RADIUS + walk:
		return false
	var boss := w.actors.pos(i)
	var f := clampf((boss - hero).dot(delta) / maxf(0.0001, delta.length_squared()), 0.0, 1.0)
	var body := w.actors.radius[i] + w.player.radius_m
	return f <= 0.0 or Kin.length(hero + delta * f - boss) >= body


static func _fits(w: World, i: int, room: Rect2, safe: Vector2, post: Vector2) -> bool:
	var boss := w.actors.pos(i)
	var body := w.actors.radius[i]
	return (
		room.grow(-w.player.radius_m).has_point(safe)
		and room.grow(-0.54).has_point(post)
		and Kin.length(safe - boss) >= body + w.player.radius_m
		and Kin.length(post - boss) >= body + 0.52
	)


static func _unit(d: Vector2) -> Vector2:
	return d / maxf(Kin.length(d), 0.0001)


static func _safe(boss: Vector2, post: Vector2, push: bool) -> Vector2:
	return post + _unit(post - boss) * (OFFSET if push else -OFFSET)


static func _add(w: World, b: int, post: Vector2, safe: Vector2) -> bool:
	var n := w.bosses.step[b]
	for k in n:
		if (
			Kin.length(w.bosses.pt(b, k) - post) < RADIUS * 2.2
			or Kin.length(w.bosses.pt(b, COUNT + k) - safe) < RADIUS * 2.0
		):
			return false
	w.bosses.set_pt(b, n, post)
	w.bosses.set_pt(b, COUNT + n, safe)
	w.bosses.step[b] = n + 1
	return true


## A hero trapped between the boss and an arena corner can be too close to fit a
## full radial breakwater. Let the water curl around a post beside the wall there.
## Test shorter walks first and bend the stream only as much as the wall requires.
static func _corner(w: World, i: int, b: int, room: Rect2, push: bool, walk: float) -> void:
	var hero := w.player_pos()
	var boss := w.actors.pos(i)
	var angle := Kin.angle_of(hero - boss)
	for bend: int in [0, 256, -256, 512, -512, 768, -768, 1024, -1024, 1280, -1280, 1536, -1536]:
		for distance: float in [minf(walk * 0.9 + RADIUS, 2.15), 1.3, 0.75, 0.0]:
			for offset in range(0, 4096, 256):
				var safe := hero + Kin.dir(angle + offset) * distance
				var incoming := Kin.angle_of(safe - boss) + bend
				var post := safe + Kin.dir(incoming) * (-OFFSET if push else OFFSET)
				if not _fits(w, i, room, safe, post) or not _can_reach(w, i, safe, walk):
					continue
				_add(w, b, post, safe)
				return
	# Rarely the boss itself seals the corner, with less than a player's width
	# left beside it. Put the pillar just beyond the body and extend the wake
	# down the same wall to the hero, without requiring movement through the boss.
	var edge := room.grow(-0.56)
	for turn in range(0, 4096, 256):
		var post := (hero + Kin.dir(turn) * 3.75).clamp(edge.position, edge.end)
		if Kin.length(post - hero) < OFFSET or not _fits(w, i, room, hero, post):
			continue
		_add(w, b, post, hero)
		return


## Two choices beside the player, two more near the boss. The near pair is chosen in
## walking space first, even at a corner or with a slow pool underneath the player.
static func _place(w: World, i: int, b: int, push: bool, ticks: int) -> void:
	var hero := w.player_pos()
	var boss := w.actors.pos(i)
	var room := BossDance.room_of(w, i)
	var angle := Kin.angle_of(hero - boss)
	var walk := _walk(w, ticks)
	var reach := RADIUS + minf(1.7, walk * 0.9)
	w.bosses.step[b] = 0
	for side in [1, -1]:
		for offset: int in ANGLES:
			var safe := hero + Kin.dir(angle + offset * side) * reach
			var post := safe + _unit(safe - boss) * (-OFFSET if push else OFFSET)
			if not _fits(w, i, room, safe, post) or not _can_reach(w, i, safe, walk):
				continue
			if _add(w, b, post, safe):
				break
	if w.bosses.step[b] == 0:
		_corner(w, i, b, room, push, walk)
	# If no shelter can be reached (e.g. a custom arena), never charge for a failed solve.
	if w.bosses.step[b] == 0:
		return
	for offset in [1024, -1024, 1536, -1536, 512, -512, 2048]:
		var post := boss + Kin.dir(angle + offset) * 5.0
		var safe := _safe(boss, post, push)
		if _fits(w, i, room, safe, post):
			_add(w, b, post, safe)
		if w.bosses.step[b] == COUNT:
			break


static func sheltered(w: World, b: int) -> bool:
	for k in w.bosses.step[b]:
		var safe := w.bosses.pt(b, COUNT + k)
		if w.player_pos().distance_squared_to(safe) <= RADIUS * RADIUS:
			return true
	return false


## One avoidable hit when the marked tide breaks. A dash also works. No damage without a
## displayed shelter, including a save from before the pillars were added.
static func strike(w: World, i: int, b: int) -> void:
	if w.bosses.step[b] == 0 or w.is_dashing() or sheltered(w, b):
		return
	# The throw is the hit reaction. Keep its continuous half-second motion and the
	# beat clock intact, retaining any hit stop another effect already queued.
	var prior_freeze := w.freeze_ticks
	SafeArea.hurt(w, i, COST, SafeArea.Mode.ONCE, w.bosses.attack[b], EFFECT)
	w.freeze_ticks = prior_freeze


static func read(w: World, i: int, atk: BossAttackTable, tide: Dictionary) -> Dictionary:
	var b := BossAi.entry_of(w, i)
	var st := w.actors.state_t[i]
	var windup: bool = tide["windup"]
	var outward := not windup and st >= atk.tide_pull_ticks - WARN
	var left := atk.windup_ticks - st if windup else atk.tide_pull_ticks - st
	var warning := windup or (outward and left > 0)
	var slots: Array[Dictionary] = []
	for k in w.bosses.step[b]:
		var post := w.bosses.pt(b, k)
		var safe := w.bosses.pt(b, COUNT + k)
		var inside := w.player_pos().distance_squared_to(safe) <= RADIUS * RADIUS
		slots.append({"post": post, "centre": safe, "inside": inside, "radius": RADIUS})
	tide["shelters"] = slots
	tide["outward"] = outward
	tide["warning"] = left if warning else 0
	tide["span"] = atk.windup_ticks if windup else WARN
	if warning:
		tide["speed"] = 0.0
	return tide
