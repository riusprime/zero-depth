extends RefCounted
## Wells keep their damaging centre separate from the wider pull. The
## fractured floor, lifted lip and orbiting dust end with the actual well.
const Art := preload("abyss_art.gd")
const Stone := preload("heart_stone.gd")
const WELL := preload("gravity_well.gdshader")
const SHARD := preload("cinder.gdshader")
const BOUNDS := AABB(Vector3(-20, -1, -20), Vector3(40, 8, 40))
const CAP := 3
const FRAGMENTS := 21

var pool: MultiMeshInstance3D
var dust: MultiMeshInstance3D
var _flow: ShaderMaterial


func build(host: Node3D) -> void:
	var plane := Art.plate()
	plane.subdivide_width = 28
	plane.subdivide_depth = 28
	_flow = Art.optical(WELL, -4)
	_flow.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	pool = Art.batch(host, "GravityWells", plane, _flow, CAP, BOUNDS)
	var rock := Stone.new()
	rock.flint(Vector3.ZERO, Vector3(1.0, 0.94, 0.68), 7)
	var mat := Art.optical(SHARD, 0)
	dust = Art.batch(host, "WellDebris", rock.mesh(), mat, CAP * FRAGMENTS, BOUNDS)


static func area(pit: Dictionary, center: Vector2) -> Transform3D:
	var r := float(pit.radius)
	var point := SimPlane.to_3d(pit.pos - center, 0.036)
	return Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), point)


static func appearance(pit: Dictionary, fraction: float) -> Vector4:
	var core := float(pit.core) / float(pit.radius)
	var age := float(pit.age) + fraction
	var wind := float(pit.warning)
	var opened := smoothstep(wind - 0.1, wind + 5.0, age)
	var alive := 0.79 + 0.21 * smoothstep(0.0, 36.0, float(pit.length) - age)
	return Vector4(core, Art.fraction(age, wind), opened, alive)


func draw(scene: Dictionary, time: float, fraction: float, hero: Vector3) -> void:
	var shown := 0
	var count := 0
	_flow.set_shader_parameter(&"time_s", time)
	if scene.sealed and not scene.wells.is_empty() and scene.state not in [&"consume", &"rupture"]:
		_flow.set_shader_parameter(&"floor_hero", hero)
		for pit: Dictionary in scene.wells:
			if shown >= CAP:
				break
			var frame := area(pit, scene.center)
			var state := appearance(pit, fraction)
			Art.put(pool, shown, frame, state)
			shown += 1
			if state.z > 0 and not ViewPrefs.reduced_motion:
				count = _debris(count, frame.origin, pit.radius, time + shown * 0.41, state.z)
	pool.multimesh.visible_instance_count = shown
	dust.multimesh.visible_instance_count = count


func _debris(first: int, center: Vector3, r: float, t: float, amount: float) -> int:
	var pieces := 7 if ViewPrefs.effects_density == "low" else FRAGMENTS
	for i in pieces:
		var u := fposmod(t * (0.32 + 0.09 * sin(i)) + i * 0.47, 1.0)
		var radius := r * (0.89 - u * u * 0.76)
		var phi := 3.28 * i + u * u * 7.72
		var point := center + Vector3(cos(phi), 0.0, sin(phi)) * radius
		point.y += sin(PI * u) * (0.54 + 0.24 * sin(i * 2.71))
		var size := (0.136 + 0.077 * sin(i * 2.05)) * sin(u * PI)
		var axis := Basis(Vector3.UP, phi) * Basis(Vector3.RIGHT, t * 1.61 - i)
		var frame := Transform3D(axis * Basis.from_scale(Vector3.ONE * maxf(0.001, size)), point)
		Art.put(dust, first + i, frame, Vector4(u, 0.05, 0.43, (0.11 + 0.56 * u) * amount))
	return first + pieces
