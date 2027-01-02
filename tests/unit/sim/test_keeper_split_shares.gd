extends "res://tests/support/keeper_wand_lab.gd"

const F := preload("res://tests/support/fusion_lab.gd")


func test_split_keeps_all_sibling_shares_after_twin_and_burst_merge() -> void:
	for rank in range(1, 4):
		for twin: bool in [false, true]:
			var cards := [&"gun_shotgun", &"gun_burst"]
			if twin:
				cards.append(&"gun_twin")
			cards.append(&"split_shot")
			var w := _world(cards, rank)
			var label := "rank %d twin %s" % [rank, twin]
			var spec := Modifiers.bolt(w)
			spec.damage = 90
			spec.damage_permille = 1000
			w.player.bolt_push_m = 0.0
			w.add_dummy(Vector2(1.7, 0), 1.45, 100000)
			var parents := 0
			var children := 0
			var shards := {}
			var placed := []
			for tick in 14:
				W.run(w, 1, 0, W.S if tick == 0 else 0)
				for id: int in w.wand_lanes:
					var m: Dictionary = w.wand_lanes[id]
					if m.born != tick:
						continue
					if not m.child:
						parents += m.share
						continue
					children += m.share
					shards[id] = true
					var at: Vector2 = m.path[0] + Kin.dir(m.direction) * 0.25
					if not placed.has(at):
						placed.append(at)
						w.add_dummy(at, 0.07, 100000)
			assert_eq(shards.size(), 6, label)
			assert_eq(ShotCap.last_second(w), 11, label)
			assert_almost_eq(children, parents * (rank + 1) / 2, 6, label)
			var landed := 0
			for hit in W.damage(w, &"*"):
				if shards.has(hit.source_id):
					landed += hit.amount
			var bonus := [0.0, 1.45, 1.70, 1.95][rank] as float
			var expected := 90.0 * bonus * parents / KeeperVolley.UNIT * (rank + 1) / 2
			assert_almost_eq(float(landed), expected, 2.0, label)


func test_missed_parents_lose_their_own_children() -> void:
	var w := _world([&"gun_shotgun", &"split_shot"], 1)
	w.add_dummy(Vector2(2.0, 0), 0.08, 100000)
	W.run(w, 1, 0, W.S)
	W.run(w, 40)
	assert_eq(ShotCap.last_second(w), 4, "three parents, only the centre releases two shards")


func test_forging_split_leaves_fragment_ownership_with_the_fusion() -> void:
	var recipe := FusionRecipes.Recipe.EVENT_HORIZON
	var w := F.world(&"gun", [&"gun_void", &"split_shot", &"gun_shotgun", &"gun_burst"])
	assert_eq(KeeperPatterns.rank(w, &"split_shot"), 1)
	F.fuse(w, recipe)
	assert_gte(Fusions.active(w, recipe), 0)
	W.run(w, 1, 0, W.S)
	assert_eq(w.wand_cycles.values()[0].pattern.split, 0)
	W.run(w, 125)
	for lane: Dictionary in w.wand_lanes.values():
		assert_false(lane.child, "embedded Split cannot create ordinary fragments")
