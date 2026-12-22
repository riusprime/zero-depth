extends GutTest
## Every shop on a real run floor is the biome's tent stall: floors built as Main builds them (SaveLab.build_floor)
## in every biome and on every floor that has a shop, over the seed loop. A shop present means a stall present.

const BIOMES: Array[StringName] = [
	&"ruins",
	&"night_rocks",
	&"red_canyon",
	&"frozen_shore",
	&"starfall",
	&"wispwood",
	&"belfry",
	&"hanging_market"
]
const FLOORS: Array[int] = [1, 3, 5]


func test_a_shop_on_a_run_floor_is_always_the_tent_stall() -> void:
	var repo := ContentRepository.load_all()
	var def := repo.get_def(&"run", RunSaver.RUN_ID) as RunDefinition
	var n := maxi(FLOORS.size(), ceili(float(Seeds.count(60)) / BIOMES.size()))
	var shops := 0
	var missing := []
	for s in n:
		for b in BIOMES.size():
			var floor_index: int = FLOORS[(s + b) % FLOORS.size()]
			var run_seed := 7000 + s * 131 + b
			var run := SaveLab.run_state(run_seed, floor_index, &"blade", 0, repo)
			# Select the complete district, including its room geometry and boss.
			run.biome_order[floor_index - 1] = def.biomes.find(BIOMES[b])
			var w := SaveLab.build_floor(run, &"", repo)
			if not Shop.present(w):
				continue
			shops += 1
			if w.floor_layout.shop_layout != StringName("shop_%s" % BIOMES[b]):
				missing.append("%s floor %d seed %d" % [BIOMES[b], floor_index, run_seed])
	print("shop floors %d, without a stall %d %s" % [shops, missing.size(), missing])
	assert_gt(shops * 2, n * BIOMES.size(), "most of the floors have a shop")
	assert_eq(missing, [], "a shop present means its stall present")
