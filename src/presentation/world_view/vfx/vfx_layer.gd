class_name VfxLayer
extends VfxCore
## Real 3D effects for the elements (owner, 2026-10-09: "fire should be fire, even if minimalistic, that matches the
## style of the game … not a circle with bad made particles on top"; G2 Effects: "the after"; docs/art/VFX_REQUESTS.md).
## One look per element, drawn on every form: a lingering patch (field), an expanding ring, a line (beams, chains),
## a burst (bomb landings, blasts), and the statuses on an enemy. AttackFormCanvas calls it per frame instead of
## drawing its flat ground shapes when the new look is on (WorldViewRoot sets canvas.vfx); StatusVisuals draws the
## enemy statuses into it. Pools, lights and floor marks: VfxCore.
## Kinds: &"fire", &"storm", &"frost", &"venom", &"void", &"bleed".

const WARM := Color(1.0, 0.6, 0.28)
const COLD := Color(0.55, 0.75, 1.0)
const ICE := Color(0.72, 0.9, 1.0)
const VENOM := Color(0.45, 0.92, 0.3)
const VOID_GLOW := Color(0.62, 0.32, 1.0)
const VOID_TENDRIL := Color(0.5, 0.26, 0.9)
const BLOOD := Color(0.58, 0.05, 0.09)
const SCORCH := Color(0.05, 0.04, 0.035, 0.85)
## The fire props' flame sprites (were 2.2, 1.8, 1.4): the
## same warm hue, bright enough to read as fire, no longer blooming over the room.
const PROP_FIRE_COLOR := Color(1.6, 1.32, 1.04, 1.0)
const FROST_MARK := Color(0.78, 0.93, 1.0, 0.8)
const VENOM_MARK := Color(0.2, 0.55, 0.12, 0.85)
## The hero's lasting frost or venom patch (Blizzard, Venom Pool; field's `calm`) under the fight: its floor mark in a
## cooler, fainter ice and a fainter green, and a small light, so the patch reads without being the brightest thing
## on screen. A hostile patch keeps FROST_MARK / VENOM_MARK and FROST_LIGHT / VENOM_LIGHT.
const FROST_FIELD_MARK := Color(0.5, 0.84, 0.91, 0.45)
const VENOM_FIELD_MARK := Color(0.2, 0.55, 0.12, 0.55)
const FIELD_LIGHT := 0.35
const FROST_LIGHT := 0.9
const VENOM_LIGHT := 0.8
const BLOOD_MARK := Color(0.32, 0.02, 0.04, 0.9)
const VOID_MARK := Color(0.12, 0.04, 0.2, 0.85)
## v0.9.0 VX V43: the fire_patch decal's tint (Fire's core, ground-safe: AttackFormLooks.ground_safe keeps it).
const FIRE_PATCH_TINT := Color(1.0, 0.667, 0.2, 0.9)
## The closest two flames of different patches stand in one frame (m): overlapping patches (a dash's Flame Trail)
## thin out to about one layer of flames (owner, 2026-10-12: "that's too much fire").
const FLAME_SPACING := 0.8
## The hero's fire-patch flames at this much of their height and brightness.
const FIRE_LOW := 0.6
## Mark keys: an effect's seed times MARK_KINDS plus its kind, so two marks of one effect never collide.
const MARK_KINDS := 8
## The
## bursts' frame budget. The first BURST_FULL bursts of a frame draw as before (each with its light); past them a
## burst within BURST_MERGE_M of one already drawn this frame is merged into it (not drawn), the rest draw thinned
## (BURST_THIN of the density, no light of their own), and past BURST_MAX none is drawn. The canvas draws the newest
## effects first, so the fresh blasts keep their full look and the older smoke thins. Starting values (the probe:
## docs/roadmap/v0.8.0/evidence/PERF.md); the pools (VfxCore.POOLS) saturate at about 21 full explosions anyway.
const BURST_FULL := 12
const BURST_MAX := 32
const BURST_MERGE_M := 1.2
const BURST_THIN := 0.3
## A burst lighter than this (a small pop) has no light.
const POP_LIGHT_W := 0.5
## VFX_PACK R18: the fire explosion's fireball, debris and smoke are the pack's effects (PackFx);
## false keeps the sprite explosion (the before shots).
const PACK_EXPLOSION := true
## Pack explosion ids (picked by seed), the factor on the burst radius that makes the pack's ~3 m fireball fill
## it and the thinned burst's scale. no smoke cloud after it (the
## pack's smoke_vfx_02 hung 4 s over every blast).
const PACK_EXPLOSIONS: Array[StringName] = [
	&"explosion_fire_a", &"explosion_fire_b", &"explosion_fire_c"
]
const PACK_SCALE_PER_M := 1.0 / 1.5
const PACK_THIN_SCALE := 0.6
## A burst's seed is forgotten this long (ticks) after it was last drawn.
const PACK_SEEN_TICKS := 180.0

## VFX_PACK R19-R26, R28-R30, R41: the zones, rings, element bursts and the statuses on enemies are the
## pack's effects (PackFx); false keeps the old sprites for that area (the before shots). Each also falls back, one
## instance at a time, when PackFx has no room in the effect's family.
const PACK_ZONES := true  # fire, frost, venom and bleed patches; the element rings
const PACK_BURSTS := true  # frost, shatter, venom, bleed and Wildfire bursts
const PACK_STATUS := true  # burn, poison and frost on an enemy
## The most burn stacks a body's flames and light grow with: past it more stacks look the same, so a heavily burning
## crowd keeps its models readable (the owner: the fire "covers the whole enemies"). A starting value.
const BURN_STACKS_SHOWN := 3
## A burning body's light (it washed the model orange): this, and a little more a stack shown. Starting values.
const BURN_LIGHT := 0.45
const BURN_LIGHT_PER_STACK := 0.05
## What an element ring draws, for the frame probe's A/B runs (scripts/checks/frame_spans.gd --ab=no_ring,
## no_ring_light, no_ring_sparks): the ring at all, its light, the storm ring's sparks along its edge. The game
## never changes them.
const NO_PROP_FIRE: Array = []
static var rings_drawn := true
static var ring_lights := true
static var ring_sparks := true
## The pack effects (WorldViewRoot sets it); none: the sprite explosion draws.
var pack_fx: PackFx = null
## The pack explosion's child nodes the next burst() leaves out (the Mortar Grid's strikes: no Smoke).
var burst_hide: Array = []
## ring() is drawing a followed ring (its `follow`), read by the ring drawers' hold keys.
var ring_follow := false
var _pack_seen := {}  # seed -> the tick the burst was last drawn
## Each fire prop's fixed numbers by its seed (_prop_fire_numbers).
var _prop_fires := {}
var _fire_writer: Object = (
	ClassDB.instantiate(&"ZdEffects") if ClassDB.class_exists(&"ZdEffects") else null
)
var _burst_weight := 1.0  # W3-S4: the burst being drawn's weight (burst())
## The pack's zones, bursts and statuses (VfxPackViews).
var _views := VfxPackViews.new(self)
## The storm looks, the pack's lightning (StormPack).
var _storm := StormPack.new(self)
## The bleed status and the void rifts in the pack's style (GapPack).
var _gap := GapPack.new(self)


# --- Public: one call per form ----------------------------------------------------------------------------------
## A lingering patch of radius `r` at `c` (ground). `fade` 0..1, `age` in ticks, `sd` the effect's seed.
## `calm`: the hero's own lasting spell (Blizzard, Venom Pool), drawn quieter than a hostile patch (VfxPackViews).
func field(
	kind: StringName,
	c: Vector3,
	r: float,
	fade: float,
	age: float,
	sd: int,
	hostile := false,
	calm := false
) -> void:
	if fade <= 0.0:
		return
	match kind:
		&"fire":
			_fire(c, r, fade, age, sd, hostile)
		&"storm":
			_storm.field(c, r, fade, age, sd)
		&"frost":
			_frost_field(c, r, fade, age, sd, calm)
		&"venom":
			_liquid_field(c, r, fade, age, sd, VENOM, true, calm)
		&"bleed":
			_liquid_field(c, r, fade, age, sd, BLOOD, false)
		&"void":
			_gap.void_field(c, r, fade, age, sd)


## A ring of radius `r` at `c` now (its front), no fill. `follow`: `sd` names this one ring wherever it is (a
## travelling ring), so its held pack effects are keyed by `sd` alone and follow it as it flies; keyed by place they
## were released and taken again from PackFx every frame the ring moved (about a thousand spawns a second with one
## Ring). A followed ring's held effects stay at their animation's start, the look the ring was tuned with.
func ring(
	kind: StringName, c: Vector3, r: float, fade: float, age: float, sd: int, follow := false
) -> void:
	if r < 0.1 or fade <= 0.0 or not rings_drawn:
		return
	var was_off := _lights_off
	_lights_off = was_off or not ring_lights
	ring_follow = follow
	_ring_kind(kind, c, r, fade, age, sd)
	ring_follow = false
	_lights_off = was_off


## The hold key of the ring being drawn's effect in `slot` (ring()'s `follow`).
func ring_key(sd: int, slot: int, c: Vector3) -> int:
	return VfxPackViews.zkey(sd, slot, Vector3.ZERO if ring_follow else c)


## What a ring's held effect is set up with when it is first taken (none unless the ring is followed).
func ring_setup() -> Callable:
	return _hold_at_start if ring_follow else Callable()


## Holds a followed ring's new pack effect at its animation's start.
func _hold_at_start(node: Node3D) -> void:
	var anim := node.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim != null and anim.is_playing():
		anim.seek(0.0, true)
		anim.pause()


func _ring_kind(kind: StringName, c: Vector3, r: float, fade: float, age: float, sd: int) -> void:
	match kind:
		&"fire":
			_fire_ring(c, r, fade, age, sd)
		&"storm":
			_storm.ring(c, r, fade, age, sd)
		&"frost":
			_frost_ring(c, r, fade, age, sd)
		&"venom":
			_liquid_ring(c, r, fade, age, sd, VENOM)
		&"bleed":
			_liquid_ring(c, r, fade, age, sd, BLOOD)
		&"void":
			_gap.void_ring(c, r, fade, age, sd)


## A line from `a` to `b` (a beam or a chain at body height).
func line(kind: StringName, a: Vector3, b: Vector3, fade: float, age: float, sd: int) -> void:
	if fade <= 0.0:
		return
	match kind:
		&"fire":
			_fire_line(a, b, fade, age, sd)
		&"storm":
			_storm.lightning(a, b, fade, age, sd, COLD)
		&"frost":
			_frost_line(a, b, fade, age, sd)
		&"venom":
			_liquid_line(a, b, fade, age, sd, VENOM, VENOM_MARK)
		&"bleed":
			_liquid_line(a, b, fade, age, sd, BLOOD, BLOOD_MARK)
		&"void":
			_gap.void_line(a, b, fade, age, sd)


## A burst of radius `r` at `c` (ground), `u` (0..1) through its life: a bomb landing or a blast.
## `weight` (0..1, BlastLook: a hook blast's damage) dims it: its pieces at BURST_THIN..1 of
## the density, its light at `weight` (none below POP_LIGHT_W: a small pop). The caller sizes `r`.
func burst(kind: StringName, c: Vector3, r: float, u: float, sd: int, weight := 1.0) -> void:
	bursts_asked += 1
	var full := bursts_drawn < BURST_FULL
	if not _claim(&"burst", c, BURST_MERGE_M) and not full:
		bursts_merged += 1
		return
	if bursts_drawn >= BURST_MAX:
		bursts_skipped += 1
		return
	bursts_drawn += 1
	var base := density
	if not full:
		density = base * BURST_THIN
		_lights_off = true
	density *= lerpf(BURST_THIN, 1.0, clampf(weight, 0.0, 1.0))
	_lights_off = _lights_off or weight < POP_LIGHT_W
	_burst_weight = clampf(weight, 0.0, 1.0)
	_burst_kind(kind, c, r, u, sd)
	density = base
	_lights_off = false
	_burst_weight = 1.0


## Only the floor mark burst(kind, c, r,...) leaves (the same key, texture, size and colour), for a
## burst wholly off screen whose pieces are not drawn (StatusVisuals' payoffs): the mark is there when the camera
## arrives. A kind that leaves none does nothing.
func burst_mark(kind: StringName, c: Vector3, r: float, sd: int) -> void:
	match kind:
		&"frost", &"shatter":
			mark(sd * MARK_KINDS + 1, &"frost_burst", c, r * 1.35, FROST_MARK)
		&"venom":
			mark(sd * MARK_KINDS + 2, _splat(sd), c, r * 1.3, VENOM_MARK)
		&"bleed":
			mark(sd * MARK_KINDS + 2, _splat(sd), c, r * 1.3, BLOOD_MARK)
		&"storm", &"void":
			pass
		_:  # the fire explosions (wildfire, the default): the scorch of _explosion_rest
			mark(sd * MARK_KINDS, &"scorch", c, r * 1.25, SCORCH)


## Only the floor mark line(kind, a, b,...) leaves at `b`, for a line wholly off screen.
func line_mark(kind: StringName, b: Vector3, sd: int) -> void:
	match kind:
		&"venom":
			mark(sd * MARK_KINDS + 2, _splat(sd), Vector3(b.x, 0.0, b.z), 0.7, VENOM_MARK)
		&"bleed":
			mark(sd * MARK_KINDS + 2, _splat(sd), Vector3(b.x, 0.0, b.z), 0.7, BLOOD_MARK)


func _burst_kind(kind: StringName, c: Vector3, r: float, u: float, sd: int) -> void:
	match kind:
		&"storm":
			_storm.burst(c, r, u, sd)
		&"frost":
			_frost_burst(c, r, u, sd)
		&"shatter":  # A frozen enemy's shatter: the frost burst and a small ice patch
			_frost_burst(c, r, u, sd, true)
		&"wildfire":  # Wildfire from a burning kill: fire_area_03, or the fire sprites' explosion
			if not (PACK_BURSTS and pack_fx != null and _views.wildfire(c, r, u, sd)):
				_explosion(c, r, u, sd)
		&"venom":
			_liquid_burst(c, r, u, sd, VENOM, VENOM_MARK, true)
		&"bleed":
			_liquid_burst(c, r, u, sd, BLOOD, BLOOD_MARK, false)
		&"void":
			_gap.void_burst(c, r, u, sd)
		_:
			_explosion(c, r, u, sd)


## An enemy's statuses at `p` (its feet), body radius `r`, body `top` (m above its feet): {burn, shock, bleed, frost,
## frozen, poison: stacks}. Everything sits on the body's outside or above it, never inside it (the body hides it).
## Burning: flames on the body; shocked: arcs over it; bleeding: red drips; poisoned: bubbles and green drips;
## frost: ice crystals at its feet, frozen: a crystal cage and frost under it.
func status(p: Vector3, r: float, on: Dictionary, sd: int, top: float = 0.9) -> void:
	var age := _now
	var burn: int = mini(on.get(&"burn", 0), BURN_STACKS_SHOWN)
	if burn > 0:
		var packed := PACK_STATUS and pack_fx != null and _views.burn(p, r, burn, sd, top)
		var n := 0 if packed else clampi(1 + burn / 2, 1, 4)
		for k in n:
			var a := TAU * (k / float(n) + h(sd, k))
			# Round the body's top edge, licking up past it.
			var q := p + Vector3(cos(a) * r, top * (0.5 + 0.35 * h(sd + 1, k)), sin(a) * r)
			var beat := 0.85 + 0.15 * sin(age * 0.4 + TAU * h(sd + 2, k))
			var hgt := (0.45 + 0.25 * h(sd + 3, k) + 0.04 * burn) * beat
			var cell := (k + int(age / 11.0)) % 4
			_put(
				&"flame",
				_facing(q, hgt * 0.72, hgt, false),
				Color(1.6, 1.4, 1.2, 1.0),
				cell,
				0.0,
				h(sd, k) * 10.0
			)
		if not packed:
			_embers(p + Vector3(0, top, 0), age, sd, 2, 1.0)
		# A status light (merged, the brightest few: VfxCore.STATUS_LIGHTS_MAX).
		_light_status(
			p + Vector3(0, top + 0.4, 0), WARM, BURN_LIGHT + BURN_LIGHT_PER_STACK * burn, 3.0
		)
	var shock: int = on.get(&"shock", 0)
	if shock > 0 and not _storm.shock(p, r, sd, age, top) and (int(age / 3.0) + sd) % 3 != 0:
		var strike := int(age / 3.0)
		var a := TAU * h(sd + strike, 1)
		var b := a + PI * (0.6 + 0.6 * h(sd + strike, 2))
		_storm.lightning(
			p + Vector3(cos(a) * r, 0.35 + 0.5 * h(sd + strike, 3), sin(a) * r),
			p + Vector3(cos(b) * r, 0.35 + 0.5 * h(sd + strike, 4), sin(b) * r),
			0.9,
			age,
			sd + 5,
			COLD,
			0.28,
			false
		)
	var bleed: int = on.get(&"bleed", 0)
	if bleed > 0:  # The pack's drips and splatter (GapPack), or the old drips
		_gap.bleed_status(p, r, top, age, sd, bleed)
	var poison: int = on.get(&"poison", 0)
	if poison > 0 and not (PACK_STATUS and pack_fx != null and _views.poison(p, r, sd, top)):
		_drips(p, r, top, age, sd + 3, mini(2, 1 + poison / 4), VENOM)
		for k in mini(4, 1 + poison / 2):
			_bubble(p + Vector3(0, top * 0.8, 0), r * 0.6, age, sd + 9 * k, 0.2, 1.0, 40.0, VENOM)
	var frozen := on.has(&"frozen")
	# The pack's mist at the feet replaces the frost crystals; a frozen enemy keeps our cage (and gets the mist too)
	var mist: bool = (
		(frozen or on.get(&"frost", 0) > 0)
		and PACK_STATUS
		and pack_fx != null
		and _views.frost(p, r, sd)
	)
	var frost := (
		0 if (mist and not frozen) else _thin(&"ice", 6 if frozen else mini(on.get(&"frost", 0), 4))
	)
	for k in frost:
		var a := TAU * k / maxf(frost, 1) + h(sd, k + 20)
		var out := Vector3(cos(a), 0, sin(a))
		var lean := (-0.35 if frozen else 0.45) + 0.15 * h(sd, k + 21)
		var hgt := (1.05 if frozen else 0.35) * (0.8 + 0.4 * h(sd, k + 22))
		_crystal(p + out * (r * (1.0 if frozen else 0.95)), Vector3.UP + out * lean, hgt, 0.22, ICE)
	if frozen:
		mark(_status_key(sd, 2, 0), &"frost", p, r * 2.4, FROST_MARK)


## A fire prop's flames (a barrel or a brazier) at `p`, the top of its fire: three tongues swapping shape and a few
## embers. The prop has its own light (StageKit); this is the flame you see, bright enough to bloom (owner,
## 2026-10-12: the torch flames should halo, not stay flat).
func prop_fire(p: Vector3, sd: int) -> void:
	var age := _now
	var c: Array = _prop_fires.get(sd, NO_PROP_FIRE)
	if c.is_empty() or c[0] != p:
		c = _prop_fire_numbers(p, sd)
		_prop_fires[sd] = c
	var feet: PackedVector3Array = c[1]
	var n: PackedFloat64Array = c[2]
	if _fire_writer != null and not record and not _hero_on and _full_prop_fire(p, feet, n):
		return
	for k in 3:
		var o := k * 5
		var beat := 0.85 + 0.15 * sin(age * n[o] + n[o + 1])
		var hgt := n[o + 2] * beat
		var cell := (k + int(age / n[o + 3])) % 4
		_put(
			&"flame", _facing(feet[k], hgt * 0.7, hgt, false), PROP_FIRE_COLOR, cell, 0.0, n[o + 4]
		)
	_embers(p, age, sd, 2, 1.0)


## Only take the batch path when all five pieces will fit. The normal spark
## thinning decision happens after three flames have consumed their slots.
func _full_prop_fire(p: Vector3, feet: PackedVector3Array, n: PackedFloat64Array) -> bool:
	var flame: Dictionary = pools.get(&"flame", NO_POOL)
	var spark: Dictionary = pools.get(&"spark", NO_POOL)
	if flame.is_empty() or spark.is_empty() or _sprite_left < 5:
		return false
	var f: int = flame.used
	var s: int = spark.used
	if f + 3 > int(flame.cap) or s + 2 > int(spark.cap):
		return false
	if (
		s >= int(float(spark.cap) * PRESSURE)
		or MAX_SPRITES - _sprite_left + 3 >= int(MAX_SPRITES * PRESSURE)
	):
		return false
	if not _fire_writer.prop_fire(
		flame.mm, f, spark.mm, s, _cam_basis, feet, n, p, PROP_FIRE_COLOR, _now
	):
		return false
	flame.used = f + 3
	spark.used = s + 2
	_sprite_left -= 5
	sprites_asked += 5
	return true


## A fire prop's numbers that never change, worked out once (the prop and its seed stay): [its foot, its three
## flames' feet, per flame its beat's rate and phase, its base height, its frame period and its seed for the shader].
## The same sums prop_fire made every frame for every fire of the floor.
static func _prop_fire_numbers(p: Vector3, sd: int) -> Array:
	var feet := PackedVector3Array()
	var n := PackedFloat64Array()
	for k in 3:
		var a := TAU * (k / 3.0 + h(sd, k))
		feet.append(p + Vector3(cos(a), 0, sin(a)) * 0.07 * float(k > 0))
		n.append(0.4 + 0.15 * h(sd + 1, k))
		n.append(TAU * h(sd + 2, k))
		n.append(0.62 if k == 0 else 0.42 + 0.12 * h(sd + 3, k))
		n.append(8.0 + 4.0 * h(sd, k + 40))
		n.append(h(sd, k) * 10.0)
	# The two embers also have fixed phase, period and direction.
	for j in 2:
		var period := 34.0 + 20.0 * h(sd, j)
		var angle := TAU * h(sd + 2, j)
		n.append(period)
		n.append(h(sd + 1, j) * period)
		n.append(cos(angle) * 0.25)
		n.append(sin(angle) * 0.25)
	return [p, feet, n]


static func _status_key(sd: int, kind: int, slot: int) -> int:
	return -((sd * 4096 + slot) * MARK_KINDS + kind) - 1


static func _splat(k: int) -> StringName:
	return [&"splat0", &"splat1", &"splat2", &"splat3"][posmod(k, 4)]


# --- Fire -------------------------------------------------------------------------------------------------------
## Fire over a patch: upright flames with a taller core, rising embers, a little smoke, warm light, a scorch.
func _fire(c: Vector3, r: float, fade: float, age: float, sd: int, hostile := false) -> void:
	if PACK_ZONES and pack_fx != null and _views.fire(c, r, fade, age, sd, hostile):
		return
	# The hero's flames inside FIRE_DRAW_R of the patch, lower and dimmer (VfxPackViews).
	var dr := r * (1.0 if hostile else VfxPackViews.FIRE_DRAW_R)
	var low := 1.0 if hostile else FIRE_LOW
	var n := clampi(int(round((3.0 + r * r * 2.0) * density)), 3, 16)
	for k in n:
		var a := TAU * h(sd, k)
		# The first three flames make a taller core near the centre, so the patch reads as one blaze.
		var d := sqrt(h(sd + 3, k)) * dr * (0.3 if k < 3 else 0.85)
		var p := c + Vector3(cos(a) * d, 0.0, sin(a) * d)
		# Each flame breathes on its own beat and swaps its shape now and then.
		var beat := 0.85 + 0.15 * sin(age * (0.35 + 0.2 * h(sd + 5, k)) + TAU * h(sd + 7, k))
		var hgt := (
			(0.6 + 0.55 * h(sd + 9, k))
			* (0.6 + 0.4 * (1.0 - d / maxf(r, 0.01)))
			* beat
			* fade
			* (1.25 if k < 3 else 1.0)
			* low
		)
		if _flame(p, hgt, k, age, sd, fade * low) and k % 2 == 0:
			_embers(p, age, sd + k * 13, 1, fade)
	if _claim(&"fire_smoke", c, 1.6):
		_smoke(c + Vector3(0, 0.5, 0), age, sd + 77, 0.35 + r * 0.25, fade * 0.45, 70.0)
	_light_merged(
		c + Vector3(0, 0.9, 0),
		WARM,
		(
			(2.6 + r)
			* fade
			* (0.85 + 0.15 * sin(age * 0.9 + sd))
			* (1.0 if hostile else VfxPackViews.FIRE_LIGHT)
		),
		r + 3.5,
		2.5
	)
	mark(sd * MARK_KINDS, &"scorch", c, r * 1.1, SCORCH)
	# v0.9.0 VX V43: the owner's fire_patch under the flames once installed (the flames alone are the fallback), tinted
	# Fire's own colour, which keeps out of the telegraphs' hostile hues (V49: ground_safe leaves it as it is).
	if has_tex("fire_patch"):
		mark(sd * MARK_KINDS + 5, &"fire_patch", c, r, FIRE_PATCH_TINT)


## A flame at `p`, unless one already burns within FLAME_SPACING this frame; true when drawn.
func _flame(p: Vector3, hgt: float, k: int, age: float, sd: int, fade: float) -> bool:
	if not _claim(&"flame", p, FLAME_SPACING, sd):
		return false
	var cell := (k + int(age / (9.0 + 5.0 * h(sd, k + 40)))) % 4
	_put(
		&"flame",
		_facing(p, hgt * 0.72, hgt, false),
		Color(1.6, 1.4, 1.2, fade),
		cell,
		0.0,
		h(sd, k) * 10.0
	)
	return true


## Flames along a ring's edge.
func _fire_ring(c: Vector3, r: float, fade: float, age: float, sd: int) -> void:
	if PACK_ZONES and pack_fx != null and _views.ring(&"fire", c, r, fade, sd):
		return
	var n := clampi(int(r * 4.0 * density), 8, 24)
	for k in n:
		var a := TAU * (k + 0.3 * h(sd, k)) / n
		var hgt := (0.5 + 0.35 * h(sd + 1, k)) * fade
		_flame(c + Vector3(cos(a), 0, sin(a)) * r, hgt, k, age, sd, fade)
	_light(c + Vector3(0, 0.8, 0), WARM, 2.0 * fade, r + 2.5)


## Flames along the ground under a beam.
func _fire_line(a: Vector3, b: Vector3, fade: float, age: float, sd: int) -> void:
	var g0 := Vector3(a.x, 0.05, a.z)
	var g1 := Vector3(b.x, 0.05, b.z)
	var n := clampi(int(g0.distance_to(g1) / 0.55), 2, 24)
	for k in n:
		var t := (k + 0.5) / n
		var side := Vector3(h(sd, k) - 0.5, 0, h(sd + 1, k) - 0.5) * 0.4
		_flame(g0.lerp(g1, t) + side, (0.45 + 0.35 * h(sd + 2, k)) * fade, k, age, sd, fade)
	_light(g0.lerp(g1, 0.5) + Vector3(0, 0.8, 0), WARM, 2.2 * fade, g0.distance_to(g1) * 0.5 + 2.5)


## Rising embers from `p`: `n` sparks on short cycles.
func _embers(p: Vector3, age: float, sd: int, n: int, fade: float) -> void:
	for j in _thin(&"spark", n):
		var period := 34.0 + 20.0 * h(sd, j)
		var u := fposmod(age + h(sd + 1, j) * period, period) / period
		var a := TAU * h(sd + 2, j)
		var q := p + Vector3(cos(a) * 0.25 * u, 0.2 + 1.4 * u, sin(a) * 0.25 * u)
		var s := 0.07 * (1.0 - u * 0.6)
		_put(&"spark", _facing(q, s, s, true), Color(2.2, 1.1, 0.35, (1.0 - u) * fade), 3, 0.0, 0.0)


## A smoke puff rising from `p` on a `period`-tick cycle, `size` across at the start, tinted `tint`.
func _smoke(
	p: Vector3,
	age: float,
	sd: int,
	size: float,
	alpha: float,
	period: float,
	tint: Color = Color(0.46, 0.43, 0.41)
) -> void:
	var u := fposmod(age + h(sd, 1) * period, period) / period
	var q := p + Vector3((h(sd, 2) - 0.5) * 0.6 * u, 1.4 * u, (h(sd, 3) - 0.5) * 0.6 * u)
	var s := size * (0.6 + 1.1 * u)
	var a := alpha * sin(PI * u)
	_put(
		&"smoke",
		_facing(q, s, s, true, h(sd, 4) * TAU),
		Color(tint, a),
		int(h(sd, 5) * 4.0),
		0.0,  # alpha fades it: a dissolve broke the puff into streaks
		h(sd, 6)
	)


## A bomb landing: a fireball that blooms and burns out (fading, darkening, no streaks), debris thrown out, a smoke
## cloud that rises after it, a light flash, a ragged scorch.
func _explosion(c: Vector3, r: float, u: float, sd: int) -> void:
	if PACK_EXPLOSION and pack_fx != null:
		_pack_explosion(c, r, sd)
	else:
		_explosion_sprites(c, r, u, sd)
	_explosion_rest(c, r, u, sd)


## The pack's fire explosion, once per burst (the first frame its seed is drawn). A thinned burst
## (past BURST_FULL) is a smaller one.
func _pack_explosion(c: Vector3, r: float, sd: int) -> void:
	var seen := _pack_seen.has(sd)
	_pack_seen[sd] = now()
	if seen:
		return
	for k: int in _pack_seen.keys():
		if absf(now() - float(_pack_seen[k])) > PACK_SEEN_TICKS:
			_pack_seen.erase(k)
	var size := r * PACK_SCALE_PER_M
	var id := PACK_EXPLOSIONS[absi(sd) % PACK_EXPLOSIONS.size()]
	if _lights_off:  # the thinned burst (burst() turns the light off for it)
		pack_fx.spawn(id, c, size * PACK_THIN_SCALE, {}, -1.0, 1.0, burst_hide)
		return
	pack_fx.spawn(id, c, size, {}, -1.0, 1.0, burst_hide)


## The frame as VfxCore starts it, and the pack's (its pause clock).
func begin(p_now: float) -> void:
	super.begin(p_now)
	_views.begin(pack_fx)
	_storm.begin(pack_fx)
	if pack_fx == null:
		return
	pack_fx.follow(p_now)


## The frame's end: the pack effects nothing touched this frame (a patch, ring or status that ended) go back to PackFx.
func finish() -> void:
	super.finish()
	_views.end()
	_storm.end()


func _explosion_sprites(c: Vector3, r: float, u: float, sd: int) -> void:
	var bloom := clampf(u / 0.2, 0.0, 1.0)
	var burn := clampf((u - 0.1) / 0.3, 0.0, 1.0)
	if burn < 1.0:
		for k in 3:
			var a := TAU * h(sd, k)
			var off := Vector3(cos(a), 0, sin(a)) * r * 0.35 * h(sd + 1, k)
			var s := r * (0.9 + 0.5 * h(sd + 2, k)) * (0.5 + 0.7 * bloom + 0.2 * burn)
			var hot := 1.0 - burn
			_put(
				&"blast",
				_facing(c + off + Vector3(0, 0.05 + 0.4 * burn, 0), s, s, false),
				Color(1.8, 1.0 + 0.6 * hot, 0.5 + 0.9 * hot, hot * hot),
				(sd + k) % 4,
				0.0,
				h(sd, k)
			)
	var nd := _thin(&"debris", int(round(4 * density)))
	for k in nd:
		var a := TAU * (k + h(sd + 4, k)) / maxf(nd, 1)
		var sp := r * (0.9 + 0.8 * h(sd + 5, k))
		var t := clampf(u * 1.6, 0.0, 1.0)
		var q := (
			c
			+ Vector3(
				cos(a) * sp * t,
				(2.4 * t - 2.6 * t * t) * (0.8 + h(sd + 6, k)) + 0.15,
				sin(a) * sp * t
			)
		)
		var s := 0.9 + 0.4 * h(sd + 7, k)
		_put(
			&"debris",
			_facing(q, s, s, true, u * 6.0 * (h(sd, k) - 0.5)),
			Color(0.95, 0.9, 0.85, 1.0 - clampf((u - 0.35) / 0.2, 0.0, 1.0)),
			(sd + k) % 4,
			0.0,
			0.0
		)
	# The smoke takes over as the fireball goes: a cloud that rises and spreads, light grey so it reads on dark floors.
	for k in _thin(&"smoke", int(round(5 * density))):
		var a := TAU * h(sd + 8, k)
		var q := c + Vector3(cos(a) * r * 0.45, 0.5 + 1.6 * u, sin(a) * r * 0.45)
		var s := r * (0.8 + 1.0 * u) * (0.8 + 0.4 * h(sd + 11, k))
		var al := 0.85 * clampf((u - 0.08) / 0.2, 0.0, 1.0) * (1.0 - u) * (1.0 - u * 0.3)
		_put(
			&"smoke",
			_facing(q, s, s, true, TAU * h(sd + 9, k)),
			Color(0.52, 0.48, 0.45, al),
			(sd + k) % 4,
			0.0,
			h(sd, k + 9)
		)


## The explosion's sparks, light flash and scorch mark (the same with the sprite or the pack fireball).
func _explosion_rest(c: Vector3, r: float, u: float, sd: int) -> void:
	var t := clampf(u * 2.2, 0.0, 1.0)
	# Past t = 1 (the last 55 % of a burst) every spark is wholly clear (alpha 1 - t): none is laid out
	for k in _thin(&"spark", int(round(10 * density))) if t < 1.0 else 0:
		var a := TAU * h(sd + 10, k)
		var q := (
			c + Vector3(cos(a) * r * 1.3 * t, 0.3 + 1.6 * t - 1.8 * t * t, sin(a) * r * 1.3 * t)
		)
		_put(&"spark", _facing(q, 0.12, 0.12, true), Color(2.4, 1.3, 0.4, 1.0 - t), k % 4, 0.0, 0.0)
	_light(c + Vector3(0, 1.0, 0), WARM, 7.0 * pow(1.0 - u, 2.0) * _burst_weight, r * 3.0 + 2.0)
	mark(sd * MARK_KINDS, &"scorch", c, r * 1.25, SCORCH)


# --- Frost ------------------------------------------------------------------------------------------------------
## Frost over a patch: ice crystals grown out of the floor, a low cold mist, glints, frost on the floor.
func _frost_field(c: Vector3, r: float, fade: float, age: float, sd: int, calm := false) -> void:
	if PACK_ZONES and pack_fx != null and _views.frost_field(c, r, fade, sd, calm):
		return
	var grow := clampf(age / 10.0, 0.0, 1.0)
	var n := _thin(&"ice", clampi(int(round((3.0 + r * r * 2.0) * density)), 3, 16))
	for k in n:
		var a := TAU * h(sd, k)
		var d := sqrt(h(sd + 1, k)) * r * 0.85
		var out := Vector3(cos(a), 0, sin(a))
		var hgt := (0.35 + 0.55 * h(sd + 2, k)) * (1.0 - 0.5 * d / maxf(r, 0.01)) * grow * fade
		_crystal(
			c + out * d,
			Vector3.UP + out * (0.25 + 0.4 * h(sd + 3, k)),
			hgt,
			0.2 + 0.12 * h(sd + 4, k),
			ICE
		)
		if k < 4:
			_glint(c + out * d + Vector3(0, hgt, 0), age, sd + k, fade)
	for k in _thin(&"smoke", 2):
		_smoke(
			c + Vector3(0, 0.1, 0),
			age,
			sd + 40 + k,
			0.5 + r * 0.4,
			0.35 * fade,
			110.0,
			Color(0.75, 0.88, 1.0)
		)
	_light(c + Vector3(0, 0.6, 0), ICE, (FIELD_LIGHT if calm else FROST_LIGHT) * fade, r + 2.0)
	mark(sd * MARK_KINDS + 1, &"frost", c, r * 1.2, FROST_FIELD_MARK if calm else FROST_MARK)


## A ring of ice spikes erupting along the ring's front.
func _frost_ring(c: Vector3, r: float, fade: float, age: float, sd: int) -> void:
	if PACK_ZONES and pack_fx != null and _views.ring(&"frost", c, r, fade, sd):
		return
	var n := _thin(&"ice", clampi(int(r * 4.0 * density), 8, 24))
	for k in n:
		var a := TAU * (k + 0.4 * h(sd, k)) / n
		var out := Vector3(cos(a), 0, sin(a))
		var hgt := (0.4 + 0.4 * h(sd + 1, k)) * fade
		_crystal(c + out * r, Vector3.UP + out * 0.5, hgt, 0.22, ICE)
		if k % 4 == 0:
			_glint(c + out * r + Vector3(0, hgt, 0), age, sd + k, fade)
	_light(c + Vector3(0, 0.5, 0), ICE, 1.2 * fade, r + 2.0)


## Ice spikes along the ground under a beam, glints along it.
func _frost_line(a: Vector3, b: Vector3, fade: float, age: float, sd: int) -> void:
	var g0 := Vector3(a.x, 0.0, a.z)
	var g1 := Vector3(b.x, 0.0, b.z)
	var dir := (g1 - g0).normalized()
	var side := dir.cross(Vector3.UP)
	var n := _thin(&"ice", clampi(int(g0.distance_to(g1) / 0.5), 2, 28))
	for k in n:
		var t := (k + 0.5) / n
		var s := 1.0 if k % 2 == 0 else -1.0
		var hgt := (0.35 + 0.3 * h(sd, k)) * fade
		_crystal(
			g0.lerp(g1, t) + side * s * 0.15, Vector3.UP + side * s * 0.4 + dir * 0.2, hgt, 0.2, ICE
		)
	for k in 3:
		_glint(a.lerp(b, h(sd + int(age / 6.0), k)), age, sd + k, fade)
	_light(g0.lerp(g1, 0.5) + Vector3(0, 0.6, 0), ICE, 1.3 * fade, g0.distance_to(g1) * 0.5 + 2.0)


## Ice bursting out of the floor: crystals erupt outward, shards fly, a cold flash, frost left behind.
func _frost_burst(c: Vector3, r: float, u: float, sd: int, shatter := false) -> void:
	if PACK_BURSTS and pack_fx != null and _views.frost_burst(c, r, u, sd, shatter):
		return
	var rise := clampf(u / 0.12, 0.0, 1.0)
	var sink := clampf((u - 0.6) / 0.4, 0.0, 1.0)
	var n := _thin(&"ice", clampi(int(round((6.0 + r * 4.0) * density)), 6, 20))
	for k in n:
		var a := TAU * (k + h(sd, k)) / n
		var d := r * (0.25 + 0.65 * h(sd + 1, k))
		var out := Vector3(cos(a), 0, sin(a))
		var hgt := (0.5 + 0.7 * h(sd + 2, k)) * (1.0 - 0.4 * d / r) * rise * (1.0 - sink)
		_crystal(c + out * d, Vector3.UP + out * (0.3 + 0.5 * h(sd + 3, k)), hgt, 0.26, ICE)
	for k in _thin(&"spark", int(round(10 * density))):
		var a := TAU * h(sd + 5, k)
		var t := clampf(u * 2.5, 0.0, 1.0)
		var q := (
			c + Vector3(cos(a) * r * 1.1 * t, 0.2 + 1.4 * t - 1.6 * t * t, sin(a) * r * 1.1 * t)
		)
		_put(&"spark", _facing(q, 0.14, 0.14, true, a), Color(1.4, 1.8, 2.2, 1.0 - t), 2, 0.0, 0.0)
	_smoke(
		c + Vector3(0, 0.1, 0),
		u * 60.0,
		sd + 7,
		r * 0.9,
		0.4 * (1.0 - u),
		60.0,
		Color(0.8, 0.9, 1.0)
	)
	_light(c + Vector3(0, 0.8, 0), ICE, 4.0 * (1.0 - u) * (1.0 - u), r * 2.5 + 1.5)
	mark(sd * MARK_KINDS + 1, &"frost_burst", c, r * 1.35, FROST_MARK)


func _glint(p: Vector3, age: float, sd: int, fade: float) -> void:
	var u := fposmod(age + 40.0 * h(sd, 1), 40.0) / 40.0
	if u > 0.25:
		return
	var s := 0.22 * sin(PI * u / 0.25)
	_put(&"spark", _facing(p, s, s, true), Color(1.6, 1.9, 2.2, fade), 0, 0.0, 0.0)


# --- Venom and bleed (liquids) -----------------------------------------------------------------------------------
## A liquid patch: splatters on the floor, splashes and drips cycling, and for venom bubbles and green gas.
func _liquid_field(
	c: Vector3, r: float, fade: float, age: float, sd: int, col: Color, toxic: bool, calm := false
) -> void:
	var mark_c := (VENOM_FIELD_MARK if calm else VENOM_MARK) if toxic else BLOOD_MARK
	mark(sd * MARK_KINDS + 2, _splat(sd), c, r * 1.15, mark_c)
	if r > 1.4:
		var a := TAU * h(sd, 70)
		mark(
			sd * MARK_KINDS + 3,
			_splat(sd + 1),
			c + Vector3(cos(a), 0, sin(a)) * r * 0.5,
			r * 0.7,
			mark_c
		)
	if PACK_ZONES and pack_fx != null and _views.liquid_field(c, r, fade, sd, toxic, calm):
		if toxic:
			_light(
				c + Vector3(0, 0.5, 0), col, (FIELD_LIGHT if calm else VENOM_LIGHT) * fade, r + 2.0
			)
		return
	var n := clampi(int(round((2.0 + r * r * 1.5) * density)), 2, 12)
	for k in n:
		var a := TAU * h(sd, k)
		var d := sqrt(h(sd + 1, k)) * r * 0.8
		var p := c + Vector3(cos(a) * d, 0.02, sin(a) * d)
		if toxic:
			_bubble(p, 0.15, age, sd + k * 5, 0.14 + 0.1 * h(sd + 2, k), fade, 50.0, col)
		else:
			_splash_cycle(p, age, sd + k * 5, 0.35, fade, col)
	if toxic:
		for k in 2:
			_smoke(c, age, sd + 60 + k, 0.5 + r * 0.35, 0.3 * fade, 90.0, Color(0.42, 0.75, 0.3))
		_light(c + Vector3(0, 0.5, 0), col, 0.8 * fade, r + 2.0)


## Splashes cycling along a ring's front.
func _liquid_ring(c: Vector3, r: float, fade: float, age: float, sd: int, col: Color) -> void:
	var kind := &"venom" if col == VENOM else &"bleed"
	if PACK_ZONES and pack_fx != null and _views.ring(kind, c, r, fade, sd):
		return
	var n := clampi(int(r * 3.0 * density), 6, 18)
	for k in n:
		var a := TAU * (k + 0.4 * h(sd, k)) / n
		_splash_cycle(c + Vector3(cos(a), 0, sin(a)) * r, age, sd + k, 0.45, fade, col)


## A spray along a beam: sideways jets along it, a splash and a splatter where it ends.
func _liquid_line(
	a: Vector3, b: Vector3, fade: float, age: float, sd: int, col: Color, mark_c: Color
) -> void:
	var n := clampi(int(a.distance_to(b) / 0.8), 1, 12)
	var dir := b - a
	var screen := Vector2(dir.dot(_cam_basis.x), dir.dot(_cam_basis.y))
	var roll := screen.angle()
	for k in n:
		var t := (k + 0.5) / n
		var s := 0.8 + 0.3 * h(sd + int(age / 5.0), k)
		_put(
			&"splash",
			_facing(a.lerp(b, t), s, s * 0.6, true, roll),
			Color(col, 0.9 * fade),
			1,
			0.0,
			0.0
		)
	_splash_cycle(Vector3(b.x, 0.02, b.z), age, sd, 0.6, fade, col)
	mark(sd * MARK_KINDS + 2, _splat(sd), Vector3(b.x, 0.0, b.z), 0.7, mark_c)


## A liquid blast: a crown splash, drops thrown out, a splatter left on the floor; venom bubbles after it.
func _liquid_burst(
	c: Vector3, r: float, u: float, sd: int, col: Color, mark_c: Color, toxic: bool
) -> void:
	if PACK_BURSTS and pack_fx != null and _views.liquid_burst(c, r, u, sd, toxic):
		return
	var grow := clampf(u / 0.25, 0.0, 1.0)
	var gone := clampf((u - 0.3) / 0.3, 0.0, 1.0)
	if gone < 1.0:
		var s := r * (0.9 + 0.6 * grow)
		_put(
			&"splash",
			_facing(c, s * 1.3, s * 0.8, false),
			Color(col, 1.0 - gone),
			0,
			gone * 0.6,
			h(sd, 1)
		)
		_put(
			&"splash",
			_facing(c, s * 0.7, s, false),
			Color(col, 1.0 - gone),
			2,
			gone * 0.6,
			h(sd, 2)
		)
	for k in int(round(10 * density)):
		var a := TAU * h(sd + 3, k)
		var t := clampf(u * 1.8, 0.0, 1.0)
		var q := (
			c + Vector3(cos(a) * r * 1.2 * t, 0.3 + 1.8 * t - 2.0 * t * t, sin(a) * r * 1.2 * t)
		)
		var sz := 0.2 + 0.12 * h(sd + 4, k)
		_put(&"bubble", _facing(q, sz, sz, true), Color(col, 1.0 - t), 0, 0.0, 0.0)
	if toxic:
		for k in 4:
			_bubble(c, r * 0.8, u * 70.0, sd + 9 * k, 0.18, 1.0 - u, 40.0, col)
		_smoke(c, u * 60.0, sd + 5, r, 0.4 * (1.0 - u), 60.0, Color(0.42, 0.75, 0.3))
	_light(c + Vector3(0, 0.6, 0), col, 2.0 * (1.0 - u), r * 2.0 + 1.0)
	mark(sd * MARK_KINDS + 2, _splat(sd), c, r * 1.3, mark_c)


## A splash at `p` on a cycle: it rises and falls back.
func _splash_cycle(p: Vector3, age: float, sd: int, size: float, fade: float, col: Color) -> void:
	var period := 30.0 + 20.0 * h(sd, 1)
	var u := fposmod(age + h(sd, 2) * period, period) / period
	if u > 0.5:
		return
	var s := size * (0.6 + 0.8 * u)
	var cell := 0 if h(sd, 3) < 0.5 else 2
	_put(
		&"splash",
		_facing(p, s, s * 0.8, false),
		Color(col, fade * (1.0 - 2.0 * u)),
		cell,
		u,
		h(sd, 4)
	)


## A bubble rising from somewhere within `spread` of `p` and popping at the top of its cycle.
func _bubble(
	p: Vector3,
	spread: float,
	age: float,
	sd: int,
	size: float,
	fade: float,
	period: float,
	col: Color
) -> void:
	var u := fposmod(age + h(sd, 1) * period, period) / period
	var a := TAU * h(sd, 2)
	var q := p + Vector3(cos(a) * spread * h(sd, 3), 0.1 + 0.8 * u, sin(a) * spread * h(sd, 3))
	var pop := u > 0.85
	var s := size * (1.6 if pop else 0.7 + 0.5 * u)
	var cell := 2 if pop else (0 if h(sd, 4) < 0.6 else 1)
	_put(&"bubble", _facing(q, s, s, true), Color(col.lightened(0.25), fade * 0.9), cell, 0.0, 0.0)


## Drips running down the outside of a body of radius `r` and height `top` at `p`, to the floor.
func _drips(p: Vector3, r: float, top: float, age: float, sd: int, n: int, col: Color) -> void:
	for k in n:
		var u := fposmod(age / 40.0 + k / float(n) + h(sd, k), 1.0)
		var a := TAU * h(sd + 1, k)
		var q := p + Vector3(cos(a) * r * 1.08, top * 0.9 * (1.0 - u * u), sin(a) * r * 1.08)
		_put(&"splash", _facing(q, 0.22, 0.3, true), Color(col, 1.0 - u * 0.5), 3, 0.0, 0.0)
