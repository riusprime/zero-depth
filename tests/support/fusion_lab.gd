class_name FusionLab
extends RefCounted
## Compact fight with the shipped compatibility, element, spell and blade tables. Commands use
## the real interact and pick path. There is no dependency on a randomly offered recipe.


static func world(weapon: StringName, cards: Array, enemies := []) -> World:
	var w := Mx4World.world(weapon, cards, enemies)
	var r := Mx4World.repo()
	w.slot_table = WandCompiler.slots(r, w.item_tables)
	w.pair_table = WandCompiler.pairs(r)
	w.blade_table = BladeCompiler.from_repo(r)
	w.spell_tables = SpellCompiler.compile(r, w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(r)
	w.forge.entry = w.interactables.add(Interactables.Kind.FUSION, Vector2(-1, 0), 1.9, 0)
	Modifiers.invalidate(w)
	return w


static func pick(w: World, value: int) -> void:
	var f := InputFrame.new()
	f.pick = value
	w.step(f)


static func fuse(w: World, recipe: int) -> void:
	w.step(Mx4World.frame(InputFrame.INTERACT))
	pick(w, InputFrame.PICK_FUSION_BASE + recipe)


static func marks(w: World, kind: StringName) -> Array[Dictionary]:
	var selected: Array[Dictionary] = []
	for m in w.forge.marks:
		if m.kind == kind:
			selected.append(m)
	return selected
