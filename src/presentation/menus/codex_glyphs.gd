class_name CodexGlyphs
extends RefCounted
## The Codex's emblems for enemies and bosses, in the item icons' style (ItemIcons: shapes in a unit box,
## y down, drawn with CanvasItem calls, no external art), and a biome's small landscape in its own palette. An enemy
## is drawn by its behaviour, a boss by its id; one this table doesn't know gets the generic emblem, so new content
## shows without code. Presentation only (EI-07).

const DARK := Color(0.05, 0.06, 0.09)
## The emblems' colours: hostile red for enemies, a hotter red-gold for bosses.
const ENEMY := Color("#FF6A5A")
const BOSS := Color("#FFB347")


## Accessibility pass: under a colour-blind mode an enemy's emblem wears that mode's enemy colour
## (ThemePalette), as the enemies do in the game.
static func color(page: StringName) -> Color:
	if page == &"bosses":
		return BOSS
	return ENEMY if ThemePalette.mode == &"off" else ThemePalette.color(&"enemy_body")


## The shapes of an enemy (by behaviour id) or a boss (by id).
static func shapes(page: StringName, key: StringName) -> Array:
	# The two halves of the Void Sentry are its identifying feature, even
	# though it shares the Needle's ranged positioning and timing contract.
	if key == &"void_sentry" and page != &"bosses":
		return _enemy(key)
	return _boss(key) if page == &"bosses" else _enemy(BehaviourSchemas.VARIANT_OF.get(key, key))


static func _enemy(behaviour: StringName) -> Array:
	match behaviour:
		&"void_ray":
			return [
				_poly([[0.03, 0.27], [0.44, 0.4], [0.48, 0.78], [0.18, 0.58]]),
				_poly([[0.97, 0.27], [0.56, 0.4], [0.52, 0.78], [0.82, 0.58]]),
				_poly([[0.5, 0.16], [0.63, 0.49], [0.5, 0.94], [0.37, 0.49]]),
				_poly([[0.5, 0.44], [0.56, 0.57], [0.5, 0.79], [0.44, 0.57]], true),
				_line([[0.5, 0.06], [0.5, 0.41]], 0.045)
			]
		&"void_bloom":
			return [
				_poly([[0.05, 0.46], [0.38, 0.57], [0.5, 0.78], [0.21, 0.72]]),
				_poly([[0.95, 0.46], [0.62, 0.57], [0.5, 0.78], [0.79, 0.72]]),
				_poly([[0.19, 0.14], [0.39, 0.34], [0.44, 0.54], [0.26, 0.43]]),
				_poly([[0.81, 0.14], [0.61, 0.34], [0.56, 0.54], [0.74, 0.43]]),
				_poly([[0.5, 0.07], [0.59, 0.25], [0.5, 0.4], [0.41, 0.25]]),
				_poly([[0.5, 0.43], [0.64, 0.66], [0.5, 0.95], [0.36, 0.66]]),
				_circle(Vector2(0.5, 0.625), 0.053, 0.0, true),
			]
		&"void_weaver":
			return [
				_poly([[0.35, 0.07], [0.19, 0.35], [0.38, 0.53], [0.06, 0.42], [0.11, 0.26]]),
				_poly([[0.65, 0.07], [0.81, 0.35], [0.62, 0.53], [0.94, 0.42], [0.89, 0.26]]),
				_poly([[0.5, 0.22], [0.72, 0.49], [0.5, 0.84], [0.28, 0.49]]),
				_poly([[0.5, 0.33], [0.57, 0.46], [0.5, 0.61], [0.43, 0.46]], true),
				_line([[0.07, 0.83], [0.18, 0.6], [0.49, 0.51], [0.82, 0.6], [0.93, 0.83]], 0.053),
				_line([[0.3, 0.92], [0.32, 0.72], [0.5, 0.58], [0.68, 0.72], [0.7, 0.92]], 0.05),
			]
		&"void_stalker":
			return [
				_poly([[0.08, 0.26], [0.46, 0.4], [0.18, 0.61], [0.08, 0.83], [0.1, 0.53]]),
				_poly([[0.92, 0.26], [0.54, 0.4], [0.82, 0.61], [0.92, 0.83], [0.9, 0.53]]),
				_poly([[0.26, 0.42], [0.5, 0.15], [0.74, 0.42], [0.5, 0.81]]),
				_poly([[0.33, 0.4], [0.5, 0.48], [0.67, 0.4], [0.5, 0.64]], true),
			]
		&"void_sentry":
			return [
				_poly([[0.5, 0.04], [0.8, 0.44], [0.5, 0.33], [0.2, 0.44]]),
				_poly([[0.5, 0.96], [0.8, 0.56], [0.5, 0.67], [0.2, 0.56]]),
				_poly([[0.5, 0.4], [0.64, 0.5], [0.5, 0.6], [0.36, 0.5]]),
			]
		&"void_knight":
			return [
				_poly([[0.26, 0.19], [0.5, 0.08], [0.74, 0.19], [0.56, 0.37], [0.44, 0.37]]),
				_poly([[0.3, 0.42], [0.7, 0.42], [0.5, 0.95]]),
				_poly([[0.04, 0.5], [0.23, 0.44], [0.31, 0.69], [0.12, 0.77]]),
				_poly([[0.96, 0.5], [0.77, 0.44], [0.69, 0.69], [0.88, 0.77]]),
				_poly([[0.43, 0.49], [0.57, 0.49], [0.5, 0.66]], true),
			]
		&"void_mote":
			return [
				_poly([[0.22, 0.34], [0.78, 0.34], [0.5, 0.87]]),
				_poly([[0.3, 0.26], [0.5, 0.09], [0.7, 0.26]]),
			]
		&"charger", &"hatchling":
			var s := 1.0 if behaviour == &"charger" else 0.7
			return [
				_poly(_scaled([[0.14, 0.2], [0.62, 0.5], [0.14, 0.8], [0.32, 0.5]], s)),
				_poly(_scaled([[0.46, 0.2], [0.9, 0.5], [0.46, 0.8], [0.62, 0.5]], s)),
			]
		&"warden":
			return [
				_poly([[0.2, 0.14], [0.8, 0.14], [0.86, 0.62], [0.5, 0.9], [0.14, 0.62]]),
				_line([[0.5, 0.24], [0.5, 0.78]], 0.07, true),
				_line([[0.26, 0.42], [0.74, 0.42]], 0.07, true),
			]
		&"needle", &"lens_drone":
			if behaviour == &"lens_drone":
				return [
					_ellipse(Vector2(0.5, 0.5), Vector2(0.4, 0.24)),
					_circle(Vector2(0.5, 0.5), 0.12, 0.0, true),
				]
			return [
				_circle(Vector2(0.4, 0.58), 0.26, 0.0),
				_line([[0.5, 0.5], [0.9, 0.22]], 0.11),
				_circle(Vector2(0.4, 0.58), 0.08, 0.0, true),
			]
		&"arc_caster":
			return [
				_poly(
					[
						[0.56, 0.06],
						[0.24, 0.54],
						[0.46, 0.54],
						[0.38, 0.94],
						[0.78, 0.4],
						[0.54, 0.4]
					]
				),
			]
		&"bomb_drone":
			return [
				_circle(Vector2(0.46, 0.58), 0.3, 0.0),
				_line([[0.66, 0.36], [0.8, 0.18]], 0.06),
				_circle(Vector2(0.84, 0.14), 0.07, 0.0),
			]
		&"swarmer":
			var out := []
			for p: Array in [[0.3, 0.3], [0.7, 0.3], [0.5, 0.5], [0.3, 0.72], [0.7, 0.72]]:
				out.append(_circle(Vector2(p[0], p[1]), 0.13, 0.0))
			return out
		&"dust_mite":  # The horde critters
			return [
				_circle(Vector2(0.5, 0.56), 0.24, 0.0),
				_circle(Vector2(0.5, 0.26), 0.1, 0.0),
				_line([[0.18, 0.4], [0.82, 0.72]], 0.05),
				_line([[0.82, 0.4], [0.18, 0.72]], 0.05),
			]
		&"cave_bat":
			return [
				_poly(
					[[0.08, 0.36], [0.5, 0.5], [0.92, 0.36], [0.76, 0.7], [0.5, 0.6], [0.24, 0.7]]
				),
				_circle(Vector2(0.5, 0.42), 0.1, 0.0),
			]
		&"ember_flea":
			return [
				_circle(Vector2(0.56, 0.42), 0.2, 0.0),
				_line([[0.42, 0.56], [0.24, 0.84], [0.4, 0.84]], 0.05),
			]
		&"ice_crab":
			return [
				_poly(
					[[0.2, 0.5], [0.34, 0.34], [0.66, 0.34], [0.8, 0.5], [0.66, 0.66], [0.34, 0.66]]
				),
				_circle(Vector2(0.18, 0.24), 0.08, 0.0),
				_circle(Vector2(0.82, 0.24), 0.08, 0.0),
			]
		&"star_mote":
			return [
				_poly(
					[
						[0.6, 0.14],
						[0.68, 0.36],
						[0.9, 0.4],
						[0.72, 0.54],
						[0.76, 0.78],
						[0.6, 0.64],
						[0.44, 0.78],
						[0.48, 0.54],
						[0.3, 0.4],
						[0.52, 0.36]
					]
				),
				_line([[0.4, 0.6], [0.12, 0.88]], 0.05),
			]
		&"splitter":
			return [
				_circle(Vector2(0.5, 0.5), 0.38, 0.0),
				_line([[0.42, 0.14], [0.56, 0.4], [0.44, 0.6], [0.58, 0.86]], 0.07, true),
			]
		&"splitling":
			return [_poly([[0.2, 0.56], [0.3, 0.32], [0.5, 0.22], [0.7, 0.32], [0.8, 0.56]])]
		&"star_warper":  # A hooded body and the star it marks beside it
			return [
				_poly([[0.22, 0.86], [0.3, 0.42], [0.42, 0.14], [0.54, 0.42], [0.6, 0.86]]),
				_poly(
					[
						[0.78, 0.5],
						[0.82, 0.62],
						[0.94, 0.64],
						[0.84, 0.72],
						[0.88, 0.86],
						[0.78, 0.78],
						[0.68, 0.86],
						[0.72, 0.72],
						[0.62, 0.64],
						[0.74, 0.62]
					]
				),
			]
		&"gravity_node":  # An orb in its ring of pull
			return [
				_circle(Vector2(0.5, 0.5), 0.2, 0.0),
				_circle(Vector2(0.5, 0.5), 0.38, 0.05),
				_circle(Vector2(0.5, 0.5), 0.07, 0.0, true),
			]
		&"shield_bearer":
			return [
				_poly([[0.22, 0.12], [0.78, 0.12], [0.78, 0.5], [0.5, 0.9], [0.22, 0.5]]),
				_poly([[0.34, 0.24], [0.66, 0.24], [0.66, 0.48], [0.5, 0.72], [0.34, 0.48]], true),
			]
		&"mender":
			return [
				_poly([[0.38, 0.12], [0.62, 0.12], [0.62, 0.88], [0.38, 0.88]]),
				_poly([[0.12, 0.38], [0.88, 0.38], [0.88, 0.62], [0.12, 0.62]]),
			]
		&"mine_layer":
			return [
				_circle(Vector2(0.5, 0.5), 0.24, 0.0),
				_line([[0.5, 0.08], [0.5, 0.92]], 0.07),
				_line([[0.08, 0.5], [0.92, 0.5]], 0.07),
				_circle(Vector2(0.5, 0.5), 0.08, 0.0, true),
			]
		&"sniper":
			return [
				_circle(Vector2(0.5, 0.5), 0.32, 0.07),
				_line([[0.5, 0.06], [0.5, 0.34]], 0.06),
				_line([[0.5, 0.66], [0.5, 0.94]], 0.06),
				_line([[0.06, 0.5], [0.34, 0.5]], 0.06),
				_line([[0.66, 0.5], [0.94, 0.5]], 0.06),
			]
		&"wire_weaver":  # Two posts and the live cable between them
			return [
				_line([[0.2, 0.2], [0.2, 0.86]], 0.08),
				_line([[0.8, 0.2], [0.8, 0.86]], 0.08),
				_line([[0.2, 0.32], [0.38, 0.4], [0.5, 0.3], [0.62, 0.42], [0.8, 0.32]], 0.05),
				_circle(Vector2(0.2, 0.16), 0.06, 0.0),
				_circle(Vector2(0.8, 0.16), 0.06, 0.0),
			]
		&"scrap_hound":  # a low hound mid-dart
			return [
				_poly([[0.1, 0.5], [0.62, 0.4], [0.9, 0.46], [0.62, 0.6], [0.1, 0.62]]),
				_line([[0.24, 0.6], [0.16, 0.86]], 0.06),
				_line([[0.58, 0.58], [0.68, 0.86]], 0.06),
				_circle(Vector2(0.8, 0.47), 0.04, 0.0, true),
			]
		&"rock_lurker":  # a boulder with glowing cracks
			return [
				_poly(
					[
						[0.14, 0.78],
						[0.2, 0.36],
						[0.46, 0.18],
						[0.78, 0.26],
						[0.88, 0.6],
						[0.8, 0.82]
					]
				),
				_line([[0.36, 0.34], [0.48, 0.52], [0.42, 0.72]], 0.05, true),
				_line([[0.66, 0.36], [0.6, 0.58]], 0.05, true),
			]
		&"stone_thrower":  # a rock held overhead in two arms
			return [
				_circle(Vector2(0.5, 0.2), 0.14, 0.0),
				_poly([[0.28, 0.52], [0.72, 0.52], [0.78, 0.9], [0.22, 0.9]]),
				_line([[0.3, 0.54], [0.36, 0.26]], 0.08),
				_line([[0.7, 0.54], [0.64, 0.26]], 0.08),
			]
		&"kiln_beetle":  # A round shell over a glowing belly
			return [
				_poly([[0.14, 0.56], [0.24, 0.26], [0.5, 0.14], [0.76, 0.26], [0.86, 0.56]]),
				_circle(Vector2(0.5, 0.66), 0.18, 0.0),
				_circle(Vector2(0.5, 0.66), 0.08, 0.0, true),
			]
		&"cinder_priest":  # a hood and a tall staff over a vent
			return [
				_poly([[0.5, 0.1], [0.72, 0.4], [0.66, 0.9], [0.34, 0.9], [0.28, 0.4]]),
				_line([[0.82, 0.12], [0.82, 0.92]], 0.06),
				_circle(Vector2(0.82, 0.12), 0.08, 0.0),
			]
		&"frost_spitter":  # a lobbed blob on its arc
			return [
				_circle(Vector2(0.26, 0.7), 0.18, 0.0),
				_line([[0.36, 0.56], [0.52, 0.3], [0.7, 0.3], [0.82, 0.5]], 0.06),
				_circle(Vector2(0.82, 0.62), 0.1, 0.0),
			]
		&"glacier_turtle":  # a domed shell held in front
			return [
				_poly([[0.12, 0.7], [0.2, 0.34], [0.5, 0.18], [0.8, 0.34], [0.88, 0.7]]),
				_line([[0.3, 0.42], [0.7, 0.42]], 0.06, true),
				_line([[0.5, 0.22], [0.5, 0.66]], 0.06, true),
			]
	return [  # any other enemy: a hostile diamond with an eye
		_poly([[0.5, 0.08], [0.9, 0.5], [0.5, 0.92], [0.1, 0.5]]),
		_circle(Vector2(0.5, 0.5), 0.12, 0.0, true),
	]


static func _boss(id: StringName) -> Array:
	match id:
		&"heart_of_the_abyss":
			var mid := Vector2(0.5, 0.5)
			var path := []
			for k in 28:
				var turn := TAU * k / 28.0
				path.append(mid + Vector2(0.493 * cos(turn), 0.13 * sin(turn)).rotated(-0.49))
			return [
				_circle(mid, 0.309, 0.056),
				_poly(path),
				_circle(mid, 0.223, 0.0, true),
				_poly([[0.19, 0.2], [0.24, 0.12], [0.29, 0.19], [0.24, 0.26]]),
				_poly([[0.71, 0.81], [0.76, 0.74], [0.81, 0.8], [0.76, 0.88]]),
			]
		&"graftheart":
			# A carnivorous bloom around a slit seed.
			var petals := []
			var center := Vector2(0.5, 0.5)
			for k in 6:
				var d := Vector2.UP.rotated(k * TAU / 6.0)
				var flank := d.orthogonal() * 0.14
				var base := center + d * 0.24
				petals.append(_poly([center, base + flank, center + d * 0.46, base - flank]))
			petals.append(_circle(center, 0.19, 0.0, true))
			petals.append(_poly([[0.5, 0.35], [0.59, 0.5], [0.5, 0.65], [0.41, 0.5]]))
			return petals
		&"tollmaster":
			# Bell, suspended clapper and the split through its flared lip.
			return [
				_circle(Vector2(0.5, 0.19), 0.095, 0.05),
				_poly(
					[
						[0.14, 0.74],
						[0.25, 0.56],
						[0.3, 0.31],
						[0.4, 0.22],
						[0.6, 0.22],
						[0.7, 0.31],
						[0.75, 0.56],
						[0.86, 0.74]
					]
				),
				_poly(
					[
						[0.55, 0.75],
						[0.45, 0.54],
						[0.54, 0.54],
						[0.47, 0.33],
						[0.65, 0.59],
						[0.56, 0.59],
						[0.66, 0.75]
					],
					true
				),
				_circle(Vector2(0.5, 0.84), 0.073, 0.0),
			]
		&"silk_leviathan":
			# Crescent wings with two weighted silk tethers.
			return [
				_line([[0.24, 0.42], [0.22, 0.69]], 0.043),
				_line([[0.76, 0.42], [0.78, 0.69]], 0.043),
				_circle(Vector2(0.22, 0.71), 0.066, 0.0),
				_circle(Vector2(0.78, 0.71), 0.066, 0.0),
				_poly(
					[
						[0.04, 0.14],
						[0.38, 0.27],
						[0.5, 0.15],
						[0.62, 0.27],
						[0.96, 0.14],
						[0.79, 0.49],
						[0.59, 0.61],
						[0.5, 0.94],
						[0.41, 0.61],
						[0.21, 0.49]
					]
				),
				_poly([[0.5, 0.29], [0.59, 0.43], [0.5, 0.61], [0.41, 0.43]], true),
			]
		&"gatekeeper":
			return [
				_poly([[0.12, 0.92], [0.12, 0.3], [0.5, 0.08], [0.88, 0.3], [0.88, 0.92]]),
				_poly([[0.32, 0.92], [0.32, 0.46], [0.5, 0.34], [0.68, 0.46], [0.68, 0.92]], true),
			]
		&"brood_mother":
			return [
				_circle(Vector2(0.5, 0.42), 0.3, 0.0),
				_circle(Vector2(0.22, 0.8), 0.11, 0.0),
				_circle(Vector2(0.5, 0.86), 0.11, 0.0),
				_circle(Vector2(0.78, 0.8), 0.11, 0.0),
			]
		&"siege_engine":
			return [
				_poly([[0.1, 0.5], [0.62, 0.5], [0.62, 0.86], [0.1, 0.86]]),
				_line([[0.4, 0.56], [0.92, 0.2]], 0.16),
				_circle(Vector2(0.24, 0.86), 0.09, 0.0, true),
				_circle(Vector2(0.5, 0.86), 0.09, 0.0, true),
			]
		&"warlord":
			return [
				_line([[0.12, 0.88], [0.86, 0.14]], 0.07),
				_line([[0.88, 0.88], [0.14, 0.14]], 0.07),
				_poly([[0.3, 0.3], [0.7, 0.3], [0.7, 0.6], [0.5, 0.82], [0.3, 0.6]]),
			]
		&"hive_lens":
			var out := []
			for k in 8:
				var a := TAU * k / 8.0
				var d := Vector2(cos(a), sin(a))
				out.append(
					_line([Vector2(0.5, 0.5) + d * 0.36, Vector2(0.5, 0.5) + d * 0.46], 0.05)
				)
			out.append(_circle(Vector2(0.5, 0.5), 0.3, 0.0))
			out.append(_circle(Vector2(0.5, 0.5), 0.12, 0.0, true))
			return out
		&"foundry":
			return [
				_poly([[0.12, 0.62], [0.88, 0.62], [0.76, 0.92], [0.24, 0.92]]),
				_poly([[0.5, 0.08], [0.7, 0.36], [0.62, 0.56], [0.38, 0.56], [0.3, 0.36]]),
				_poly([[0.5, 0.3], [0.58, 0.44], [0.5, 0.54], [0.42, 0.44]], true),
			]
		&"tidecaller":  # A bell over two waves
			return [
				_poly([[0.36, 0.14], [0.64, 0.14], [0.74, 0.5], [0.26, 0.5]]),
				_circle(Vector2(0.5, 0.56), 0.06, 0.0, true),
				_line([[0.1, 0.7], [0.3, 0.62], [0.5, 0.7], [0.7, 0.62], [0.9, 0.7]], 0.05),
				_line([[0.1, 0.86], [0.3, 0.78], [0.5, 0.86], [0.7, 0.78], [0.9, 0.86]], 0.05),
			]
		&"twin_wardens":  # Two tower shields joined by a chain
			return [
				_poly([[0.08, 0.2], [0.34, 0.2], [0.34, 0.7], [0.21, 0.86], [0.08, 0.7]]),
				_poly([[0.66, 0.2], [0.92, 0.2], [0.92, 0.7], [0.79, 0.86], [0.66, 0.7]]),
				_circle(Vector2(0.42, 0.5), 0.05, 0.0, false),
				_circle(Vector2(0.5, 0.5), 0.05, 0.0, false),
				_circle(Vector2(0.58, 0.5), 0.05, 0.0, false),
			]
		&"clockwork_judge":  # A clock face, its two hands, a gear beneath
			return [
				_circle(Vector2(0.5, 0.4), 0.3, 0.0, false),
				_line([[0.5, 0.4], [0.5, 0.18]], 0.05),
				_line([[0.5, 0.4], [0.66, 0.48]], 0.05),
				_circle(Vector2(0.5, 0.84), 0.1, 0.0, false),
			]
		&"lantern_shade":  # An empty hood over a hanging lantern
			return [
				_poly([[0.5, 0.06], [0.78, 0.3], [0.74, 0.62], [0.26, 0.62], [0.22, 0.3]]),
				_poly([[0.5, 0.2], [0.64, 0.34], [0.6, 0.54], [0.4, 0.54], [0.36, 0.34]], true),
				_line([[0.5, 0.62], [0.5, 0.72]], 0.03),
				_poly([[0.42, 0.72], [0.58, 0.72], [0.6, 0.94], [0.4, 0.94]]),
				_circle(Vector2(0.5, 0.83), 0.05, 0.0, true),
			]
	return [  # any other boss: a crown
		_poly(
			[
				[0.12, 0.8],
				[0.12, 0.3],
				[0.32, 0.5],
				[0.5, 0.2],
				[0.68, 0.5],
				[0.88, 0.3],
				[0.88, 0.8]
			]
		),
		_line([[0.12, 0.8], [0.88, 0.8]], 0.06, true),
	]


## Draws `shapes` (unit box, y down) into `rect` of `ci` in `color`; returns the number drawn.
static func draw(ci: CanvasItem, shapes_list: Array, rect: Rect2, c: Color) -> int:
	var side := minf(rect.size.x, rect.size.y)
	var origin := rect.position + (rect.size - Vector2(side, side)) * 0.5
	var n := 0
	for s: Dictionary in shapes_list:
		var col := DARK if s.get("dark", false) else c
		match s["t"]:
			"line":
				var pts := PackedVector2Array()
				for p: Vector2 in s["pts"]:
					pts.append(origin + p * side)
				ci.draw_polyline(pts, col, maxf(1.0, float(s["w"]) * side), true)
			"poly":
				var pts := PackedVector2Array()
				for p: Vector2 in s["pts"]:
					pts.append(origin + p * side)
				ci.draw_colored_polygon(pts, col)
			"circle":
				var w: float = s["w"]
				ci.draw_circle(
					origin + s["c"] * side,
					s["r"] * side,
					col,
					w <= 0.0,
					-1.0 if w <= 0.0 else maxf(1.0, w * side),
					true
				)
		n += 1
	return n


## A biome's small landscape in its palette (BiomeDefinition.PALETTE_KEYS order: ground, ground_alt, cover, accent,
## edge, ambient, outline): its light above, its ground in two tones, cover stones and accent marks, outlined.
static func draw_biome(ci: CanvasItem, palette: Array[Color], rect: Rect2, locked: bool) -> void:
	var p := palette.duplicate()
	while p.size() < 7:
		p.append(Color.GRAY)
	if locked:
		for k in p.size():
			p[k] = Color(0.12, 0.14, 0.18).lerp(Color(0.2, 0.22, 0.27), p[k].get_luminance())
	var r := rect
	var horizon := r.position.y + r.size.y * 0.46
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, horizon - r.position.y)), p[5].darkened(0.55))
	ci.draw_circle(r.position + r.size * Vector2(0.76, 0.24), r.size.y * 0.09, p[3].lightened(0.2))
	ci.draw_rect(Rect2(r.position.x, horizon, r.size.x, r.end.y - horizon), p[0])
	for k in 3:
		var y := horizon + (r.end.y - horizon) * (0.22 + 0.26 * k)
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, (r.end.y - horizon) * 0.1), p[1])
	for k in 3:
		var cx := r.position.x + r.size.x * (0.18 + 0.3 * k)
		var base := horizon + r.size.y * (0.08 + 0.06 * (k % 2))
		var h := r.size.y * (0.26 - 0.05 * k)
		var stone := PackedVector2Array(
			[
				Vector2(cx - r.size.x * 0.1, base),
				Vector2(cx - r.size.x * 0.06, base - h),
				Vector2(cx + r.size.x * 0.05, base - h * 0.86),
				Vector2(cx + r.size.x * 0.1, base),
			]
		)
		ci.draw_colored_polygon(stone, p[2])
		ci.draw_polyline(stone, p[4], 2.0, true)
	ci.draw_rect(r, p[6], false, 3.0)


static func _pts(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Variant in pts:
		out.append(q if q is Vector2 else Vector2(q[0], q[1]))
	return out


static func _scaled(pts: Array, s: float) -> Array:
	var out := []
	for q: Array in pts:
		out.append([0.5 + (q[0] - 0.5) * s, 0.5 + (q[1] - 0.5) * s])
	return out


static func _line(pts: Array, w: float, dark := false) -> Dictionary:
	return {"t": "line", "pts": _pts(pts), "w": w, "dark": dark}


static func _poly(pts: Array, dark := false) -> Dictionary:
	return {"t": "poly", "pts": _pts(pts), "dark": dark}


static func _circle(c: Vector2, r: float, w: float, dark := false) -> Dictionary:
	return {"t": "circle", "c": c, "r": r, "w": w, "dark": dark}


static func _ellipse(c: Vector2, radii: Vector2) -> Dictionary:
	var pts := []
	for k in 24:
		var a := TAU * k / 24.0
		pts.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return _poly(pts)
