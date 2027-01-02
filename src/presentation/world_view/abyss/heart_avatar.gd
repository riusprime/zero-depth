extends BossAvatar
## The actual combatant. The shell's VAT channels orbit the singularity while
## the disk and gravitational lens follow the same authoritative cast.
const Art := preload("abyss_art.gd")
const Vault := preload("vault.gd")
const PropRig := preload("../prop_vat.gd")
const HORIZON := preload("event_horizon.gdshader")
const PHOTONS := preload("photon_sphere.gdshader")
const DISK := preload("accretion.gdshader")
const BEND := preload("../portal_refraction.gdshader")
const FACING := Vector3.BACK
const UP := Vector3.UP
const TILT := 0.318
const LEAN := -1.329

var globe := Node3D.new()
var horizon: MeshInstance3D
var photons: MeshInstance3D
var lens: MeshInstance3D
var disk: MeshInstance3D
var ruin: MultiMeshInstance3D
var orbit := 0.0
var loose := 0.0
var heat := 0.0
var _story := {}
var _hero := Art.SAFE
var _world_center := Vector3.ZERO
var _gold := 0.0
var _eaten := 0
var _lit: Array[ShaderMaterial] = []
var _optic: ShaderMaterial
var _gas: ShaderMaterial
var _vault: ShaderMaterial


func _accent() -> Color:
	return Color("#DA9EFF")


func _weak_point_at() -> Vector3:
	return UP * Art.crown(_story)


func _build() -> void:
	# World metres. The player's reachable target remains at the foot.
	model.scale = Vector3.ONE
	globe.name = "Singularity"
	globe.position = _weak_point_at()
	model.add_child(globe)
	var surface := Art.optical(HORIZON, 0, true)
	var glow := Art.optical(PHOTONS, 1, true)
	_gas = Art.optical(DISK, 2, true)
	_lit.assign([surface, glow, _gas])
	_gas.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	horizon = Art.piece(globe, "Horizon", Art.ball(1.0, 72, 36), surface)
	photons = Art.piece(globe, "Corona", Art.ball(1.54, 48, 24), glow)
	disk = Art.piece(globe, "Accretion", _disk_mesh(), _gas)
	disk.custom_aabb = AABB(-Vector3.ONE * 3.8, Vector3.ONE * 7.6)
	var film := QuadMesh.new()
	film.size = Vector2(4.14, 6.32)
	_optic = Art.optical(BEND, -7)
	_optic.set_shader_parameter(&"span", Vector2.ONE)
	lens = Art.piece(globe, "Lens", film, _optic)
	lens.basis = Art.SCREEN
	ruin = PropRig.draw_set(Vault.KEY, Vault.build, 1, Vault.BOUNDS)
	Art.stencil(ruin, -1.0, true)
	_vault = ruin.material_override as ShaderMaterial
	model.add_child(ruin)
	ruin.multimesh.visible_instance_count = 1
	_pose(0.0)


## Physical annulus. Each radial slice bends in the vertex program. A real
## back arc and front arc let the opaque sphere occlude the correct half.
static func _disk_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var flow := PackedVector2Array()
	var triangles := PackedInt32Array()
	const SEGMENTS := 112
	const RINGS := 12
	for i in SEGMENTS + 1:
		var v := float(i) / SEGMENTS
		var point := Vector3(cos(v * TAU), sin(v * TAU), 0.0)
		for j in RINGS + 1:
			var n := vertices.size()
			vertices.append(point)
			flow.append(Vector2(float(j) / RINGS, v))
			if i > 0 and j > 0:
				var p := n - RINGS - 1
				triangles.append_array(PackedInt32Array([p - 1, p, n, p - 1, n, n - 1]))
	var m := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vertices
	a[Mesh.ARRAY_TEX_UV] = flow
	a[Mesh.ARRAY_INDEX] = triangles
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func sync(reader: WorldReader, i: int) -> void:
	var record := reader.abyss()
	if record.is_empty():
		return
	rotation.y = -SimPlane.yaw_of(reader.actor_facing(i))
	var health := reader.actor_hp(i)
	if _last_hp > health:
		flinch()
	_last_hp = health
	feed(record, reader.player_pos())


func feed(record: Dictionary, hero: Vector2) -> void:
	if not _story.is_empty() and (int(record.consumed) & ~_eaten) != 0:
		_gold = 1.0
	_eaten = record.consumed
	_story = record
	_hero = SimPlane.to_3d(hero)
	_world_center = SimPlane.to_3d(record.center)
	_just_synced = true
	_since_sync = 0.0
	visible = bool(record.active)
	if visible:
		_pose(0.0)


func advance(delta: float) -> void:
	if _story.is_empty() or not visible:
		return
	var dt := clampf(delta, 0.0, 0.05)
	if _just_synced:
		_just_synced = false
	else:
		_since_sync = minf(1.0 / 60.0, _since_sync + dt)
	_gold = maxf(0.0, _gold - dt * 2.26)
	_flinch = maxf(0.0, _flinch - dt * 5.2)
	if not ViewPrefs.reduced_motion and _story.state != &"victory":
		var accelerated := float(_story.phase)
		var stress := 0.0
		var cast: StringName = _story.get("cast_state", _story.state)
		if _story.state in [&"consume", &"collapse"]:
			stress = 1.0
		elif _story.attack == &"ray" and cast in [&"charge", &"target", &"lock"]:
			stress = 0.79
		stress = maxf(stress, float(_story.get("gravity", 0.0)))
		heat += dt * (1.0 + 1.64 * stress + 0.37 * accelerated)
		orbit = fposmod(orbit + dt * (0.021 + 0.023 * accelerated + 0.052 * stress), 1.0)
		loose = fposmod(loose + dt * (0.049 + 0.053 * accelerated + 0.19 * stress), 1.0)
	_pose(dt)


func _pose(_dt: float) -> void:
	if disk == null:
		return
	var state: StringName = _story.get("cast_state", _story.get("state", &"idle"))
	var attack: StringName = _story.get("attack", &"")
	var phase := float(_story.get("phase", 0))
	var u := 0.0 if _story.is_empty() else Art.progress(_story, _since_sync * 60.0)
	var reduced := ViewPrefs.reduced_motion
	var low := ViewPrefs.effects_density == "low"
	var opening := 0.0
	var breached := 0.0
	var stress := 0.0
	var crack := 0.0
	var release := 0.0
	var contraction := 0.0
	var reveal := 1.0
	var close := 0.0
	var remnant := 0.0
	var scale_m := Art.magnification(_story)
	var crown := Vector3.UP * Art.crown(_story)
	var bright := 1.0
	match state:
		&"approach":
			reveal = 0.47
			bright = 0.5
		&"rise":
			reveal = lerpf(0.47, 1.0, smoothstep(0.0, 0.78, u))
			stress = sin(u * PI)
		&"charge", &"target", &"lock":
			stress = smoothstep(0.0, 0.93, u) if state == &"charge" else 1.0
			contraction = stress * (0.52 if attack == &"pulse" else 0.19)
			opening = stress * (0.43 if attack == &"ray" else 0.18)
		&"fire":
			stress = 1.0 - u * u
			release = 1.0 - smoothstep(0.0, 0.51, u)
		&"recover":
			stress = 0.36 * (1.0 - u)
		&"consume":
			opening = 1.0 if _story.broken else smoothstep(0.0, 21.0, float(_story.age))
			var n := 0
			for i in 4:
				if _eaten & (1 << i):
					n += 1
			crack = n * (0.4 / maxf(1.0, _story.need))
			stress = 0.41 + 0.47 * (1.0 - Art.fraction(_story.remaining, _story.duration))
		&"collapse":
			opening = smoothstep(0.0, 0.4, u)
			stress = 0.6 + 1.2 * u
			reveal = 1.0 + 0.26 * u - 0.33 * smoothstep(0.84, 1.0, u)
		&"rupture":
			opening = 1.0 - smoothstep(0.12, 0.92, u)
			if _story.get("cycle", 0) > 0:
				breached = smoothstep(0.0, 0.051, u) * (1.0 - smoothstep(0.954, 1.0, u))
				opening = maxf(opening, breached)
				crown.y -= breached * 0.69
			release = 1.0 - smoothstep(0.0, 48.0, float(_story.age))
			stress = release
		&"victory":
			var age := float(_story.age) + 60.0 * _since_sync
			var burst := float(_story.burst_tick)
			var gift := float(_story.gift_tick)
			var before := Art.fraction(age, burst)
			close = smoothstep(0.13, 0.88, before)
			opening = smoothstep(0.0, 0.35, before)
			remnant = smoothstep(burst, burst + 6.0, age)
			var flight := smoothstep(burst + 3.0, gift, age)
			var hero := _hero - _world_center + UP * 0.87
			crown = crown.lerp(hero, flight)
			if not reduced:
				crown += UP * sin(PI * flight) * 0.48
				crown += Art.SCREEN.x * sin(PI * flight) * 0.82
			reveal = 1.0 - close * 0.983 + 0.156 * remnant / scale_m
			reveal *= 1.0 - smoothstep(gift - 3.0, gift + 1.0, age)
			bright = 1.0 - smoothstep(gift - 1.0, gift + 1.0, age)
			stress = 0.78 * sin(before * PI)
	var lift := float(_story.get("lift", 0.0))
	var gravity := float(_story.get("gravity", 0.0))
	contraction = maxf(contraction, 0.64 * lift)
	stress = maxf(stress, 0.46 * lift + 0.54 * gravity)
	if not reduced:
		crown += Art.SCREEN.x * (sin(heat * 24.0) * gravity * 0.027)
	if state != &"victory":
		crown.y *= 0.39 + 0.61 * reveal
		if not reduced:
			crown += UP * (sin(heat * 1.53) * 0.057 + _gold * 0.061)
	globe.position = crown
	globe.visible = reveal > 0.003
	ruin.visible = close < 0.985
	var breath := 0.0 if reduced else 0.013 * sin(heat * 2.78)
	var r := Art.RADIUS * scale_m * maxf(0.001, reveal) * (1.0 + breath - 0.12 * contraction)
	globe.scale = Vector3.ONE * r
	weak_core.position = crown
	var theta := TILT
	if not reduced:
		theta += 0.049 * sin(heat * 0.71) + 0.05 * phase
	disk.basis = Art.SCREEN * Basis(FACING, theta) * Basis(Vector3.RIGHT, LEAN)
	var split := maxf(breached, minf(1.0, phase * 0.5 + crack))
	var pull := clampf(opening + close * 0.4, 0.0, 1.0)
	var pulse := stress * (0.37 if reduced else 1.0) + _flinch * 0.37
	var furnace := Vector4(heat, pulse, _gold * (0.54 if reduced else 1.0), phase * 0.5)
	for material in _lit:
		material.set_shader_parameter(&"furnace", furnace)
		material.set_shader_parameter(&"bright", bright)
		material.set_shader_parameter(&"abyss_hero", _hero)
		material.set_shader_parameter(&"screen_guard", 0.0 if remnant > 0.0 else 1.0)
	var span := 2.31 + phase * 0.23 + 0.42 * opening + 0.24 * release - contraction * 1.48
	_gas.set_shader_parameter(&"breach", breached)
	_lit[0].set_shader_parameter(&"breach", breached)
	_gas.set_shader_parameter(&"span", span)
	_gas.set_shader_parameter(&"inward", opening)
	lens.visible = not reduced and not low and remnant == 0.0
	_optic.set_shader_parameter(&"hero_offset", _hero - _world_center - crown)
	_optic.set_shader_parameter(&"step_time", heat)
	_optic.set_shader_parameter(&"proximity", minf(1.0, pull + stress * 0.19))
	var shrink := maxf(0.004, reveal * (1.0 - 0.226 * opening + 0.13 * release))
	var frame := Art.SCREEN * Basis.from_scale(Vector3.ONE * shrink * scale_m)
	frame *= Basis.from_scale(Vector3(1.0 + breached * 0.72, 1.0 + breached * 0.44, 1.0))
	var drives := Vector4(orbit, split, pull, loose)
	var light := 0.48 + 0.41 * split + 0.49 * stress + 0.39 * release
	PropRig.set_pose(ruin, 0, Transform3D(frame, crown), drives, light)
	_vault.set_shader_parameter(&"abyss_hero", _hero)
