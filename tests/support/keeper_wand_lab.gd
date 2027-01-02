extends GutTest

const W := preload("res://tests/support/mx4_world.gd")


func _world(cards: Array, rank := 3) -> World:
	var w := W.world(&"gun")
	w.wand_table = WandCompiler.from_repo(W.repo())
	w.slot_table = WandCompiler.slots(W.repo(), w.item_tables)
	w.floor_index = 5
	w.run_floor = 5
	for card: StringName in cards:
		if card != &"":
			var code := W.item(w, card)
			assert_true(BuildSlots.take(w, code), "equip %s" % card)
			CardLevels.set_level(w, code, rank)
	Modifiers.invalidate(w)
	return w
