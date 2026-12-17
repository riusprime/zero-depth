extends RefCounted
## The frame probe's build (scripts/checks/frame_probe.gd): which cards the Gun is given before the measured fight.
## Probe-only, never loaded by the game.
## By default the Gun gets BUILD_KEYS at BUILD_LEVEL; --heavy adds HEAVY_KEYS at HEAVY_LEVEL.
## --cards=<id[:level],id[:level],...> grants exactly the named cards instead of BUILD_KEYS (item or ability ids as in
## data/items and data/abilities, level BUILD_LEVEL when none is given), so a scene can be "Gun + Ring" alone;
## --cards=none is the Gun alone:
##   ... -s scripts/checks/frame_probe.gd -- --cards=gun_ring
##   ... -s scripts/checks/frame_probe.gd -- --cards=gun_ring,gun_seekers,storm_core:5
## A card that is not in the catalog, that the Gun can't use, or whose grant does not take (the card is not held
## afterwards) is an error: the probe reports it and quits with a non-zero code instead of measuring another build.

## [name_key] of the cards granted at BUILD_LEVEL: Gun forms and two elements (fire and lightning).
const BUILD_KEYS: Array[StringName] = [
	&"ITEM_GUN_GLAIVE",
	&"ITEM_GUN_RING",
	&"ITEM_SPLIT_SHOT",
	&"ITEM_EMBER_CORE",
	&"ITEM_STORM_CORE",
]
const BUILD_LEVEL := 3
## The extra cards of --heavy, at HEAVY_LEVEL.
const HEAVY_KEYS: Array[StringName] = [
	&"ITEM_GUN_TWIN",
	&"ITEM_HALO_SHOT",
	&"ITEM_GUN_RAPID_FIRE",
	&"ITEM_WILDFIRE",
	&"ITEM_CHAIN_BLAST",
	&"ITEM_GUN_RUNE_EXPLOSION",
]
const HEAVY_LEVEL := 5

## Legal card levels, each form in its own run. No explosion cards.
const LOADOUTS := [
	"gun_twin:3,split_shot:3,gun_rapid_fire:1",
	"gun_wisps:1,gun_twin:3,split_shot:3,gun_rapid_fire:1",
	"gun_seekers:1,gun_twin:3,split_shot:3,gun_rapid_fire:1,venom_core:3",
]
var matrix := false
var heavy := false  # --heavy
var cards: PackedStringArray = []  # --cards, as given ("none": the Gun alone)
var exact := false  # --cards was given
## The report's build line: every card asked for, with its level, or why it is missing.
var names: PackedStringArray = []
var _shots := PackedInt32Array()
var _special := PackedInt32Array()
var _case := 0
var _taken: Array[int] = []


## Takes the option `s` (without its "--"); false when it is not one of this file's.
func parse(s: String) -> bool:
	if s == "projectiles":
		matrix = true
	elif s == "heavy":
		heavy = true
	elif s.begins_with("cards="):
		exact = true
		cards = s.trim_prefix("cards=").split(",", false)
		if cards.has("none"):
			cards.remove_at(cards.find("none"))
	else:
		return false
	return true


## The report's description of the build.
func describe() -> String:
	var what := (
		"requested cards, replacements marked"
		if exact
		else "requested level %d (Glaive, Ring, Split, fire core, lightning core)" % BUILD_LEVEL
	)
	return (
		"build: Gun + "
		+ ", ".join(names)
		+ "  ("
		+ what
		+ (" + --heavy requested level %d" % HEAVY_LEVEL if heavy else "")
		+ ")"
	)


## Grants the build through the Playground's own take. Returns the errors (empty: every card is held).
func grant(api: PlaygroundApi) -> PackedStringArray:
	names.clear()
	_taken.clear()
	var errors: PackedStringArray = []
	if not exact:
		_grant_keys(api, BUILD_KEYS, BUILD_LEVEL, errors)
	else:
		for c in cards:
			var p := c.split(":", false)
			var level := int(p[1]) if p.size() > 1 else BUILD_LEVEL
			var code := _code_of(api.world, StringName(p[0]))
			_take(api, code, String(p[0]), level, errors)
	if heavy:
		_grant_keys(api, HEAVY_KEYS, HEAVY_LEVEL, errors)
	if not errors.is_empty():
		return errors
	# A later card can replace an earlier card of the same category.
	for i in _taken.size():
		var code := _taken[i]
		if not BuildSlots.held(api.world, code):
			if matrix:
				errors.append("replaced card: " + names[i])
			names[i] += " (replaced)"
		elif matrix and CardLevels.level(api.world, code) != int(cards[i].get_slice(":", 1)):
			errors.append("wrong level: " + names[i])
	return errors


func _grant_keys(
	api: PlaygroundApi, keys: Array[StringName], level: int, errors: PackedStringArray
) -> void:
	var codes := {}
	for e: Dictionary in api.catalog():
		if keys.has(e["name_key"]):
			codes[e["name_key"]] = int(e["code"])
	for k in keys:
		_take(api, int(codes.get(k, -1)), String(k), level, errors)


## One card in, checked: the grant must say yes and the card must be held after it.
func _take(
	api: PlaygroundApi, code: int, label: String, level: int, errors: PackedStringArray
) -> void:
	if code < 0:
		names.append("%s (NOT IN THE CATALOG)" % label)
		errors.append("%s is not a card the Gun can be given here" % label)
		return
	var ok := api.grant_now(code, level)
	if not ok or not BuildSlots.held(api.world, code):
		names.append("%s (GRANT FAILED)" % label)
		errors.append(
			"%s: grant_now said %s, held %s" % [label, ok, BuildSlots.held(api.world, code)]
		)
		return
	_taken.append(code)
	var actual := CardLevels.level(api.world, code) if Offers.type_of(code) == Offers.MOD else level
	names.append("%s L%d" % [label, actual])


## The Offers code of the item or ability `id` in the catalog (usable by this build), or -1.
static func _code_of(w: World, id: StringName) -> int:
	for k in w.item_tables.size():
		if w.item_tables[k].id == id:
			return k if ItemPool.usable(w, k) else -1
	for a in w.ability_tables.size():
		if w.ability_tables[a].id == id:
			return Offers.ability_code(a)
	return -1


func prepare(biomes: Array, weapon: StringName) -> bool:
	if heavy or exact or biomes.size() != 1 or weapon != &"gun":
		push_error("--projectiles needs one biome and the Gun, without --heavy or --cards")
		return false
	biomes.resize(LOADOUTS.size())
	biomes.fill(biomes[0])
	return true


func select_case(index: int) -> void:
	_shots.clear()
	_special.clear()
	if matrix:
		_case = index
		parse("cards=" + LOADOUTS[index])


func sample(reader: WorldReader) -> void:
	var total := 0
	var special := 0
	for i in reader.projectile_count():
		if reader.projectile_team(i) != 0:
			continue
		total += 1
		if _case == 1 and reader.projectile_is_wisp(i):
			special += 1
		elif _case == 2 and reader.projectile_is_dart(i):
			special += 1
	_shots.append(total)
	_special.append(special)


func counts() -> String:
	return (
		"player_shots %s %s %s"
		% [_stats(_shots), ["", "wisp_shots", "darts"][_case], _stats(_special) if _case else ""]
	)


static func _stats(values: PackedInt32Array) -> String:
	var total := 0
	var peak := 0
	for v in values:
		total += v
		peak = maxi(peak, v)
	return "mean=%.2f peak=%d" % [total / maxf(values.size(), 1), peak]


func tag(enemies: int, default_count: int) -> String:
	var suffix := "_heavy%d" % enemies if heavy or enemies != default_count else ""
	if exact:
		suffix += (
			"_cards-" + ("-".join(cards).replace(":", "L") if not cards.is_empty() else "none")
		)
	return suffix


## Shared by the rendered and headless combat probes. Spawn order is part of the workload.
static func top_up(
	api: PlaygroundApi, enemies: int, only := -1, kind_list: Array[int] = [], hp_permille := 1000
) -> void:
	var w := api.world
	var alive := 0
	var a := w.actors
	for i in a.ids.size():
		if a.teams[i] == ActorStore.TEAM_ENEMY and a.dead[i] == 0 and a.hp[i] > 0:
			alive += 1
	var p := w.player_pos()
	var kinds := api.enemy_choices()
	if kinds.is_empty():
		return
	var tries := 0
	while alive < enemies and tries < maxi(80, enemies * 3):
		tries += 1
		var ang := float(tries * 137) * 0.0174533 + float(w.tick) * 0.01
		var dist := 7.0 + float((tries * 53) % 6)
		var kind: int = kinds[(tries + alive) % kinds.size()]["kind"] if only < 0 else only
		if not kind_list.is_empty():
			kind = kind_list[(tries + alive) % kind_list.size()]
		if api.place_enemy_now(kind, p + Vector2(cos(ang), sin(ang)) * dist):
			alive += 1
			if hp_permille != 1000:  # a later floor's toughness: statuses stack as they do there
				var last := a.ids.size() - 1
				a.max_hp[last] = a.max_hp[last] * hp_permille / 1000
				a.hp[last] = a.max_hp[last]
