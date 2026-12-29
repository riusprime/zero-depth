class_name SpellFx
extends Node3D
## Draw each cast once and keep continuous fields keyed to their simulation
## source. The pool holds three-dimensional spell shapes. The effects layer
## supplies impact particles, travelling orbs, light and grounded materials.

const Crests := preload("spell_crests.gd")
const ArenaFx := preload("trial_spell_fx.gd")
const VENOM_ORB_SCALE := 0.64
const VENOM_FUMES_PER_M := 0.4
const NOVA_TICKS := 24.0
const BURST_TICKS := 20.0
const BOLT_TICKS := Crests.STRIKE_TICKS
const JUMP_TICKS := Crests.JUMP_TICKS
const CHEST_M := 0.9
const BALL_M := 1.2
const O10_SEED := 700000
const FIREBALL_SCALE := 0.6
# The pack contributes debris and sparks. Put the fire and smoke on the
# spell clock so a delayed particle can't swallow the next attack warning.
const BLAST_HIDE := ["Core", "Smoke"]
const LAND_HIDE := ["Ground_Impact"]

var seen := {}
var drawn := {}
var vfx_on := false
var crests := Crests.new()
## Live casts are [kind, at, to, start tick, radius in metres, spell, serial, compact burst, impact played].
var _live: Array = []
var _shapes := ArenaFx.new()
var _hold := PackHold.new()
var _serial := 0
var _tick := 0
var _zones := {}
var _ball_to := PackedVector2Array()
var _ball_at := PackedVector2Array()
var _ball_spell := PackedInt32Array()
var _seen_tick := -1
var _seen_n := 0
var _scale := 1.0
var _glow := 1.0


func _init() -> void:
	name = "SpellFx"
	_shapes.name = "SpellShapes"
	add_child(_shapes)
	add_child(crests)


func sync(reader: WorldReader, budget: HeroFxBudget = null) -> void:
	_scale = budget.spell_scale if budget != null else 1.0
	_glow = budget.spell_gain if budget != null else 1.0
	crests.opacity = _glow
	_shapes.opacity = _glow
	var fx := reader.spell_fx()
	var tick := reader.tick()
	_zones = reader.spell_zones()
	if _zones.has("trial") and (_zones["trial"]["paused"] or fx["tick"].is_empty()):
		# A reward pause can last forever without the sim clock advancing.
		_live.clear()
		_seen_tick = -1
		_seen_n = 0
	_take(fx)
	# Retire expired casts in place. Keep their order and the per-cast impact flag.
	var alive := 0
	for cast: Array in _live:
		if tick - int(cast[3]) < _life(int(cast[0])):
			_live[alive] = cast
			alive += 1
	_live.resize(alive)
	_tick = tick
	_ball_to = fx.get("ball_to", PackedVector2Array())
	_ball_at = fx["balls"]
	_ball_spell = fx["ball_spell"]
	for s: int in _ball_spell:
		seen[s] = true
	for s: int in _zones["spell"]:
		seen[s] = true
	# One set of profiles across both modes, even with particles switched off.
	if _zones.has("trial") and _zones.trial.paused:
		crests.sync([], {"kind": []}, tick)
	else:
		crests.sync(_live, _zones, tick, fx)
	_shapes.compact = crests.compact
	_shapes.sync(_zones, _live, fx, tick, vfx_on, reader.player_pos())


func _take(fx: Dictionary) -> void:
	var kinds: PackedInt32Array = fx["kind"]
	var ticks: PackedInt32Array = fx["tick"]
	if kinds.is_empty():
		return
	if ticks[ticks.size() - 1] < _seen_tick:
		_seen_tick = -1
		_seen_n = 0
	var sp: PackedInt32Array = fx.get("spell", PackedInt32Array())
	var at_tick := 0
	var last := -1
	for k in kinds.size():
		var t := ticks[k]
		at_tick = at_tick + 1 if t == last else 1
		last = t
		if t < _seen_tick or (t == _seen_tick and at_tick <= _seen_n):
			continue
		var spell := sp[k] if k < sp.size() else -1
		_serial += 1
		var radius := float(fx["size"][k])
		var compact := (
			kinds[k] == WorldReader.SPELL_FX_BURST
			and Crests.intersects_fields(_zones, fx["from"][k], radius)
		)
		_live.append(
			[kinds[k], fx["from"][k], fx["to"][k], t, radius, spell, _serial, compact, false]
		)
		if spell >= 0:
			seen[spell] = true
		drawn[kinds[k]] = int(drawn.get(kinds[k], 0)) + 1
	_seen_tick = last
	_seen_n = at_tick


static func _life(kind: int) -> float:
	match kind:
		WorldReader.SPELL_FX_NOVA:
			return NOVA_TICKS
		WorldReader.SPELL_FX_BURST:
			return BURST_TICKS
		WorldReader.SPELL_FX_BOLT:
			return BOLT_TICKS
		WorldReader.SPELL_FX_LANCE, WorldReader.SPELL_FX_SHATTER, WorldReader.SPELL_FX_DISCHARGE:
			return 14.0
		WorldReader.SPELL_FX_THORNS, WorldReader.SPELL_FX_HEMO:
			return 20.0
		WorldReader.SPELL_FX_STRIKE:
			return 26.0
		WorldReader.SPELL_FX_DRAIN:
			return 10.0
		WorldReader.SPELL_FX_SPIT, WorldReader.SPELL_FX_ZAP:
			return 7.0
	return JUMP_TICKS


## Keep held pack particles attached to their moving source until it expires.
func draw_fx(layer: VfxLayer) -> void:
	if layer.pack_fx == null:
		return
	_hold.fx = layer.pack_fx
	_hold.begin()
	if _scale < 0.01:
		_hold.end()
		return
	_pack_o10(layer)
	_pack_casts(layer)
	if _zones.has("trial"):
		_trial_arcs(layer, _zones.trial)
	_pack_zones(layer)
	for k in _ball_at.size():
		var at := SimPlane.to_3d(_ball_at[k], BALL_M)
		if k < _ball_spell.size() and _ball_spell[k] == WorldReader.SPELL_VENOM_ORB:
			_held(k * 4 + 2, &"vx2_big_venom", &"projectile", at, VENOM_ORB_SCALE)
		elif not crests.compact.has(k):
			_held(k * 4 + 3, &"vx2_bolt_ember", &"projectile", at, FIREBALL_SCALE)
			if (
				k < 6
				and k < _ball_to.size()
				and layer.density >= .75
				and ArtLayers.has(ArtLayers.EFFECTS)
			):
				var back := SimPlane.to_3d((_ball_at[k] - _ball_to[k]).normalized())
				layer.sprite(&"glow", at, .66, Color(1., .86, .43, .95), 0, 0.)
				if not ViewPrefs.reduced_motion and not back.is_zero_approx():
					layer.streak(
						&"flame", at, at + back * .95, .38, Color(1., .37, .08, .73), k & 3
					)
	_hold.end()


## Held particles keep the actual flight. PackHold owns the instance materials
## and PackFx restores their intensity when a pooled effect is reused.
func _held(
	key: int, id: StringName, family: StringName, at: Vector3, size: float, colors := {}
) -> Node3D:
	var node := _hold.touch(key, id, family, at, size * _scale, colors)
	PackFx.set_glow(node, _glow)
	return node


## Keep the impact flag on the live cast. A long run can retire thousands
## of particles without forgetting which simultaneous impacts already fired.
static func _first_impact(cast: Array) -> bool:
	if cast[8]:
		return false
	cast[8] = true
	return true


## These links follow their endpoints in world space. The shared storm
## renderer keeps its jagged beam and reuses a single bolt across ticks.
func _trial_arcs(layer: VfxLayer, trial: Dictionary) -> void:
	if trial.wire:
		for k in _zones.kind.size():
			if int(_zones.kind[k]) == WorldReader.SPELL_ZONE_ORB:
				var p := SimPlane.to_3d(trial.player, 0.75)
				var q := SimPlane.to_3d(_zones.pos[k], 0.96)
				layer.line(&"storm", p, q, 0.9, _tick, 630000 + int(_zones.root[k]))
	for effect: Array in trial.get("effects", []):
		if effect[0] == &"thunderstep":
			var a := SimPlane.to_3d(effect[1], 0.32)
			var b := SimPlane.to_3d(effect[2], 0.32)
			var fade := minf(1, float(effect[4]) * 4.0)
			layer.line(&"storm", a, b, fade, _tick, 640000 + int(effect[5]))


## Keep the first three casts' serials distinct from other drawers' pack keys.
func _pack_o10(layer: VfxLayer) -> void:
	var fx := layer.pack_fx
	for e: Array in _live:
		var kind := int(e[0])
		if kind > WorldReader.SPELL_FX_JUMP:
			continue
		var u := clampf(float(_tick - int(e[3])) / _life(kind), 0.0, 1.0)
		var fade := 1.0 - u * u
		var sd := O10_SEED + int(e[6])
		var c := SimPlane.to_3d(e[1], 0.0)
		var r := float(e[4]) * _scale
		match kind:
			WorldReader.SPELL_FX_NOVA:
				if (
					layer.density >= .75
					and ArtLayers.has(ArtLayers.EFFECTS)
					and not ViewPrefs.reduced_motion
					and layer.used(&"ice") < 18
				):
					var height := sin(PI * u) * minf(.72, r * .27)
					for i in 6:
						var spoke := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6. + sd % 11)
						layer._crystal(
							c + spoke * r * (.36 + .36 * u),
							Vector3.UP + spoke * .65,
							height,
							height * .32,
							Color(.48, .9, 1.)
						)
				if not _zones.has("trial"):
					layer.field(&"frost", c, r * 0.64, fade * 0.52, float(_tick), sd, false, true)
				if _first_impact(e):
					var cols := VfxPackViews.kind_colors(&"frost", false)
					var size := r * 0.14
					fx.spawn(&"burst_frost", c, size, cols, -1.0, 1.0, BLAST_HIDE)
			WorldReader.SPELL_FX_BURST:
				# Keep the sparks and ground flames in SpellShapes. The extra explosion
				# would cover both rims. Decide once at impact to avoid a late flash.
				if e[7]:
					continue
				layer.burst_hide = BLAST_HIDE
				var size := minf(1.16, r * 0.54)
				layer.burst(&"fire", c, size, u, sd)
				layer.burst_hide = []


func _pack_casts(layer: VfxLayer) -> void:
	var fx := layer.pack_fx
	var bleed := VfxPackViews.kind_colors(&"bleed", false)
	for e: Array in _live:
		var kind := int(e[0])
		if kind <= WorldReader.SPELL_FX_JUMP:
			continue
		var u := clampf(float(_tick - int(e[3])) / _life(kind), 0.0, 1.0)
		var fade := 1.0 - u * u
		var sd := int(e[6])
		var c := SimPlane.to_3d(e[1], 0.0)
		var r := float(e[4]) * _scale
		match kind:
			WorldReader.SPELL_FX_SHATTER:
				layer.burst(&"shatter", c, 1.2 * _scale, u, sd)
			WorldReader.SPELL_FX_SPIT:
				_fly(fx, sd, &"vx2_small_venom", e, CHEST_M, u, &"vx1_hit_venom", {})
			WorldReader.SPELL_FX_ZAP:
				var a := SimPlane.to_3d(e[1], 1.0)
				layer.line(
					&"storm", a, SimPlane.to_3d(e[2], CHEST_M), fade * _glow, float(_tick), sd
				)
			WorldReader.SPELL_FX_STRIKE:
				layer.burst_hide = BLAST_HIDE
				layer.burst(&"fire", c, minf(1.64, r * 0.58), u, sd + O10_SEED)
				layer.burst_hide = []
				if _first_impact(e):
					fx.spawn(&"p10l_meteor_land", c, r * 0.28, {}, -1.0, 1.0, LAND_HIDE)
			WorldReader.SPELL_FX_DISCHARGE:
				var venom := int(e[5]) in WorldReader.VENOM_DISCHARGES
				layer.burst(&"venom" if venom else &"storm", c, r, u, sd)
			WorldReader.SPELL_FX_HEMO:
				layer.burst(&"bleed", c, r, u, sd)
			WorldReader.SPELL_FX_DRAIN:
				_fly(fx, sd, &"vx2_small_bleed", e, CHEST_M, u, &"", bleed)


## A held pack projectile from the entry's start to its end over its life, the `hit` effect where it lands (once).
func _fly(
	fx: PackFx,
	sd: int,
	id: StringName,
	e: Array,
	height: float,
	u: float,
	hit: StringName,
	cols: Dictionary
) -> void:
	var a := SimPlane.to_3d(e[1], height)
	var b := SimPlane.to_3d(e[2], height)
	var t := minf(1.0, u * 1.6)
	if t >= 1.0:
		if hit != &"" and _first_impact(e):
			fx.spawn(hit, b, _scale)
		return
	# Flying casts use negative serials. The positive slots are split
	# between persistent zones (0, 1) and moving balls (2, 3).
	var n := _held(-sd, id, &"projectile", a.lerp(b, t), 0.7, cols)
	if n != null and a.distance_to(b) > 0.1 and n.is_inside_tree():
		n.look_at(b, Vector3.UP)


func _pack_zones(layer: VfxLayer) -> void:
	if _zones.is_empty():
		return
	var kinds: PackedInt32Array = _zones["kind"]
	var age := float(_tick)
	var bleed := VfxPackViews.kind_colors(&"bleed", false)
	for k in kinds.size():
		var sd := int(_zones["root"][k])
		var c := SimPlane.to_3d(_zones["pos"][k], 0.0)
		var r := float(_zones["r"][k])
		var left := float(_zones["left"][k]) / 1000.0
		var fade := clampf(left * 4.0, 0.0, 1.0)
		match kinds[k]:
			WorldReader.SPELL_ZONE_BLIZZARD:
				layer.field(&"frost", c, r * _scale, fade * _glow, age, sd, false, true)
			WorldReader.SPELL_ZONE_FIRE:
				if _zones.spell[k] == WorldReader.SPELL_BURNING_GROUND:
					continue
				layer.mark(sd * VfxLayer.MARK_KINDS, &"scorch", c, r * 1.1, VfxLayer.SCORCH)
				layer._light_merged(c + Vector3.UP, VfxLayer.WARM, 1.7 * fade * _glow, r + 2.0, 2.5)
			WorldReader.SPELL_ZONE_METEOR_MARK:
				_held(
					sd * 4 + 1,
					&"p10l_meteor_head",
					&"projectile",
					c + Vector3.UP * (0.6 + 11.0 * left),
					1.2
				)
			WorldReader.SPELL_ZONE_ORB:
				var orb_size := 0.53 if _zones.has("trial") else 0.8
				_held(sd * 4, &"vx2_big_storm", &"projectile", c + Vector3.UP, orb_size)
			WorldReader.SPELL_ZONE_POOL:
				layer.field(&"venom", c, r * _scale, fade * _glow, age, sd, false, true)
				if k < 8 and layer.density >= .75 and ArtLayers.has(ArtLayers.EFFECTS):
					layer.flat_sprite(
						&"splash",
						c + Vector3.UP * .035,
						r * 1.45,
						Color(.44, .75, .16, .43 * fade * _glow),
						sd & 3,
						float(sd % 6)
					)
			WorldReader.SPELL_ZONE_PUFF:
				_held(sd * 4, &"fumes_cloud", &"cloud", c, r * VENOM_FUMES_PER_M)
			WorldReader.SPELL_ZONE_VINE:
				_held(sd * 4, &"status_poison_bubble", &"status", c + Vector3.UP * 0.4, 1.6)
				if int(_zones["level"][k]) >= 3:
					var p := c + Vector3(0.45, 0.3, 0.0)
					_held(sd * 4 + 1, &"status_poison_bubble", &"status", p, 1.2)
			WorldReader.SPELL_ZONE_HEMO:
				_held(sd * 4, &"vx7_bleed_drips", &"status", c + Vector3.UP * 1.6, 1.0, bleed)
