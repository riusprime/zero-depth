extends GutTest
## A deliberate dash opens a sealed room. Weapons still break containers and light fuses.


func _wall_up(w: World) -> bool:
	var o := w.floor_layout.crack_wall
	for x in w.walls:
		if x.center == o.center and x.half == o.half and x.angle == o.angle:
			return true
	return false


func test_one_dash_opens_the_room_once_with_its_reward() -> void:
	var w := CrackLab.world(&"blade")
	assert_not_null(w, "a floor with a cracked wall")
	if w == null:
		return
	var reader := WorldReader.new(w)
	var f := w.floor_layout
	var b := w.breakables
	w.step(InputFrame.new())
	assert_true(_wall_up(w), "the wall stands from the first tick")
	assert_true(reader.hidden_rooms().has(f.crack_room), "the room behind it unseen")
	var i := w.rewards.index_of(b.crack_reward_id)
	assert_gte(i, 0, "a reward behind it")
	assert_eq(f.room_of(w.rewards.pos(i)), f.crack_room)
	assert_true(reader.reward_hidden(i), "unseen")
	for q in w.spawn_points:
		assert_ne(f.room_of(q), f.crack_room, "no enemy spawns inside")
	CrackLab.dash(w)
	assert_eq(b.crack_broken, 1, "one dash")
	assert_false(_wall_up(w), "the wall is gone")
	assert_false(reader.hidden_rooms().has(f.crack_room), "the room is seen")
	assert_false(reader.reward_hidden(i))
	var broke := b.crack_break_tick
	var reward := b.crack_reward_id
	var count := w.rewards.size()
	w.dash_cooldown_left = 0
	CrackLab.dash(w)
	assert_eq(b.crack_hp, 0)
	assert_eq(b.crack_break_tick, broke)
	assert_eq(b.crack_reward_id, reward)
	assert_eq(w.rewards.size(), count)


func test_weapons_and_the_unchanged_secondary_blast_cannot_open_rooms() -> void:
	for loadout: StringName in [&"blade", &"gun", &"gun_ring"]:
		var w := CrackLab.world(&"blade" if loadout == &"blade" else &"gun")
		if loadout == &"gun_ring":
			assert_true(w.add_item(AttackScenario.item_index(w.item_tables, loadout)))
			assert_eq(Modifiers.bolt(w).form, AttackSpec.Form.RING)
			assert_eq(Modifiers.skill(w).form, AttackSpec.Form.BEAM)
		w.step(InputFrame.new())
		for k in 3:
			CrackLab.skill(w, 1.2 + k * 0.6)
		assert_eq(w.breakables.crack_hp, 1, str(loadout))
		assert_eq(w.breakables.crack_hit_tick, -1)
		assert_true(_wall_up(w))
		CrackLab.dash(w)
		assert_false(_wall_up(w), str(loadout))


func test_swept_dash_ignores_sides_and_jambs_and_cannot_pass_through_cover() -> void:
	var w := CrackLab.world(&"gun")
	w.step(InputFrame.new())
	var f := w.floor_layout
	var at := CrackLab.before_wall(w, w.player.radius_m)
	var inward := Kin.dir(CrackLab.toward_wall(w))
	var edge := Vector2(-inward.y, inward.x)
	assert_false(Breakables.on_dash(w, at, at - inward))
	assert_false(Breakables.on_dash(w, at, at + edge))
	assert_false(Breakables.on_dash(w, at, at + edge * 2.0 + inward * 0.2))
	var side := at + edge * (f.door_widths[f.crack_door] * 0.5)
	assert_false(Breakables.on_dash(w, side, side + inward))
	var far := at - inward * 2.2
	var end := at + inward * 2.7
	assert_false(Breakables.on_dash(w, end, far), "from the secret room")
	var blocker := Obb.make(at - inward, Vector2(0.2, 0.2), 0)
	w.add_barrier(blocker)
	assert_false(Breakables.on_dash(w, far, end), "another wall first")
	w.remove_barriers([blocker])
	assert_true(_wall_up(w))
	assert_true(Breakables.on_dash(w, far, end), "the whole slab within one tick")
	assert_false(_wall_up(w))


func test_a_blink_from_the_host_opens_the_same_door() -> void:
	var w := CrackLab.world(&"gun")
	w.player.utility = PlayerTable.Utility.BLINK
	w.step(InputFrame.new())
	CrackLab.face_wall(w, 1.1)
	CrackLab.press(w, InputFrame.UTILITY, 1)
	assert_gte(w.blink_tick, 0)
	assert_false(_wall_up(w))


func test_rooted_can_press_dash_only_at_the_crack_without_getting_a_dash() -> void:
	var w := CrackLab.world(&"blade")
	w.step(InputFrame.new())
	assert_true(Curses.add(w, EventLab.curse_index(w, &"rooted")))
	CrackLab.dash(w, 1.75)
	assert_true(_wall_up(w))
	CrackLab.face_wall(w, 0.62)
	var start := w.player_pos()
	CrackLab.press(w, InputFrame.DASH, 1)
	assert_false(_wall_up(w))
	assert_eq(w.dash_ticks_left, 0)
	assert_eq(w.dash_cooldown_left, 0)
	assert_lt(w.player_pos().distance_to(start), 0.02)


func test_push_or_walk_towards_the_wall_does_not_count_as_a_dash() -> void:
	var w := CrackLab.world(&"blade")
	w.step(InputFrame.new())
	CrackLab.face_wall(w, 0.95)
	var angle := CrackLab.toward_wall(w)
	w.vel = Kin.dir(angle) * 11.0
	for k in 36:
		var step := Vector2i(Kin.dir(angle) * SimTick.MOVE_MAX)
		w.step(InputFrame.make(step, angle, 300, 0, 0))
	assert_true(_wall_up(w))
	assert_eq(w.breakables.crack_hit_tick, -1)


func test_no_other_attack_marks_it() -> void:
	for build: StringName in [&"blade", &"gun"]:
		var w := CrackLab.world(build)
		if w == null:
			return
		w.step(InputFrame.new())
		var button := InputFrame.PRIMARY if build == &"blade" else InputFrame.SHOOT
		for k in 30:
			CrackLab.face_wall(w, 1.0)
			CrackLab.press(w, button, 20)
		assert_eq(w.breakables.crack_hp, 1, "%s: 30 primary attacks leave it whole" % build)
		assert_true(_wall_up(w))


func test_a_container_breaks_to_one_hit_and_drops() -> void:
	var w := CrackLab.world(&"blade", false)
	assert_not_null(w, "a floor with props")
	if w == null:
		return
	var b := w.breakables
	var i := _first(b, [Breakables.Kind.CRATE, Breakables.Kind.URN, Breakables.Kind.BARREL])
	assert_gte(i, 0, "a container on the floor")
	if i < 0:
		return
	b.drop[i] = Breakables.Drop.SHARDS
	b.drop_amount[i] = 4
	var shards := w.shards
	_swing_at(w, b.pos[i])
	assert_eq(b.broken[i], 1, "one swing breaks it")
	assert_eq(w.shards, shards + 4, "its few shards")
	var j := _first(b, [Breakables.Kind.CRATE, Breakables.Kind.URN, Breakables.Kind.BARREL], i + 1)
	if j >= 0:
		b.drop[j] = Breakables.Drop.HEAL
		var orbs := w.orbs.size()
		_swing_at(w, b.pos[j])
		assert_eq(b.broken[j], 1)
		assert_eq(w.orbs.size(), orbs + 1, "or a heal orb")
	var drops := 0
	var heals := 0
	var all := 0
	for k in b.pos.size():
		if b.kind[k] != Breakables.Kind.EXPLOSIVE:
			all += 1
			drops += 1 if b.drop[k] != Breakables.Drop.NONE else 0
			heals += 1 if b.drop[k] == Breakables.Drop.HEAL else 0
	gut.p(
		(
			"CONTAINERS| floor_props=%d containers=%d with_drop=%d heals=%d"
			% [b.pos.size(), all, drops, heals]
		)
	)


func test_the_barrel_fuse_then_the_blast_hurts_both_and_names_its_cause() -> void:
	var w := CrackLab.world(&"blade", false)
	if w == null:
		return
	var b := w.breakables
	var i := _first(b, [Breakables.Kind.EXPLOSIVE])
	if i < 0:
		b.add(w.player_pos() + Vector2(3.0, 0.0), Breakables.Kind.EXPLOSIVE, 0, 0, 0)
		i = b.pos.size() - 1
	var at := b.pos[i]
	w.actors.invuln[0] = 0
	var check := ReadableCause.new(w)
	var id := w.add_enemy(ActorStore.Kind.CHARGER, at + Vector2(1.2, 0.0))
	var reader := WorldReader.new(w)
	_swing_at(w, at)
	assert_eq(b.broken[i], 0, "a hit lights it, it doesn't blow yet")
	assert_gte(b.fuse_tick[i], 0, "the fuse is lit")
	assert_true(reader.breakable_fusing(i))
	var lit := b.fuse_tick[i]
	w.actors.set_pos(0, at + Vector2(-1.0, 0.0))
	var hp := w.actors.hp[0]
	var e := w.actors.index_of(id)
	var ehp := w.actors.hp[e]
	while b.broken[i] == 0 and w.tick - lit < 200:
		w.actors.set_pos(0, at + Vector2(-1.0, 0.0))
		w.vel = Vector2.ZERO
		w.step(InputFrame.new())
		check.observe(w)
	assert_eq(b.break_tick[i] - lit, 60, "it blows after a 1.0 s fuse")
	assert_lt(w.actors.hp[0], hp, "the blast hurt the hero")
	# the hero's share, through the hero's own damage taken (the Blade takes 25 % less: 15 -> 11)
	assert_between(hp - w.actors.hp[0], 1, b.hero_damage, "by the hero's share, after armour")
	e = w.actors.index_of(id)
	assert_true(e < 0 or w.actors.hp[e] < ehp, "and the enemy beside it")
	assert_true(check.by_cause.has("CAUSE_EXPLOSIVE_BARREL"), "the hit names the barrel")
	assert_eq(check.violations.size(), 0, "a readable cause: %s" % str(check.violations))


func test_a_blast_that_kills_the_hero_is_in_the_recap() -> void:
	var w := CrackLab.world(&"blade", false)
	if w == null:
		return
	var b := w.breakables
	b.add(w.player_pos() + Vector2(1.0, 0.0), Breakables.Kind.EXPLOSIVE, 0, 0, 0)
	var i := b.pos.size() - 1
	w.actors.invuln[0] = 0
	w.actors.hp[0] = 1
	Breakables.hit(w, i)
	for k in 70:
		w.step(InputFrame.new())
	assert_true(w.player_dead(), "the blast killed the hero")
	assert_eq(
		WorldReader.new(w).killer_cause_key(),
		Breakables.CAUSE_KEY,
		"the recap says an explosive barrel"
	)


func test_a_blast_chains_to_props_in_reach() -> void:
	var w := CrackLab.world(&"blade", false)
	if w == null:
		return
	var b := w.breakables
	var at := w.floor_layout.start_pos + Vector2(0.0, 3.0)
	b.add(at, Breakables.Kind.EXPLOSIVE, 0, 0, 0)
	b.add(at + Vector2(1.5, 0.0), Breakables.Kind.CRATE, 0, 0, 0)
	b.add(at + Vector2(-1.5, 0.0), Breakables.Kind.EXPLOSIVE, 0, 0, 0)
	var n := b.pos.size()
	Breakables.hit(w, n - 3)
	for k in 61:
		w.step(InputFrame.new())
	assert_eq(b.broken[n - 3], 1, "the first blew")
	assert_eq(b.broken[n - 2], 1, "the crate beside it broke")
	assert_gte(b.fuse_tick[n - 1], 0, "and the next barrel's fuse is lit")


func test_saves_mid_way_and_after_resume_exactly() -> void:
	var w := CrackLab.world(&"blade")
	if w == null:
		return
	w.step(InputFrame.new())
	w.breakables.crack_max = 3  # Partially chipped wall on an old save
	w.breakables.crack_hp = 2
	var b := w.breakables
	var i := _first(b, [Breakables.Kind.EXPLOSIVE])
	if i >= 0:
		Breakables.hit(w, i)
	var snap := WorldSnapshot.take(w)
	var base := CrackLab.world(&"blade")
	assert_eq(WorldSnapshot.apply(base, snap), "", "a save with the wall up and a fuse lit fits")
	assert_eq(base.state_hash(), w.state_hash(), "same state")
	CrackLab.dash(w)
	CrackLab.dash(base)
	assert_eq(base.state_hash(), w.state_hash(), "and breaks the same")
	assert_eq(base.breakables.crack_broken, 1)
	var after := WorldSnapshot.take(w)
	var base2 := CrackLab.world(&"blade")
	assert_eq(WorldSnapshot.apply(base2, after), "", "a save after it broke fits")
	assert_eq(base2.state_hash(), w.state_hash())


## Swings the Blade at `at` from 1 m away (a fresh swing, the last one waited out).
func _swing_at(w: World, at: Vector2) -> void:
	var from := at + Vector2(-1.0, 0.0)
	w.actors.set_pos(0, from)
	w.vel = Vector2.ZERO
	w.build_state.facing_angle = Kin.angle_of(at - from)
	var a := Kin.angle_of(at - from)
	w.step(InputFrame.make(Vector2i.ZERO, a, 100, InputFrame.PRIMARY, InputFrame.PRIMARY))
	for k in 30:
		w.step(InputFrame.make(Vector2i.ZERO, a, 100, 0, 0))


func _first(b: Breakables, kinds: Array, from: int = 0) -> int:
	for k in range(from, b.pos.size()):
		if b.kind[k] in kinds and b.broken[k] == 0:
			return k
	return -1


## v0.9.5 BK: drives the hero at prop i from 2 m west along +x for 90 ticks; how close its centre came.
func _walk_into(w: World, i: int) -> float:
	var b := w.breakables
	w.actors.set_pos(0, b.pos[i] + Vector2(-2.0, 0.0))
	w.vel = Vector2.ZERO
	var closest := 1.0e9
	for t in 90:
		w.step(InputFrame.make(Vector2i(127, 0), 0, 100, 0, 0))
		closest = minf(closest, (w.player_pos() - b.pos[i]).length())
	return closest


func test_unbroken_props_are_solid_and_open_when_broken() -> void:
	var w := CrackLab.world(&"blade", false)
	assert_not_null(w)
	if w == null:
		return
	var b := w.breakables
	var seen := {}
	for i in b.pos.size():
		var kd: int = b.kind[i]
		if seen.has(kd) or b.broken[i] == 1:
			continue
		# a lone prop: the walls and the other solids cleared
		w.set_walls([] as Array[Obb])
		w.solids = Solids.new()
		w.solids.on = true
		b.make_solid(w, i)
		w.step(InputFrame.new())
		var half := (
			Breakables.CRATE_HALF_M if kd == Breakables.Kind.CRATE else Breakables.ROUND_HALF_M
		)
		var closest := _walk_into(w, i)
		assert_gte(
			closest,
			w.actors.radius[0] + half - 0.05,
			"kind %d stops the hero (%.2f)" % [kd, closest]
		)
		assert_eq(b.broken[i], 0, "walking into it breaks nothing")
		if kd != Breakables.Kind.EXPLOSIVE:
			Breakables.hit(w, i)
			assert_eq(w.solids.find(Solids.Kind.BREAKABLE, i), -1, "broken: no footprint")
			_walk_into(w, i)
			assert_gt(w.player_pos().x, b.pos[i].x + 0.5, "broken: the hero walks through")
		seen[kd] = true
	assert_gte(seen.size(), 1)


func test_a_bolt_still_hits_and_breaks_a_solid_prop() -> void:
	var w := CrackLab.world(&"gun", false)
	assert_not_null(w)
	if w == null:
		return
	var b := w.breakables
	var i := _first(b, [Breakables.Kind.CRATE, Breakables.Kind.URN, Breakables.Kind.BARREL])
	assert_gte(i, 0)
	if i < 0:
		return
	assert_gte(w.solids.find(Solids.Kind.BREAKABLE, i), 0, "it stands as a footprint")
	w.set_walls([] as Array[Obb])
	var at: Vector2 = b.pos[i]
	var from := at + Vector2(-3.0, 0.0)
	w.projectiles.add(
		w.take_id(), w.actors.ids[0], ActorStore.TEAM_PLAYER, from, Vector2(0.5, 0.0), 0.1, 60
	)
	for t in 20:
		w.step(InputFrame.new())
		if b.broken[i] == 1:
			break
	assert_eq(b.broken[i], 1, "a player bolt broke it: its footprint does not stop shots")


func test_no_prop_within_one_and_a_half_metres_of_a_doorway() -> void:
	var repo := ContentRepository.load_all()
	var kept := 0
	var dropped := 0
	for s in range(1, 101):
		var w := RunLab.new(repo, s, &"blade").floor_world()
		Breakables.setup(w, CrackLab.rules(false))
		if w.breakables != null:
			kept += w.breakables.pos.size()
			dropped += w.breakables.dropped
			for q in w.breakables.pos:
				for d in w.floor_layout.door_centers:
					assert_gte((q - d).length(), Breakables.DOOR_CLEAR_M, "seed %d" % s)
	gut.p("BK| seeds=100 kept=%d dropped=%d" % [kept, dropped])
	assert_gt(kept, 0, "props still stand away from the doorways")
