extends GutTest
## Every procedural blocker must use the installed model's ground footprint.


func test_the_dresser_and_sim_agree_on_every_regional_piece() -> void:
	for id: StringName in RegionalRooms.SIZE:
		assert_true(KitModels.SPECS.has(id), String(id))
		if not KitModels.SPECS.has(id):
			continue
		var spec: Dictionary = KitModels.SPECS[id]
		assert_eq(spec["role"], &"biome", String(id))
		assert_eq(spec["foot"], RegionalRooms.SIZE[id], String(id))
		assert_gt(spec["height"], 0.0, String(id))
		assert_eq(StageDresser.role_of(id), &"", "%s keeps its named model" % id)
