extends Node3D
## Pooled, world-space details for magic and arena events. Each shape costs
## one draw per batch, even when several mutations and echoes overlap.

enum Form { CRYSTAL, THORN, BLADE, SPARK, FLAME, LIGHT, VAPOR, CORD }
const MATERIAL := preload("astral_fragments.gdshader")
const CAPACITY := [180, 160, 32, 384, 190, 96, 88, 36]
const UP := Vector3.UP
const RIM := 0.075

static var _shapes := {}

var time := 0.0
var density := 1.0
var opacity := 1.0
var keeper := Vector3.ZERO
var _meshes: Array[MultiMesh] = []
var _materials: Array[ShaderMaterial] = []
var _used := PackedInt32Array()


func _init() -> void:
	# Batches are rebuilt in visible order every render. Interpolating a slot
	# between unrelated casts creates streaks and delays freshly spawned hits.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_used.resize(CAPACITY.size())
	for i in CAPACITY.size():
		var batch := _batch(i)
		batch.instance_count = CAPACITY[i]
		batch.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.name = Form.keys()[i]
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := _form_material(i)
		node.material_override = mat
		add_child(node)
		_meshes.append(batch)
		_materials.append(mat)


## Compile the real instance layouts on the cover. Live casts keep their own material
## parameters, and a hero without spells never starts updating the spell pool.
static func prepare_samples(samples: Array) -> void:
	for i in CAPACITY.size():
		var batch := _batch(i)
		batch.instance_count = 1
		batch.set_instance_transform(0, Transform3D.IDENTITY)
		batch.set_instance_color(0, Color.WHITE)
		batch.set_instance_custom_data(0, Color(0, 0, 1, 1))
		samples.append([batch, _form_material(i)])


static func _form_material(i: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = MATERIAL
	mat.set_shader_parameter(&"form", i)
	mat.render_priority = -6 if i == Form.LIGHT else (-4 if i == Form.VAPOR else -2)
	return mat


static func _batch(i: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	if not _shapes.has(i):
		_shapes[i] = _mesh(i)
	batch.mesh = _shapes[i]
	return batch


func begin(tick: int, focus: Vector2) -> void:
	_used.fill(0)
	keeper = SimPlane.to_3d(focus, 0.72)
	time = tick / 60.0
	density = (
		0.35
		if ViewPrefs.effects_density == "low"
		else (0.65 if ViewPrefs.effects_density == "medium" else 1.0)
	)


func finish() -> void:
	# Batches for absent elements and dormant arena events stay idle.
	var motion := 0.22 if ViewPrefs.reduced_motion else 1.0
	for i in _meshes.size():
		if _meshes[i].visible_instance_count != _used[i]:
			_meshes[i].visible_instance_count = _used[i]
		if _used[i] == 0:
			continue
		var mat := _materials[i]
		mat.set_shader_parameter(&"seconds", time)
		mat.set_shader_parameter(&"keeper", keeper)
		mat.set_shader_parameter(&"motion", motion)


func count(form: int = -1) -> int:
	if form >= 0:
		return _used[form]
	var n := 0
	for k in _used:
		n += k
	return n


## A seed always picks the same variation. Nothing here consumes a run's RNG.
static func variation(k: int) -> float:
	return float(posmod(k * 48271 + 3371, 65521)) / 65521.0


static func around(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


func emit(
	kind: int, p: Vector3, basis: Basis, tint: Color, factor: float, key := 0, turns := 0.0
) -> void:
	tint.a *= opacity
	var i := _used[kind]
	if i >= CAPACITY[kind] or tint.a <= 0.01 or factor < 0.02:
		return
	var mm := _meshes[kind]
	mm.set_instance_transform(i, Transform3D(basis, p))
	mm.set_instance_color(i, tint.srgb_to_linear())
	mm.set_instance_custom_data(i, Color(variation(key), factor, turns, 0.0))
	_used[kind] += 1


func patch(p: Vector3, r: float, tint: Color, alpha: float, key := 0) -> void:
	if r > 0.02 and alpha > 0.01:
		var base := Basis(UP, key * 0.37).scaled(Vector3(r, 1, r))
		emit(Form.LIGHT, p + UP * RIM, base, Color(tint, alpha), 1.0, key)


func coals(p: Vector3, r: float, alpha: float, key: int) -> void:
	if r > 0.02 and alpha > 0.01:
		var base := Basis(UP, key * 0.37).scaled(Vector3(r, 1, r))
		emit(Form.LIGHT, p + UP * RIM, base, Color(1, 1, 1, alpha), 1.0, key, 1.0)


func glow(p: Vector3, size: float, tint: Color, alpha: float, key := 0) -> void:
	if size > 0.005 and alpha > 0.01:
		emit(
			Form.VAPOR, p, Basis.IDENTITY.scaled(Vector3.ONE * size), Color(tint, alpha), 1.35, key
		)


func flame(p: Vector3, h: float, w: float, alpha: float, key: int) -> void:
	if h < 0.02:
		return
	var basis := Basis(UP, key * 0.81).scaled_local(Vector3(w, h, w))
	emit(Form.FLAME, p, basis, Color(1.0, 0.28, 0.025, alpha), 1.2, key)


func shard(
	p: Vector3,
	ray: Vector3,
	width: float,
	tint: Color,
	key := 0,
	shape := Form.CRYSTAL,
	power := 1.25
) -> void:
	if ray.length_squared() < 0.0001 or width < 0.001:
		return
	var orientation := Basis(Quaternion(UP, ray.normalized())) * Basis(UP, key * 0.34)
	emit(shape, p, orientation.scaled_local(Vector3(width, ray.length(), width)), tint, power, key)


func fleck(p: Vector3, velocity: Vector3, width: float, tint: Color, key := 0) -> void:
	shard(p, velocity, width, tint, key, Form.SPARK, 1.75)


func tether(a: Vector3, b: Vector3, width: float, tint: Color, key := 0) -> void:
	var ray := b - a
	var length := ray.length()
	if length < 0.02:
		return
	var basis := Basis(Quaternion(UP, ray / length)).scaled_local(Vector3(width, length, width))
	emit(Form.CORD, a, basis, tint, 1.55, key, clampf(length * 2.3, 5, 23))


func spray(p: Vector3, r: float, age: float, tint: Color, key: int, amount := 13) -> void:
	var n := maxi(2, roundi(amount * density))
	var u := clampf(age, 0.0, 1.0)
	var v := 1.0 - u
	if v <= 0.01:
		return
	for j in n:
		if _used[Form.SPARK] == CAPACITY[Form.SPARK]:
			break
		var s := key + j * 13
		var dir := around(j * 2.39996 + key * 0.57)
		var d := r * (0.46 + 0.6 * variation(s)) * (1.0 - v * v)
		var h := minf(1.9, r * 0.5) * (0.4 + variation(s + 17))
		var pos := p + dir * d + UP * (0.07 + h * 4.0 * u * v)
		var vel := dir * 0.16 * v + UP * ((0.5 - u) * 0.31)
		fleck(pos, vel, (0.044 + 0.08 * variation(s + 4)) * v, Color(tint, v), s)


## Tapered cross sections follow a bent spine. Facet normals are deliberately
## separate to catch the camera light as shards rotate and the briars unfold.
static func _mesh(kind: int) -> Mesh:
	if kind == Form.LIGHT:
		var floor_mesh := PlaneMesh.new()
		floor_mesh.size = Vector2(2, 2)
		return floor_mesh
	if kind == Form.VAPOR:
		var mist := SphereMesh.new()
		mist.radial_segments = 10
		mist.rings = 6
		mist.height = 2.0
		mist.radius = 1.0
		return mist
	var steps: int = [3, 6, 14, 2, 7, 0, 0, 20][kind]
	var sides := 4 if kind in [Form.SPARK, Form.BLADE, Form.CORD] else 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in steps:
		var lo := float(row) / steps
		var hi := float(row + 1) / steps
		for j in sides:
			var a := TAU * j / sides
			var b := TAU * (j + 1) / sides
			var p := _profile(kind, lo, a)
			var q := _profile(kind, lo, b)
			var s := _profile(kind, hi, a)
			var t := _profile(kind, hi, b)
			_face(st, p, s, q)
			_face(st, q, s, t)
	return st.commit()


static func _profile(kind: int, u: float, a: float) -> Vector3:
	var d := around(a)
	match kind:
		Form.BLADE:
			var angle := (u - 0.5) * 3.65
			var edge := around(angle)
			var bevel := sin(PI * u)
			return edge * (0.8 + d.x * 0.21 * bevel) + UP * (d.z * 0.095 * bevel)
		Form.THORN:
			var bark := 1.0 - u
			return Vector3(u * u * 1.65, u, sin(u * PI) * 0.3) + d * bark
		Form.FLAME:
			var width := pow(1.0 - u, 0.77) * (1.06 + 0.26 * cos(a * 2.0 + u * 8.0))
			return UP * u + d * width
		Form.CORD:
			return UP * u + d * (0.4 + 0.55 * sin(PI * u))
		Form.SPARK:
			return UP * u + d * sin(PI * u)
	var width := 0.03 if u < 0.01 or u > 0.99 else (1.0 if u < 0.5 else 0.72)
	return UP * u + d * width + Vector3(0.13 * u, 0, 0)


static func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	tool.set_normal(n.normalized())
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
