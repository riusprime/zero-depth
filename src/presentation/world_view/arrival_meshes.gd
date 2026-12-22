extends RefCounted
## Two cuts of an enchanted crystal, with thin gold settings. All meshes are
## shared across runs. The pose and energy of each gem belong to its own altar.

const WAVE_TEX := "res://assets/BinbunVFX/shared/texture/flare/flare_02.png"
const CUT := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

instance uniform float glow = 1.0;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	// A stable cool key in camera space. The real face normals catch it as
	// each stone turns, even in a room lit by red torches.
	vec3 n = normalize(NORMAL);
	float facet = dot(n, normalize(vec3(-0.7, 0.55, 0.4))) * 0.5 + 0.5;
	float rim = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 2.0);
	float flash = pow(max(0.0, dot(n, normalize(vec3(-0.47, 0.36, 0.8)))), 12.0);
	float top = smoothstep(-0.52, 0.5, height);
	vec3 ice = mix(vec3(0.003, 0.015, 0.1), vec3(0.02, 0.71, 0.96), facet * facet + 0.16 * top);
	vec3 metal = mix(vec3(0.34, 0.12, 0.025), vec3(1.0, 0.84, 0.36), facet);
	vec3 color = mix(ice, metal, COLOR.r) + vec3(0.74, 0.97, 1.0) * (0.45 * rim + 1.15 * flash);
	ALBEDO = color * (0.065 + 0.8 * min(glow, 1.0) + 0.34 * max(0.0, glow - 1.0));
}
"""
const SEGMENTS := 48
## Radius and height of the leading edge and its wake, in metres.
const CREST := [Vector2(1.05, 0.025), Vector2(2.15, 0.17), Vector2(2.75, 0.0)]

static var _cuts: Array[ArrayMesh] = [null, null]
static var _wave: ArrayMesh


## The larger gems have a slanted gold band and two loose satellite chips.
static func glyph(cut := 0) -> ArrayMesh:
	if _cuts[cut] != null:
		return _cuts[cut]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.BLACK)
	if cut == 0:
		_gem(st, Vector3.ZERO, 0.24, 0.68, 6)
		_gem(st, Vector3(-0.37, 0.17, 0), 0.067, 0.17, 4)
		_gem(st, Vector3(0.37, -0.17, 0), 0.067, 0.17, 4)
	else:
		_gem(st, Vector3.ZERO, 0.22, 0.49, 5)
	st.set_color(Color.RED)  # Metal on the same surface.
	var axis := Basis(Vector3.BACK, -0.44 if cut == 0 else 0.65)
	var radius := 0.285 if cut == 0 else 0.215
	for i in 12:
		var a := axis * Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * radius
		var b := axis * Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 12.0) * radius
		var h := Vector3.UP * 0.035
		_face(st, a + h, a - h, b + h)
		_face(st, a - h, b - h, b + h)
	_cuts[cut] = st.commit()
	return _cuts[cut]


static func _gem(st: SurfaceTool, at: Vector3, r: float, h: float, sides: int) -> void:
	for i in sides:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides) * r
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / sides) * r
		var c := a.rotated(Vector3.UP, 0.22) * 0.83 + Vector3.DOWN * h * 0.28
		var d := b.rotated(Vector3.UP, 0.22) * 0.83 + Vector3.DOWN * h * 0.28
		_face(st, at + a, at + b, at + Vector3.UP * h)
		_face(st, at + a, at + c, at + b)
		_face(st, at + b, at + c, at + d)
		_face(st, at + d, at + c, at + Vector3.DOWN * h)


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal((b - a).cross(c - a).normalized())
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


## Map the pack's radial glow across a low, raised wave. The softly broken rim
## travels over the last step and down onto the floor.
static func wave() -> ArrayMesh:
	if _wave != null:
		return _wave
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		for j in CREST.size() - 1:
			for corner: int in [0, 1, 2, 2, 1, 3]:
				var angle := TAU * (i + corner % 2) / SEGMENTS
				var profile: Vector2 = CREST[j + (corner >> 1)]
				var p := Vector2.from_angle(angle) * profile.x
				st.set_uv(Vector2(0.5, 0.5) + p / (2.0 * CREST[-1].x))
				st.add_vertex(Vector3(p.x, profile.y, p.y))
	_wave = st.commit()
	return _wave
