extends RefCounted
## The four monoliths share one VAT draw. Transfers are always positioned
## from the simulation's actual cores. Only their vertical arc is cosmetic.
const Art := preload("abyss_art.gd")
const Pillar := preload("obelisk.gd")
const Relic := preload("relic.gd")
const PropRig := preload("../prop_vat.gd")
const THREAD := preload("strand.gdshader")
const GLYPH := preload("keystone.gdshader")
const SOCKETS := 4
const MOTES := 13
const BOUNDS := AABB(Vector3(-16, -3, -16), Vector3(32, 12, 32))
const HEIGHT := Vector3.UP * Art.HEIGHT
var stones: MultiMeshInstance3D
var keys: MultiMeshInstance3D
var links: MultiMeshInstance3D
var light: MultiMeshInstance3D
var gems: MultiMeshInstance3D
var glints: MultiMeshInstance3D
var _glint: ShaderMaterial
var _thread: ShaderMaterial
var _stone: ShaderMaterial
var _glyph: ShaderMaterial


func build(host: Node3D) -> void:
	stones = PropRig.draw_set(Pillar.KEY, Pillar.build, SOCKETS, BOUNDS)
	stones.name = "Obelisks"
	host.add_child(stones)
	Art.stencil(stones, Pillar.CORE)
	_stone = stones.material_override as ShaderMaterial
	keys = Relic.mount(host, &"gold", SOCKETS, BOUNDS)
	Art.stencil(keys, 0.0)
	var spark := Relic.Stone.new()
	spark.seed_crystal(Vector3.ZERO, 0.33, 1.31, Relic.Stone.SUN)
	gems = Art.batch(
		host,
		"GoldMotes",
		spark.mesh(),
		Art.optical(preload("cinder.gdshader"), 2),
		MOTES * SOCKETS,
		BOUNDS
	)
	_glint = Art.optical(preload("gold_glint.gdshader"), 4, true)
	glints = Art.batch(host, "HeartGold", Art.ball(1.0, 24, 10), _glint, SOCKETS, BOUNDS)
	_thread = Art.optical(THREAD, 3, true)
	_thread.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	_glyph = Art.optical(GLYPH, -3)
	links = Art.batch(host, "Tethers", Art.tube(30), _thread, SOCKETS, BOUNDS)
	light = Art.batch(host, "Footings", Art.plate(), _glyph, SOCKETS + 1, BOUNDS)


func feed(s: Dictionary, hero: Vector3, time: float, sub: float) -> void:
	var age := float(s.age) + sub
	var consuming: bool = s.state == &"consume"
	var risen := 1.0
	if s.state == &"rise":
		risen = 0.42 + 0.58 * smoothstep(0.0, s.length * 0.71, age)
	elif s.state == &"approach":
		risen = 0.42
	elif s.state == &"victory":
		risen = 1.0 - smoothstep(0.0, 0.63 * s.burst_tick, age)
	elif s.state == &"cleared":
		risen = 0.0
	var pulse := 1.0 - smoothstep(0.0, 225.0, float(s.remaining)) if consuming else 0.0
	var opened := 0.0
	if consuming:
		opened = 1.0 if s.broken or s.consumed else smoothstep(0.0, 21.0, age)
	elif s.state == &"rupture":
		opened = 1.0 - smoothstep(0.0, 31.0, age)
	var low := ViewPrefs.effects_density == "low"
	var t := time if not ViewPrefs.reduced_motion else 0.0
	_thread.set_shader_parameter(&"time_s", t * (1.0 + pulse * 0.14))
	_thread.set_shader_parameter(&"abyss_hero", hero)
	_glyph.set_shader_parameter(&"time_s", t)
	_stone.set_shader_parameter(&"abyss_hero", hero)
	(keys.material_override as ShaderMaterial).set_shader_parameter(&"abyss_hero", hero)
	_glint.set_shader_parameter(&"abyss_hero", hero)
	_glint.set_shader_parameter(&"time_s", t)
	var beads := 0
	var sparks := 0
	var bars := 0
	var active := 0
	var foot := 0
	var flights := 0
	if risen > 0.0:
		for i: int in s.anchors.size():
			var d: Vector2 = s.anchors[i] - s.center
			var base := SimPlane.to_3d(d)
			var broken := (int(s.broken) & (1 << i)) != 0
			var angle := 0.46 + 0.24 * sin(i * 3.14 + 0.4)
			var xf := Transform3D(Basis(Vector3.UP, angle), base)
			var shattered := 1.0 if broken else 0.0
			var spin := fposmod(t * 0.59 + i * 0.23, 1.0)
			var drives := Vector4(risen, maxf(opened, shattered), shattered, spin)
			var glow := 0.74 + opened * (0.32 + pulse * 0.60)
			if broken:
				glow = 0.02
			PropRig.set_pose(stones, bars, xf, drives, glow)
			bars += 1
			if broken or not s.sealed:
				continue
			var above := base + Vector3.UP * lerpf(Pillar.TIP, Pillar.CORE, opened)
			var receiver := HEIGHT * (0.52 + 0.48 * risen)
			var strand := Art.beam(above, receiver)
			var radius := 0.128 + 0.091 * opened
			var signal_strength := (0.27 if low else 0.4) + opened * 0.42
			var phase := i * 3.68
			var args := Vector4(phase, opened, signal_strength * risen, radius)
			Art.put(links, active, strand, args)
			active += 1
			if consuming:
				var point := base + Vector3.UP * (Pillar.CORE + sin(spin * TAU * 2.0) * 0.078)
				_fire(beads, point, spin, opened * (1.0 + pulse * 0.21))
				beads += 1
				if not ViewPrefs.reduced_motion:
					sparks = _motes(sparks, point, t + phase, opened, low)
				var ground := base + Vector3.UP * 0.036
				var ring := Basis.from_scale(Vector3.ONE * (float(s.anchor_radius) / 0.767))
				var mark := Vector4(1, 0.57 + 0.21 * pulse, pulse, 0.63)
				Art.put(light, foot, Transform3D(ring, ground), mark)
				foot += 1
	if bool(s.sealed):
		var origin := Transform3D(
			Basis.from_scale(Vector3.ONE * (float(s.radius) / 0.767)), Vector3.UP * 0.034
		)
		var vulnerable := 1.0 if int(s.exposed) > 0 else 0.0
		var setting := Vector4(vulnerable, 0.43 + 0.51 * vulnerable, 0.0, 1.0)
		Art.put(light, foot, origin, setting)
		foot += 1
	if consuming:
		for item: Dictionary in s.crystals:
			var u := Art.fraction(float(item.age) + sub, float(item.length))
			var height := lerpf(Pillar.CORE, Art.HEIGHT, u * u)
			if not ViewPrefs.reduced_motion:
				height += sin(u * PI) * 0.57
			var p := SimPlane.to_3d(item.pos - s.center, height)
			var spin := fposmod(t * 0.79 + 0.16 * item.index, 1.0)
			var turn := Basis(Vector3.BACK, sin(u * PI) * 0.53)
			var lift := Transform3D(turn, p)
			PropRig.set_pose(keys, flights, lift, Vector4(spin, 0.21, 0.0, 0.0), 1.62)
			flights += 1
			_fire(beads, p, spin, 1.24)
			beads += 1
			var tail := SimPlane.to_3d(item.from - s.center, Pillar.CORE)
			tail = tail.lerp(p, u * 0.64)
			if tail.distance_squared_to(p) > 0.003 and active < SOCKETS:
				var args := Vector4(1.0, 1.0, 1.23, 0.17)
				Art.put(links, active, Art.beam(tail, p), args)
				active += 1
	glints.multimesh.visible_instance_count = beads
	gems.multimesh.visible_instance_count = sparks
	stones.multimesh.visible_instance_count = bars
	links.multimesh.visible_instance_count = active
	keys.multimesh.visible_instance_count = flights
	light.multimesh.visible_instance_count = foot


func _fire(i: int, at: Vector3, phase: float, power: float) -> void:
	var basis := Basis.from_scale(Vector3.ONE * 0.96)
	Art.put(glints, i, Transform3D(basis, at), Vector4(phase, power, 0.0, 0.0))


func _motes(first: int, at: Vector3, t: float, power: float, low: bool) -> int:
	var count := 5 if low else MOTES
	for i in count:
		var phase := i * 3.14 + t * 1.63
		var stage := fposmod(t * 0.61 + i * 0.237, 1.0)
		var d := Vector3(cos(phase), 0.0, sin(phase)) * (0.39 + 0.29 * stage)
		d.y = stage * 1.35 - 0.64
		var amount := maxf(0.001, sin(PI * stage) * (0.059 + 0.018 * cos(i)))
		var basis := Basis(Vector3.BACK, phase * 0.7) * Basis.from_scale(Vector3.ONE * amount)
		Art.put(gems, first + i, Transform3D(basis, at + d), Vector4(stage, 1.0, 0.81, power))
	return first + count
