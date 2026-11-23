class_name WavePackFx
extends RefCounted
## The Wave's pack effects (WaveView owns one): the Magic Projectiles pack's wave (vx7_wave_crest,
## mprojectile_wave_vfx_03) held along each crest, stretched across it in up to SEGS_MAX pieces so a wide band is
## still one rolling front; a spray burst at the crest's foot every few ticks; and a small spark at both its ends. All
## in the element's colours, and kept quiet (GLOW_K) so a volley of waves does not wash out the fight.
## Spray and sparks are timed pack hits: they play only at Medium and High effects, never with reduced motion, and only
## while the hit family is under half its cap, so a fight's real hits are never pushed out for them. Presentation only
## (EI-07): the sim decides where the band is, how wide and which way; the timing reads the sim's tick.

const CREST_ID := &"vx7_wave_crest"
const SPRAY_ID := &"vx7_wave_spray"
const SPARK_ID := &"vx7_wave_spark"
## A crest piece spans at most SEG_HALF_M of half width; a wider band takes more pieces, up to SEGS_MAX.
const SEG_HALF_M := 1.0
const SEGS_MAX := 3
## The pack wave's own size: its head is HEAD_R round (m) and sits HEAD_X ahead of its origin, along its -X.
const HEAD_R := 0.45
const HEAD_X := 0.6
## The held crest: how tall it stands (m, its middle's height), how long it stretches along the flight (a factor on
## the scene's), how much of a piece's span it fills, and how strongly it glows (a factor on its scene's).
const CREST_UP := 0.5
const CREST_TALL := 1.2
const CREST_LONG := 0.7
const CREST_FILL := 1.45
const CREST_GLOW := 0.55
## The pack wave's bolt head and its white-hot core: stretched across a band they read as glowing blobs, so a crest
## keeps only the wave's curling sheets (another user of the scene shows them again: PackFx.HIDE_PER_SPAWN,
## FormPackHold spawns its own instances).
const BALLS: Array[NodePath] = [^"Head", ^"Core"]
## Spray at the foot and sparks at the ends: one every this many ticks a wave at High (twice as long at Medium), their
## scales, and the spray's height and how far behind the front it rises.
const SPRAY_TICKS := 7
const SPARK_TICKS := 9
const SPRAY_SCALE := 0.35
const SPARK_SCALE := 0.16
const SPRAY_UP := 0.08
## How strongly the spray and sparks glow (a factor on their scenes').
const BURST_GLOW := 0.5
const SPRAY_BACK := 0.15
const SPARK_UP := 0.35

var pack: PackFx = null:
	set(v):
		pack = v
		crest_hold.pack = v
var crest_hold := FormPackHold.new()
## How many spray bursts and sparks this view has played (tests).
var sprays := 0
var sparks := 0
var _colors := {}
var _last_tick := -1
var _burst := false
var _rate := 1


## Each sync, before the waves: the element's colours (when they changed) and whether this tick plays bursts.
func begin(tick: int, colors: Dictionary) -> void:
	_colors = colors
	crest_hold.begin()
	_burst = tick != _last_tick and not ViewPrefs.reduced_motion
	_last_tick = tick
	match ViewPrefs.effects_density:
		"high":
			_rate = 1
		"medium":
			_rate = 2
		_:
			_burst = false


## Holds wave `id`'s crest standing at `base` (its foot's middle; unit vectors `x` along the flight, `z` across) with
## half width `half` (m); true when every piece is the pack's (the view then hides its own sheet).
func crest(id: int, base: Vector3, x: Vector3, z: Vector3, half: float) -> bool:
	if pack == null:
		return false
	var n := clampi(ceili(half / SEG_HALF_M - 0.001), 1, SEGS_MAX)
	var seg := half / n
	var basis := Basis(
		-x * CREST_LONG,
		Vector3.UP * (CREST_TALL / (2.0 * HEAD_R)),
		-z * (seg * CREST_FILL / HEAD_R)
	)
	var origin := base - x * (HEAD_X * CREST_LONG) + Vector3.UP * CREST_UP
	var all := true
	for j in n:
		var xf := Transform3D(basis, origin + z * (seg * (2 * j + 1) - half))
		var node := crest_hold.put(id * SEGS_MAX + j, CREST_ID, &"projectile", xf, _colors)
		if node == null:
			all = false
		else:
			PackFx.set_glow(node, CREST_GLOW)
			for part: NodePath in BALLS:
				var ball := node.get_node_or_null(part) as Node3D
				if ball != null and ball.visible:
					ball.visible = false
	return all


## The spray at wave `id`'s foot and the sparks at its ends, on their ticks.
func bursts(id: int, tick: int, base: Vector3, x: Vector3, z: Vector3, half: float) -> void:
	if not _burst or pack == null:
		return
	var t := tick + id * 5
	if t % (SPRAY_TICKS * _rate) == 0 and _room():
		var across := (VfxCore.h(id * 31 + tick, 7) * 2.0 - 1.0) * half * 0.8
		var at := base + z * across - x * SPRAY_BACK + Vector3.UP * SPRAY_UP
		var spray := pack.spawn(SPRAY_ID, at, SPRAY_SCALE, _colors)
		if spray != null:
			PackFx.set_glow(spray, BURST_GLOW)
			sprays += 1
	if t % (SPARK_TICKS * _rate) == 0:
		for e in 2:
			if not _room():
				return
			var at := base + z * ((e * 2 - 1) * half) + Vector3.UP * SPARK_UP
			var spark := pack.spawn(SPARK_ID, at, SPARK_SCALE, _colors)
			if spark != null:
				PackFx.set_glow(spark, BURST_GLOW)
				sparks += 1


## After the waves: the crests not held this sync go back to the pool.
func end() -> void:
	crest_hold.end()


func clear() -> void:
	crest_hold.clear()


func _room() -> bool:
	return pack.live_count(&"hit") < pack.cap_for(&"hit") / 2
