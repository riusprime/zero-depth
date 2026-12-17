extends GutTest
## Boss rooms are empty (owner: "bosses should be always in empty rooms, because the obstacles make the some bosses
## mechanics pretty hard"): every boss names the open arena, the game's own arena spec (RunSaver.boss_arena) lays no
## interior piece in the boss room on any seed, and what may still block a fight is only the boss's own mechanic
## pieces, named in one place (BossSchemas.ARENA_MECHANIC_PIECES).

## A wall counts as standing in the room when its bounds reach this far inside the room's interior (the frame's
## strips and the door's cut only touch its edge).
const INSIDE_M := 0.2

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func test_every_boss_names_the_open_arena() -> void:
	assert_eq(BossSchemas.ARENA_TEMPLATE_EMPTY, FloorLayout.Template.OPEN)
	var seen := 0
	for kind in [&"bosses", &"final_bosses"]:
		for def: BossDefinition in _repo.all_of(kind):
			seen += 1
			assert_eq(def.arena_template, FloorLayout.Template.OPEN, "%s: an empty room" % def.id)
	assert_gt(seen, 10, "every boss and final boss read")


func test_the_kept_mechanic_pieces_are_the_bosses_own() -> void:
	assert_eq(
		BossSchemas.ARENA_MECHANIC_PIECES,
		(
			[&"siege_boulders", &"quake_spikes", &"judge_gears", &"nemesis_pillars"]
			as Array[StringName]
		),
		"the Siege Engine's boulders and the Gatekeeper's spikes stay, with the Judge's gears and the Nemesis's pillars"
	)


## The pieces of f past its structure (FloorLayout.slab_first) that stand inside the boss room.
static func _pieces_in_boss_room(f: FloorLayout) -> int:
	var inside := f.rooms[f.boss_room].grow(-INSIDE_M)
	var n := 0
	for w in f.walls.slice(f.slab_first):
		if w.bounds().intersects(inside):
			n += 1
	return n


func test_no_boss_room_holds_an_obstacle_on_any_seed() -> void:
	var bosses := ContentCompiler.compile_bosses(_repo)
	var seeds := Seeds.count(1000)
	var others := 0
	for s in seeds:
		var seed_value := 9100 + s * 37
		var b := s % bosses.size()
		var f := FloorGenerator.generate(seed_value)
		BossRoomBuilder.attach(f, RunSaver.boss_arena(bosses, b))
		Routes.place_deep_gate(f)
		var tag := "seed %d %s" % [seed_value, bosses[b].id]
		assert_eq(f.room_template[f.boss_room], FloorLayout.Template.OPEN, tag + ": open")
		assert_eq(_pieces_in_boss_room(f), 0, tag + ": no piece blocks or covers in the boss room")
		for r in f.room_count():
			if r != f.boss_room and r != f.start_room:
				for w in f.walls.slice(f.slab_first):
					if f.rooms[r].encloses(w.bounds()):
						others += 1
						break
		if is_failing():
			return
	assert_gt(others, 0, "the other rooms keep their pieces")
