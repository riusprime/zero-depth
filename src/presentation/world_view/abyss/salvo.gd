extends RefCounted
## Sim projectiles and forecasts share the same position, radius and angle.
## Read-only batches use the previous tick for high-refresh interpolation.
const Art := preload("abyss_art.gd")
const PropRig := preload("../prop_vat.gd")
const Relic := preload("relic.gd")
const PATH := preload("throw_path.gdshader")
const METEOR := preload("meteor.gdshader")
const EMBER := preload("cinder.gdshader")
const BOUNDS := AABB(Vector3(-25, -2, -25), Vector3(50, 12, 50))
const SHOTS := 64
const FORECASTS := 30
const LOOKS := {
	&"abyss_pulse": &"pulse",
	&"abyss_spiral": &"spiral",
	&"abyss_barrage": &"barrage",
}
const PIECES := [&"column", &"arch", &"rock"]
var rocks := {}
var glow: MultiMeshInstance3D
var tell: MultiMeshInstance3D
var tail: MultiMeshInstance3D
var _haze: ShaderMaterial
var _lanes: ShaderMaterial
var _counts := {}
var _v := []
var _halos := 0
var _traces := 0


func build(host: Node3D) -> void:
	for look: StringName in Relic.LOOKS:
		if look == &"gold":
			continue
		var m := Relic.mount(host, look, SHOTS if look == &"pulse" else 36, BOUNDS)
		rocks[look] = m
		_counts[look] = 0
	_haze = Art.optical(METEOR, 6)
	_lanes = Art.optical(PATH, -1)
	tell = Art.batch(host, "SalvoTell", Art.plate(), _lanes, FORECASTS, BOUNDS)
	glow = Art.batch(host, "Coronae", Art.ball(1.0, 14, 6), _haze, SHOTS + FORECASTS, BOUNDS)
	var sparks := Relic.Stone.new()
	sparks.seed_crystal(Vector3.ZERO, 0.41, 1.0, Relic.CORAL)
	tail = Art.batch(host, "ShotChips", sparks.mesh(), Art.optical(EMBER, 0), SHOTS * 3, BOUNDS)


func sample(reader: WorldReader, scene: Dictionary) -> void:
	_v.clear()
	if scene.is_empty() or not scene.sealed or scene.state == &"rupture":
		return
	var hero := reader.player_pos()
	_lanes.set_shader_parameter(&"floor_hero", SimPlane.to_3d(hero))
	_haze.set_shader_parameter(&"hero_xz", Vector2(hero.x, -hero.y))
	var latched := reader as LatchedReader
	var ids := reader.projectile_ids_column()
	var looks := reader.projectile_look_column()
	var xs := reader.projectile_pos_x_column()
	var ys := reader.projectile_pos_y_column()
	var vx := reader.projectile_vel_x_column()
	var vy := reader.projectile_vel_y_column()
	var radii := reader.projectile_radius_column()
	for i in mini(ids.size(), looks.size()):
		var key := StringName(looks[i])
		if not LOOKS.has(key):
			continue
		var id := ids[i]
		var at := Vector2(xs[i], ys[i])
		var prev := at
		if latched != null:
			var before: Variant = latched.projectile_pos_before(id)
			if before is Vector2:
				prev = before
		var dir := Vector2(vx[i], vy[i]).normalized()
		var look: StringName = LOOKS[key]
		if look == &"barrage":
			look = PIECES[id % PIECES.size()]
		_v.append([id, look, prev - scene.center, at - scene.center, dir, radii[i]])


func draw(scene: Dictionary, time: float, sub: float) -> void:
	_haze.set_shader_parameter(&"time_s", time)
	_lanes.set_shader_parameter(&"time_s", time)
	_halos = 0
	_traces = 0
	for key: StringName in rocks:
		_counts[key] = 0
	var rays := 0
	if scene.sealed and scene.state != &"rupture":
		for body: Array in _v:
			var p := (body[2] as Vector2).lerp(body[3], sub)
			_orb(p, body[4], body[5], body[1], time, body[0])
		rays = _forecast(scene, time)
	for key: StringName in rocks:
		var node := rocks[key] as MultiMeshInstance3D
		node.multimesh.visible_instance_count = _counts[key]
	tell.multimesh.visible_instance_count = rays
	glow.multimesh.visible_instance_count = _halos
	tail.multimesh.visible_instance_count = _traces


func _orb(
	sim: Vector2, d: Vector2, r: float, look: StringName, t: float, id: int, warning := -1.0
) -> void:
	var batch := rocks[look] as MultiMeshInstance3D
	var index: int = _counts[look]
	if index >= batch.multimesh.instance_count or _halos >= SHOTS + FORECASTS:
		return
	var direction := SimPlane.to_3d(d)
	var center := SimPlane.to_3d(sim, SimPlane.CORE_HEIGHT)
	var flag := warning >= 0.0
	var firing := 1.0 if not flag else 0.25 + warning * 0.39
	var tumble := look in PIECES
	var speed := 0.8 if tumble else 1.7
	var angle := fposmod(t * speed + id * 0.131, 1.0)
	var thickness := r * (1.37 if tumble else 1.19)
	var axis := Basis(Vector3.UP, d.angle()) * Basis(Vector3.BACK, -PI * 0.5)
	if tumble:
		axis *= Basis(Vector3.RIGHT, t * 1.46 + id)
		if flag:
			var u := 1.0 - warning
			var spin := 1.91 * u if not ViewPrefs.reduced_motion else 0.0
			center = center.rotated(Vector3.UP, spin) + Vector3.UP * 1.64 * u
			thickness *= 1.0 + u * 0.58
	elif flag:
		thickness *= 0.69 + 0.31 * warning
	var pose := Vector4(angle, 0.77 if tumble else 0.54, 0.0, 0.0)
	var frame := Transform3D(axis * Basis.from_scale(Vector3.ONE * thickness), center)
	PropRig.set_pose(batch, index, frame, pose, firing * 1.46)
	_counts[look] = index + 1
	var coat := Vector4(float(look == &"spiral"), float(tumble), firing * 0.91, angle * TAU)
	var halo := Transform3D(Basis.from_scale(Vector3.ONE * thickness * 1.49), center)
	Art.put(glow, _halos, halo, coat)
	_halos += 1
	if flag or ViewPrefs.reduced_motion or ViewPrefs.effects_density == "low":
		return
	var chip := center - direction * (r * 1.06)
	for j in 3:
		if _traces >= SHOTS * 3:
			break
		var s := j * 0.36 + fposmod(t * 3.89 + id, 1.0) * 0.31
		var side := Vector3.UP.cross(direction) * sin(t * 13.0 + j + id)
		var behind := chip - direction * r * s + side * r * 0.37 * s
		var scale_xyz := Vector3(0.39, 0.82, 0.41) * r * (1.0 - s * 0.73)
		var xf := Transform3D(axis * Basis.from_scale(scale_xyz), behind)
		Art.put(tail, _traces, xf, Vector4(s, 0.84, 0.3, 0.74))
		_traces += 1


func _forecast(s: Dictionary, time: float) -> int:
	# Only the very next launch. Staggered waves must not erase the first
	# walking gap. The next group appears immediately after its predecessor.
	var count := 0
	var salvo := -1
	for shot: Dictionary in s.launches:
		var ticks := int(shot.in_ticks)
		if salvo < 0:
			salvo = ticks
		if ticks != salvo or count >= FORECASTS:
			break
		var stone: bool = shot.kind == &"barrage"
		var duration := 75.0 if stone else 57.0
		if ticks > duration:
			continue
		var progress := 1.0 - Art.fraction(ticks, duration)
		var yaw := SimPlane.yaw_of(shot.angle)
		var forward := Vector2(cos(yaw), sin(yaw))
		var p: Vector2 = shot.from - s.center
		var look: StringName = PIECES[count % 3] if stone else shot.kind
		_orb(p, forward, shot.radius, look, time, count, progress)
		var span := minf(shot.length, 3.85 if shot.kind == &"spiral" else 3.19)
		if stone:
			var dot := p.dot(forward)
			var radius := float(s.arena_radius)
			var end := sqrt(maxf(0.0, radius * radius - p.length_squared() + dot * dot)) - dot
			span = minf(shot.length, end)
		var pos := SimPlane.to_3d(p + forward * (span * 0.5), 0.051)
		var base := Basis(Vector3.UP, yaw)
		var size := Vector3(span * 0.5, 1.0, float(shot.radius) / 0.64)
		var xf := Transform3D(base * Basis.from_scale(size), pos)
		Art.put(
			tell,
			count,
			xf,
			Vector4(progress, float(stone), float(s.get("cast_state", s.state) == &"fire"), span)
		)
		count += 1
	return count
