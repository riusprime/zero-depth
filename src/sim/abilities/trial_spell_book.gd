class_name TrialSpellBook
extends RefCounted
## Both modes keep elemental IDs 0–14. The court adds 15–24 and excludes the
## campaign-only neutral spells at 25–27 when building its local spell table.

const CINDER_WHEEL := 15
const FURNACE_WALL := 16
const HAIL_VOLLEY := 17
const GLACIER_GATE := 18
const ARC_LASH := 19
const THUNDERSTEP := 20
const ACID_FAN := 21
const BLIGHT_BLOOM := 22
const CRESCENT_BLADES := 23
const RED_THREAD := 24

const MUTATIONS := [
	&"firewalk",
	&"solar_flare",
	&"bellows",
	&"shooting_star",
	&"fire_cage",
	&"backdraft",
	&"broadside",
	&"shatter",
	&"avalanche",
	&"icefall",
	&"long_arc",
	&"feedback",
	&"aftershock",
	&"forked_path",
	&"miasma",
	&"slipstream",
	&"acid_bite",
	&"bloom_shot",
	&"runoff",
	&"splashback",
	&"seedbed",
	&"early_bloom",
	&"contagion",
	&"rupture",
	&"blood_trail",
	&"crimson_ward",
	&"homing_moon",
	&"eclipse",
	&"close_knit",
	&"sever",
]

## Key, index, school, cooldown before Trials haste (seconds), reach (m), damage per hit.
## Each spell has a single base level. Ranks and mastery are applied once at impact.
const NEW_SPELLS := [
	[&"cinder_wheel", CINDER_WHEEL, Spells.ELEMENT_FIRE, 10, 6.0, 6],
	[&"furnace_wall", FURNACE_WALL, Spells.ELEMENT_FIRE, 12, 9.0, 5],
	[&"hail_volley", HAIL_VOLLEY, Spells.ELEMENT_FROST, 10, 11.0, 10],
	[&"glacier_gate", GLACIER_GATE, Spells.ELEMENT_FROST, 12, 8.0, 12],
	[&"arc_lash", ARC_LASH, Spells.ELEMENT_LIGHTNING, 9, 4.5, 15],
	[&"thunderstep", THUNDERSTEP, Spells.ELEMENT_LIGHTNING, 9, 10.0, 13],
	[&"acid_fan", ACID_FAN, Spells.ELEMENT_VENOM, 10, 8.0, 10],
	[&"blight_bloom", BLIGHT_BLOOM, Spells.ELEMENT_VENOM, 11, 10.0, 27],
	[&"crescent_blades", CRESCENT_BLADES, Spells.ELEMENT_BLEED, 11, 8.0, 9],
	[&"red_thread", RED_THREAD, Spells.ELEMENT_BLEED, 12, 8.0, 7],
]


static func install(w: World) -> void:
	# Trials uses spell ID as its dense array index and has no neutral slots.
	w.spell_tables = w.spell_tables.duplicate()
	for i in range(w.spell_tables.size() - 1, -1, -1):
		if Spells.neutral(w.spell_tables[i].spell):
			w.spell_tables.remove_at(i)
	for row: Array in NEW_SPELLS:
		var t := SpellTable.new()
		t.spell = row[1]
		if Spells.table(w, t.spell) != null:
			continue
		var key := String(row[0])
		t.id = StringName("spell_" + key)
		t.name_key = StringName("SPELL_" + key.to_upper())
		t.desc_key = StringName("TR_PICK_" + key.to_upper() + "_DESC")
		t.element = row[2]
		t.cooldown_ticks = int(row[3]) * SimTick.TICKS_PER_SECOND
		t.reach_m = row[4]
		t.damage = PackedInt32Array([row[5]])
		w.spell_tables.append(t)
	enable_statuses(w)


static func enable_statuses(w: World) -> void:
	# A campaign build gets these values from elemental items. Trials has no such
	# drops, so give the arena a small, bounded baseline for the same status engines.
	# No weapon hooks are granted. A spell still has to land to apply its status.
	var m := w.item_mods
	if m.bleed_max_stacks <= 0:
		m.bleed_max_stacks = 5
		m.bleed_damage = 1
		m.bleed_period_ticks = 45
		m.bleed_ticks = 240
	if m.poison_max_stacks <= 0:
		m.poison_max_stacks = 4
		m.poison_damage = 1
		m.poison_period_ticks = 60
		m.poison_ticks = 180
	if m.frost_threshold <= 0:
		m.frost_threshold = 4
		m.frost_ticks = 120
		m.freeze_ticks = 36
	if m.burn_max_stacks <= 0:
		m.burn_max_stacks = 3
		m.burn_damage = 1
		m.burn_period_ticks = 60
		m.burn_duration_ticks = 120
