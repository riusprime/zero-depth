extends RefCounted
## Build localized Trials card faces and previews for the campaign controls.

const TrialRewards := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const Loadout := preload("../trial_loadout.gd")
## Each sheet follows SPELLS in school order. The illustrations have
## uneven transparent gutters. The last sheet needs a separate cut per row.
const SHEETS := [
	{
		"id": &"trial_spells",
		"x": [[18, 257, 504, 752, 1001, 1258]],
		"y": [20, 258, 498, 730, 981, 1214],
	},
	{
		"id": &"trial_first",
		"x": [[0, 249, 501, 746, 997, 1254]],
		"y": [11, 253, 488, 734, 981, 1235],
	},
	{
		"id": &"trial_second",
		"x":
		[
			[0, 264, 505, 757, 1000, 1263],
			[0, 264, 508, 757, 997, 1263],
			[0, 251, 494, 764, 1004, 1263],
			[0, 257, 496, 739, 1010, 1263],
			[0, 252, 505, 743, 1000, 1263],
		],
		"y": [0, 262, 500, 729, 957, 1227],
	},
]
const ICONS := {
	&"thorn_guard": &"thorn_guard",
	&"pilgrims_thread": &"pilgrims_thread",
	&"storm_quill": &"storm_quill",
	&"first_light": &"first_light",
	&"dusk_mirror": &"dusk_mirror",
	&"ruby_heart": &"ruby_heart",
	&"glass_star": &"glass_star",
	&"storm_dial": &"storm_dial",
	&"void_boots": &"void_boots",
	&"iron_vow": &"iron_vow",
	&"spark_engine": &"spark_engine",
	&"choir_bell": &"choir_bell",
	&"fireball": &"ember_core",
	&"frost_nova": &"frost_core",
	&"ball_lightning": &"storm_core",
	&"meteor": &"const_starfall",
	&"sky_strike": &"chain_blast",
	&"blood_thorns": &"thorn_mantle",
	&"ice_lances": &"gun_lance",
	&"venom_orb": &"venom_core",
	&"static_field": &"gun_ring",
	&"blizzard": &"brittle",
	&"fork": &"split_shot",
	&"afterburn": &"wildfire",
	&"still_image": &"decoy",
	&"ice_bridge": &"cold_snap",
	&"slingshot": &"gun_ricochet",
	&"live_wire": &"gun_threadline",
	&"bait": &"gun_void",
	&"second_sky": &"const_meteor",
	&"rapid_conduit": &"third_strike",
	&"storm_chain": &"chain_cut",
	&"heartbloom": &"vampiric_core",
	&"thorn_fence": &"rooted",
	&"crosscut": &"split_wave",
	&"ice_return": &"recall",
	&"corrosive_pull": &"gun_swirl",
	&"toxic_burst": &"gun_rune_explosion",
	&"static_tide": &"gun_wave",
	&"chain_field": &"gun_echo",
	&"storm_eye": &"gun_spiral",
	&"deep_freeze": &"shared_stress_mark",
	&"burning_ground": &"meltdown",
	&"firewalk": &"kinetic_dash",
	&"solar_flare": &"thermal_edge",
	&"cinder_wheel": &"blade_orbit",
	&"bellows": &"flurry",
	&"shooting_star": &"gun_wisps",
	&"furnace_wall": &"heat_shield",
	&"fire_cage": &"halo_shot",
	&"backdraft": &"gun_backfire",
	&"hail_volley": &"gun_seekers",
	&"broadside": &"gun_twin",
	&"shatter": &"fissure",
	&"glacier_gate": &"engineer_barrier",
	&"avalanche": &"gun_pierce",
	&"icefall": &"gun_wave",
	&"arc_lash": &"riposte_chain",
	&"long_arc": &"long_shadow",
	&"feedback": &"counter",
	&"thunderstep": &"phase_strike",
	&"aftershock": &"pulse_gun",
	&"forked_path": &"split_shot",
	&"toxic_cloud": &"fevered",
	&"miasma": &"vent_mend",
	&"slipstream": &"momentum",
	&"spitter_vine": &"lifesprout",
	&"acid_bite": &"heavy_hands",
	&"bloom_shot": &"gun_big_shot",
	&"acid_fan": &"split_wave",
	&"runoff": &"gun_mine",
	&"splashback": &"gun_rune_explosion",
	&"blight_bloom": &"summoner_00",
	&"seedbed": &"rooted",
	&"early_bloom": &"finisher_plus",
	&"hemorrhage": &"const_deep_wounds",
	&"contagion": &"shared_bleed",
	&"rupture": &"overkill",
	&"leech": &"blood_price",
	&"blood_trail": &"onrush",
	&"crimson_ward": &"parry_edge",
	&"crescent_blades": &"gun_glaive",
	&"homing_moon": &"gun_homing",
	&"eclipse": &"blade_storm",
	&"red_thread": &"engineer_tether",
	&"close_knit": &"close_quarters",
	&"sever": &"whirl",
	&"extra_projectile": &"extra_projectile",
	&"max_hp": &"max_hp",
	&"damage": &"damage",
	&"spell_cooldown": &"spell_cooldown",
	&"dash_cooldown": &"dash_cooldown",
	&"move_speed": &"move_speed",
	&"luck": &"luck",
	&"spell_damage": &"spell_damage",
	&"attack_speed": &"attack_speed",
	&"crit_chance": &"crit_chance",
	&"crit_damage": &"crit_damage",
	&"armour": &"armour",
	&"regen": &"regen",
	&"area": &"area",
	&"starfire": &"starfire",
	&"royal_edge": &"royal_edge",
	&"equinox": &"equinox",
	&"ironheart": &"ironheart",
	&"twin_fangs": &"twin_fangs",
	&"hunters_eye": &"hunters_eye",
	&"timeweaver": &"timeweaver",
}

static var _paintings := {}


static func icon(id: StringName) -> Texture2D:
	if _paintings.has(id):
		return _paintings[id]
	var spell: StringName = TrialRewards.MUTATIONS.get(id, id)
	var slot := TrialRewards.SPELLS.find(spell)
	if slot < 0:
		return AstralCardArt.icon(ICONS.get(id, AstralCardArt.UNKNOWN))
	var path := 0 if id == spell else 1 + mutations_of(spell).find(id)
	var sheet: Dictionary = SHEETS[path]
	if not AstralCardArt.has_icon(sheet.id):
		# The direct painting is an exact match for each of the 25 spell roots.
		# A mutation without its sheet can still use its own legacy symbol.
		var direct := StringName("spell_" + String(spell))
		if path == 0 and AstralCardArt.has_icon(direct):
			return AstralCardArt.icon(direct)
		return AstralCardArt.icon(ICONS[id])
	var row := slot / 5
	var col := slot % 5
	var x: Array = sheet.x[0 if sheet.x.size() == 1 else row]
	var at := Vector2(x[col], sheet.y[row])
	var end := Vector2(x[col + 1], sheet.y[row + 1])
	var sprite := AtlasTexture.new()
	sprite.atlas = AstralCardArt.icon(sheet.id)
	sprite.region = Rect2(at, end - at)
	var edge := maxf(258.0, sprite.region.size[sprite.region.size.max_axis_index()])
	var pad := Vector2.ONE * edge - sprite.region.size
	sprite.margin = Rect2((pad * 0.5).floor(), pad)
	sprite.filter_clip = true
	_paintings[id] = sprite
	return sprite


static func title(id: StringName) -> String:
	var prefix := "TR_PICK_"
	if id in TrialRewards.SPELLS:
		prefix = "SPELL_"
	elif id in [&"move_speed", &"max_hp", &"attack_speed", &"armour", &"regen", &"area"]:
		prefix = "STAT_"
	return TranslationServer.translate(prefix + String(id).to_upper())


static func face(run: TrialRewards, card: TrialRewards.Offer, world: World = null) -> Dictionary:
	var id := card.id
	var label := ""
	var ribbon := ""
	if id in TrialRewards.MUTATIONS and id not in run.mutations:
		var spell: StringName = TrialRewards.MUTATIONS[id]
		if run.mastered(spell, id):
			label = TranslationServer.translate("TR_MASTERY") % title(spell)
	if card.price > run.crowns:
		ribbon = TranslationServer.translate("TR_PICK_SHORT") % (card.price - run.crowns)
	if id in run.spells:
		var rank := run.spell_rank(id) + 1
		label = TranslationServer.translate("UI_CARD_LEVEL_UP") % [rank, rank + card.amount]
	elif id == &"luck":
		label = TranslationServer.translate("TR_PICK_LUCK_BONUS") % card.amount
	elif id == &"extra_projectile":
		label = TranslationServer.translate("TR_PICK_EXTRA_SHOTS") % (run.extra_shots.size() + 1)
	elif id == &"regen":
		label = "%d → %d HP/s" % [run.stat(id), run.stat(id) + card.amount]
	return {
		"id": ICONS[id],
		"title": title(id),
		"sentence": description(run, card),
		"tier": card.tier,
		"tier_text": _category(run, card),
		"level_text": label,
		"replaces_text": ribbon,
		"gain": _gain(run, card, world),
	}


static func _gain(run: TrialRewards, card: TrialRewards.Offer, world: World) -> Dictionary:
	var id := card.id
	if id not in TrialRewards.ATTRIBUTES or id in [&"luck", &"extra_projectile", &"regen"]:
		return {}
	var current := run.stat(id)
	if id == &"max_hp":
		if world == null:
			return {}
		var hp := world.actors.max_hp[0] + run.pending_points(id)
		return {"kind": WorldReader.GAIN_HP, "old": hp, "new": hp + card.amount}
	var bonus := card.amount * 10
	var before := current * 10
	var after := before + bonus
	if id == &"attack_speed" and world != null:
		var wand := AttackRate.weapon_bonus(world)
		var base := Stats.value(world, Stats.Stat.ATTACK_SPEED) + run.pending_points(id) * 10
		before = AttackRate.rate_at(world, base, wand)
		after = AttackRate.rate_at(world, base + bonus, wand)
	elif id == &"crit_damage" and world != null:
		before = Stats.crit_mult(world) + run.pending_points(id) * 10
		after = before + bonus
	elif id == &"crit_chance" and world != null:
		before = Stats.crit_chance(world) + run.pending_points(id) * 10
		after = before + bonus
	elif id in [&"damage", &"spell_damage", &"move_speed", &"area"]:
		before += 1000
		after += 1000
	return {"kind": WorldReader.GAIN_PERMILLE, "old": before, "new": after}


static func _category(run: TrialRewards, card: TrialRewards.Offer) -> String:
	if card.id in TrialRewards.RELICS:
		return TranslationServer.translate("TR_PICK_RELIC")
	if card.id in run.spells:
		return TranslationServer.translate("TR_PICK_POWER")
	if card.id in TrialRewards.SPELLS:
		return TranslationServer.translate("TR_PICK_SCHOOL") % school_name(card.id)
	if card.id in TrialRewards.MUTATIONS:
		return (
			TranslationServer.translate("TR_PICK_MUTATION") % title(TrialRewards.MUTATIONS[card.id])
		)
	var index := 3 if card.tier == 4 else card.tier
	return TranslationServer.translate(PickPanel.RARITY_KEYS[index])


static func school_name(spell: StringName) -> String:
	for i in TrialRewards.SCHOOL_SPELLS.size():
		if spell in TrialRewards.SCHOOL_SPELLS[i]:
			return title(TrialRewards.SCHOOLS[i])
	return ""


static func mutations_of(spell: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in TrialRewards.MUTATIONS:
		if TrialRewards.MUTATIONS[id] == spell:
			ids.append(id)
	return ids


static func inspect(_run: TrialRewards, id: StringName) -> String:
	return TranslationServer.translate("TR_PICK_%s_DESC" % String(id).to_upper())


static func description(run: TrialRewards, card: TrialRewards.Offer) -> String:
	if card.id in run.spells:
		return (
			TranslationServer.translate("TR_PICK_POWER_DESC")
			% (TrialRewards.SPELL_RANK_POWER * card.amount)
		)
	if card.id in TrialRewards.LEGENDARY:
		var grants: Dictionary = TrialRewards.LEGENDARY[card.id]
		var lines: PackedStringArray = []
		for stat: StringName in grants:
			lines.append(_stat(stat, grants[stat] * TrialRewards.VALUES[stat]))
		return "\n".join(lines)
	if card.id in TrialRewards.ATTRIBUTES and card.id != &"luck":
		return _stat(card.id, card.amount)
	return TranslationServer.translate("TR_PICK_%s_DESC" % String(card.id).to_upper())


static func _stat(id: StringName, amount: int) -> String:
	var sentence := String(TranslationServer.translate("TR_PICK_%s_DESC" % String(id).to_upper()))
	return sentence % [amount, amount] if id == &"max_hp" else sentence % amount


## Compare the active weapon and the spells that are actually equipped. Timings
## use the same tick rounding and attack-rate curve as the Keeper.
static func detail(run: TrialRewards, card: TrialRewards.Offer, world: World = null) -> String:
	var id := card.id
	if id in TrialRewards.SPELLS:
		var lines := PackedStringArray()
		for mutation in mutations_of(id):
			lines.append("%s    %s" % [title(mutation), inspect(run, mutation)])
		return "\n".join(lines)
	if id in TrialRewards.MUTATIONS:
		var spell: StringName = TrialRewards.MUTATIONS[id]
		return "%s    %s" % [title(spell), inspect(run, spell)]
	if (
		id
		in [
			&"extra_projectile", &"damage", &"area", &"crit_chance", &"crit_damage", &"spell_damage"
		]
	):
		return _attacks(run, id)
	if id == &"dash_cooldown":
		var start := run.dash_cooldown_multiplier()
		var end := start - card.amount / 100.0
		return _time(
			title(&"dash"), roundi(Loadout.DASH_TICKS * start), roundi(Loadout.DASH_TICKS * end)
		)
	if world != null:
		return _timings(run, card, world)
	return ""


static func _attacks(run: TrialRewards, id: StringName) -> String:
	var targets := PackedStringArray()
	if id == &"extra_projectile":
		for target in run.projectile_targets():
			targets.append(title(target))
	else:
		var crit := id in [&"crit_chance", &"crit_damage"]
		if id != &"spell_damage":
			targets.append(title(&"blade" if &"thorn_guard" in run.relics else &"gun"))
		if id == &"area" or crit:
			targets.append(TranslationServer.translate("SKILL_SCATTER_BLAST"))
		if id == &"spell_damage" or crit:
			for spell in run.spells:
				targets.append(title(spell))
	if targets.is_empty():
		return ""
	return TranslationServer.translate("TR_PICK_AFFECTS") % _list(targets, 5)


## Five timers or a full list of affected attacks need a second line. Keep each
## attack's name, old value and new value together in both the shop and draft.
static func _list(entries: PackedStringArray, limit: int) -> String:
	const GAP := "   ·   "
	if entries.size() <= limit:
		return GAP.join(entries)
	var split := 3 if entries.size() >= 5 else 2
	return GAP.join(entries.slice(0, split)) + "\n" + GAP.join(entries.slice(split))


static func _timings(run: TrialRewards, card: TrialRewards.Offer, w: World) -> String:
	if card.id == &"spell_cooldown":
		var times := PackedStringArray()
		var start := run.spell_cooldown_multiplier()
		var end := start - card.amount / 100.0
		for spell in run.spells:
			var table: SpellTable = w.spell_tables[Loadout.SPELL_IDS[spell]]
			var before := TrialSpells.cooldown_at(table, start)
			var after := TrialSpells.cooldown_at(table, end)
			times.append(_time(title(spell), before, after))
		return _list(times, 3)
	if card.id == &"move_speed":
		var multiplier := run.speed_multiplier()
		var applied := multiplier - run.pending_points(card.id) / 100.0
		var base := w.player.move_speed * SimTick.TICKS_PER_SECOND / applied
		var current := base * multiplier
		var add := base * card.amount / 100.0
		return "%.2f → %.2f m/s" % [current, current + add]
	if card.id == &"attack_speed":
		var gain := _gain(run, card, w)
		var blade := &"thorn_guard" in run.relics
		var name := title(&"blade" if blade else &"gun")
		return _time(name, _period(w, blade, gain.old), _period(w, blade, gain.new))
	return ""


static func _period(w: World, blade: bool, rate: int) -> float:
	if blade:
		var first: SwingStep = w.player.combo[0]
		var hit := maxi(1, AttackRate.scaled(first.active_tick, rate))
		return maxi(hit + 1, AttackRate.scaled(first.ticks, rate))
	var ticks := Modifiers.bolt(w).period_ticks
	return maxi(AttackRate.MIN_SHOT_TICKS * 1000, ticks * 1000000 / rate) / 1000.0


static func _time(label: String, before: float, after: float) -> String:
	var hz := float(SimTick.TICKS_PER_SECOND)
	return "%s   %.2f → %.2f s" % [label, before / hz, after / hz]


## Read actual controls, including player remaps. The standalone arena can be built
## before the profile applies, in which case the same defaults supply the hint.
static func actions(pad: bool, starter_id := &"") -> String:
	var move := String(TranslationServer.translate("TR_PICK_STICK"))
	if not pad or _custom_stick():
		var keys: PackedStringArray = []
		for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
			keys.append(binding(action, pad))
		move = " ".join(keys)
	var blade := starter_id == &"thorn_guard"
	var primary := binding(&"primary" if blade else &"shoot", pad)
	return (
		TranslationServer.translate("TR_PICK_BLADE_KEYS" if blade else "TR_PICK_KEYS")
		% [move, primary, binding(&"dash", pad), binding(&"skill", pad)]
	)


static func _custom_stick() -> bool:
	for id: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		var bound := InputRebind.binding(id, InputRebind.PAD)
		if not bound.is_empty() and not InputRebind.same(bound, InputDefaults.ACTIONS[id][1]):
			return true
	return false


static func binding(action: StringName, pad: bool) -> String:
	var spec := InputRebind.binding(action, InputRebind.PAD if pad else InputRebind.KBM)
	if spec.is_empty():
		spec = InputDefaults.ACTIONS[action][1 if pad else 0]
	return InputLabels.short_text(spec)
