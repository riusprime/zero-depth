extends RefCounted
## A broken, three-point crown in the same unit envelope as a rising spike.
## Independent of the model cache, texture settings and effect density.

const FACETS := [Color("#161529"), Color("#463465"), Color("#8272ac"), Color("#241932")]
const RIM := Color("#e7a865")
const VEIN := Color("#ffaaf7")
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying float height;
varying float heat;
void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	heat = INSTANCE_CUSTOM.x;
}
void fragment() {
	if (height < 0.005) discard;
	float lift = smoothstep(0.02, 0.38, height);
	float gleam = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	vec3 edge = vec3(0.43, 0.23, 0.88) * (0.32 + heat) * gleam;
	ALBEDO = mix(vec3(0.017,0.008,0.036), COLOR.rgb + edge, 0.32 + 0.68 * lift);
	EMISSION = COLOR.rgb * (0.34 + 1.72 * heat) * smoothstep(0.3, 0.8, COLOR.r);
}
"""


static func make() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tooth(st, 0.0, 0.25, 1.0)
	for side in [-1.0, 1.0]:
		_tooth(st, side, 0.145, 0.76)
	st.generate_normals()
	var mesh := st.commit()
	var material := ShaderMaterial.new()
	material.shader = FxTextures.shader(SHADER)
	mesh.surface_set_material(0, material)
	return mesh


static func _tooth(st: SurfaceTool, side: float, width: float, tip: float) -> void:
	var point := Vector3(side * 0.49, tip, 0.0)
	var base := Vector3(side * 0.145, -0.035, 0.0)
	var shoulder := Vector3(side * 0.31, tip * 0.44, 0.0)
	for j in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 6.0) * width
		var b := Vector3.RIGHT.rotated(Vector3.UP, (j + 1) * TAU / 6.0) * width
		var p := shoulder + a
		var q := shoulder + b
		var r := base + a * 0.81
		var s := base + b * 0.81
		var u := p.lerp(point, 0.075)
		var v := q.lerp(point, 0.075)
		_face(st, r, s, p, FACETS[j % 4])
		_face(st, s, p, q, FACETS[(j + 1) % 4])
		_face(st, p, q, u, RIM)
		_face(st, q, u, v, RIM)
		_face(st, u, u.lerp(v, 0.085), point, VEIN)
		_face(st, u.lerp(v, 0.085), v, point, FACETS[(j + 2) % 4])


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	st.set_color(tint.srgb_to_linear())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
