extends RefCounted
## Split, absorb, release. Every event has an actual birth tick and a finite
## footprint. The victory sphere and a core breaking inside the disk are
## separate pulses, so neither can be mistaken for incoming floor damage.
const Art := preload("abyss_art.gd")
const Stone := preload("heart_stone.gd")
const SHELL := preload("rupture.gdshader")
const SHARD := preload("cinder.gdshader")
const THREAD := preload("strand.gdshader")
const BOUNDS := AABB(Vector3(-20, -4, -20), Vector3(40, 17, 40))
const MAX_CUES := 20
const MAX_CHIPS := 192
const EJECTA := 36
# Ticks, blast radius, gold, fragment count. None changes damage or camera.
const KINDS := {
	&"abyss_rise": [28, 1.94, 0.0, 27],
	&"abyss_absorb": [17, 0.47, 0.0, 5],
	&"abyss_crack": [20, 0.84, 0.68, 11],
	&"abyss_shatter": [39, 1.94, 0.17, 47],
	&"abyss_swallow": [22, 2.67, 0.04, 53],
	&"abyss_anchor": [24, 1.13, 1.0, 29],
	&"abyss_core": [27, 1.91, 1.0, 26],
	&"abyss_consume": [26, 2.38, 0.0, 24],
	&"abyss_rupture": [48, 3.78, 0.27, 63],
	&"abyss_timeout": [29, 2.31, 0.12, 31],
	&"abyss_burst": [46, 4.77, 0.0, 85],
	&"abyss_gift": [28, 1.07, 0.11, 24],
}
var blasts: MultiMeshInstance3D
var dust: MultiMeshInstance3D
var tails: MultiMeshInstance3D
var drift: MultiMeshInstance3D
var _stones: ShaderMaterial
var _thread: ShaderMaterial
var _hot: ShaderMaterial
var _live: Array[Dictionary] = []
var _last := -1
var _now := 0
var _fragments := 0
var _crown := Vector3.ZERO


func build(host: Node3D) -> void:
	_hot = Art.optical(SHELL, 5, true)
	_hot.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	_thread = Art.optical(THREAD, 3, true)
	_thread.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	tails = Art.batch(host, "Infall", Art.tube(16), _thread, MAX_CUES, BOUNDS)
	blasts = Art.batch(host, "Ruptures", Art.ball(1.0, 40, 20), _hot, MAX_CUES * 2, BOUNDS)
	var jewel := Stone.new()
	jewel.seed_crystal(Vector3.ZERO, 0.42, 1.0, Stone.LAVENDER)
	dust = Art.batch(host, "Sparks", jewel.mesh(), Art.optical(SHARD, 0), MAX_CHIPS, BOUNDS)
	var slab := Stone.new()
	slab.flint(Vector3.ZERO, Vector3(1.36, 0.82, 1.14), 9, Stone.STONE)
	_stones = Art.optical(SHARD, 0, true)
	drift = Art.batch(host, "Ejecta", slab.mesh(), _stones, EJECTA, BOUNDS)


func hear(reader: WorldReader, scene: Dictionary) -> void:
	_now = reader.tick()
	if scene.is_empty():
		_live.clear()  # A Playground dismissal can precede a new Heart on the same tick.
	if scene.is_empty() or (not scene.active and _live.is_empty()):
		_last = reader.last_event_seq()
		return
	_crown = Vector3.UP * Art.crown(scene)
	if scene.state in [&"victory", &"cleared"]:
		# Skipping the interlude jumps over the normal fade. Stop the
		# bloom on the gift frame even on repeat clears or early skips.
		if scene.state == &"cleared" or scene.age >= scene.gift_tick:
			for i in range(_live.size() - 1, -1, -1):
				if _live[i].key == &"abyss_burst":
					_live.remove_at(i)
	if _last == reader.last_event_seq():
		return
	for e in reader.events_since(_last):
		if e.kind != SimEvent.Kind.STATUS_APPLY or not KINDS.has(e.effect_id):
			continue
		if _now - e.tick > 8:
			continue
		var point := SimPlane.to_3d(e.pos - scene.center, _crown.y)
		if e.effect_id == &"abyss_absorb":
			point.y = SimPlane.CORE_HEIGHT
		elif e.effect_id in [&"abyss_anchor", &"abyss_crack", &"abyss_shatter"]:
			point.y = 1.48 * Art.socket_scale(scene)
		elif e.effect_id in [&"abyss_gift", &"abyss_timeout"]:
			point = SimPlane.to_3d(reader.player_pos() - scene.center, 0.81)
		elif e.effect_id == &"abyss_burst" and scene.age >= scene.gift_tick:
			continue
		if _live.size() == MAX_CUES:
			_live.pop_front()
		var ticks := int(KINDS[e.effect_id][0])
		if e.effect_id == &"abyss_burst":
			ticks = mini(ticks, scene.gift_tick - scene.burst_tick)
		_live.append(
			{
				"tick": e.tick,
				"from": point,
				"key": e.effect_id,
				"phase": e.seq * 0.654,
				"duration": ticks
			}
		)
	_last = reader.last_event_seq()


func draw(hero: Vector3, time: float, sub: float) -> void:
	_thread.set_shader_parameter(&"abyss_hero", hero)
	_thread.set_shader_parameter(&"time_s", time)
	_hot.set_shader_parameter(&"abyss_hero", hero)
	_fragments = 0
	var pieces := 0
	var sparks := 0
	var curls := 0
	var calm := ViewPrefs.reduced_motion
	var low := ViewPrefs.effects_density == "low"
	for i in range(_live.size() - 1, -1, -1):
		var cue := _live[i]
		var spec: Array = KINDS[cue.key]
		var u := Art.fraction(_now - int(cue.tick) + sub, cue.duration)
		if u >= 1.0:
			_live.remove_at(i)
			continue
		var at: Vector3 = cue.from
		var size: float = spec[1]
		var weight: float = spec[2]
		var phase: float = cue.phase
		var swallow: bool = cue.key == &"abyss_absorb"
		if swallow:
			var start := at
			at = at.lerp(_crown, u * u)
			if not calm:
				at += Vector3(at.z, 0.89, -at.x) * sin(PI * u) * 0.49
			var goal := at.lerp(_crown, 0.47 + 0.53 * u)
			if start.distance_squared_to(goal) > 0.02:
				var energy := 0.63 * (1.0 - u * u)
				var arc := Art.beam(start.lerp(at, 0.43), goal)
				Art.put(tails, curls, arc, Vector4(phase, 0.11, energy, 0.153))
				curls += 1
		var spread := 0.16 + 0.84 * (1.0 - pow(1.0 - u, 2.1))
		if cue.key == &"abyss_burst" and not (low or calm):
			# The equatorial sheet outruns the shell. Basalt slabs carry
			# the motion through its fade, then dissolve before the gift.
			size = 6.76
			spread = 0.21 + 0.79 * (1.0 - pow(1.0 - u, 3.8))
			_stones.set_shader_parameter(&"abyss_hero", hero)
			_eject(u, phase)
			pieces = EJECTA
		if calm:
			spread = 0.81
		var radius := size * spread
		var axis := Basis(Vector3.UP, phase) * Basis.from_scale(Vector3.ONE * radius)
		var strength := 0.49 if low or calm else 0.88
		var args := Vector4(u, weight, 0.11 if calm else (0.57 if swallow else 1.0), strength)
		Art.put(blasts, sparks, Transform3D(axis, at), args)
		sparks += 1
		if (
			cue.key in [&"abyss_burst", &"abyss_rupture"]
			and sparks < MAX_CUES - 1
			and not (low or calm)
		):
			# A tilted equatorial wave separates from the bloom at the disk.
			var ring := Basis(Vector3.BACK, 0.24) * Basis(Vector3.RIGHT, 0.21)
			var stretch := Vector3(1.37, 0.19, 1.37) * radius
			var xform := Transform3D(ring * Basis.from_scale(stretch), at)
			Art.put(blasts, sparks, xform, Vector4(u, weight, 0.63, 0.51))
			sparks += 1
		if not calm:
			var count := int(spec[3]) / (3 if low else 1)
			_chips(count, at, u, size, weight, phase, swallow)
	tails.multimesh.visible_instance_count = curls
	blasts.multimesh.visible_instance_count = sparks
	dust.multimesh.visible_instance_count = _fragments
	drift.multimesh.visible_instance_count = pieces


func _eject(u: float, phase: float) -> void:
	var lift := 1.0 - pow(1.0 - u, 2.1)
	var fade := 1.0 - smoothstep(0.61, 1.0, u)
	for i in EJECTA:
		var theta := i * 2.39996 + phase + lift * 0.63
		var variation := sin(1.37 * i + phase)
		var d := Vector3(cos(theta), 0.0, sin(theta))
		var p := _crown + d * (0.63 + lift * (6.47 + variation * 2.64))
		p.y = maxf(0.096, p.y + sin(PI * u) * (0.43 + 2.01 * sin(i * 3.48)) - u * u * 1.72)
		var radius := (0.24 + 0.13 * cos(i * 1.96)) * fade
		var axis := Basis(Vector3.UP, theta + 6.32 * u) * Basis(Vector3.RIGHT, variation + 4.13 * u)
		var scale_xyz := Vector3(0.83, 0.57 + 0.32 * variation, 1.31) * maxf(0.001, radius)
		var xf := Transform3D(axis * Basis.from_scale(scale_xyz), p)
		Art.put(drift, i, xf, Vector4(u, 0.047, 0.43, 0.054 + 0.34 * (1.0 - u)))


func _chips(
	count: int, from: Vector3, u: float, r: float, gold: float, phase: float, entry: bool
) -> void:
	for i in count:
		if _fragments >= MAX_CHIPS:
			return
		var h := float(i + 0.5) / count * 2.0 - 1.0
		var spiral := phase + i * 2.39996323
		var direction := Vector3(cos(spiral), h * 0.86, sin(spiral)).normalized()
		var mass := 0.5 + 0.5 * sin(i * 6.72 + phase)
		var lift := (0.25 + 0.75 * u) * (1.0 - u) * 0.79
		var p := from + direction * r * (0.38 + 0.83 * mass) * (0.05 + u * (1.9 - u))
		p.y += r * lift - r * 0.58 * u * u
		if entry:
			p = from + direction * r * (1.0 - u)
		if p.y < 0.05:
			continue
		var radius := (0.068 + 0.054 * mass) * (1.0 - smoothstep(0.61, 1.0, u))
		var scale_xyz := Vector3(0.77, 1.09 + 1.93 * mass, 0.76) * radius
		var spin := Basis(Vector3.BACK, spiral + u * 3.12) * Basis(Vector3.RIGHT, u * 4.0)
		var xf := Transform3D(spin * Basis.from_scale(scale_xyz), p)
		Art.put(dust, _fragments, xf, Vector4(u, gold, mass, 1.0 - u * 0.69))
		_fragments += 1
