extends GutTest
## v0.12.5 removed obstructions from boss rooms. Pin the new whole-floor walls and play for
## each hall biome, then check the arch geometry and traversal independently.
const TICKS := 300
## Per biome: [run seed (its second floor lays a hall), sha256 of its walls' keys, state hash after TICKS of FightBot].
const FLOORS := {
	&"ruins":
	[
		5,
		"241138a5179c56c0dbb371c8680e68e9c57523c1cfd9633b193c0c4930f776be",
		"33db5c5eebe12690c9a233d0d8e4f513e2141f2a4d4a89ee5366e1667aba37ed"
	],
	&"starfall":
	[
		1,
		"c0d383c877a822c09ee45201690a60f5f28caa3d617b6da3a1ec179e054632b3",
		"787f20f72e6edcc97a37f7a952a3650027c389938289556aaa350054c57c92a0"
	],
	&"night_rocks":
	[
		1,
		"49c07b82e3b57f5f16e58adb54fe55a81c835f64de17f69448d85152ac2a923d",
		"899ac54116d3c27a8b4fe959bf447979baaebaa20a67af8dd31140df8e337901"
	],
}
## SaveLab's biome argument selects the hall palette. The seeded campaign order
## still sets the room geometry. Floor 2 of seed 1 now draws Wispwood instead
## of Frozen Shore. Keep the original three measurements above for old saves.
const WISPWOOD := {
	&"starfall":
	[
		"185e2efe9a00d364528e848344f02b02528acaf0a17463f8fb5ccfc5caca0452",
		"1b921993b44b537aa293071fd7959bc7896588fc569b895856ad50e9f96a91cf"
	],
	&"night_rocks":
	[
		"21003498ef65e0144004083f18b84c09ef764f0ead6f686b98b34e5181594cae",
		"217f0a9d5344dc80a3b5983ad4623fcdc68fc70f0f6afeb7d97a126e79f338d2"
	],
}
## The arch's legs as the hall's palette lays them (scripts/content/room_purposes.gd FOCAL_ARCH): each leg's
## footprint and the legs' centres each side of the arch's.
const LEG := Vector2(1.52, 2.0)
const LEG_AT := 2.07
const ARCH_BIOMES: Array[StringName] = [&"ruins", &"night_rocks"]


static func _walls_sha(w: World) -> String:
	var keys := PackedStringArray()
	for o in w.walls:
		keys.append(FloorLayout.piece_key(o))
	return "|".join(keys).sha256_text()


func _assert_hall(w: World, want: Array, label: String) -> void:
	assert_true(w.floor_layout.room_purpose.has(&"hall"), "%s: the floor lays a hall" % label)
	var walls := _walls_sha(w)
	var bot := FightBot.new(5)
	for t in TICKS:
		w.step(SaveLab.frame(w, bot))
	assert_eq(walls, want[0], "%s: the same walls" % label)
	assert_eq(w.state_hash(), want[1], "%s: the same play" % label)


func test_a_hall_floor_plays_as_measured() -> void:
	var def: RunDefinition = SharedContent.repo().get_def(&"run", SaveLab.RUN_ID)
	var old := ContentCompiler.compile_run(def)
	old.biome_count = 5
	for palette: StringName in FLOORS:
		var want: Array = FLOORS[palette]
		var run := SaveLab.run_state(want[0], 2)
		var room := def.biomes[run.biome_of()]
		assert_eq(room, &"wispwood" if WISPWOOD.has(palette) else &"frozen_shore")
		var current: Array = WISPWOOD.get(palette, want.slice(1))
		_assert_hall(SaveLab.build_floor(run, palette), current, "%s / %s" % [room, palette])
		# A continued five-biome campaign keeps the draw from its save.
		var saved := SaveLab.run_state(want[0], 2)
		saved.biome_order = RunState.start(want[0], old, &"blade").biome_order
		_assert_hall(SaveLab.build_floor(saved, palette), want.slice(1), "saved / %s" % palette)


## The arch's two legs on a seeded hall floor of `biome`: [leg, leg, the hall's room rect].
static func _legs(w: World) -> Array:
	var f := w.floor_layout
	var legs: Array[Obb] = []
	for o in w.walls:
		if f.piece_tag(o) == &"grand_arch":
			legs.append(o)
	var room := Rect2()
	for i in f.room_purpose.size():
		if f.room_purpose[i] == &"hall":
			room = f.rooms[i]
	return [legs, room]


func test_the_arch_stands_on_two_legs_inside_its_span() -> void:
	for biome in ARCH_BIOMES:
		var w := SaveLab.build_floor(SaveLab.run_state(FLOORS[biome][0], 2), biome)
		var legs: Array[Obb] = _legs(w)[0]
		assert_eq(legs.size(), 2, "%s: the arch is two leg blockers" % biome)
		if legs.size() != 2:
			continue
		for o in legs:
			assert_almost_eq(o.half.x * 2.0, LEG.x, 0.011, "%s: a leg along the span" % biome)
			assert_almost_eq(o.half.y * 2.0, LEG.y, 0.011, "%s: a leg across it" % biome)
			assert_eq(o.angle, legs[0].angle, "%s: both legs turn with the arch" % biome)
		var apart := legs[0].center.distance_to(legs[1].center)
		assert_almost_eq(apart, LEG_AT * 2.0, 0.03, "%s: the legs stand at its ends" % biome)
		var axis := (legs[1].center - legs[0].center) / apart
		assert_almost_eq(absf(axis.dot(legs[0].axis_u)), 1.0, 0.001, "%s: side by side" % biome)


## The opening between the legs is floor: the hero and the widest enemy fit in it, and with the floor walled off past
## each leg (so the only way from in front of the arch to behind it is through it) the path flood still joins the two.
func test_the_opening_between_the_legs_is_passable_floor() -> void:
	var clearance := FloorParams.defaults().nav_clearance
	for biome in ARCH_BIOMES:
		var w := SaveLab.build_floor(SaveLab.run_state(FLOORS[biome][0], 2), biome)
		var got := _legs(w)
		var legs: Array[Obb] = got[0]
		var room: Rect2 = got[1]
		if legs.size() != 2:
			fail_test("%s: no arch" % biome)
			continue
		var mid := (legs[0].center + legs[1].center) * 0.5
		var axis := (legs[1].center - legs[0].center).normalized()
		var across := Vector2(-axis.y, axis.x)
		var opening := legs[0].center.distance_to(legs[1].center) - LEG.x
		assert_gt(
			opening, 2.0 * clearance + FloorReach.CELL, "%s: wider than the flood needs" % biome
		)
		for o in w.walls:
			assert_eq(
				Collide.circle_vs_obb(mid, clearance, o),
				Vector2.ZERO,
				"%s: the opening is clear" % biome
			)
		for i in w.solids.size():  # No container nor the purple dais stands in it
			assert_eq(
				Collide.circle_vs_obb(mid, clearance, w.solids.obb(i)),
				Vector2.ZERO,
				"%s: nothing solid stands in the opening" % biome
			)
		var ways := w.floor_layout.purpose_ways
		assert_eq(ways.size(), 1, "%s: the hall's one way through" % biome)
		if ways.size() == 1:
			assert_almost_eq(ways[0].distance_to(mid), 0.0, 0.02, "%s: between the legs" % biome)
		for q in w.spawn_points:
			assert_gte(q.distance_to(mid), RoomPurposes.WAY_CLEAR_M, "%s: no spawn in it" % biome)
		var closed: Array[Obb] = w.walls.duplicate()
		for side: float in [-1.0, 1.0]:  # A wall from each leg's outer side to well past the room
			var c := mid + axis * side * (opening * 0.5 + 30.0)
			closed.append(Obb.make(c, Vector2(30.0, LEG.y * 0.5), legs[0].angle))
		var front := mid + across * 3.0
		var back := mid - across * 3.0
		var reach := FloorReach.new()
		reach.build(room, closed, clearance)
		assert_gte(reach.region_at(front), 0, "%s: in front of the arch is floor" % biome)
		assert_eq(
			reach.region_at(front), reach.region_at(back), "%s: the way through the arch" % biome
		)
		closed.append(Obb.make(mid, Vector2(opening * 0.5, LEG.y * 0.5), legs[0].angle))
		reach.build(room, closed, clearance)
		assert_ne(
			reach.region_at(front), reach.region_at(back), "%s: and it is the only way" % biome
		)


## The hero walks straight through the opening, from 3 m in front of the arch to behind it.
func test_the_hero_walks_through_the_arch() -> void:
	for biome in ARCH_BIOMES:
		var w := SaveLab.build_floor(SaveLab.run_state(FLOORS[biome][0], 2), biome)
		var legs: Array[Obb] = _legs(w)[0]
		if legs.size() != 2:
			fail_test("%s: no arch" % biome)
			continue
		var mid := (legs[0].center + legs[1].center) * 0.5
		var axis := (legs[1].center - legs[0].center).normalized()
		var across := Vector2(-axis.y, axis.x)
		w.actors.set_pos(0, mid + across * 3.0)
		var step := InputFrame.new()
		step.move = Vector2i(roundi(-across.x * 127.0), roundi(-across.y * 127.0))
		for t in 240:  # The hero stands still through the floor's arrival first
			if (w.actors.pos(0) - mid).dot(across) < -2.0:
				break
			w.step(step)
		var at := w.actors.pos(0) - mid
		assert_lt(at.dot(across), -2.0, "%s: the hero is behind the arch" % biome)
		assert_lt(absf(at.dot(axis)), 0.5, "%s: having walked straight through" % biome)
