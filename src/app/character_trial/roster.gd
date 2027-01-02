extends RefCounted
## Portal-only roster. Keep the two legacy loadouts and their data indices
## unchanged. The new characters append their own wand entries per run.

const Hero := preload("hero_world.gd")
const SPIRIT := &"summoner"
const RIG := &"engineer"
const IDS: Array[StringName] = [SPIRIT, RIG]
const FORMS := Hero.BASE
const PLAYTEST := "--character-playtest"


static func enabled(id: StringName) -> bool:
	return id in IDS


static func title(id: StringName) -> StringName:
	return StringName("BUILD_" + String(id).to_upper())


static func grant(profile: ProfileStore, id: StringName) -> bool:
	var owned := profile.section("unlocks")
	if not enabled(id) or owned.get(String(id), false):
		return false
	owned[String(id)] = true
	return true


static func locks(profile: ProfileStore) -> Dictionary:
	var locked := SwordLock.locked_builds(profile)
	for id in IDS:
		if not profile.section("unlocks").get(String(id), false):
			locked[id] = StringName(String(title(id)) + "_LOCKED")
	return locked


static func selected(profile: ProfileStore) -> StringName:
	var id := StringName(profile.section("loadout").get("portal_character", ""))
	return id if enabled(id) and not locks(profile).has(id) else Wardrobe.build_of(profile)


static func remember(profile: ProfileStore, id: StringName) -> void:
	var loadout := profile.section("loadout")
	loadout.portal_character = String(id)
	if not enabled(id):
		loadout.build = String(id)


static func portal_defs(repo: ContentRepository) -> Array:
	var defs := repo.all_of(&"build").duplicate()
	for id in IDS:
		var def := BuildDefinition.new()
		def.id = id
		def.name_key = title(id)
		def.desc_key = StringName(String(def.name_key) + "_DESC")
		defs.append(def)
	return defs


## Only the dedicated local launcher requests this profile. Clone settings
## and past progress once, then use an independent profile AND Continue file.
static func playtest() -> bool:
	if not DevGate.enabled() or PLAYTEST not in OS.get_cmdline_user_args():
		return false
	var path := "user://character-playtest.json"
	var local := ProfileStore.new(path)
	if not FileAccess.file_exists(path):
		local.data = ProfileStore.shared().data.duplicate(true)
	else:
		local.load_file()
	SwordLock.grant(local)
	for id in IDS:
		grant(local, id)
	ProfileStore.use_shared(local)
	RunSaveStore.use_shared(RunSaveStore.new("user://saves/character-playtest.save"))
	local.save_file()
	return true


static func code(id: StringName, idx: int) -> StringName:
	return StringName("%s_%02d" % [id, idx])


static func key(id: StringName, idx: int) -> StringName:
	return StringName("HERO_" + String(code(id, idx)).to_upper())


static func items(repo: ContentRepository, id: StringName) -> Array[ItemTable]:
	var tables := ContentCompiler.compile_items(repo)
	if not enabled(id):
		return tables
	# Personal cards follow the shared items by numeric index in existing saves.
	# These Keeper-only additions must leave that boundary in place.
	for i in range(tables.size() - 1, -1, -1):
		if KeeperWandCards.IDS.has(tables[i].id):
			tables.remove_at(i)
	var count := Hero.Hunt.NAMES.size() if id == SPIRIT else WorkshopParts.NAMES.size()
	for i in FORMS + count:
		var card := ItemTable.new()
		card.id = code(id, i)
		card.kind = ItemTable.Kind.WAND
		card.name_key = key(id, i)
		card.desc_key = StringName(String(card.name_key) + "_DESC")
		card.tags = PackedStringArray(["wand", "character"])
		card.slot_category = AttackSlots.FORM if i < FORMS else AttackSlots.FREE
		card.level_max = 1 if i < FORMS else 3
		# A payload scales its own damage. Geometry and timing cards use
		# the shared weapon factor, just like Keeper forms.
		if i >= FORMS:
			var local := Hero.Hunt.PAYLOADS if id == SPIRIT else WorkshopParts.PAYLOADS
			if i - FORMS in local:
				card.tags.append("personal_payload")
			var copyable: Array = (
				[
					Hero.Hunt.Rune.THREAD,
					Hero.Hunt.Rune.TRAIL,
					Hero.Hunt.Rune.REINS,
					Hero.Hunt.Rune.LANTERNS
				]
				if id == SPIRIT
				else [
					WorkshopParts.Part.MAGNET,
					WorkshopParts.Part.HYDRAULICS,
					WorkshopParts.Part.COOLANT,
					WorkshopParts.Part.SHATTER,
					WorkshopParts.Part.RELAY
				]
			)
			if i - FORMS in copyable:
				card.tags.append("copyable")
		card.loot_category = LootPacing.Category.FORM if i < FORMS else LootPacing.Category.ADVANCED
		card.rarity = ItemTable.COMMON if i % 3 == 0 else ItemTable.RARE
		if i == FORMS + 2:
			card.rarity = ItemTable.EPIC
		tables.append(card)
	return tables


static func weapon(id: StringName) -> StringName:
	return &"gun" if enabled(id) else id


static func make_world(id: StringName) -> GDScript:
	return Hero if enabled(id) else World


static func bind_controls(controls: PlayerInput, world: World) -> void:
	var hero := world as Hero
	if hero != null and hero.mode == Hero.Kit.CRESCENT:
		controls.order_reach = hero.hunt.order_reach


static func install(w: Hero, id: StringName) -> void:
	w.campaign = true
	w.hero_id = id
	w.mode = Hero.Kit.CRESCENT if id == SPIRIT else Hero.Kit.WORKSHOP
	w.player.skill = null
	w.hunt.reset(w.player_pos())
	w.card_base = (
		w.item_tables.size()
		- FORMS
		- (w.hunt.NAMES.size() if id == SPIRIT else WorkshopParts.NAMES.size())
	)
	for ability in w.ability_tables:
		if ability.start_weapon == PlayerTable.WEAPON_GUN:
			ability.id = id
			ability.name_key = title(id)
			ability.desc_key = StringName(String(title(id)) + "_DESC")
			ability.offered = false
	var allowed := {}
	for i in w.card_base:
		var item := w.item_tables[i]
		if item.slot_category == AttackSlots.ELEMENT:
			allowed[i] = SlotTable.CELL_ON
		elif BuildSlots.is_slot_item(item) or item.requires_weapon != 0:
			if not w.locked_items.has(i):
				w.locked_items.append(i)
	var slots := w.slot_table
	for i in FORMS:
		slots.form_ids.append(code(id, i))
		slots.form_cards.append(w.card_base + i)
		slots.form_cells.append(allowed)
		slots.form_pruned.append({})
	# As with Gun's Orbs, the base attack needs no card or slot.
	slots.default_form = slots.form_ids.size()
	slots.form_ids.append(StringName(String(id) + "_base"))
	slots.form_cards.append(-1)
	slots.form_cells.append(allowed)
	slots.form_pruned.append({})
	if id == RIG:
		_sockets(w)


static func _sockets(w: Hero) -> void:
	# Two small cells near the start. One reachable supply per room centre.
	var origin := w.player_pos()
	var spots := PackedVector2Array([origin + Vector2(1.25, 0), origin + Vector2(-1.25, 0)])
	for i in w.floor_layout.room_count():
		var c: Vector2 = w.floor_layout.rooms[i].get_center()
		if c.distance_to(origin) > 3:
			spots.append(c + Vector2(1.3, 1.3))
	for pos in spots:
		var clear := true
		for i in w.walls_along(pos, pos, 0.42):
			if Collide.circle_vs_obb(pos, 0.42, w.walls[i]) != Vector2.ZERO:
				clear = false
				break
		if clear:
			w.machine.cells.append(pos)
	w.machine.refill.resize(w.machine.cells.size())
	w.machine.refill.fill(0)


## Before the combo expansion, the personal cards ended two slots earlier.
## Keep their indices and initialise only the added state for those saves.
static func upgrade_snapshot(w: Hero, snapshot: Dictionary) -> void:
	var data: Dictionary = snapshot.get("world", {})
	if data.has("machine"):
		var rig: Dictionary = data.machine
		if not rig.has("drones"):
			rig.drones = []
		for key in ["triggers", "last_trigger"]:
			var array: PackedInt32Array = rig.upgrades[key]
			while array.size() < WorkshopParts.NAMES.size():
				array.append(0 if key == "triggers" else -1000)
			rig.upgrades[key] = array
		# Older saves queued instant follow-ups without target IDs.
		if not rig.upgrades.get("pulls") is Dictionary:
			rig.upgrades.pulls = {}
		if not rig.has("charges"):
			# The old placement timer was shared with attack speed. Preserve
			# deployed devices and start with a fresh pair of charges.
			if data.get("mode") == Hero.Kit.WORKSHOP:
				data.action_cd = 0
			for key in [
				"charges",
				"tool_cd",
				"tool_total",
				"crane",
				"tool",
				"hazards",
				"pickup_tick",
				"install_tick",
				"source",
				"dock"
			]:
				rig[key] = w.machine.get(key)
		for device in rig.devices:
			if not device.has("plates"):
				device.plates = WorkshopDevice.PLATES
				device.wear = 0
				device.engaged_until = -1
				device.protected_until = 0
			if not device.has("bomb_id"):
				device.bomb_id = -1
	if data.has("card_base") and data.has("hunt"):
		var saved: Dictionary = data.hunt
		for field in ["guard_target", "guard_velocity", "guard_face", "heat_until"]:
			if not saved.has(field):
				saved[field] = w.hunt.get(field)
	if not data.has("card_base") or data.has("rank_key"):
		return
	var defaults := WorldSnapshot.take(w, PackedStringArray()).world as Dictionary
	for k in [
		"ranks", "payloads", "residue", "repeats", "pending", "touched", "arc_used", "rank_key"
	]:
		data[k] = defaults[k]
	data.rank_key = PackedInt32Array()
	var pack: Dictionary = data.hunt
	for k in [
		"cycle",
		"next_cycle",
		"wheel_angle",
		"brood",
		"marks",
		"expires",
		"transfers",
		"swapped",
		"last_snap",
		"detached"
	]:
		pack[k] = defaults.hunt[k]
	for spirit in pack.pair:
		spirit.wave_root = 0
	var parts: Dictionary = data.machine.upgrades
	parts.patches = []
	var device := WorldSnapshot._encode_object(
		WorkshopDevice.new(), {}, "device", PackedStringArray()
	)
	for u in data.machine.devices:
		for key in [
			"root",
			"next_root",
			"rail",
			"used_rails",
			"split",
			"preview",
			"chain_root",
			"bent_until",
			"bend",
			"burst_early",
			"centered"
		]:
			u[key] = device[key]
