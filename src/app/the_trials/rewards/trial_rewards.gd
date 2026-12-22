extends RefCounted
## Run-local draft ledger. The arena owns this object. Views can preview a card without
## rolling it again or spending a Crown. Reward rolls never advance a combat stream.

const CYCLE := 6
const SHOP_INTERVAL := 3
const RELIC_INTERVAL := 4
const MAX_BONUS_RELICS := 5
const SPELL_CAP := 5
const PAYOUT := 3
const MAX_CHANCE := 950
const PRICES := [3, 7, 16]
const STARTERS: Array[StringName] = [&"thorn_guard", &"pilgrims_thread", &"storm_quill"]
const STARTER_MUTATIONS := {
	&"thorn_guard": &"heartbloom", &"pilgrims_thread": &"fork", &"storm_quill": &"rapid_conduit"
}
const BONUS_RELICS: Array[StringName] = [
	&"first_light",
	&"dusk_mirror",
	&"ruby_heart",
	&"glass_star",
	&"storm_dial",
	&"void_boots",
	&"iron_vow",
	&"spark_engine",
	&"choir_bell"
]
const RELICS := STARTERS + BONUS_RELICS
const SPELL_OFFER := 2
const SCHOOLS: Array[StringName] = [&"fire", &"ice", &"lightning", &"venom", &"bleed"]
const FIRE: Array[StringName] = [
	&"fireball", &"meteor", &"burning_ground", &"cinder_wheel", &"furnace_wall"
]
const ICE: Array[StringName] = [
	&"frost_nova", &"ice_lances", &"blizzard", &"hail_volley", &"glacier_gate"
]
const LIGHTNING: Array[StringName] = [
	&"sky_strike", &"static_field", &"ball_lightning", &"arc_lash", &"thunderstep"
]
const VENOM: Array[StringName] = [
	&"venom_orb", &"toxic_cloud", &"spitter_vine", &"acid_fan", &"blight_bloom"
]
const BLEED: Array[StringName] = [
	&"blood_thorns", &"hemorrhage", &"leech", &"crescent_blades", &"red_thread"
]
const SCHOOL_SPELLS := [FIRE, ICE, LIGHTNING, VENOM, BLEED]
const SPELLS := FIRE + ICE + LIGHTNING + VENOM + BLEED
const PROJECTILES: Array[StringName] = [
	&"fireball",
	&"venom_orb",
	&"ice_lances",
	&"acid_fan",
	&"hail_volley",
	&"crescent_blades",
	&"spitter_vine"
]
const MUTATIONS := {
	&"fork": &"fireball",
	&"afterburn": &"fireball",
	&"still_image": &"frost_nova",
	&"ice_bridge": &"frost_nova",
	&"slingshot": &"ball_lightning",
	&"live_wire": &"ball_lightning",
	&"bait": &"meteor",
	&"second_sky": &"meteor",
	&"rapid_conduit": &"sky_strike",
	&"storm_chain": &"sky_strike",
	&"heartbloom": &"blood_thorns",
	&"thorn_fence": &"blood_thorns",
	&"crosscut": &"ice_lances",
	&"ice_return": &"ice_lances",
	&"corrosive_pull": &"venom_orb",
	&"toxic_burst": &"venom_orb",
	&"static_tide": &"static_field",
	&"chain_field": &"static_field",
	&"storm_eye": &"blizzard",
	&"deep_freeze": &"blizzard",
	&"firewalk": &"burning_ground",
	&"solar_flare": &"burning_ground",
	&"bellows": &"cinder_wheel",
	&"shooting_star": &"cinder_wheel",
	&"fire_cage": &"furnace_wall",
	&"backdraft": &"furnace_wall",
	&"broadside": &"hail_volley",
	&"shatter": &"hail_volley",
	&"avalanche": &"glacier_gate",
	&"icefall": &"glacier_gate",
	&"long_arc": &"arc_lash",
	&"feedback": &"arc_lash",
	&"aftershock": &"thunderstep",
	&"forked_path": &"thunderstep",
	&"miasma": &"toxic_cloud",
	&"slipstream": &"toxic_cloud",
	&"acid_bite": &"spitter_vine",
	&"bloom_shot": &"spitter_vine",
	&"runoff": &"acid_fan",
	&"splashback": &"acid_fan",
	&"seedbed": &"blight_bloom",
	&"early_bloom": &"blight_bloom",
	&"contagion": &"hemorrhage",
	&"rupture": &"hemorrhage",
	&"blood_trail": &"leech",
	&"crimson_ward": &"leech",
	&"homing_moon": &"crescent_blades",
	&"eclipse": &"crescent_blades",
	&"close_knit": &"red_thread",
	&"sever": &"red_thread",
}
const ATTRIBUTES: Array[StringName] = [
	&"max_hp",
	&"damage",
	&"spell_cooldown",
	&"dash_cooldown",
	&"move_speed",
	&"spell_damage",
	&"attack_speed",
	&"crit_chance",
	&"crit_damage",
	&"armour",
	&"regen",
	&"area",
	&"luck",
	&"extra_projectile"
]
const WEAPON_STATS := [
	&"damage", &"attack_speed", &"crit_chance", &"crit_damage", &"area", &"extra_projectile"
]
const MAX_RANK := {
	&"spell_cooldown": 4,
	&"dash_cooldown": 4,
	&"move_speed": 4,
	&"attack_speed": 6,
	&"crit_chance": 8,
	&"crit_damage": 8,
	&"armour": 5,
	&"regen": 4,
	&"area": 4
}
const HP := 20
const DAMAGE := 20
const SPELL_CD := 10
const DASH_CD := 10
const SPEED := 10
const SPELL_POWER := 25
const SPELL_RANK_POWER := 25
const HASTE := 25
const CRIT_CHANCE := 10
const CRIT_DAMAGE := 35
const ARMOUR := 7
const REGEN := 1
const AREA := 12
const VALUES := {
	&"max_hp": HP,
	&"damage": DAMAGE,
	&"spell_cooldown": SPELL_CD,
	&"dash_cooldown": DASH_CD,
	&"move_speed": SPEED,
	&"spell_damage": SPELL_POWER,
	&"attack_speed": HASTE,
	&"crit_chance": CRIT_CHANCE,
	&"crit_damage": CRIT_DAMAGE,
	&"armour": ARMOUR,
	&"regen": REGEN,
	&"area": AREA,
}
## Stat cards hold the actual points shown. The fourth value belongs to the gold
## legendary tier (index 4 in PickSlot). Tier 3 is reserved for magic.
const CARD_POINTS := {
	&"max_hp": [20, 32, 48, 65],
	&"damage": [20, 32, 48, 65],
	&"spell_cooldown": [5, 8, 12, 15],
	&"dash_cooldown": [5, 8, 12, 15],
	&"move_speed": [5, 8, 12, 15],
	&"spell_damage": [25, 40, 60, 80],
	&"attack_speed": [20, 30, 45, 60],
	&"crit_chance": [8, 12, 16, 20],
	&"crit_damage": [30, 45, 65, 90],
	&"armour": [5, 8, 12, 15],
	&"regen": [1, 2, 3, 4],
	&"area": [8, 12, 16, 24],
	&"extra_projectile": [40, 55, 70, 85],
	&"luck": [5, 8, 12, 15],
}
## A legendary purchase applies actual attribute ranks. Its description and
## eligibility both use these amounts. Uncapped bundles keep late shops varied.
const LEGENDARY := {
	&"starfire": {&"spell_damage": 4},
	&"royal_edge": {&"damage": 4},
	&"equinox": {&"damage": 2, &"spell_damage": 2},
	&"ironheart": {&"max_hp": 2, &"armour": 2, &"regen": 1},
	&"twin_fangs": {&"damage": 2, &"attack_speed": 2, &"area": 1},
	&"hunters_eye": {&"crit_chance": 2, &"crit_damage": 3},
	&"timeweaver": {&"dash_cooldown": 2, &"spell_cooldown": 2, &"move_speed": 1},
}

var wave := 0
var crowns := 0
var luck := 0
var spells: Array[StringName] = []
var relics: Array[StringName] = []
var mutations: Array[StringName] = []
var upgrades := {}
var spell_ranks := {}
var phase := &"relic"
var offers: Array[Offer] = []
var roll_won := false
var curse_lifted := false
var extra_shots := PackedInt32Array()
var school_offers: Array[Offer] = []
var default_school := -1
var _partial := {}
var _before_shop: Offer
var _rolls: RngStream
var _qualities: RngStream
var _cards: RngStream
var _stock: RngStream
var _altars: RngStream
var _schools: RngStream
var _stats: RngStream
var _bonus: RngStream
var _rotation: Array[StringName] = [&"ice", &"venom"]
var _school_bags := {}
var _previous_spell := {}
var _opening: Array[StringName] = [&"move_speed", &"spell_cooldown", &"extra_projectile"]
var _stat_bag: Array[StringName] = ATTRIBUTES.duplicate()
var _last_stat := &""
var _last_mutation := &""
var _last_weapon := &""
var _last_rank := &""
var _rank_bag: Array[StringName] = []
var _last_focus := &""
var _last_legend := &""
var _reserved := &""
var _fresh := &""
var _rare_seen := false
var _last_epic := 0


class Offer:
	extends RefCounted

	var id: StringName
	var tier: int
	var price: int
	## Points for stats, bonus shot damage for Extra Projectile, ranks for spells.
	var amount: int

	func _init(key: StringName, rarity := 0, cost := 0, ranks := 1) -> void:
		id = key
		tier = rarity
		price = cost
		amount = ranks
		if key in CARD_POINTS:
			amount = CARD_POINTS[key][3 if rarity == 4 else rarity]


func _init(run_seed: int) -> void:
	_rolls = RngStream.derive(run_seed, "trial_rolls")
	_qualities = RngStream.derive(run_seed, "trial_quality")
	_cards = RngStream.derive(run_seed, "trial_draft")
	_stock = RngStream.derive(run_seed, "trial_stock")
	_altars = RngStream.derive(run_seed, "trial_altars")
	_schools = RngStream.derive(run_seed, "trial_schools")
	_stats = RngStream.derive(run_seed, "trial_attributes")
	_bonus = RngStream.derive(run_seed, "trial_bonus")
	for id in STARTERS:
		offers.append(Offer.new(id, 2))


func pending() -> bool:
	return not offers.is_empty()


## Bundles and test presets use whole ranks. Preserve exact card points that
## fall between two ranks, so the preview and applied values always agree.
func stat(id: StringName) -> int:
	if id == &"luck":
		return luck
	if id == &"extra_projectile":
		return extra_shots.size()
	return int(upgrades.get(id, 0)) * int(VALUES[id]) + int(_partial.get(id, 0))


## The free pick is in the ledger when the shop opens. Combat stats still
## describe the previous phase until the player buys something or leaves.
func pending_points(id: StringName) -> int:
	return _before_shop.amount if _before_shop and _before_shop.id == id else 0


func extra_hp() -> int:
	return stat(&"max_hp")


func weapon_multiplier() -> float:
	return 1.0 + stat(&"damage") / 100.0


func spell_cooldown_multiplier() -> float:
	return 1.0 - stat(&"spell_cooldown") / 100.0


func dash_cooldown_multiplier() -> float:
	return 1.0 - stat(&"dash_cooldown") / 100.0


func speed_multiplier() -> float:
	return 1.0 + stat(&"move_speed") / 100.0


func spell_multiplier() -> float:
	return 1.0 + stat(&"spell_damage") / 100.0


func spell_rank(spell: StringName) -> int:
	return int(spell_ranks.get(spell, 0))


## Completing both mutations on the same spell rewards a focused build.
## Previewing the second card uses this same check before the choice is made.
func mastered(spell: StringName, preview: StringName = &"") -> bool:
	var count := 0
	for id: StringName in MUTATIONS:
		if MUTATIONS[id] == spell and (id == preview or id in mutations):
			count += 1
	return count >= 2


## Luck is a point total. Only the ledger converts it into odds, in thousandths.
## Five points have the same weight as the original common card.
func _roll_permille() -> int:
	return mini(MAX_CHANCE, 200 + 10 * luck)


func _rare_permille(at_wave: int) -> int:
	return mini(MAX_CHANCE, 100 + 2 * at_wave * luck)


func _luck_can_help() -> bool:
	return _roll_permille() < MAX_CHANCE or _rare_permille(wave + 1) < MAX_CHANCE


## School previews are part of the dealt hand. Browsing them never spends a
## Crown, advances a stream, or changes the live loadout.
func clear_wave(cleared: int, cursed := false) -> bool:
	if pending() or cleared != wave + 1:
		return false
	wave = cleared
	curse_lifted = cursed
	crowns += PAYOUT
	roll_won = _rolls.chance_permille(_roll_permille())
	phase = &"draft"
	var tier := _quality(_qualities)
	var build_tier := _quality(_qualities)
	if wave >= 3 and not _rare_seen:
		tier = maxi(1, tier)
	if cursed or (wave >= 9 and wave - _last_epic >= 6):
		tier = maxi(2, tier)
	_deal(tier, build_tier)
	for offer in offers:
		if offer.id not in ATTRIBUTES:
			continue
		if offer.tier >= 1:
			_rare_seen = true
		if offer.tier >= 2:
			_last_epic = wave
	return true


func _quality(rng: RngStream) -> int:
	# A single draw keeps higher Luck strictly beneficial on a given roll.
	var rare := mini(MAX_CHANCE, _rare_permille(wave) + mini(250, wave * 5))
	var epic := rare * 3 / 10 + mini(60, wave * 2)
	var roll := rng.range_int(0, 999)
	if roll < epic * 15 / 100:
		return 4
	if roll < epic:
		return 2
	return 1 if roll < rare else 0


func can_choose(index: int) -> bool:
	if index == -1:
		return phase == &"shop"
	return index >= 0 and index < offers.size() and offers[index].price <= crowns


func choose(index: int, school := -1) -> bool:
	if not can_choose(index):
		return false
	if (
		school != -1
		and (
			phase != &"draft"
			or index != SPELL_OFFER
			or school < 0
			or school >= school_offers.size()
		)
	):
		return false
	var open_shop := phase == &"draft" and wave % SHOP_INTERVAL == 0
	_before_shop = null
	if index >= 0:
		var pick := offers[index] if school == -1 else school_offers[school]
		crowns -= pick.price
		_grant(pick)
		if open_shop and pick.id in ATTRIBUTES:
			_before_shop = pick
	school_offers.clear()
	if spells.size() >= SPELL_CAP:
		default_school = -1
	offers.clear()
	if open_shop:
		phase = &"shop"
		_shop()
	elif (
		phase in [&"draft", &"shop"]
		and wave % RELIC_INTERVAL == 0
		and relics.size() - 1 < MAX_BONUS_RELICS
	):
		phase = &"bonus_relic"
		var pool: Array[StringName] = BONUS_RELICS.duplicate()
		for id in relics:
			pool.erase(id)
		if stat(&"crit_chance") == 0:
			pool.erase(&"storm_dial")
		for _i in 3:
			offers.append(Offer.new(_draw(pool, _altars), 2))
	else:
		phase = &""
	return true


func _grant(pick: Offer) -> void:
	var id := pick.id
	if id in RELICS:
		relics.append(id)
		if id in STARTER_MUTATIONS:
			var mutation: StringName = STARTER_MUTATIONS[id]
			_fresh = MUTATIONS[mutation]
			spells.append(_fresh)
			mutations.append(mutation)
	elif id in LEGENDARY:
		for key: StringName in LEGENDARY[id]:
			upgrades[key] = int(upgrades.get(key, 0)) + int(LEGENDARY[id][key])
	elif id in SPELLS:
		if id in spells:
			spell_ranks[id] = spell_rank(id) + pick.amount
		elif spells.size() < SPELL_CAP:
			spells.append(id)
			_fresh = id
	elif id in MUTATIONS:
		mutations.append(id)
	elif id == &"luck":
		luck += pick.amount
	elif id == &"extra_projectile":
		extra_shots.append(pick.amount)
	else:
		var total := stat(id) + pick.amount
		upgrades[id] = total / int(VALUES[id])
		_partial[id] = total % int(VALUES[id])


func _available_mutations(for_spell := &"") -> Array[StringName]:
	var pool: Array[StringName] = []
	for id: StringName in MUTATIONS:
		if for_spell != &"" and MUTATIONS[id] != for_spell:
			continue
		if id == &"rupture" and stat(&"crit_chance") == 0:
			continue
		if MUTATIONS[id] in spells and id not in mutations:
			pool.append(id)
	return pool


func projectile_targets() -> Array[StringName]:
	var targets: Array[StringName] = []
	if &"thorn_guard" not in relics:
		targets.append(&"gun")
	for id in spells:
		if id in PROJECTILES:
			targets.append(id)
	return targets


func _available_stats(tier: int) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id in ATTRIBUTES:
		var points := int(CARD_POINTS[id][3 if tier == 4 else tier])
		if _fits(id, points) and not _offered(id):
			pool.append(id)
	return pool


func _fits(id: StringName, points: int) -> bool:
	if id == &"extra_projectile":
		return extra_shots.size() < 2 and not projectile_targets().is_empty()
	if id == &"luck":
		return _luck_can_help()
	if id == &"crit_damage" and stat(&"crit_chance") == 0:
		return false
	if id not in MAX_RANK:
		return true
	var cap := int(MAX_RANK[id]) * int(VALUES[id])
	if id == &"attack_speed" and &"storm_quill" in relics:
		cap -= 50
	return stat(id) + points <= cap


func _offered(id: StringName) -> bool:
	for offer in offers:
		if offer.id == id:
			return true
	return false


## The third card changes from school discovery to a guaranteed spell rank
## once the fifth slot is filled. Reserve its spell before rolling the other cards.
func _deal(tier: int, build_tier: int) -> void:
	var attribute := _next_stat(tier)
	var focus := _next_focus() if spells.size() >= SPELL_CAP else &""
	offers.append(_build_offer(attribute, build_tier, focus))
	offers.append(Offer.new(attribute, tier))
	if focus != &"":
		offers.append(Offer.new(focus, 3))
	else:
		_deal_schools()
	if roll_won:
		_bonus_choice()


## Each equipped spell gets one turn per shuffle, without a repeated offer at
## the boundary. The first card and Luck can still offer other ranks.
func _next_focus() -> StringName:
	if _rank_bag.is_empty():
		_rank_bag = spells.duplicate()
	var options := _rank_bag.duplicate()
	if options.size() > 1:
		options.erase(_last_focus)
	_last_focus = _draw(options, _schools)
	_rank_bag.erase(_last_focus)
	return _last_focus


func _next_stat(tier: int) -> StringName:
	var available := _available_stats(tier)
	if wave <= 3 and not _opening.is_empty():
		var id := _draw(_opening, _stats)
		if id == &"extra_projectile" and id not in available:
			id = &"attack_speed"
		if id in available:
			_stat_bag.erase(id)
			return id
	if wave == 4 and &"luck" in available:
		_last_stat = &"luck"
		_stat_bag.erase(_last_stat)
		return _last_stat
	var options: Array[StringName] = []
	for id in _stat_bag:
		if id in available:
			options.append(id)
	if options.is_empty():
		_stat_bag = ATTRIBUTES.duplicate()
		options = available
	if options.size() > 1:
		options.erase(_last_stat)
	_last_stat = _draw(options, _stats)
	_stat_bag.erase(_last_stat)
	return _last_stat


func _build_offer(attribute: StringName, tier: int, focus: StringName) -> Offer:
	var pool: Array[StringName] = []
	if _fresh != &"":
		pool = _available_mutations(_fresh)
		_fresh = &""
	if pool.is_empty() and (wave == 1 or wave % 3 == 0):
		pool = _available_mutations()
	if not pool.is_empty():
		if pool.size() > 1:
			pool.erase(_last_mutation)
		_last_mutation = _draw(pool, _cards)
		return Offer.new(_last_mutation, 3)
	if wave % 2 == 0:
		for id in _available_stats(tier):
			if id in WEAPON_STATS and id != attribute:
				pool.append(id)
		if not pool.is_empty():
			if pool.size() > 1:
				pool.erase(_last_weapon)
			_last_weapon = _draw(pool, _cards)
			return Offer.new(_last_weapon, tier)
	pool = spells.duplicate()
	pool.erase(focus)
	if pool.size() > 1:
		pool.erase(_last_rank)
	_last_rank = _draw(pool, _cards)
	return Offer.new(_last_rank, 3)


func _deal_schools() -> void:
	if _rotation.is_empty():
		if wave == 3:
			_rotation.assign([&"fire", &"lightning", &"bleed"])
		else:
			_rotation = SCHOOLS.duplicate()
	# Only exclude the last school for this draw, so a shuffle still gives
	# every school a turn as the default.
	var choices := _rotation.duplicate()
	if default_school >= 0:
		choices.erase(SCHOOLS[default_school])
	var selected := _draw(choices, _schools)
	_rotation.erase(selected)
	default_school = SCHOOLS.find(selected)
	for school in SCHOOLS.size():
		var bag: Array[StringName] = []
		if _school_bags.has(school):
			bag = _school_bags[school]
		for equipped in spells:
			bag.erase(equipped)
		if bag.is_empty():
			bag.assign(SCHOOL_SPELLS[school])
			for equipped in spells:
				bag.erase(equipped)
			_school_bags[school] = bag
		var pool := bag.duplicate()
		if pool.size() > 1:
			pool.erase(_previous_spell.get(school, &""))
		var id := _draw(pool, _schools)
		bag.erase(id)
		_previous_spell[school] = id
		school_offers.append(Offer.new(id, 3))
	offers.append(school_offers[default_school])


func _bonus_choice() -> void:
	var tier := _quality(_bonus)
	var options := _available_stats(tier)
	for id in _available_mutations():
		if not _offered(id):
			options.append(id)
	for spell in spells:
		if not _offered(spell):
			options.append(spell)
	var id := _draw(options, _bonus)
	offers.append(Offer.new(id, tier if id in ATTRIBUTES else 3))


func _shop() -> void:
	var common := _draw(_available_stats(0), _stock)
	offers.append(Offer.new(common, 0, PRICES[0]))
	var rare := _available_mutations()
	if not rare.is_empty():
		offers.append(Offer.new(_draw(rare, _stock), 1, PRICES[1]))
	else:
		offers.append(Offer.new(_draw(spells.duplicate(), _stock), 1, PRICES[1], 2))
	var options: Array[StringName] = []
	for id: StringName in LEGENDARY:
		if _bundle_fits(LEGENDARY[id]):
			options.append(id)
	# Keep the preview on the next visit when the player couldn't yet afford it.
	# If an intervening upgrade filled a required stat, show a usable bundle.
	if _reserved in options:
		_last_legend = _reserved
	else:
		options.erase(_last_legend)
		_last_legend = _draw(options, _stock)
	_reserved = _last_legend if crowns < PRICES[2] else &""
	offers.append(Offer.new(_last_legend, 4, PRICES[2]))


func _bundle_fits(bundle: Dictionary) -> bool:
	for id: StringName in bundle:
		if id == &"crit_damage" and bundle.has(&"crit_chance") and stat(&"crit_chance") == 0:
			continue
		if not _fits(id, int(bundle[id]) * int(VALUES[id])):
			return false
	return true


func _draw(pool: Array[StringName], rng: RngStream) -> StringName:
	return pool.pop_at(rng.range_int(0, pool.size() - 1))
