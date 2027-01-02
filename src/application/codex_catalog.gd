class_name CodexCatalog
extends RefCounted
## Every entry the Codex lists, read from the content (ContentRepository), so new cards, enemies,
## bosses and biomes appear without code (NB1 / NB2's biomes land on the Biomes page by their data alone).
## - Cards: the items, abilities and stat cards, minus the v0.6 cards `data/wand/migration.tres` retires and the
##   starting weapons (they are never a card). Sections (in this order): the Gun pool (wand cards that need the Gun),
##   the Blade pool, the shared pool (the other wand cards), the triggers, the legendary cards (legendary-rarity
##   items: the unique triggers), the stat cards, the utilities (Blink, Aegis), other abilities, and the passives
##   (the v0.5 items outside the wand that are still offered; WAND.md "Not in the table").
## - Enemies, bosses and biomes: every definition of their category. the Bosses page has a second
##   section, the final boss's bodies (FinalBossDefinition, in the run's order), after the floors' bosses.
## Each entry is a Dictionary: page, id, section, name_key, desc_key, and by page: type (WorldReader.CARD_*), rarity
## (0 common, 1 rare, 2 epic, 3 legendary), leveled (it levels 1–5), alt_name_key (the Gun face of a two-faced
## card), desc_permille (a stat card's numbers at common rarity, per mille, for its sentence's %s), kind (an enemy's
## or boss's actor kind), palette (a biome's colours, ground first).
## The order inside a section is the content's (by id). Pure reads; nothing here touches a run.

const SECTIONS := {
	&"cards":
	[
		&"gun",
		&"blade",
		&"shared",
		&"triggers",
		&"legendary",
		&"stats",
		&"utilities",
		&"abilities",
		&"spells",
		&"passives",
		&"starbound",  # v0.10.5 W3-P10f
		&"constellations",
		&"relics",  # The relics (the City's Heart)
	],
	&"enemies": [&"enemies"],
	&"bosses": [&"bosses", &"final"],
	&"biomes": [&"biomes"],
	&"lore": [&"lore", &"ledger"],
}
## The Starbound cards and the Constellations (G1 §B, §C). A Starbound card is listed from its
## ItemDefinition when the content has one (item_section), else from this list; a Constellation is a run rule, not
## content, so its entries are always this list (icon `icon_<id>.png`, falling back to `icon_unknown`).
const STARBOUND_IDS: Array[StringName] = [
	&"starbound_arc_jump",
	&"starbound_rising_edge",
	&"starbound_echo_cast",
	&"starbound_fervour",
	&"starbound_detonation",
]
const CONSTELLATION_IDS: Array[StringName] = [
	&"const_prism",
	&"const_twin_star",
	&"const_glass_sky",
	&"const_starfall",
	&"const_meteor",
	&"const_deep_wounds",
	&"const_supernova",
	&"const_hunters_sky",
]
const WAND_TAG := "wand"
const TRIGGER_TAG := "trigger"

## The Rune Archive's collectibles, in shelf order (CollectibleBook.defs; the Codex's Collectibles page).
var collectibles: Array[CollectibleDefinition] = []
var _entries := {}
var _index := {}
## Actor kind -> enemy id, and -> boss id (the recorder's per-tick lookups).
var _enemy_kinds := {}
var _boss_kinds := {}


func _init() -> void:
	for page: StringName in CodexStore.PAGES:
		_entries[page] = []


## The catalog of `repo` (the shipped content: ContentRepository.load_all()).
static func build(repo: ContentRepository) -> CodexCatalog:
	var c := CodexCatalog.new()
	var retired := retired_ids(repo)
	var sorted := {}
	for s: StringName in SECTIONS[&"cards"]:
		sorted[s] = []
	for def: ItemDefinition in repo.all_of(&"items"):
		if not retired.has(def.id):
			sorted[item_section(def)].append(_item_entry(def))
	for def: AbilityDefinition in repo.all_of(&"ability"):
		if retired.has(def.id) or def.start_weapon != &"":
			continue
		var util := def.tags.has(&"utility")
		sorted[&"utilities" if util else &"abilities"].append(_ability_entry(def, util))
	for def: SpellDefinition in repo.all_of(&"spells"):
		var entry := _run_rule_entry(&"spells", def.id, 1)
		(
			entry
			. merge(
				{
					"name_key": def.name_key,
					"desc_key": def.desc_key,
					"type": Offers.SPELL,
					"leveled": true,
				},
				true
			)
		)
		sorted[&"spells"].append(entry)
	for k in RunPowers.IDS.size():
		var id := RunPowers.IDS[k]
		var entry := _run_rule_entry(&"passives", id, 1)
		var key := "POWER_" + String(id).to_upper()
		(
			entry
			. merge(
				{
					"name_key": StringName(key),
					"desc_key": StringName(key + "_DESC"),
					"type": Offers.POWER,
					"leveled": true,
					"gain_key": StringName(key + "_GAIN"),
					"unit": RunPowers.UNIT[k],
				},
				true
			)
		)
		sorted[&"passives"].append(entry)
	for recipe in FusionRecipes.ROWS.size():
		var gun := FusionRecipes.gun(recipe)
		var section := &"gun" if gun else &"blade"
		var entry := _run_rule_entry(section, FusionRecipes.id(recipe), Offers.LEGENDARY)
		entry.name_key = FusionRecipes.key(recipe)
		entry.category = AttackSlots.FREE
		entry.leveled = true
		var names: Array[StringName] = []
		for part: StringName in [FusionRecipes.primary(recipe), FusionRecipes.secondary(recipe)]:
			var ingredient := repo.get_def(&"items", part) as ItemDefinition
			if ingredient != null:
				if part == FusionRecipes.primary(recipe):
					var categories := ItemDefinition.SLOT_CATEGORIES
					entry.category = maxi(0, categories.find(ingredient.slot_category))
				var use_alt := gun and ingredient.name_key_gun != &""
				names.append(ingredient.name_key_gun if use_alt else ingredient.name_key)
		if names.size() == 2:
			entry.ingredients = names
			entry.gain_key = FusionRecipes.key(recipe, "_UP")
		sorted[section].append(entry)
	for def: StatCardDefinition in repo.all_of(&"stat_card"):
		sorted[&"stats"].append(_stat_entry(def))
	for id: StringName in STARBOUND_IDS:
		if repo.get_def(&"items", id) == null:
			sorted[&"starbound"].append(_run_rule_entry(&"starbound", id, 2))
	for id: StringName in CONSTELLATION_IDS:
		sorted[&"constellations"].append(_run_rule_entry(&"constellations", id, 3))
	for def: RelicDefinition in repo.all_of(&"relic"):  # v0.11.0 O14b
		sorted[&"relics"].append(_relic_entry(def))
	for s: StringName in SECTIONS[&"cards"]:
		for e: Dictionary in sorted[s]:
			c._add(e)
	for def: EnemyDefinition in repo.all_of(&"enemies"):
		(
			c
			. _add(
				{
					"page": &"enemies",
					"section": &"enemies",
					"id": def.id,
					"name_key": def.name_key,
					"desc_key": def.desc_key,
					"kind": ContentCompiler.enemy_kind(def),
					"behaviour": def.behaviour_id,
					"weak_to": def.weak_to,  # The matchup (CodexView.matchup_text)
					"resists": def.resists,
				}
			)
		)
	for def: BossDefinition in repo.all_of(&"bosses"):
		(
			c
			. _add(
				{
					"page": &"bosses",
					"section": &"bosses",
					"id": def.id,
					"name_key": def.name_key,
					"desc_key": def.desc_key,
					"kind": int(ContentCompiler.BOSS_KINDS.get(def.id, -1)),
				}
			)
		)
	for def: BossDefinition in _final_bodies(repo):  # v0.8.0 FB1
		(
			c
			. _add(
				{
					"page": &"bosses",
					"section": &"final",
					"id": def.id,
					"name_key": def.name_key,
					"desc_key": def.desc_key,
					"kind": int(ContentCompiler.BOSS_KINDS.get(def.id, -1)),
				}
			)
		)
	for def: BiomeDefinition in repo.all_of(&"biomes"):
		var palette: Array[Color] = []
		for k in BiomeDefinition.PALETTE_KEYS:
			palette.append(def.palette.get(k, Color.GRAY))
		(
			c
			. _add(
				{
					"page": &"biomes",
					"section": &"biomes",
					"id": def.id,
					"name_key": def.name_key,
					"desc_key": def.desc_key,
					"palette": palette,
				}
			)
		)
	for id: StringName in CodexStore.LORE_IDS + CodexStore.LEDGER:
		(
			c
			. _add(
				{
					"page": &"lore",
					"section": &"ledger" if id in CodexStore.LEDGER else &"lore",
					"id": id,
					"name_key": StringName("LORE_%s_TITLE" % String(id).to_upper()),
					"desc_key": StringName("LORE_%s" % String(id).to_upper()),
					"always": CodexStore.LORE_ALWAYS.has(id),
				}
			)
		)
	c.collectibles = CollectibleBook.defs(repo)  # v0.9.0 CL
	return c


## The final boss's bodies in the run's order (RunDefinition.final_bosses), then any other by id.
static func _final_bodies(repo: ContentRepository) -> Array:
	var out := []
	var run: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	if run != null:
		for id: StringName in run.final_bosses:
			var d := repo.get_def(&"final_bosses", id)
			if d != null:
				out.append(d)
	for d: ContentDef in repo.all_of(&"final_bosses"):
		if not out.has(d):
			out.append(d)
	return out


## The ids `data/wand/migration.tres` retires (never offered again, so never listed).
static func retired_ids(repo: ContentRepository) -> Dictionary:
	# Spiral's card remains loadable in pre-pact runs, but cannot be found as a card.
	var out := {&"gun_spiral": true}
	for d: ContentDef in repo.all_of(&"wand"):
		if d is WandMigrationDefinition:
			for id in (d as WandMigrationDefinition).old_ids:
				out[id] = true
	return out


## The Cards page section of an item.
static func item_section(def: ItemDefinition) -> StringName:
	if STARBOUND_IDS.has(def.id):
		return &"starbound"
	if def.rarity == ItemDefinition.Rarity.LEGENDARY:
		return &"legendary"
	if def.tags.has(TRIGGER_TAG):
		return &"triggers"
	if def.tags.has(WAND_TAG):
		match def.requires_weapon:
			&"gun":
				return &"gun"
			&"blade":
				return &"blade"
		return &"shared"
	return &"passives"


## A Starbound card or Constellation listed without a definition: the keys are STARBOUND_<ID> / CONST_<NAME> (+ _DESC).
static func _run_rule_entry(section: StringName, id: StringName, rarity: int) -> Dictionary:
	var key := String(id).to_upper()
	return {
		"page": &"cards",
		"section": section,
		"id": id,
		"name_key": StringName(key),
		"alt_name_key": &"",
		"desc_key": StringName(key + "_DESC"),
		"type": Offers.MOD,
		"rarity": rarity,
		"leveled": false,
	}


## A relic (RelicDefinition), legendary: one in the whole game, held once a run.
static func _relic_entry(def: RelicDefinition) -> Dictionary:
	return {
		"page": &"cards",
		"section": &"relics",
		"id": def.id,
		"name_key": def.name_key,
		"alt_name_key": &"",
		"desc_key": def.desc_key,
		"type": Offers.MOD,
		"rarity": 3,
		"leveled": false,
	}


static func _item_entry(def: ItemDefinition) -> Dictionary:
	return {
		"page": &"cards",
		"section": item_section(def),
		"id": def.id,
		"name_key": def.name_key,
		"alt_name_key": def.name_key_gun,
		"desc_key": def.desc_key,
		"type": Offers.MOD,
		"rarity": ItemTable.tier_of(int(def.rarity)),  # The four tiers in order
		"category": maxi(0, ItemDefinition.SLOT_CATEGORIES.find(def.slot_category)),  # Its role
		"leveled": def.tags.has(WAND_TAG),
	}


static func _ability_entry(def: AbilityDefinition, utility: bool) -> Dictionary:
	return {
		"page": &"cards",
		"section": &"utilities" if utility else &"abilities",
		"id": def.id,
		"name_key": def.name_key,
		"alt_name_key": &"",
		"desc_key": def.desc_key,
		"type": Offers.ABILITY,
		"rarity": int(def.rarity),
		"leveled": true,
	}


static func _stat_entry(def: StatCardDefinition) -> Dictionary:
	var nums := PackedInt32Array()
	if not def.amounts.is_empty():
		nums.append(int(round(def.amounts[0] * 10.0)))
	if not def.side.is_empty():
		nums.append(int(round(def.side[0] * 10.0)))
	return {
		"page": &"cards",
		"section": &"stats",
		"id": def.id,
		"name_key": def.name_key,
		"alt_name_key": &"",
		"desc_key": def.desc_key,
		"desc_permille": nums,
		"type": Offers.STAT,
		"rarity": 0,
		"leveled": false,
	}


func _add(e: Dictionary) -> void:
	var page: StringName = e["page"]
	_entries[page].append(e)
	_index["%s/%s" % [page, e["id"]]] = e
	if page == &"enemies" and not _enemy_kinds.has(e["kind"]):
		_enemy_kinds[e["kind"]] = e["id"]
	elif page == &"bosses" and int(e["kind"]) >= 0:
		_boss_kinds[e["kind"]] = e["id"]


## A page's entries, section by section.
func entries(page: StringName) -> Array:
	return _entries.get(page, [])


## A page's entries in one section.
func section_entries(page: StringName, section: StringName) -> Array:
	return entries(page).filter(func(e: Dictionary) -> bool: return e["section"] == section)


## The sections of a page that have entries, in order.
func sections(page: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for s: StringName in SECTIONS.get(page, []):
		if not section_entries(page, s).is_empty():
			out.append(s)
	return out


func has(page: StringName, id: StringName) -> bool:
	return _index.has("%s/%s" % [page, id])


func entry(page: StringName, id: StringName) -> Dictionary:
	return _index.get("%s/%s" % [page, id], {})


func size(page: StringName) -> int:
	return entries(page).size()


## The enemy id of actor kind `kind` (&"" when none).
func enemy_of_kind(kind: int) -> StringName:
	return _enemy_kinds.get(kind, &"")


## The actor kinds (kind -> true) whose enemy entry `store` has unlocked.
func known_kinds(store: CodexStore) -> Dictionary:
	var out := {}
	for kind: int in _enemy_kinds:
		if store.is_unlocked(&"enemies", _enemy_kinds[kind]):
			out[kind] = true
	return out


## The boss id of actor kind `kind` (&"" when none).
func boss_of_kind(kind: int) -> StringName:
	return _boss_kinds.get(kind, &"")


## Collectible `id` (null when the content has none of that id).
func collectible(id: StringName) -> CollectibleDefinition:
	for d in collectibles:
		if d.id == id:
			return d
	return null
