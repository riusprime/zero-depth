class_name FusionShrine
extends RefCounted
## A single free merge on a seeded floor, room and safe spot. Browsing and preview are local
## UI state. Only a final answer reaches the simulation, and is verified against the live wand.

const LEGACY_FLOOR := 3
const REACH := 1.9
const OFFSET := 1.9
const CORNERS := [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]


## Permanent weapon eligibility, independent of the cards and spell slots currently held.
static func supports(w: World) -> bool:
	return _supports_weapon(w, true) or _supports_weapon(w, false)


static func _supports_weapon(w: World, gun: bool) -> bool:
	return not w.get("hero_id") and (AttackSlots.gun(w) if gun else PlayerBuild.has_blade(w))


static func roll(seed_value: int, floors: int, first := 1) -> int:
	if first > floors:
		return 0
	var rng := RngStream.derive(seed_value, "run:fusion")
	return rng.range_int(first, floors) if rng.chance_permille(500) else 0


## Place after secrets so a closed door, a switch or another interaction
## cannot claim the same spot. Retain the checked coordinates for Continue.
static func setup(w: World, run: RunState, clearance: float) -> void:
	var f := w.floor_layout
	if f == null or w.forge.entry >= 0:
		return
	if run.fusion_floor < 0:
		run.fusion_floor = (
			roll(run.run_seed, run.table.floors, maxi(1, run.exploration_from))
			if supports(w)
			else 0
		)
	if run.loop != 1 or run.run_floor() != run.fusion_floor or not supports(w):
		return
	if run.fusion_room >= 0:
		_install(w, run.fusion_room, run.fusion_site)
		return
	var rng := RngStream.derive(f.seed_value, "map:fusion")
	var rooms := Gamble.rooms(f)
	var taken := Shrines.site_rooms(w)
	taken.append_array(w.ev.room)
	taken.append_array(f.timed_switch_rooms)
	taken.append_array(f.purpose_rooms())
	taken.append_array(
		PackedInt32Array(
			[
				f.shop_room,
				f.timed_room,
				f.timed_host,
				f.rune_room,
				f.rune_host,
				f.crack_room,
				f.crack_host,
				f.purple_room
			]
		)
	)
	var avoid := PurpleRunes.avoid_spots(w)
	avoid.append_array(w.interactables.pos)
	avoid.append_array(w.solids.center)
	var order := Events._shuffled(rng, rooms)
	order.append(f.start_room)  # Guaranteed landing-pad fallback on crowded floors.
	for room in order:
		if taken.has(room) and room != f.start_room:
			continue
		var hall := room == f.start_room
		var visits := f.door_approaches(room)
		var points := PackedVector2Array()
		if hall:
			visits.append(f.start_pos)
			for corner: Vector2 in CORNERS:
				points.append(f.start_pos + corner * OFFSET)
		else:
			points.append(f.rooms[room].get_center())
			points.append_array(f.spawn_points[room])
		var walls := f.room_walls(room)
		for i in w.solids.size():
			if f.rooms[room].has_point(w.solids.center[i]):
				walls.append(w.solids.obb(i))
		var first := rng.range_int(0, points.size() - 1)
		for i in points.size():
			var q := points[(i + first) % points.size()]
			if not _apart(q, avoid) or not _safe(f, q, walls, visits, clearance):
				continue
			run.fusion_room = room
			run.fusion_site = q
			_install(w, room, q)
			return


static func _apart(q: Vector2, avoid: PackedVector2Array) -> bool:
	for p in avoid:
		if Kin.length(q - p) < Gamble.ITEM_GAP_M:
			return false
	return true


static func _install(w: World, room: int, q: Vector2) -> void:
	w.forge.entry = w.interactables.add(Interactables.Kind.FUSION, q, REACH, room)
	var live: Array[Obb] = w.walls.duplicate()
	live.append(Gamble.collider(q))
	w.set_walls(live)
	w.prepare_wall(w.floor_layout.boss_door_wall)
	if w.gamble_table != null:
		w.spawn_points = Gamble.free_spawns(w.spawn_points, q, w.gamble_table)


static func legacy(w: World, clearance: float) -> void:
	var f := w.floor_layout
	if w.floor_index != LEGACY_FLOOR or f == null or w.forge.entry >= 0 or not supports(w):
		return
	# Rotate round the landing pad without drawing from the floor's random streams.
	# Check the actual footprint and all exits before installing a static plinth.
	var walls := f.room_walls(f.start_room)
	var visits := f.door_approaches(f.start_room)
	visits.append(f.start_pos)
	for corner: Vector2 in CORNERS:
		var q: Vector2 = f.start_pos + corner * OFFSET
		if not _safe(f, q, walls, visits, clearance):
			continue
		w.forge.entry = w.interactables.add(Interactables.Kind.FUSION, q, REACH, f.start_room)
		var live: Array[Obb] = w.walls.duplicate()
		live.append(Gamble.collider(q))
		w.set_walls(live)
		w.prepare_wall(f.boss_door_wall)
		return


static func _safe(
	f: FloorLayout, q: Vector2, walls: Array[Obb], visits: PackedVector2Array, clearance: float
) -> bool:
	var room := f.room_of(q)
	if room < 0:
		return false
	var hall := f.rooms[room]
	if not hall.grow(-1.0).has_point(q):
		return false
	for p in visits:
		if Kin.length(q - p) < Gamble.DOOR_GAP_M:
			return false
	for p in f.item_spots:
		if Kin.length(q - p) < Gamble.ITEM_GAP_M:
			return false
	for wall in walls:
		if Collide.circle_vs_obb(q, 0.82, wall) != Vector2.ZERO:
			return false
	var with: Array[Obb] = walls.duplicate()
	with.append(Gamble.collider(q))
	var must := visits.duplicate()
	must.append(Gamble.front(q, f.start_pos if room == f.start_room else visits[0]))
	if room != f.start_room:
		for i in f.item_rooms.size():
			if f.item_rooms[i] == room:
				must.append(Gamble.front(f.item_spots[i], q))
	return FloorReach.whole(hall, with, clearance, must)


static func open(w: World, i: int) -> void:
	if i == w.forge.entry and _can_use(w):
		w.forge.open = true
		w.input_buffer.fill(0)


static func _can_use(w: World) -> bool:
	var i := w.forge.entry
	return (
		i >= 0
		and i < w.interactables.size()
		and w.forge.used_tick == -1
		and not w.player_dead()
		and w.interactables.enabled[i] != 0
		and w.interactables.kind[i] == Interactables.Kind.FUSION
		and Kin.length(w.player_pos() - w.interactables.pos[i]) <= w.interactables.reach[i]
		and not BuildSlots.swapping(w)
		and supports(w)
	)


static func choose(w: World, frame: InputFrame) -> void:
	var forge := w.forge
	if not forge.open or frame.pick == InputFrame.PICK_NONE:
		return
	if frame.pick == InputFrame.PICK_CANCEL or not _can_use(w):
		forge.open = false
		return
	var recipe := frame.pick - InputFrame.PICK_FUSION_BASE
	if recipe < 0 or recipe >= FusionRecipes.ROWS.size():
		return
	var a := FusionRecipes.code(w, FusionRecipes.primary(recipe))
	var b := FusionRecipes.code(w, FusionRecipes.secondary(recipe))
	if reason(w, recipe, a, b) != &"":
		return
	Fusions.fold(w, recipe, a, b)
	forge.result = recipe
	forge.used_tick = w.tick
	forge.open = false
	var r := w.interactables
	r.enabled[forge.entry] = 0
	r.state[forge.entry] = 1
	var pid := w.actors.ids[0]
	var e := w.emit_event(SimEvent.Kind.PICKUP, r.ids[forge.entry], pid, pid, r.pos[forge.entry])
	e.amount = a
	e.effect_id = FusionRecipes.id(recipe)


## The same check builds the preview and guards confirmation. A Gun form is always compiled
## first. A partner after a Trigger would move to another attack, so require a reorder first.
static func reason(w: World, recipe: int, a: int, b: int) -> StringName:
	var gun := FusionRecipes.gun(recipe)
	if not _supports_weapon(w, gun):
		return &"FUSION_NEED_GUN" if gun else &"FUSION_NEED_BLADE"
	if a < 0 or b < 0 or a == b:
		return &"FUSION_MISSING"
	for code: int in [a, b]:
		if Fusions.primary_at(w, code) >= 0 or Fusions.embedded(w, code):
			return &"FUSION_EMBEDDED"
		if not w.items_owned.has(code):
			return &"FUSION_MISSING"
		if not w.mod_slots.has(code) or WandLock.off(w, code) or not ItemPool.usable(w, code):
			return &"FUSION_INACTIVE"
	if not Fusions.before_cut(w, b) or (not gun and not Fusions.before_cut(w, a)):
		return &"FUSION_REORDER"
	if w.mod_slots.size() > Wand.slots(w):
		return &"FUSION_OVERFULL"
	return &""


static func read(w: World) -> Dictionary:
	var f := w.forge
	if f.entry < 0:
		return {}
	return {
		"pos": w.interactables.pos[f.entry],
		"entry": f.entry,
		"used_tick": f.used_tick,
		"open": f.open,
		"result": FusionRecipes.id(f.result) if f.result >= 0 else &"",
		"primary": FusionRecipes.primary(f.result) if f.result >= 0 else &"",
		"secondary": FusionRecipes.secondary(f.result) if f.result >= 0 else &"",
	}


static func recipes(w: World) -> Array[Dictionary]:
	var book: Array[Dictionary] = []
	if not supports(w):
		return book
	var wand := Wand.read(w)
	var pairs := 0
	var mask := ElementPairs.mask(w)
	for k in ElementPairs.COUNT:
		if mask & (1 << k):
			pairs += 1
	for recipe in FusionRecipes.ROWS.size():
		var a := FusionRecipes.code(w, FusionRecipes.primary(recipe))
		var b := FusionRecipes.code(w, FusionRecipes.secondary(recipe))
		var primary := _ingredient(w, a, FusionRecipes.primary(recipe))
		var secondary := _ingredient(w, b, FusionRecipes.secondary(recipe))
		# The shrine can experiment with the current wand. It never publishes a shopping list.
		if not primary.held or not secondary.held:
			continue
		var why := reason(w, recipe, a, b)
		var slot := AttackSlots.tag(w, b)
		var weight := 16 if why == &"" else 0
		if FusionRecipes.gun(recipe) == AttackSlots.gun(w):
			weight += 8
		(
			book
			. append(
				{
					"recipe": recipe,
					"id": FusionRecipes.id(recipe),
					"name_key": FusionRecipes.key(recipe),
					"desc_key": FusionRecipes.key(recipe, "_DESC"),
					"gain_key": FusionRecipes.key(recipe, "_UP"),
					"primary": primary,
					"secondary": secondary,
					"reason": why,
					"weight": weight,
					"slot":
					AttackSlots.TAG_KEYS[slot] if slot != AttackSlots.FREE else &"FUSION_WAND",
					"free": Wand.slots(w) - w.mod_slots.size() + 1,
					"spells": w.spell_slots.size(),
					"pairs": pairs,
					"cuts": wand.cuts.size(),
				}
			)
		)
	book.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return a.weight > b.weight or (a.weight == b.weight and a.recipe < b.recipe)
	)
	return book


static func _ingredient(w: World, code: int, id: StringName) -> Dictionary:
	var held := code >= 0 and w.mod_slots.has(code) and Fusions.primary_at(w, code) < 0
	return {
		"id": id,
		"name_key": Offers.item_keys(w, w.item_tables[code])[0] if code >= 0 else &"FUSION_MISSING",
		"held": held,
		"level": CardLevels.level(w, code) if held else 0,
		"position": w.mod_slots.find(code) + 1 if held else 0,
	}
