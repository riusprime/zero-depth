class_name EnemyPalettes
extends RefCounted
## The normal enemy kinds' colours, one table, so the owner's G2 pick is a data
## swap. Families by role, shades differing inside a role: melee rushers red / orange, ranged casters blue / violet,
## bombers and mines yellow, support green, tanks bronze. Every kind keeps its glowing eye (or visor), the outline,
## the team ring and the red bar, so it still reads as hostile. Bosses keep their own colours; elites keep their crown.
## Presentation only (EI-07): avatars read this when they build; nothing here reaches the sim.
##
## Each palette gives every kind four slots (hex):
## - body: the main plate (the Charger's hood, the Warden's shell, the Needle's cube, a robe, a hull);
## - trim: the second plate or trim (the Charger's back flap, the Warden's visor frame, the Needle's pods, a hem, a cap,
##   the Splitter's right half, the Shield Bearer's shield bands);
## - grey: the kind's limbs and frame (legs, arms, staff, barrel); the biome casts its tint on it
##   (ActorViews.tint_greys);
## - eye: the glowing eye, slit or visor.
## The palettes: `current` (today's red and grey, the shipped default until the owner picks), and the G2 candidates
## `a` (saturated role colours), `b` (muted, weathered role colours on the plates, closer to the kit's worn look) and
## `c` (grey bodies, the role colour only on the trims and the glowing eye). Starting values.

const Swatch := preload("regional_gear/swatch.gd")
const CURRENT := &"current"
const CANDIDATES: Array[StringName] = [&"a", &"b", &"c"]
const SLOTS: Array[StringName] = [&"body", &"trim", &"grey", &"eye"]
## The 14 normal kinds by id (data/enemies/<id>.tres), with their role.
const ROLES := {
	&"charger": &"melee",
	&"hatchling": &"melee",
	&"swarmer": &"melee",
	&"splitter": &"melee",
	&"splitling": &"melee",
	&"needle": &"ranged",
	&"arc_caster": &"ranged",
	&"sniper": &"ranged",
	&"lens_drone": &"ranged",
	&"bomb_drone": &"bomber",
	&"mine_layer": &"bomber",
	&"mender": &"support",
	&"warden": &"tank",
	&"shield_bearer": &"tank",
}
const KIND_IDS := {
	WorldReader.KIND_CHARGER: &"charger",
	WorldReader.KIND_HATCHLING: &"hatchling",
	WorldReader.KIND_SWARMER: &"swarmer",
	WorldReader.KIND_SPLITTER: &"splitter",
	WorldReader.KIND_SPLITLING: &"splitling",
	WorldReader.KIND_NEEDLE: &"needle",
	WorldReader.KIND_ARC_CASTER: &"arc_caster",
	WorldReader.KIND_SNIPER: &"sniper",
	WorldReader.KIND_LENS_DRONE: &"lens_drone",
	WorldReader.KIND_BOMB_DRONE: &"bomb_drone",
	WorldReader.KIND_MINE_LAYER: &"mine_layer",
	WorldReader.KIND_MENDER: &"mender",
	WorldReader.KIND_WARDEN: &"warden",
	WorldReader.KIND_SHIELD_BEARER: &"shield_bearer",
}
## palette -> {"eyes_on_all": the Splitter / Splitling and the Mender get an eye slit too (their seam and heal
## crystal keep their own colours, so every hostile shows the palette's eye), "kinds": id -> [body, trim, grey, eye]}.
## `current` holds the exact colours the avatars drew before v0.8.0 EC, so the shipped look does not change.
const TABLE := {
	&"current":
	{
		"eyes_on_all": false,
		"kinds":
		{
			&"charger": ["#D8433A", "#C63B34", "#6E605D", "#FF2A22"],
			&"hatchling": ["#D8433A", "#C63B34", "#6E605D", "#FF2A22"],
			&"swarmer": ["#D8433A", "#5F5551", "#5F5551", "#FF2A22"],
			&"splitter": ["#D8433A", "#A9302B", "#5F5551", "#FF2A22"],
			&"splitling": ["#D8433A", "#A9302B", "#5F5551", "#FF2A22"],
			&"needle": ["#E03C30", "#5F5551", "#5F5551", "#FF2A22"],
			&"arc_caster": ["#D8433A", "#A9302B", "#5F5551", "#FF2A22"],
			&"sniper": ["#D8433A", "#24272D", "#5F5551", "#FF2A22"],
			&"lens_drone": ["#D8433A", "#5F5551", "#5F5551", "#FF2A22"],
			&"bomb_drone": ["#D8433A", "#5F5551", "#5F5551", "#FF2A22"],
			&"mine_layer": ["#D8433A", "#5F5551", "#5F5551", "#FF2A22"],
			&"mender": ["#D8433A", "#5F5551", "#5F5551", "#FF2A22"],
			&"warden": ["#DA4036", "#2E2B2E", "#6E5B53", "#FC2824"],
			&"shield_bearer": ["#D8433A", "#D8433A", "#5F5551", "#FF2A22"],
		},
	},
	# A: saturated role colours on the plates and trims; the eye stays the hostile red.
	&"a":
	{
		"eyes_on_all": true,
		"kinds":
		{
			&"charger": ["#D8433A", "#A8302A", "#6E605D", "#FF2A22"],
			&"hatchling": ["#C93A1E", "#9A2C16", "#6E605D", "#FF2A22"],
			&"swarmer": ["#B82A48", "#8A1E36", "#5F5551", "#FF2A22"],
			&"splitter": ["#D8682A", "#A84E1E", "#5F5551", "#FF2A22"],
			&"splitling": ["#EE8E62", "#C06C46", "#5F5551", "#FF2A22"],
			&"needle": ["#3A6BD4", "#2A50A0", "#5F5551", "#FF2A22"],
			&"arc_caster": ["#8A50D8", "#6A3CA8", "#5F5551", "#FF2A22"],
			&"sniper": ["#3A55C0", "#2C4092", "#5F5551", "#FF2A22"],
			&"lens_drone": ["#A855C8", "#7E3E96", "#5F5551", "#FF2A22"],
			&"bomb_drone": ["#E8C22E", "#B09222", "#5F5551", "#FF2A22"],
			&"mine_layer": ["#C29A14", "#92740E", "#5F5551", "#FF2A22"],
			&"mender": ["#70B54F", "#4C8735", "#5F5551", "#FF2A22"],
			&"warden": ["#9A6232", "#744A26", "#6E5B53", "#FF2A22"],
			&"shield_bearer": ["#80592E", "#A87A48", "#5F5551", "#FF2A22"],
		},
	},
	# B: the same families muted and weathered (closer to the kit's worn stone and metal), on the plates.
	&"b":
	{
		"eyes_on_all": true,
		"kinds":
		{
			&"charger": ["#9E4A40", "#7A3A32", "#6E605D", "#FF2A22"],
			&"hatchling": ["#8E3E2E", "#6E3024", "#6E605D", "#FF2A22"],
			&"swarmer": ["#8A3A4A", "#6C2C3A", "#5F5551", "#FF2A22"],
			&"splitter": ["#A0603A", "#7C4A2C", "#5F5551", "#FF2A22"],
			&"splitling": ["#B47E62", "#8C624C", "#5F5551", "#FF2A22"],
			&"needle": ["#4E6898", "#3C5076", "#5F5551", "#FF2A22"],
			&"arc_caster": ["#6A5294", "#523F72", "#5F5551", "#FF2A22"],
			&"sniper": ["#44528A", "#343F6A", "#5F5551", "#FF2A22"],
			&"lens_drone": ["#86609A", "#684A78", "#5F5551", "#FF2A22"],
			&"bomb_drone": ["#B4A048", "#8C7C38", "#5F5551", "#FF2A22"],
			&"mine_layer": ["#94803A", "#72622C", "#5F5551", "#FF2A22"],
			&"mender": ["#4E8056", "#3C6242", "#5F5551", "#FF2A22"],
			&"warden": ["#7C5E40", "#5E4832", "#6E5B53", "#FF2A22"],
			&"shield_bearer": ["#6E5A44", "#8C7458", "#5F5551", "#FF2A22"],
		},
	},
	# C: grey bodies; the role colour only on the trims and on the glowing eye.
	&"c":
	{
		"eyes_on_all": true,
		"kinds":
		{
			&"charger": ["#6B6360", "#D8433A", "#6E605D", "#FF2A22"],
			&"hatchling": ["#6B6360", "#C93A1E", "#6E605D", "#FF3A3A"],
			&"swarmer": ["#6B6360", "#B82A48", "#5F5551", "#FF2058"],
			&"splitter": ["#6B6360", "#D8682A", "#5F5551", "#FF7A1A"],
			&"splitling": ["#6B6360", "#EE8E62", "#5F5551", "#FFA070"],
			&"needle": ["#6B6360", "#3A6BD4", "#5F5551", "#3E7BFF"],
			&"arc_caster": ["#6B6360", "#8A50D8", "#5F5551", "#A060FF"],
			&"sniper": ["#6B6360", "#3A55C0", "#5F5551", "#5A62FF"],
			&"lens_drone": ["#6B6360", "#A855C8", "#5F5551", "#E070FF"],
			&"bomb_drone": ["#6B6360", "#E8C22E", "#5F5551", "#FFE03A"],
			&"mine_layer": ["#6B6360", "#C29A14", "#5F5551", "#E8B000"],
			&"mender": ["#6B6360", "#44A856", "#5F5551", "#2EE05A"],
			&"warden": ["#6B6360", "#9A6232", "#6E5B53", "#C88A4A"],
			&"shield_bearer": ["#6B6360", "#A87A48", "#5F5551", "#A87040"],
		},
	},
}

## Each biome's own version of a base enemy (BehaviourSchemas.VARIANT_OF) wears its biome's colour over the whole
## body, while the base keeps its look everywhere: one model, two enemies told apart by colour alone, as the Arc Caster
## and the Cinder Priest. The palettes' four slots [body, trim, grey, eye], the same under every palette: the plates in
## the biome's hue, the frame darker, the eye a brighter glow of that hue. Red Canyon: charred ember plates under a
## burning orange flap and a yellow-hot eye (its base is already red, so the version goes dark and burning, not
## redder); Frozen Shore: ice blue under frost white; Starfall: violet under a light violet trim and a pink glow; Night
## Rocks: midnight indigo under a pale moonlit eye; Ruins: the cold slate of its broken slabs under rusted orange (its
## base is a warm bronze, so the version goes cool). Starting values.
const VERSIONS := {
	WorldReader.KIND_EMBER_CHARGER: ["#2A120E", "#FF6A1C", "#1E1412", "#FFD040"],
	WorldReader.KIND_FROST_CHARGER: ["#5FB4F0", "#E4F6FF", "#4A6A8C", "#B4FAFF"],
	WorldReader.KIND_SPLIT_SNIPER: ["#7A16C8", "#C070FF", "#2A1E40", "#FFA0F4"],
	WorldReader.KIND_DIM_NEEDLE: ["#58B6DF", "#9CE3FF", "#263F54", "#C6F0FF"],
	WorldReader.KIND_RUBBLE_WARDEN: ["#6E8AA4", "#B4521E", "#3E4A56", "#FFB040"],
}

## Only the neutral armour changes on these variants. Their eyes and role plates
## stay on the base kind's palette, including when a player changes palettes.
const ARMOUR_CAST := {
	WorldReader.KIND_BRIAR_CHARGER: Color("#799856", 0.63),
	WorldReader.KIND_ECHO_WARDEN: Color("#8773a6", 0.56),
	WorldReader.KIND_SLING_NEEDLE: Color("#c38950", 0.52),
}

## The owner's G2 pick (2026-10-14: "Color palette A"). `current` (the pre-v0.8.0 red and grey) stays in the table.
const SHIPPED := &"a"
## The palette the avatars build with: the owner's pick; the G2 shot script sets it to render each candidate.
static var active := SHIPPED


## Kind `kind`'s colour in `slot` (body / trim / grey / eye) under `palette` (default: the active one). A kind
## outside the table (a boss, the player) is magenta, as ThemePalette's unknown role, so it shows up at once. A biome's
## own version (VERSIONS) wears its own colours under every palette.
static func color(kind: int, slot: StringName, palette: StringName = &"") -> Color:
	if VERSIONS.has(kind) and SLOTS.has(slot):
		return Color(String(VERSIONS[kind][SLOTS.find(slot)]))
	if ARMOUR_CAST.has(kind):
		kind = WorldReader.body_kind(kind)
	return color_of(KIND_IDS.get(kind, &""), slot, palette)


static func color_of(id: StringName, slot: StringName, palette: StringName = &"") -> Color:
	var p: Dictionary = TABLE.get(palette if palette != &"" else active, TABLE[CURRENT])
	var row: Array = (p["kinds"] as Dictionary).get(id, [])
	var k := SLOTS.find(slot)
	if row.is_empty() or k < 0:
		return ThemePalette.UNKNOWN
	return Color(String(row[k]))


## Authored district casts select a role-specific enamel. Keep the neutral
## preview and every alternate player palette usable on the same rigs.
static func regional(kind: int, slot: StringName, cast: Color) -> Color:
	var base := color(kind, slot)
	if cast.a <= 0.0 or active != SHIPPED:
		return base
	if slot == &"body" and kind == WorldReader.KIND_ECHO_WARDEN:
		return Color("#83739c")
	if slot == &"body" and kind == WorldReader.KIND_SLING_NEEDLE:
		return Color("#c6763b")
	if not KIND_IDS.has(kind):
		return base
	var district := Swatch.region(cast)
	if district != &"":
		return Swatch.enamel(district, ROLES[KIND_IDS[kind]], slot, base)
	if slot != &"body" and slot != &"trim":
		return base
	var strength := minf(0.73, 1.55 * cast.a)
	var plate := slot == &"body"
	var amount := strength if plate else strength * 0.45
	var hue := lerp_angle(base.h * TAU, cast.h * TAU, amount) / TAU
	var chroma := maxf(0.42, lerpf(base.s, cast.s, amount))
	var value := lerpf(base.v, cast.v, amount * (0.9 if plate else 0.4))
	return Color.from_hsv(wrapf(hue, 0.0, 1.0), chroma, value, base.a)


## True when the active palette gives the Splitter / Splitling and the Mender their own eye slit.
static func eyes_on_all(palette: StringName = &"") -> bool:
	var p: Dictionary = TABLE.get(palette if palette != &"" else active, TABLE[CURRENT])
	return bool(p["eyes_on_all"])
