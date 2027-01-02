extends RefCounted
## Oblivion Ray. The floor uses the locked simulation OBB at every tick.
## Two helical streams wrap a white-hot cylinder fed by a separate spout
## under the disk. The refractive envelope never covers the hero.
const Art := preload("abyss_art.gd")
const Stone := preload("heart_stone.gd")
const CURRENT := preload("oblivion.gdshader")
const SCORCH := preload("scorch.gdshader")
const POINT := preload("focal_point.gdshader")
const LENS := preload("deflection.gdshader")
const SHARD := preload("cinder.gdshader")
const BOUNDS := AABB(Vector3(-20, -3, -20), Vector3(40, 13, 40))
const HEIGHT := Vector3.UP * SimPlane.CORE_HEIGHT
const FLAKES := 46
var path: MeshInstance3D
var belt: MeshInstance3D
var shafts: MultiMeshInstance3D
var flares: MultiMeshInstance3D
var fragments: MultiMeshInstance3D
var _path: ShaderMaterial
var _bend: ShaderMaterial
var _flow: ShaderMaterial
var _point: ShaderMaterial


func build(host: Node3D) -> void:
	_path = Art.optical(SCORCH, -2)
	_flow = Art.optical(CURRENT, 2, true)
	_point = Art.optical(POINT, 4, true)
	_bend = Art.optical(LENS, -6, true)
	var grain := FxTextures.texture_at(Art.GRAIN)
	_flow.set_shader_parameter(&"clouds", grain)
	_path.set_shader_parameter(&"clouds", grain)
	path = Art.piece(host, "RayLock", Art.plate(), _path)
	shafts = Art.batch(host, "Oblivion", Art.tube(69, 12), _flow, 6, BOUNDS)
	flares = Art.batch(host, "RayFocus", Art.ball(1.0, 24, 11), _point, 3, BOUNDS)
	belt = Art.piece(host, "RayLens", Art.tube(24, 16), _bend)
	belt.extra_cull_margin = 8.0
	var stone := Stone.new()
	stone.flint(Vector3.ZERO, Vector3(0.82, 1.77, 0.74), 18)
	fragments = Art.batch(host, "RayDebris", stone.mesh(), Art.optical(SHARD, 2), FLAKES, BOUNDS)
	_unlight()


func _unlight() -> void:
	path.hide()
	belt.hide()
	flares.multimesh.visible_instance_count = 0
	shafts.multimesh.visible_instance_count = 0
	fragments.multimesh.visible_instance_count = 0


func draw(s: Dictionary, hero: Vector3, time: float, sub: float) -> void:
	if not s.sealed or s.ray.is_empty() or s.state in [&"consume", &"rupture"]:
		if path.visible:
			_unlight()
		return
	var calm := ViewPrefs.reduced_motion
	var sparse := ViewPrefs.effects_density == "low"
	var ray: Dictionary = s.ray
	var origin := SimPlane.to_3d(ray.from - s.center)
	var r := float(ray.half)
	var span := float(ray.length)
	var u := Art.progress(s, sub)
	var cast: StringName = s.get("cast_state", s.state)
	var held: bool = cast == &"lock"
	var firing: bool = cast == &"fire"
	var spent: bool = cast == &"recover"
	var warming: bool = cast == &"charge"
	var charge := smoothstep(0.0, 1.0, u) if warming else 1.0
	var rest := 1.0 - smoothstep(0.0, 0.78, u) if spent else 1.0
	var t := 0.0 if calm else time
	# Reader already supplies the last swept angle throughout recovery.
	var yaw := SimPlane.yaw_of(ray.angle)
	var aim := Basis(Vector3.UP, yaw)
	var dir := aim.x
	var muzzle := origin + dir * (float(s.radius) + 0.09) + HEIGHT
	var tip := origin + dir * span + HEIGHT
	var p := origin + dir * (span * 0.5) + Vector3.UP * 0.049
	var axes := Basis.from_scale(Vector3(span * 0.5, 1.0, r * 2.5))
	path.transform = Transform3D(aim * axes, p)
	path.visible = true
	var intensity := 0.28 + charge * 0.46 if warming else 0.82
	if held or firing:
		intensity = 1.0
	var levels := Vector4(intensity, float(held), float(firing), float(spent))
	_path.set_shader_parameter(&"floor_hero", hero)
	_path.set_shader_parameter(&"stage", levels)
	_path.set_shader_parameter(&"turn", float(ray.turn))
	_path.set_shader_parameter(&"age", u)
	_path.set_shader_parameter(&"time_s", t)
	_path.set_shader_parameter(&"fade", rest)
	if spent:
		belt.hide()
		flares.multimesh.visible_instance_count = 0
		shafts.multimesh.visible_instance_count = 0
		fragments.multimesh.visible_instance_count = 0
		return
	for mat in [_flow, _point, _bend]:
		mat.set_shader_parameter(&"abyss_hero", hero)
		mat.set_shader_parameter(&"time_s", t)
	var focus := 0.36 + 0.44 * charge
	if held:
		focus = 1.06 - 0.35 * u
	if firing:
		focus = 0.84 + 0.35 * (1.0 - smoothstep(0.0, 0.14, u))
	var bloom := Vector4(intensity, 0.0, float(held), float(firing))
	Art.put(flares, 0, Transform3D(Basis.from_scale(Vector3.ONE * focus), muzzle), bloom)
	flares.multimesh.visible_instance_count = 1
	var spout := Art.beam(Vector3.UP * Art.crown(s), muzzle)
	Art.put(shafts, 0, spout, Vector4(0.86 * r, 0.0, intensity, 1.0))
	Art.put(shafts, 1, spout, Vector4(0.76 * r, 1.0, intensity, 1.0))
	shafts.multimesh.visible_instance_count = 2
	belt.visible = firing and not calm and not sparse
	if firing:
		var frame := Art.beam(muzzle, tip)
		if belt.visible:
			belt.transform = frame
			_bend.set_shader_parameter(&"radius", r * 2.44)
		var count := 2 if sparse or calm else 4
		for i in count:
			Art.put(shafts, 2 + i, frame, Vector4(r, float(i), focus, 0.0))
		shafts.multimesh.visible_instance_count = count + 2
		var spark := Vector4(1.0, 1.0, 0.0, 1.0)
		Art.put(flares, 1, Transform3D(Basis.from_scale(Vector3.ONE * 0.77), tip), spark)
		flares.multimesh.visible_instance_count = 2
	var amount := 0
	if not calm:
		amount = 13 if sparse else FLAKES
		_debris(amount, muzzle, tip, dir, t, charge, firing)
	fragments.multimesh.visible_instance_count = amount


func _debris(
	count: int, from: Vector3, to: Vector3, dir: Vector3, time: float, energy: float, fire: bool
) -> void:
	var side := Vector3.UP.cross(dir)
	for i in count:
		var k := i * 2.49
		var cycle := fposmod(time * (0.56 + 0.15 * sin(k)) + i * 0.4521, 1.0)
		var u := cycle * cycle
		var phi := k + 5.41 * u
		var outward := side * cos(phi) + Vector3.UP * sin(phi)
		var pos := from + outward * (1.46 - 1.22 * u)
		var front := -1.65 + 4.12 * sin(i * 3.94)
		pos += dir * front * (1.0 - u)
		pos.y = maxf(0.08, pos.y + 0.79 * (1.0 - u))
		var e := 0.34 + 0.66 * energy
		var scale_m := (0.134 + 0.081 * sin(k)) * sin(PI * cycle)
		if fire:
			pos = from.lerp(to, cycle) + outward * (0.27 + 0.28 * sin(k + 0.34))
			if i % 4 == 0:
				pos = to - dir * (0.59 * u)
				pos += side * (0.83 * cycle * cos(k)) + Vector3.UP * sin(PI * cycle) * 0.83
			scale_m *= 0.63
		var axis := Basis(dir, phi) * Basis(side, -PI * 0.5)
		var xf := Transform3D(axis * Basis.from_scale(Vector3.ONE * maxf(0.001, scale_m)), pos)
		Art.put(fragments, i, xf, Vector4(u, 0.17, 0.69, e * (0.35 + u)))
