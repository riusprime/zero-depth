class_name SpellShapes
extends "astral_fragments.gd"
## Spell geometry shared by the campaign and Trials, using the same clock
## and materials with or without the campaign's particle library.

const FIRE := Color("#ff7623")
const ICE := Color("#77d7ff")
const ARC := Color("#b09aff")
const BLOOD := Color("#ef2055")
const ROSE := Color("#ff7190")
const ACID := Color("#aded3c")
const GOLD := Color("#ffe090")
const BODY := Vector3(0, 0.79, 0)
const SNOW_OPACITY := 0.76

## These fireballs already have a cut ember at the projectile position.
var compact := {}


func draw_spells(
	z: Dictionary, live: Array, fx: Dictionary, tick: int, pack: bool, t: Dictionary
) -> void:
	_zones(z, t, pack)
	for e: Array in live:
		_impact(e, tick - int(e[3]), t, pack)
	if not pack:
		for i in fx.balls.size():
			if compact.has(i):
				continue
			var p := SimPlane.to_3d(fx.balls[i], 1.2)
			var venom: bool = fx.ball_spell[i] == WorldReader.SPELL_VENOM_ORB
			_orb(p, ACID if venom else FIRE, i)


## Gold crystals below an orb indicate that dashing through it is still useful.
func _key(at: Vector3) -> void:
	patch(at, 0.63, GOLD, 0.68)
	for sign_dir in [-1.0, 1.0]:
		var d := around(time * 2.6) * float(sign_dir)
		shard(at + d * 0.46, UP * 0.3 - d * 0.13, 0.076, GOLD)


func _zones(z: Dictionary, t: Dictionary, pack: bool) -> void:
	for k in z.kind.size():
		var p := SimPlane.to_3d(z.pos[k])
		var r := float(z.r[k])
		var key := int(z.root[k])
		var left := float(z.left[k]) * 0.001
		var fade := minf(1.0, left * 4.0)
		match int(z.kind[k]):
			WorldReader.SPELL_ZONE_FIRE:
				if z.spell[k] != WorldReader.SPELL_BURNING_GROUND:
					_flames(p, r, fade, key)
			WorldReader.SPELL_ZONE_METEOR_MARK:
				patch(p, r * 1.05, FIRE, 0.48 + 0.39 * (1.0 - left), key)
				if t.get("bait", false):
					for j in 9:
						var d := around(j * TAU / 9.0)
						var c := ICE if int(z.aux[k]) == 2 else GOLD
						var travel := fposmod(time * 2.0, 1.0)
						fleck(p + d * (r - travel * 0.5) + UP * 0.16, -d * 0.36, 0.085, c)
				if not pack:
					_orb(p + UP * (0.6 + 11.0 * left), FIRE, key)
			WorldReader.SPELL_ZONE_BLIZZARD:
				patch(p, r, ICE, 0.25 * fade, key)
				for i in maxi(6, roundi(21 * density)):
					var u := fposmod(time * 1.58 + variation(i), 1.0)
					var d := around(i * 2.4 + time * 0.7)
					var at := p + d * r * (0.47 + variation(i + 8) * 0.47)
					fleck(
						at + UP * (1.7 - u * 1.52),
						-UP * 0.095 + d * 0.075,
						0.034,
						Color(ICE, SNOW_OPACITY * fade * sin(PI * u)),
						i
					)
			WorldReader.SPELL_ZONE_ORB:
				if t.get("slingshot", false) and int(z.aux[k]) == 0:
					_key(p + UP * 0.1)
				if not pack:
					_orb(p + UP, ARC, key)
					if t.get("wire", false):
						tether(SimPlane.to_3d(t.player, 0.75), p + BODY, 0.038, ARC)
			WorldReader.SPELL_ZONE_POOL, WorldReader.SPELL_ZONE_PUFF:
				var pool: bool = z.kind[k] == WorldReader.SPELL_ZONE_POOL
				patch(p, r, ACID, (0.46 if pool else 0.22) * fade, key)
				if t.get("toxic_burst", false) and pool:
					_key(p + UP * 0.13)
				for i in 9 if pool else 2:
					var u := fposmod(time * 0.9 + variation(i), 1.0)
					var d := around(i * 2.4 + 0.25 * sin(time))
					var dist := r * (0.25 + 0.65 * variation(i + key))
					if t.get("pull", false) and pool:
						dist = r + 1.32 - u * 1.67
					var at := p + d * dist + UP * (0.09 + u * 0.26)
					glow(at, 0.11 + 0.08 * variation(i), ACID, fade * sin(u * PI), i)
			WorldReader.SPELL_ZONE_VINE:
				for i in 4:
					var d := around(i * PI * 0.5)
					shard(
						p + d * 0.19, UP * 0.86 + d * 0.29, 0.11, Color(ACID, fade), i, Form.THORN
					)
				glow(p + BODY, 0.32, ACID, fade)
			WorldReader.SPELL_ZONE_HEMO:
				_orb(p + UP * 1.9, BLOOD, key)
			WorldReader.SPELL_ZONE_LEECH:
				patch(p, r, BLOOD, 0.2 * fade, key)


func _impact(e: Array, elapsed: int, t: Dictionary, pack: bool) -> void:
	var p := SimPlane.to_3d(e[1])
	var r := float(e[4])
	var key := int(e[6])
	var kind := int(e[0])
	var u := clampf(elapsed / 20.0, 0.0, 1.0)
	match kind:
		WorldReader.SPELL_FX_THORNS:
			# Heartbloom also hits inside the usual safe center.
			if t.get("heartbloom", false):
				spray(p, r * 0.73, u, ROSE, key, 18)
				patch(p, r * 0.75, ROSE, (1.0 - u) * 0.52, key)
		WorldReader.SPELL_FX_BURST, WorldReader.SPELL_FX_STRIKE:
			var big := kind == WorldReader.SPELL_FX_STRIKE
			u = minf(1, elapsed / (26.0 if big else 20.0))
			var reach := r * (1.0 - (1.0 - u) * (1.0 - u))
			var heat := 1.0 - u * u
			# The same landing decision as the particle layer. Sparks and
			# ground flames stay visible where both persistent fields overlap.
			if not e[7]:
				_fire_burst(p, r, u, key, big)
			patch(p, r * 1.2, FIRE, heat * 0.72, key)
			spray(p, r * 1.18, u, GOLD, key, 28 if big else 17)
			var count_flames := maxi(5, roundi((14 if big else 9) * density))
			for j in count_flames:
				var d := around(j * 2.4 + key)
				var at := p + d * reach * (0.35 + variation(j) * 0.63)
				var scale := (1.32 if big else 0.98) * (0.66 + variation(j + 7))
				flame(at, scale * heat, 0.37 * scale * heat, heat * 0.85, key + j)
		WorldReader.SPELL_FX_NOVA, WorldReader.SPELL_FX_SHATTER:
			var nova := kind == WorldReader.SPELL_FX_NOVA
			u = minf(1, elapsed / (24.0 if nova else 14.0))
			r = maxf(r, 1.2)
			spray(p, r, u, ICE, key)
			var reach := r * minf(0.89, 0.2 + u * 2.5)
			var floor_basis := Basis(UP, key * 1.2).scaled(Vector3(reach, 1, reach) * 1.35)
			var energy := 1.0 - u * u
			emit(Form.LIGHT, p + UP * RIM, floor_basis, Color(ICE, energy * 0.79), 1.4, key, 3.0)
			var n := maxi(5, roundi((21 if nova else 7) * density))
			for i in n:
				var s := i + key
				var d := around(i * TAU / n + key)
				var at := p + d * reach * (0.66 + 0.31 * variation(s))
				var h := (0.5 + 0.97 * variation(s + 17)) * energy
				shard(at, (UP + d * 0.69) * h, 0.21 * h, Color(ICE, energy), s)
				if nova and i % 2 == 0:
					shard(at, (UP + d * 1.7) * h * 0.43, 0.15 * h, Color(ICE, energy), s + 3)
					glow(at + UP * 0.16, 0.51, ICE, energy * 0.38, s)
		WorldReader.SPELL_FX_DISCHARGE, WorldReader.SPELL_FX_HEMO:
			var tint := ARC
			if kind == WorldReader.SPELL_FX_HEMO:
				tint = ROSE
			elif int(e[5]) in WorldReader.VENOM_DISCHARGES:
				tint = ACID
			spray(p, r, u, tint, key)
		WorldReader.SPELL_FX_DRAIN, WorldReader.SPELL_FX_SPIT:
			if not pack:
				var tip := SimPlane.to_3d(e[2])
				var at := p.lerp(tip, minf(1.0, elapsed / 7.0)) + BODY
				_orb(at, ACID if kind == WorldReader.SPELL_FX_SPIT else BLOOD, key)
		WorldReader.SPELL_FX_BOLT:
			# The close court also lights the floor around a strike.
			if not t.is_empty():
				_sky_strike(p, minf(1.0, elapsed / 10.0), key)
		WorldReader.SPELL_FX_ZAP:
			var end := SimPlane.to_3d(e[2], 0.65)
			var life := 7.0
			var fade := maxf(0, 1.0 - elapsed / life)
			if not pack:
				tether(p + BODY, end, 0.056, Color(ICE, fade), key)
			glow(end, 0.5, ARC, 0.54 * fade, key)
			spray(end - UP * 0.45, 0.85, 1.0 - fade, ARC, key, 5)


## The pressure front crosses the same footprint as the damage. Each plume
## expands sideways first, then rises and cools, with a shorter core flash.
func _fire_burst(p: Vector3, r: float, u: float, key: int, meteor: bool) -> void:
	var size := minf(1.78 if meteor else 1.24, r * 0.54)
	var still := ViewPrefs.reduced_motion
	var flare := (1.0 - u) * (0.46 if still else 1.0)
	var wave := 1.0 - pow(1.0 - u, 3.0)
	var peak := size * (0.51 + 0.62 * wave)
	var height := peak * (1.0 + u * 0.65)
	var count := 3 if still else maxi(4, roundi((10 if meteor else 7) * density))
	glow(p + UP * 0.54, size * (1.52 - u), GOLD, flare * flare, key)
	for j in count:
		var s := key + 17 * j
		var d := around(j * 2.4 + key)
		var offset := r * wave * (0.13 + 0.56 * variation(s))
		var rise := 0.27 + height * u * (0.48 + 0.79 * variation(s + 1))
		var at := p + d * offset + UP * rise
		var spread := 0.57 + 0.52 * variation(s + 7)
		var cloud := Basis.IDENTITY.scaled(Vector3(peak, height, peak) * spread)
		emit(Form.VAPOR, at, cloud, Color(FIRE, 0.9 * flare), 1.0, s, 2.0 + u)
		if not still:
			var arc := 4.0 * u * (1.0 - u)
			var ash := p + d * offset * 1.7 + UP * (0.18 + size * arc * (0.6 + variation(s)))
			fleck(ash, UP * (0.32 - u * 0.55) + d * 0.19, 0.09 * flare, Color("#713325", flare), s)


## The campaign bolt is the luminous core. Wrap it in ionized air and
## throw fragments from the foot of the strike, all following the same clock.
func _sky_strike(p: Vector3, u: float, key: int) -> void:
	var alpha := 1.0 - u * u
	var still := ViewPrefs.reduced_motion
	var energy := alpha * (0.48 if still else 1.0)
	var floor_basis := Basis(UP, key * 0.37).scaled(Vector3(2.15, 1, 2.15))
	emit(Form.LIGHT, p + UP * RIM, floor_basis, Color(ICE, energy * 0.72), 1.32, key, 2.0)
	var width := 0.65 + 0.24 * u
	var column := Basis.IDENTITY.scaled(Vector3(width, 5.0, width))
	emit(Form.VAPOR, p + UP * 4.35, column, Color(ARC, energy * 0.14), 1.2, key, 1.0)
	glow(p + UP * 0.34, 0.78, ICE, energy * 0.46, key)
	spray(p, 1.65, u, ICE, key, 4 if still else 11)
	for i in maxi(3, roundi(9 * density)):
		var d := around(key + i * 2.4)
		var h := 0.55 + 1.18 * variation(key + i)
		var at := p + d * (0.38 + 0.83 * u) + UP * (0.28 + h * u)
		var path := (d * 0.59 + UP * h) * (0.26 + 0.21 * alpha)
		fleck(at, path, 0.051 * alpha, Color(ARC, energy), i)


func _flames(p: Vector3, r: float, fade: float, key: int) -> void:
	var n := maxi(5, roundi((9 + r * r * 4.5) * density))
	coals(p, r * 1.22, 0.92 * fade, key)
	n = mini(n, 54)
	for i in n:
		var d := around(i * 2.39996 + key)
		var scale := (0.48 + variation(i + key) * 1.12) * fade
		var foot := p + d * r * sqrt(float(i) / n) * 0.93
		flame(foot, scale, 0.32 * scale, fade * 0.80, key + i)
		var a := fposmod(time * 0.83 + variation(i), 1.0)
		fleck(foot + UP * a * 1.7 + d * 0.43 * a, UP * 0.16, 0.035, Color(GOLD, (1.0 - a) * fade))
		if i % 6 == 0 and not ViewPrefs.reduced_motion:
			glow(
				foot + UP * (0.39 + 1.18 * a) + d * 0.18,
				0.31 + a * 0.28,
				Color("#67404b"),
				sin(a * PI) * fade * 0.20,
				key + i
			)


func _orb(p: Vector3, c: Color, key: int) -> void:
	glow(p, 0.39, c, 0.72, key)
	fleck(p - UP * 0.2, UP * 0.4, 0.21, c, key)
