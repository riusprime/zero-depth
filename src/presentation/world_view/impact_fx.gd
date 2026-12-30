class_name ImpactFx
extends RefCounted
## v0.8.0 GF2 (owner O20: "the enemies, when hit by a bullet, should have particles where it hit and coming behind,
## so we have an impact, a clear impact of it"): every hit the player lands on an enemy throws an impact in the
## owner's effect atlases (VfxCore's pools: fx_spark_shapes, fx_debris_chunks, fx_smoke_puffs), tinted by the hit's
## element (none: the hero's blue-white): a flash and a few sparks back out of the hit point, and a spray out of the
## far side of the body along the hit's direction. A bolt's is the full one (with chunks and a puff of smoke); a
## slash's is smaller; any other hit (an area, an ability, a chain) a small flash and sparks only.
## Where it reads (EI-07, presentation only): HitFeel hands it each DAMAGE event the player owns (on_hit) and, after
## the events, the player's live bolts (track): a bolt's direction is its velocity at the last sync (a bolt fired
## and landed inside one tick: from the hit point into the body's centre); a melee or other hit's runs from the hero
## through the body. Its timing is the event's tick, drawn at the effects layer's frame time (VfxCore.now: sim
## ticks plus the interpolation fraction), so it pauses and replays with the sim; no Timer decides anything.
## Budget (PRESENTATION §7, the v0.8.0 PF budget): at most MAX_LIVE impacts live (the oldest goes); a hit within
## MERGE_M of a live impact that began within MERGE_TICKS is merged into it (it grows to the stronger, nothing new
## is drawn), so a burst of hits on one spot draws once; the FULL newest draw at the frame's density, the rest at
## THIN of it; every piece goes through VfxCore's pools and its frame cap (MAX_SPRITES). The Options "Effects
## density" scales the pieces (VfxCore.density, set by the attack forms' canvas every frame: low 0.25). Starting
## values.
## A slash's impact is its own: a cut flash drawn along the
## slash (the swing's tangent where it struck: the blade's way across the body; a thrust's along its aim) and sparks
## thrown along that tangent, not the bolt's spray; at SLASH strength (at least a bolt's: the 0.6 share is gone), the
## finisher's FINISHER_MULT bigger; the same budget, merging and pools. Its flinch (on_hit's return) is stronger than
## a bolt's (FLINCH_SLASH) and knocks the pose away from the swing (HitFeel, AvatarBase.flinch's knock).

## A bolt's and a slash's impact are the pack's scenes (false: the old sprites, for before/after shots).
const PACK_HITS := true
## An impact's sprites are gone this many ticks after
## its hit (the pack's scenes: PackFx.SHORT).
const LIFE_TICKS := 13.0
const MAX_LIVE := 32
const FULL := 8
const THIN := 0.35
const MERGE_M := 0.45
const MERGE_TICKS := 3
## The kinds of hit and their strength (1: a bolt's full impact).
const BOLT := 0
const SLASH := 1
const OTHER := 2
const STRENGTH := [1.0, 1.1, 0.45]
## The finisher's slash impact is this much bigger; a slash's flinch strength and knock (a bolt's: 1, 0).
const FINISHER_MULT := 1.3
const FLINCH_SLASH := 1.35
const KNOCK_SLASH := 0.8
const KNOCK_FINISHER := 1.0
## A slash's sparks along its tangent at strength 1 and full density, and the cut's half-length (m).
const SLASH_SPARKS := 13
const CUT_HALF_M := 0.9
## The fixed iso camera's direction on the sim plane (IsoRig: yaw 45 degrees). A slash's cut is drawn on
## the struck body's side between the blade's way in and the camera (CAM_SIDE of the way to the camera), so the body
## doesn't hide it.
const CAM := Vector2(0.70710678, -0.70710678)
const CAM_SIDE := 0.65
## How far out (in body radii) the cut is drawn: the models stand a little outside their sim radius.
const CAM_OUT := 1.35
## A crit's impact is this much bigger.
const CRIT_MULT := 1.25
## Heights (m) a hit is drawn at: a bolt's flight height (SimPlane.CORE_HEIGHT), a slash's.
const BOLT_Y := SimPlane.CORE_HEIGHT
const SLASH_Y := 0.6
## The hero's blue-white (a hit with no element).
const HERO := Color(0.74, 0.88, 1.0)
## Pieces at strength 1 and full density.
const SPARKS := 6
const SPRAY := 8
const CHUNKS := 2

## Counts (tests and the probe): impacts added, merged into a live one, dropped past MAX_LIVE; pieces drawn in the
## last frame.
var added := 0
var merged := 0
var dropped := 0
var last_pieces := 0
## Live impacts: [hit point (Vector3), direction (Vector3, unit, flat), far side (Vector3), colour, start tick,
## strength, kind, seed, element kind, cached flight, critical].
var _live: Array = []
var _seed := 0
## The player's bolts at the last sync: id -> [velocity, spec key]; the frame before's while this one is built.
var _bolts := {}
## Spec key -> its impact colour, for one build (attack digest).
var _colors := {}
var _kinds := {}
var _digest := ""
var _art := ArtLayers.has(ArtLayers.EFFECTS)
var _hit_tints := {}


## Live impacts (tests).
func live() -> int:
	return _live.size()


func death_tint(e: SimEvent, fallback: Color) -> Color:
	var stamp: Array = _hit_tints.get(e.target_id, [])
	if stamp.is_empty() or stamp[0] != e.tick:
		return fallback
	return fallback.lerp(stamp[1], .82)


## The impact of DAMAGE event `e` (the player's, on an enemy): records it and returns [direction on the sim plane
## (away from the hit), strength, knock (0..1)] for the flinch. a slash's direction leans along the
## swing (away from the blade's way), its strength FLINCH_SLASH and its knock KNOCK_SLASH (the finisher's more).
func on_hit(reader: WorldReader, e: SimEvent, recent: Variant = null) -> Array:
	# The reader and impact pool stay in the same frame throughout HitFeel.sync.
	# A noncritical radial pulse has the same point, strength and direction on
	# every repeat. It merges into the same row unless that row was evicted.
	var radial := (
		recent != null
		and (e.tags & (SimEvent.TAG_PROJECTILE | SimEvent.TAG_MELEE)) == 0
		and (e.tags & (SimEvent.TAG_CRIT | SimEvent.TAG_DOUBLE_CRIT)) == 0
		and not _bolts.has(e.source_id)
	)
	if radial and recent.has(e.target_id):
		var previous: Array = recent[e.target_id]
		if previous[0] == e.tick and previous[1] == dropped:
			merged += 1
			if ArtLayers.has(ArtLayers.EFFECTS):
				_hit_tints.erase(e.target_id)
			return previous[2]
	_check_build(reader)
	var idx := reader.actor_index(e.target_id)
	var centre := reader.actor_pos(idx) if idx >= 0 else e.pos
	var radius := reader.actor_radius(idx) if idx >= 0 else 0.4
	var bolt: Array = _bolts.get(e.source_id, [])
	var kind := OTHER
	if not bolt.is_empty() or e.tags & SimEvent.TAG_PROJECTILE:
		kind = BOLT
	elif e.tags & SimEvent.TAG_MELEE:
		kind = SLASH
	var dir := Vector2.ZERO
	if not bolt.is_empty():
		dir = (bolt[0] as Vector2).normalized()
	if dir == Vector2.ZERO and kind == BOLT:
		dir = (centre - e.pos).normalized()
	if dir == Vector2.ZERO:
		dir = (centre - reader.player_pos()).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var c := HERO
	var fx := &""
	if not bolt.is_empty():
		c = _key_color(reader, String(bolt[1]))
		fx = _key_kind(String(bolt[1]))
	elif kind == SLASH:
		c = _key_color(reader, "#melee", reader.step_attack_id())
		fx = _key_kind("#melee:" + String(reader.step_attack_id()))  # The cut's pack scene is the element's
	var critical := (e.tags & SimEvent.TAG_CRIT) != 0
	var double_crit := (e.tags & SimEvent.TAG_DOUBLE_CRIT) != 0
	if ArtLayers.has(ArtLayers.EFFECTS):
		if fx != &"":
			_hit_tints[e.target_id] = [e.tick, c]
		else:
			_hit_tints.erase(e.target_id)
	var crit := CRIT_MULT if e.tags & SimEvent.TAG_CRIT else 1.0
	var s: float = STRENGTH[kind] * crit
	var y := BOLT_Y if kind == BOLT else SLASH_Y
	var at := SimPlane.to_3d(e.pos, y)
	if kind != BOLT:  # a slash lands on the body's near side, not at the hero's blade tip
		at = SimPlane.to_3d(centre - dir * radius, y)
	var far := SimPlane.to_3d(centre + dir * radius, y)
	if kind != SLASH:
		add(at, SimPlane.to_3d(dir), far, c, e.tick, s, kind, fx, critical, double_crit)
		var result := [dir, s, 0.0]
		if radial and idx >= 0:
			recent[e.target_id] = [e.tick, dropped, result]
		return result
	var fin := HitFeel.finisher_hit(reader, e)
	if fin:
		s *= FINISHER_MULT
	var tan := slash_tangent(reader.swing_motion(), dir)
	var face := (-dir).lerp(CAM, CAM_SIDE).normalized()
	at = SimPlane.to_3d(centre + face * radius * CAM_OUT, y)
	add(at, SimPlane.to_3d(tan), far, c, e.tick, s, kind, fx, critical, double_crit)
	var away := (dir + tan * 0.6).normalized()
	return [away, FLINCH_SLASH * crit, KNOCK_FINISHER if fin else KNOCK_SLASH]


## The way the blade crosses a body at `radial` (unit, hero -> body) for a swing's motion: a slash's
## tangent (right-to-left turns the sim angle up, left-to-right down; the spin turns up), a thrust's along its aim.
static func slash_tangent(motion: int, radial: Vector2) -> Vector2:
	match motion:
		WorldReader.MOTION_SLASH_LEFT_TO_RIGHT:
			return Vector2(radial.y, -radial.x)
		WorldReader.MOTION_THRUST:
			return radial
	return Vector2(-radial.y, radial.x)


## Records one impact (see on_hit): merged into a live one nearby that is still young, else added (the oldest goes
## past MAX_LIVE). False when merged.
func add(
	at: Vector3,
	dir: Vector3,
	far: Vector3,
	c: Color,
	tick: int,
	strength: float,
	kind: int,
	fx: StringName = &"",
	critical := false,
	double_crit := false
) -> bool:
	for imp: Array in _live:
		if (
			tick - int(imp[4]) <= MERGE_TICKS
			and tick >= int(imp[4])
			and (imp[0] as Vector3).distance_to(at) < MERGE_M
		):
			imp[5] = maxf(float(imp[5]), strength)
			imp[6] = mini(int(imp[6]), kind)
			imp[10] = critical or imp[10]
			imp[11] = double_crit or imp[11]
			merged += 1
			return false
	if _live.size() >= MAX_LIVE:
		_live.pop_front()
		dropped += 1
	_seed += 1
	_live.append(
		[
			at,
			dir.normalized(),
			far,
			c,
			tick,
			strength,
			kind,
			_seed * 7919 + 17,
			fx,
			[],
			critical,
			double_crit
		]
	)
	added += 1
	return true


## After the events of a sync: the player's live bolts (their direction and spec key) for the next sync's hits.
func track(reader: WorldReader) -> void:
	_hit_tints.clear()
	var now := {}
	var teams := reader.projectile_team_column()
	for i in teams.size():
		if teams[i] != 0:
			continue
		now[reader.projectile_id(i)] = [reader.projectile_vel(i), reader.projectile_spec_key(i)]
	_bolts = now


func _check_build(reader: WorldReader) -> void:
	var d := reader.attack_digest() + String(ElementLooks.energy_style)
	if d != _digest:
		_digest = d
		_colors.clear()
		_kinds.clear()


## The impact colour of a spec key (its first element's core; none: the hero's blue-white), cached for the build.
## `attack_id` given: the colour of that attack's spec (the Blade's step) under the cache key `key` + its id.
func _key_color(reader: WorldReader, key: String, attack_id: StringName = &"") -> Color:
	var k := key if attack_id == &"" else key + ":" + String(attack_id)
	if _colors.has(k):
		return _colors[k]
	var spec := reader.attack_spec(attack_id) if attack_id != &"" else reader.attack_spec_at(key)
	var els: Array = Array(spec.get("elements", PackedStringArray()))
	var c := HERO if els.is_empty() else AttackFormLooks.element_color(StringName(els[0]))
	if _colors.size() > 64:
		_colors.clear()
		_kinds.clear()
	_colors[k] = c
	# v0.9.0 VX V4: the first element's effects-layer kind, for the bolt's element extra.
	_kinds[k] = ElementLooks.kind(StringName(els[0])) if not els.is_empty() else &""
	return c


## v0.9.0 VX V4: the effects-layer kind of a spec key's first element (&"" for none), read with its colour.
func _key_kind(key: String) -> StringName:
	return _kinds.get(key, &"")


# --- Drawing (a VfxCore drawer: WorldViewRoot adds draw to the effects layer's drawers) ----------------------------
func draw(layer: VfxCore) -> void:
	var now := layer.now()
	var base := layer.density
	last_pieces = 0
	var keep: Array = []
	var shown := 0
	for k in range(_live.size() - 1, -1, -1):  # the newest first: the fresh hits keep their full look
		var imp: Array = _live[k]
		var age := now - float(imp[4])
		if age > LIFE_TICKS:
			continue
		keep.append(imp)
		if age < 0.0:
			continue
		var dn := base * (1.0 if shown < FULL else THIN)
		shown += 1
		var double_crit := imp.size() > 11 and bool(imp[11])
		if (
			imp.size() > 10
			and imp[10]
			and shown <= FULL
			and dn > 0.0
			and (double_crit or (dn >= 0.5 and ArtLayers.has(ArtLayers.EFFECTS)))
		):
			var u := clampf(age / LIFE_TICKS, 0.0, 1.0)
			var calm := ViewPrefs.reduced_motion
			var tint := Color(.80, .96, 1.0) if double_crit else Color(1.0, .66, .22)
			tint.a = (1.0 - u) * (.54 if calm else .93)
			layer.sprite(
				&"prism",
				imp[0],
				1.15 if calm else 1.65,
				tint,
				2 if calm else mini(7, int(u * 8)),
				.22
			)
			if double_crit:
				# Two cut facets lift through the ice-white impact. Even low effects
				# keeps the pair. Reduced motion freezes the lift and softens the light.
				var at: Vector3 = imp[0]
				var side := (imp[1] as Vector3).cross(Vector3.UP).normalized()
				var rise := 0.0 if calm else u * (1.0 - u) * .78
				for sign_k in [-1, 1]:
					var tilt := side * float(sign_k)
					var tip := at + tilt * (0.08 + rise * .75) + Vector3.UP * rise
					layer._crystal(
						tip,
						Vector3.UP + tilt * .55,
						(.32 + rise) * (1.0 - u),
						.11 * (1.0 - u),
						tint
					)
		last_pieces += _draw_one(layer, imp, clampf(age / LIFE_TICKS, 0.0, 1.0), dn)
	keep.reverse()
	_live = keep


## One impact at u (0..1) through its life, `dn` its density: the pieces it drew.
func _draw_one(layer: VfxCore, imp: Array, u: float, dn: float) -> int:
	var at: Vector3 = imp[0]
	var d: Vector3 = imp[1]
	var far: Vector3 = imp[2]
	var c: Color = imp[3]
	var s: float = imp[5]
	var kind: int = imp[6]
	var sd: int = imp[7]
	var t := 1.0 - (1.0 - u) * (1.0 - u)  # out fast, slowing
	var n := 0
	if kind == SLASH:
		return _draw_slash(layer, imp, u, dn)
	var n_sparks := maxi(1, int(round(SPARKS * s * dn)))
	var n_spray := maxi(1, int(round(SPRAY * s * dn))) if kind != OTHER else 0
	var fl := _flight(imp, n_sparks, n_spray)
	var side: Vector3 = fl[1]
	var hot: Color = fl[2]
	var sparks: PackedVector3Array = fl[3]
	var spray: PackedVector3Array = fl[4]
	var fx: StringName = imp[8] if imp.size() > 8 else &""
	# A bolt's flash, element extra and puff are the pack's hit (heavy: impact) scene.
	var packed := PACK_HITS and kind == BOLT and HitPack.hit(layer, fx, at, u, sd, s)
	# The flash where it hit.
	if u < 0.35 and not packed:
		var f := 1.0 - u / 0.35
		if layer.sprite(&"spark", at, 0.8 * s * (0.8 + 0.6 * u), Color(hot, f), sd % 4, 0.0):
			n += 1
	# Sparks back out of the hit point (toward the shooter and to the sides).
	var drop := Vector3(0, -0.5 * u * u, 0)
	var back := maxf(0.0, t - 0.18)
	var spark_c := Color(hot, 1.0 - u)
	if _art:
		# The bright point gives way to the element instead of leaving a white fan.
		spark_c = Color(hot.lerp(c, t * 0.69), (1.0 - u) * (1.0 - u * 0.42))
	n += layer.impact_fan(sparks, n_sparks, at, back, t, Vector3.ZERO, drop, 0.08 * s, spark_c, 0)
	if kind == OTHER:
		return n
	# The spray out of the far side, along the hit (spray_at's sums, its flight read from the cache).
	var u0 := maxf(0.0, u - 0.2)
	var t0 := 1.0 - (1.0 - u0) * (1.0 - u0)
	var drop0 := Vector3(0, -0.7 * u0 * u0, 0)
	drop = Vector3(0, -0.7 * u * u, 0)
	var w := 0.11 * s * (1.0 - 0.5 * u)
	var spray_c := Color(hot, (1.0 - u) * (1.0 - u * 0.3))
	if _art:
		spray_c = Color(hot.lerp(c, 0.23 + 0.44 * t), spray_c.a)
		w *= 1.13 - 0.60 * t
	n += layer.impact_fan(spray, n_spray, far, t0, t, drop0, drop, w, spray_c, 1)
	if kind != BOLT:
		return n
	# A bolt also knocks a couple of chunks out of the far side and leaves a puff where it hit.
	var chunk := Color(c.lerp(Color(0.8, 0.8, 0.82), 0.6), clampf((1.0 - u) * 1.6, 0.0, 1.0))
	for j in int(round(CHUNKS * s * dn)):
		var spread := (VfxCore.h(sd + 6, j) - 0.5) * 1.1
		var v := (d + side * spread).normalized()
		var q := (
			far
			+ v * s * (0.6 + 0.6 * VfxCore.h(sd + 7, j)) * t
			+ Vector3(0, 0.9 * t - 1.2 * t * t, 0)
		)
		if layer.sprite(&"debris", q, 0.2 * s, chunk, (sd + j) % 4, u * 5.0):
			n += 1
	if dn >= 0.5 and not packed:
		var puff := Color(
			Color(0.6, 0.6, 0.62).lerp(c, 0.25), 0.35 * (1.0 - u) * minf(1.0, u * 6.0)
		)
		if layer.sprite(
			&"smoke", at + Vector3(0, 0.25 * u, 0), (0.3 + 0.5 * u) * s, puff, sd % 4, sd * 0.1
		):
			n += 1
	# v0.9.0 VX V4: the element's own extra (Fire embers and smoke, a Lightning fork, Frost glints and shards, Venom a
	# splash, Bleed a splatter), for the FULL newest impacts only (inside MAX_LIVE and the merge); none at Low.
	if fx != &"" and dn >= layer.density and not packed:
		var before := layer.sprites_asked
		HeroFx.impact(layer, fx, at, d, u, sd, s * 0.8)
		n += layer.sprites_asked - before
	return n


## Impact `imp`'s flight, worked out once (again when a merge makes it stronger) instead of every frame:
## [strength, side, hot colour, each spark's way out times its reach, each spray piece's]; at least `n_sparks` and
## `n_spray` of them. The same sums as the per-frame ones (spray_at), so the pieces land on the same spots.
func _flight(imp: Array, n_sparks: int, n_spray: int) -> Array:
	var s: float = imp[5]
	var fl: Array = imp[9] if imp.size() > 9 else []
	if fl.is_empty() or float(fl[0]) != s:
		var c: Color = imp[3]
		var side0 := Vector3.UP.cross(imp[1] as Vector3).normalized()
		fl = [
			s,
			side0,
			Color(c.lerp(Color.WHITE, 0.45) * 2.4, 1.0),
			PackedVector3Array(),
			PackedVector3Array()
		]
		if imp.size() > 9:
			imp[9] = fl
		else:
			imp.append(fl)
	var d: Vector3 = imp[1]
	var side: Vector3 = fl[1]
	var sd: int = imp[7]
	var sparks: PackedVector3Array = fl[3]
	if sparks.size() < n_sparks:
		for j in range(sparks.size(), n_sparks):
			var a := (VfxCore.h(sd, j) - 0.5) * 2.4
			var v := (
				(-d * 0.55 + side * sin(a) + Vector3(0, 0.25 + 0.6 * VfxCore.h(sd + 1, j), 0))
				. normalized()
			)
			sparks.append(v * (s * (0.45 + 0.5 * VfxCore.h(sd + 2, j))))
		fl[3] = sparks
	var spray: PackedVector3Array = fl[4]
	if spray.size() < n_spray:
		for j in range(spray.size(), n_spray):
			spray.append(_spray_way(d, side, s, sd, j))
		fl[4] = spray
	return fl


## Spray piece j's way out of the far side times its reach (spray_at's flight).
static func _spray_way(d: Vector3, side: Vector3, s: float, sd: int, j: int) -> Vector3:
	var spread := (VfxCore.h(sd + 3, j) - 0.5) * 0.9
	var lift := 0.45 * VfxCore.h(sd + 4, j)
	var v := (d + side * spread + Vector3(0, lift, 0)).normalized()
	return v * (s * (1.0 + 1.2 * VfxCore.h(sd + 5, j)))


## Where spray piece j of impact `imp` is at u (0..1) through its life: out of the far side along the hit, spread a
## little to the sides and up, dropping as it slows.
static func spray_at(imp: Array, j: int, u: float) -> Vector3:
	var d: Vector3 = imp[1]
	var side := Vector3.UP.cross(d).normalized()
	var t := 1.0 - (1.0 - u) * (1.0 - u)
	var way := _spray_way(d, side, float(imp[5]), int(imp[7]), j)
	return (imp[2] as Vector3) + way * t + Vector3(0, -0.7 * u * u, 0)


## One slash impact at u (0..1), `dn` its density: a cut flash along the slash (a bright streak drawn out
## across the body from the hit, then fading, over a hot spark), and sparks thrown on along the tangent (spread a
## little, lifted, falling), a couple of chips back off the body. The pieces it drew.
func _draw_slash(layer: VfxCore, imp: Array, u: float, dn: float) -> int:
	var at: Vector3 = imp[0]
	var tan: Vector3 = imp[1]
	var c: Color = imp[3]
	var s: float = imp[5]
	var sd: int = imp[7]
	var hot := Color(c.lerp(Color.WHITE, 0.5) * 2.6, 1.0)
	if _art:
		hot = Color(hot.lerp(c, u * 0.76), 1.0)
	var n := 0
	var fx: StringName = imp[8] if imp.size() > 8 else &""
	# The cut and its flash are the pack's slash scene, turned to the slash.
	var packed := PACK_HITS and HitPack.slash(layer, fx, at, tan, u, sd, s)
	# The cut: drawn out along the slash in its first moment, then fading where it lies.
	if u < 0.5 and not packed:
		var f := 1.0 - u / 0.5
		var grow := minf(1.0, u / 0.12)
		var half := CUT_HALF_M * s * (0.4 + 0.6 * grow)
		var mid := at + tan * 0.15 * s
		if _art:
			mid += tan * (grow - 0.5) * 0.31 * s
			f *= 0.61 + 0.39 * f
		if layer.streak(
			&"spark", mid - tan * half, mid + tan * half, 0.24 * s * f, Color(hot, f), 2
		):  # the round cell drawn out: a line (the diagonal cell 1 thins to nothing on a ribbon)
			n += 1
		if layer.sprite(&"spark", at, 1.3 * s * (0.8 + 0.5 * u), Color(hot, f), sd % 4, 0.0):
			n += 1
	# Cache the directions once per impact and strength. Later frames at a lower density
	# use the same prefix. A stronger merged hit replaces the flight in _flight.
	var t := 1.0 - (1.0 - u) * (1.0 - u)
	var u0 := maxf(0.0, u - 0.16)
	var t0 := 1.0 - (1.0 - u0) * (1.0 - u0)
	var sparks := maxi(1, int(round(SLASH_SPARKS * s * dn)))
	var chips := int(round(2.0 * s * dn))
	var fl := _slash_flight(imp, sparks, chips)
	n += layer.impact_fan(
		fl[5],
		sparks,
		at,
		t0,
		t,
		Vector3(0, -0.6 * u0 * u0, 0),
		Vector3(0, -0.6 * u * u, 0),
		0.12 * s * (1.0 - (0.81 if _art else 0.50) * u),
		Color(hot, (1.0 - u) * (1.0 - u * 0.3)),
		0
	)
	var chip := Color(c.lerp(Color(0.85, 0.88, 0.92), 0.5), clampf((1.0 - u) * 1.6, 0.0, 1.0))
	var paths: PackedVector3Array = fl[6]
	for j in chips:
		var q := at + paths[j] * t + Vector3(0, 0.6 * t - 1.0 * t * t, 0)
		if layer.sprite(&"debris", q, 0.12 * s, chip, (sd + j) % 4, u * 6.0):
			n += 1
	return n


## Store blade rays separately. A nearby bolt can absorb this hit or a slash
## can replace an area hit without changing the strength or seed.
func _slash_flight(imp: Array, count: int, chips: int) -> Array:
	var fl := _flight(imp, 0, 0)
	if fl.size() == 5:
		fl.append(PackedVector3Array())
		fl.append(PackedVector3Array())
	var tan: Vector3 = imp[1]
	var s: float = imp[5]
	var sd: int = imp[7]
	var rays: PackedVector3Array = fl[5]
	if rays.size() < count:
		var side: Vector3 = fl[1]
		for j in range(rays.size(), count):
			var spread := (VfxCore.h(sd + 3, j) - 0.5) * 0.8
			var lift := 0.15 + 0.5 * VfxCore.h(sd + 4, j)
			var v := (tan + side * spread + Vector3(0, lift, 0)).normalized()
			rays.append(v * (s * (0.7 + 1.1 * VfxCore.h(sd + 5, j))))
		fl[5] = rays
	var paths: PackedVector3Array = fl[6]
	if paths.size() < chips:
		var back := (imp[0] as Vector3) - (imp[2] as Vector3)
		back.y = 0.0
		back = back.normalized() if back.length_squared() > 1e-6 else -tan
		for j in range(paths.size(), chips):
			var v := (back * 0.8 + tan * (VfxCore.h(sd + 9, j) - 0.3)).normalized()
			paths.append(v * s * 0.5)
		fl[6] = paths
	return fl


## Where slash spark j of impact `imp` is at u (0..1): out of the hit point along the slash's tangent,
## spread a little to the sides and up, dropping as it slows.
static func slash_spark_at(imp: Array, j: int, u: float) -> Vector3:
	var at: Vector3 = imp[0]
	var tan: Vector3 = imp[1]
	var s: float = imp[5]
	var sd: int = imp[7]
	var side := Vector3.UP.cross(tan).normalized()
	var t := 1.0 - (1.0 - u) * (1.0 - u)
	var spread := (VfxCore.h(sd + 3, j) - 0.5) * 0.8
	var lift := 0.15 + 0.5 * VfxCore.h(sd + 4, j)
	var v := (tan + side * spread + Vector3(0, lift, 0)).normalized()
	var reach := s * (0.7 + 1.1 * VfxCore.h(sd + 5, j))
	return at + v * reach * t + Vector3(0, -0.6 * u * u, 0)
