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
	light = Art.batch(host, "Footings", Art.plate(), _glyph, SOCKETS, BOUNDS)


func feed(s: Dictionary, hero: Vector3, time: float, sub: float) -> void:
	var age := float(s.age) + sub
	var scale_m := Art.socket_scale(s)
	var crown := Art.crown(s)
	var focus := Pillar.CORE * scale_m
	var consuming: bool = s.state == &"consume"
	var guard: bool = s.state == &"defense"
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
	# Gold is the dash cue. Keep the stone sealed throughout every defense wave.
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
			var broken := ((int(s.broken) | int(s.get("shattered", 0))) & (1 << i)) != 0
			var hurt := (int(s.get("cracked", 0)) & (1 << i)) != 0
			var angle := PI * 0.5 * i
			var stone := Basis(Vector3.UP, angle) * Basis.from_scale(Vector3.ONE * scale_m)
			var xf := Transform3D(stone, base)
			var shattered := 1.0 if broken else 0.0
			var spin := fposmod(t * 0.59 + i * 0.23, 1.0)
			var drives := Vector4(risen, maxf(opened, shattered), shattered, spin)
			if guard and hurt and not broken:
				drives.y = 0.0
				xf.basis = Basis(Vector3.BACK, 0.17) * xf.basis
			var glow := 0.74 + opened * (0.32 + pulse * 0.60)
			if broken:
				glow = 0.02
			PropRig.set_pose(stones, bars, xf, drives, glow)
			bars += 1
			if broken or not s.sealed or guard:
				continue
			var above := base + Vector3.UP * lerpf(Pillar.TIP * scale_m, focus, opened)
			var receiver := Vector3.UP * crown * (0.52 + 0.48 * risen)
			var strand := Art.beam(above, receiver)
			var radius := 0.128 + 0.091 * opened
			var signal_strength := (0.27 if low else 0.4) + opened * 0.42
			var phase := i * 3.68
			var args := Vector4(phase, opened, signal_strength * risen, radius)
			Art.put(links, active, strand, args)
			active += 1
			if consuming:
				var point := base + Vector3.UP * (focus + sin(spin * TAU * 2.0) * 0.078)
				_fire(beads, point, spin, opened * (1.0 + pulse * 0.21))
				beads += 1
				if not ViewPrefs.reduced_motion:
					sparks = _motes(sparks, point, t + phase, opened, low)
				var ground := base + Vector3.UP * 0.079
				var ring := Basis.from_scale(Vector3.ONE * (float(s.anchor_radius) / 0.767))
				var mark := Vector4(1, 0.57 + 0.21 * pulse, pulse, 0.63)
				Art.put(light, foot, Transform3D(ring, ground), mark)
				foot += 1
	if consuming:
		for item: Dictionary in s.crystals:
			var u := Art.fraction(float(item.age) + sub, float(item.length))
			var height := lerpf(focus, crown, u * u)
			if not ViewPrefs.reduced_motion:
				height += sin(u * PI) * 0.57
			var p := SimPlane.to_3d(item.pos - s.center, height)
			var spin := fposmod(t * 0.79 + 0.16 * item.index, 1.0)
			var turn := (
				Basis(Vector3.BACK, sin(u * PI) * 0.53) * Basis.from_scale(Vector3.ONE * scale_m)
			)
			var lift := Transform3D(turn, p)
			PropRig.set_pose(keys, flights, lift, Vector4(spin, 0.21, 0.0, 0.0), 1.62)
			flights += 1
			_fire(beads, p, spin, 1.24)
			beads += 1
			var tail := SimPlane.to_3d(item.from - s.center, focus)
			tail = tail.lerp(p, u * 0.64)
			if tail.distance_squared_to(p) > 0.003 and active < SOCKETS:
				var args := Vector4(1.0, 1.0, 1.23, 0.17)
				Art.put(links, active, Art.beam(tail, p), args)
				active += 1
	if s.state == &"rupture" and s.get("cycle", 0) > 0:
		active = 0
		var amount := smoothstep(0.0, 24.0, age) * smoothstep(0.0, 25.0, float(s.exposed))
		var pin := Vector3.UP * (crown - 0.69 * amount)
		var total := 0
		for i in 4:
			if int(s.consumed) & (1 << i):
				total += 1
		for i in total:
			var theta := 0.318 + i * TAU / total
			var axis := Art.SCREEN * Basis(Vector3.BACK, theta - PI * 0.5)
			var at := pin + axis.y * (3.17 * amount)
			var drive := Vector4(fposmod(t * 0.4 + i * 0.17, 1.0), 0.48, 0.0, 0.0)
			var pose := Transform3D(axis.scaled(Vector3.ONE * maxf(0.002, amount * 1.53)), at)
			PropRig.set_pose(keys, flights, pose, drive, 1.86)
			flights += 1
			_fire(beads, at, drive.x, 1.52 * amount)
			beads += 1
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
