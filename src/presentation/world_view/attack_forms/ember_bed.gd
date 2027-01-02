extends RefCounted
## One shared mesh for a field of hot coals, small twisting flames and drifting sparks.
## UV2.x selects the layer and UV2.y gives each lick and ember its own phase.

const SHADER := preload("ember_bed.gdshader")
const GOLDEN_ANGLE := 2.39996323
const FLAMES := 9
const SPARKS := 6
static var _mesh: ArrayMesh


static func make_pool(capacity: int) -> AttackFormPool:
	if _mesh == null:
		_mesh = _build()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	return AttackFormPool.new(&"ember_bed", _mesh, material, capacity)


static func _build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_strip(surface, Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3.RIGHT, Vector3.RIGHT, Vector2.ZERO)
	for i in FLAMES:
		var angle := i * GOLDEN_ANGLE
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var d := sqrt((i + 0.2) / FLAMES)
		var center := radial * (0.59 * d)
		var high := 0.30 + 0.40 * (1.0 - d) + 0.07 * cos(i * 5.3)
		var width := 0.048 + high * 0.19
		# Crossed strips look like four-pointed stars from the play camera.
		# Face each tongue roughly across the iso view, with a small twist.
		var side := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.25 + 0.22 * sin(angle))
		var index := Vector2(1.0, i * 0.73)
		var base := center
		var span := side * width
		for j in 4:
			var t := (j + 1) / 4.0
			var next := center + Vector3.UP * high * t + radial * sin(t * TAU + angle) * 0.055 * t
			var edge := side.rotated(Vector3.UP, 0.23 * t) * width * (1.0 - 0.66 * t * t)
			_strip(surface, base, next, span, edge, index, t - 0.25, t)
			base = next
			span = edge
	for i in SPARKS:
		var angle := (i + 1) * GOLDEN_ANGLE
		var base := Vector3(cos(angle), 0, sin(angle)) * (0.22 + 0.48 * i / SPARKS)
		var width := Vector3.RIGHT * (0.011 + 0.005 * sin(angle))
		_strip(surface, base, base + Vector3.UP * 0.05, width, width, Vector2(2.0, i * 0.619))
	return surface.commit()


static func _strip(
	s: SurfaceTool,
	a: Vector3,
	b: Vector3,
	w: Vector3,
	tip: Vector3,
	layer: Vector2,
	v0 := 0.0,
	v1 := 1.0
) -> void:
	var vertices := [a - w, a + w, b - tip, b + tip]
	for i: int in [0, 1, 2, 2, 1, 3]:
		s.set_uv(Vector2(float(i % 2), v0 if i < 2 else v1))
		s.set_uv2(layer)
		s.add_vertex(vertices[i])
