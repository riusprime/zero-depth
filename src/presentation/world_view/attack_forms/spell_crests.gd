extends Node3D
## Draw shared casts once with either particle setting. The simulation owns
## hit positions, radii, pulse times and zone ends. SpellShapes adds the
## separate marks for Trial mutations such as Heartbloom's central hit.

const Facets := preload("spell_facets.gd")
const JUMP_TICKS := 9.0
const STRIKE_TICKS := 10.0
const LANCE_TICKS := 14.0
const THORN_TICKS := 20.0
const CHEST := 0.88
const ROOM_RIGHT := Vector3(0.70710678, 0.0, -0.70710678)
const UPRIGHT := Basis(ROOM_RIGHT, Vector3.UP, Vector3(0.70710678, 0.0, 0.70710678))
const BATCH_NAMES := ["Lance", "Shards", "Thorns", "Strike", "Fire", "StaticRing", "Jump", "Cinder"]

static var _meshes := {}

var crowded := false
var compact := {}
var opacity := 1.0

var _launch := {}
var _batches := {}
var _used := PackedInt32Array()
var _capacity := 0
var _motion := 1.0


func _init() -> void:
	name = "SpellCrests"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_used.resize(BATCH_NAMES.size())


## Only suppress the second blast where both persistent fields reach it.
static func intersects_fields(z: Dictionary, at: Vector2, radius: float) -> bool:
	var fire := false
	var charge := false
	for k in z.kind.size():
		var storm := int(z.kind[k]) == WorldReader.SPELL_ZONE_STATIC
		var flame := (
			int(z.kind[k]) == WorldReader.SPELL_ZONE_FIRE
			and int(z.spell[k]) == WorldReader.SPELL_BURNING_GROUND
		)
		if (storm or flame) and at.distance_squared_to(z.pos[k]) <= pow(radius + z.r[k], 2):
			charge = charge or storm
			fire = fire or flame
			if fire and charge:
				return true
	return false


func count(form: int) -> int:
	return _used[form]


func sync(live: Array, zones: Dictionary, tick: int, fx: Dictionary = {}) -> void:
	if _batches.is_empty() and live.is_empty() and zones.kind.is_empty():
		return
	_motion = 0.0 if ViewPrefs.reduced_motion else 1.0
	_used.fill(0)
	# Size each active batch before writing any transforms. Reallocating a MultiMesh
	# halfway through a six-lance cast would drop the shafts already submitted.
	_capacity = maxi(4, maxi(live.size() + zones.kind.size(), fx.get("balls", []).size()))
	var pulses := {}
	var strikes := 0
	for e: Array in live:
		var age := float(tick - int(e[3]))
		var seed := float(int(e[6]) % 127) * 2.4
		match int(e[0]):
			WorldReader.SPELL_FX_LANCE:
				_lance(e[1], e[2], age / LANCE_TICKS, seed)
			WorldReader.SPELL_FX_BOLT:
				var u := clampf(age / STRIKE_TICKS, 0.0, 1.0)
				var pose := Transform3D(UPRIGHT, SimPlane.to_3d(e[1], 0.085))
				_add(Facets.Form.STRIKE, pose, Color(u, 1.0 - u * u, _motion, seed))
				strikes += 1
			WorldReader.SPELL_FX_JUMP:
				var p := SimPlane.to_3d(e[1], 0.79)
				var delta := SimPlane.to_3d(e[2], 0.79) - p
				if delta.length_squared() > 0.001:
					var z := delta.normalized().cross(Vector3.UP)
					var pose := Transform3D(Basis(delta, Vector3.UP, z), p)
					var u := clampf(age / JUMP_TICKS, 0.0, 1.0)
					_add(Facets.Form.JUMP, pose, Color(u, 1.0 - u * u, _motion, seed))
			WorldReader.SPELL_FX_THORNS:
				pulses[e[1]] = clampf(age / THORN_TICKS, 0.0, 1.0)
	crowded = strikes > 1
	_projectiles(fx, tick, zones)
	_fields(zones, tick, pulses)
	for e: Array in live:
		if int(e[0]) == WorldReader.SPELL_FX_THORNS and pulses.has(e[1]):
			var u := float(pulses[e[1]])
			_add(Facets.Form.THORNS, _disc(e[1], e[4]), Color(u, 1.0 - u * u, _motion, 0.0))
			pulses.erase(e[1])
	for form: int in _batches:
		var batch: MultiMesh = _batches[form]
		if batch.visible_instance_count != _used[form]:
			batch.visible_instance_count = _used[form]


## Retain the launch treatment until this projectile lands, even when the
## ten-tick fork has faded. The root follows a projectile across array erases.
func _projectiles(fx: Dictionary, tick: int, zones: Dictionary) -> void:
	compact.clear()
	if fx.is_empty() or fx.balls.is_empty():
		_launch.clear()
		return
	var current := {}
	var mixed: bool = (
		crowded
		and (
			zones.kind.has(WorldReader.SPELL_ZONE_FIRE)
			or zones.kind.has(WorldReader.SPELL_ZONE_STATIC)
		)
	)
	for k in fx.balls.size():
		if k >= fx.ball_root.size() or k >= fx.ball_to.size() or k >= fx.ball_spell.size():
			continue
		if fx.ball_spell[k] != WorldReader.SPELL_FIREBALL:
			continue
		var root := int(fx.ball_root[k])
		if not _launch.has(root) and not mixed:
			continue
		var start := int(_launch.get(root, tick))
		current[root] = start
		compact[k] = true
		var travel := float(tick - start) / 8.0
		var h := 1.27 + 0.36 * (1.0 - smoothstep(0.0, 1.0, travel))
		var p := SimPlane.to_3d(fx.balls[k], h)
		var delta := SimPlane.to_3d(fx.ball_to[k], h) - p
		var d := ROOM_RIGHT if delta.is_zero_approx() else delta.normalized()
		var z := d.cross(Vector3.UP)
		var b := Basis(d, Vector3.UP, z)
		_add(Facets.Form.CINDER, Transform3D(b, p), Color(travel, 1.0, _motion, 0.0))
	_launch = current


func _lance(start: Vector2, end: Vector2, age: float, seed: float) -> void:
	var p := SimPlane.to_3d(end, CHEST)
	var delta := p - SimPlane.to_3d(start, CHEST)
	var d := ROOM_RIGHT if delta.is_zero_approx() else delta.normalized()
	var z := d.cross(Vector3.UP)
	var u := clampf(age, 0.0, 1.0)
	var fade := 1.0 - u * u
	var reach := delta.length() - 0.37
	if reach > 0.015:
		var rise := Vector3.UP * minf(0.27, reach * 0.42)
		var shaft := Basis(d * reach + rise, Vector3.UP, z)
		_add(Facets.Form.LANCE, Transform3D(shaft, p), Color(u, fade, _motion, seed))
	var fan := Basis(d, Vector3.UP, z)
	_add(Facets.Form.SHARDS, Transform3D(fan, p), Color(u, fade, _motion, seed))


func _disc(at: Vector2, r: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), SimPlane.to_3d(at, 0.062))


func _fields(z: Dictionary, tick: int, pulses: Dictionary) -> void:
	var seconds := float(tick) / 60.0 if _motion > 0.0 else 0.0
	for k in z.kind.size():
		var kind := int(z.kind[k])
		if kind == WorldReader.SPELL_ZONE_FIRE and z.spell[k] != WorldReader.SPELL_BURNING_GROUND:
			continue
		var fade := clampf(float(z.left[k]) / 250.0, 0.0, 1.0)
		var at: Vector2 = z.pos[k]
		var r := float(z.r[k])
		if kind == WorldReader.SPELL_ZONE_THORN_WALL:
			# A level-five cast and its wall start on the same tick. The wall
			# inherits the pulse instead of drawing two bright coincident surfaces.
			var u := float(pulses.get(at, 0.34 + 0.19 * cos(seconds * TAU * 2.0)))
			_add(Facets.Form.THORNS, _disc(at, r), Color(u, fade, _motion, 0.0))
			pulses.erase(at)
		elif kind == WorldReader.SPELL_ZONE_FIRE or kind == WorldReader.SPELL_ZONE_STATIC:
			# Give the forks room while several hits land. Solo fields keep full light.
			if crowded:
				fade *= 0.79
			var form := (
				Facets.Form.FIRE if kind == WorldReader.SPELL_ZONE_FIRE else Facets.Form.STATIC_RING
			)
			_add(form, _disc(at, r), Color(seconds, fade, _motion, 0.0))


## Use the same meshes, shader, vertex layout and instance clock for cover draws and live casts.
## A batch belongs to one view. Only its immutable shape survives a change of floor.
static func prepare_samples(samples: Array[MultiMesh]) -> void:
	for form: Facets.Form in Facets.Form.values():
		var sample := _new_batch(form)
		sample.instance_count = 1
		sample.set_instance_transform(0, Transform3D.IDENTITY)
		sample.set_instance_custom_data(0, Color(0, 0, 1, 1))
		samples.append(sample)


static func _new_batch(form: Facets.Form) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	if not _meshes.has(form):
		_meshes[form] = Facets.new().build(form)
	batch.mesh = _meshes[form]
	return batch


func _add(form: Facets.Form, pose: Transform3D, clock: Color) -> void:
	var batch: MultiMesh = _batches.get(form)
	if batch == null:
		batch = _new_batch(form)
		var node := MultiMeshInstance3D.new()
		node.name = BATCH_NAMES[form]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 1.2
		node.multimesh = batch
		add_child(node)
		_batches[form] = batch
	if _used[form] == 0 and batch.instance_count < _capacity:
		batch.instance_count = nearest_po2(_capacity)
	batch.set_instance_transform(_used[form], pose)
	clock.g *= opacity
	batch.set_instance_custom_data(_used[form], clock)
	_used[form] += 1
