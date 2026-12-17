class_name WavePackFx
extends RefCounted
## Timed foot spray and sparks. The surface and wake share a mesh in WaveView.
const SPRAY_ID := &"vx7_wave_spray"
const SPARK_ID := &"vx7_wave_spark"
## Spray at the foot and sparks at the ends: one every this many ticks a wave at High (twice as long at Medium), their
## scales, and the spray's height and how far behind the front it rises.
const SPRAY_TICKS := 7
const SPARK_TICKS := 9
const SPRAY_SCALE := 0.23
const SPARK_SCALE := 0.10
const SPRAY_UP := 0.08
## How strongly the spray and sparks glow (a factor on their scenes').
const BURST_GLOW := 0.5
const SPRAY_BACK := 0.15
const SPARK_UP := 0.35

var pack: PackFx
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
	_burst = tick != _last_tick and not ViewPrefs.reduced_motion
	_last_tick = tick
	match ViewPrefs.effects_density:
		"high":
			_rate = 1
		"medium":
			_rate = 2
		_:
			_burst = false


## The spray at wave `id`'s foot and the sparks at its ends, on their ticks.
func bursts(id: int, tick: int, base: Vector3, x: Vector3, z: Vector3, half: float) -> void:
	if not _burst or pack == null:
		return
	var t := tick + id * 5
	if t % (SPRAY_TICKS * _rate) == 0 and _room():
		var across := (VfxCore.h(id * 31 + tick, 7) * 2.0 - 1.0) * 0.8
		var at := (
			base
			+ z * (across * half)
			- x * (SPRAY_BACK + 0.61 * across * across)
			+ Vector3.UP * SPRAY_UP
		)
		var spray := pack.spawn(SPRAY_ID, at, SPRAY_SCALE, _colors)
		if spray != null:
			PackFx.set_glow(spray, BURST_GLOW)
			sprays += 1
	if t % (SPARK_TICKS * _rate) == 0:
		for e in 2:
			if not _room():
				return
			var at := base + z * ((e * 2 - 1) * half) - x * 0.49 + Vector3.UP * SPARK_UP
			var spark := pack.spawn(SPARK_ID, at, SPARK_SCALE, _colors)
			if spark != null:
				PackFx.set_glow(spark, BURST_GLOW)
				sparks += 1


func _room() -> bool:
	return pack.live_count(&"hit") < pack.cap_for(&"hit") / 2
