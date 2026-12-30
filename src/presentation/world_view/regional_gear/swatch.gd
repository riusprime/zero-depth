extends RefCounted
## The tint is part of every existing VAT look key and is also present in the
## Wardrobe, lineup and non-campaign previews. Only authored district tints
## select a kit. Preview colors and legacy neutral casts remain ordinary rigs.

const BY_TINT := {
	Color(0.66, 0.8, 0.94, 0.45): &"ice",
	Color(0.92, 0.33, 0.115, 0.43): &"cinder",
	Color(0.81, 0.60, 0.345, 0.39): &"rubble",
	Color(0.335, 0.555, 0.94, 0.44): &"shade",
	Color(0.66, 0.56, 1, 0.4): &"orbit",
	Color(0.49, 0.745, 0.264, 0.45): &"briar",
	Color(0.965, 0.80, 0.337, 0.455): &"toll",
	Color(0.145, 0.815, 0.724, 0.44): &"glass",
}
const ROLES := {&"melee": 0, &"ranged": 1, &"bomber": 2, &"support": 3, &"tank": 4}
const TRIM := 5
const IRON := 6
const INLAY := 7
const TIP := 8
## Five enamel tones by role. Then a seam, forged frame, inlay and polished edge.
const SWATCH := {
	&"ice":
	[
		Color("#ac96dc"),
		Color("#75b1e2"),
		Color("#68c6ca"),
		Color("#70bcca"),
		Color("#9582c7"),
		Color("#62769d"),
		Color("#394865"),
		Color("#76dcfa"),
		Color("#e0fbff")
	],
	&"cinder":
	[
		Color("#cc4624"),
		Color("#be4c2b"),
		Color("#e88724"),
		Color("#da8b38"),
		Color("#a13822"),
		Color("#682b21"),
		Color("#422624"),
		Color("#ef6720"),
		Color("#ffcd62")
	],
	&"rubble":
	[
		Color("#da8653"),
		Color("#bc5e95"),
		Color("#d5a042"),
		Color("#95ad46"),
		Color("#b07a4a"),
		Color("#815339"),
		Color("#544442"),
		Color("#b98851"),
		Color("#ffda93")
	],
	&"shade":
	[
		Color("#417faf"),
		Color("#509dd0"),
		Color("#58bcce"),
		Color("#4bc7d7"),
		Color("#3b73a1"),
		Color("#376286"),
		Color("#263d58"),
		Color("#54bcd5"),
		Color("#bcf1ff")
	],
	&"orbit":
	[
		Color("#c86ab5"),
		Color("#9877df"),
		Color("#ca70bc"),
		Color("#7987e4"),
		Color("#a74fab"),
		Color("#5d458c"),
		Color("#473261"),
		Color("#f57bd7"),
		Color("#ffdbff")
	],
	&"briar":
	[
		Color("#abb93a"),
		Color("#73b966"),
		Color("#a7c44e"),
		Color("#50ac6d"),
		Color("#82962c"),
		Color("#586440"),
		Color("#533b32"),
		Color("#a5c951"),
		Color("#fee5a4")
	],
	&"toll":
	[
		Color("#7d679d"),
		Color("#8769ae"),
		Color("#876f9c"),
		Color("#a083bd"),
		Color("#675d87"),
		Color("#56516c"),
		Color("#373344"),
		Color("#978bb4"),
		Color("#ddcdff")
	],
	&"glass":
	[
		Color("#c56336"),
		Color("#c38647"),
		Color("#db9531"),
		Color("#ccab64"),
		Color("#965134"),
		Color("#93442b"),
		Color("#59333a"),
		Color("#dc9429"),
		Color("#ffdd93")
	],
}
## The old green and orange lighting casts belong to the market stalls and
## lanterns. Use leather, moonlit steel or pewter on an enemy's neutral armor.
const FRAME := {
	&"glass": Color(0.85, 0.58, 0.36, 0.38),
	&"toll": Color(0.67, 0.61, 0.79, 0.40),
	&"shade": Color(0.36, 0.65, 0.84, 0.42),
}


static func region(cast: Color) -> StringName:
	return BY_TINT.get(cast, &"")


static func frame(cast: Color) -> Color:
	return FRAME.get(region(cast), cast)


static func enamel(key: StringName, role: StringName, slot: StringName, base: Color) -> Color:
	var shades: Array = SWATCH[key]
	var main: Color = shades[ROLES[role]]
	if slot == &"trim":
		return shades[TRIM]
	if slot != &"body":
		return base
	# Value retains the differences between members of a role without shifting
	# their hue toward a contrasting base pigment.
	return main.darkened(clampf((0.88 - base.v) * 0.46, 0.0, 0.14))


static func painted(
	kind: int, cast: Color, tone: Color, tex: Texture2D, original: ShaderMaterial
) -> ShaderMaterial:
	match kind:
		WorldReader.KIND_SPLITTER, WorldReader.KIND_SPLITLING:
			if region(cast) != &"":
				return EnemyLooks.painted(tone, tex)
		WorldReader.KIND_BRASS_TICK, WorldReader.KIND_CLAY_SCARAB, WorldReader.KIND_CAVE_BAT:
			return EnemyLooks.painted(tone, tex)
	return original


static func cracks(kind: int, cast: Color, original: Color) -> Color:
	var key := region(cast)
	if kind == WorldReader.KIND_ECHO_WARDEN or key == &"toll":
		return Color("#ba9dff")
	if key in [&"shade", &"orbit", &"ice"]:
		return SWATCH[key][INLAY]
	return original


## Keep each model's atlas and all its painted details. Give the bells their
## own moonlit alloy and the rolled edges of the carpet a lapis trim.
static func coat_for(
	kind: int, key: StringName, coat: StandardMaterial3D, plates: Array[StandardMaterial3D]
) -> StandardMaterial3D:
	var bell := kind == WorldReader.KIND_BELL_KEEPER and key in [&"left", &"right"]
	var rug := kind == WorldReader.KIND_CARPET_RIDER and key in [&"carpet", &"fringe"]
	if not bell and not rug:
		return coat
	if plates.size() == 1:
		var tint := coat.duplicate() as StandardMaterial3D
		tint.albedo_color = Color(.62, .83, 1.86) if bell else Color(1.11, .71, 1.06)
		plates.append(tint)
	return plates[1]
