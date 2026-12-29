extends RefCounted
## Small, reusable architectural assemblies in local metres. The timber, moss and
## metal share one atlas. Each finished assembly costs one draw even when it
## includes hanging fabric, brass links, moving flowers and light-catching caps.
const CRAFT_TEXTURE := "res://assets/textures/kit/region_craft.png"
const TEXTILE_TEXTURE := "res://assets/textures/kit/market_carpet.png"
const BARK := 0
const MOSS := 1
const BRASS := 2
const CEDAR := 3
const STONE := 4
const WEAVE := 5
const TINT := 6
const WICK := 7
const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D craft:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D masonry:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D textile:source_color,filter_linear_mipmap_anisotropic;
uniform float wind;
void vertex() {
	float t = UV2.y;
	if (UV2.x > 8.5) {
		float loop = TIME * wind * .83 + t * 5.0;
		VERTEX.xy += vec2(.23 * sin(loop), .41 * cos(loop * 1.53)) * wind;
		t = 0.;
	}
	float phase = TIME * 1.77 + dot(MODEL_MATRIX[3].xz, vec2(0.71,0.31)) + VERTEX.x * 2.92;
	VERTEX.z += wind * t * (0.117 * sin(phase) + 0.045 * cos(phase*1.65));
	VERTEX.y += wind * t * 0.049 * sin(phase-1.42);
}
void fragment() {
	vec3 dye = COLOR.rgb;
	float piece = UV2.x;
	vec3 albedo = vec3(1.);
	if (piece < 3.5) {
		vec2 tile = vec2(mod(round(piece), 2.), floor(round(piece) * .5));
		albedo = texture(craft, 0.5 * (tile + vec2(.021) + .958 * UV)).rgb;
	} else if (piece < 4.5) {
		albedo = texture(masonry, UV).rgb;
	} else if (piece < 5.5) {
		albedo = texture(textile, UV).rgb;
	} else if (piece < 6.5) {
		vec3 fleck = texture(craft, vec2(.522,.021) + UV * .445).rgb;
		albedo *= .82 + .41 * sqrt(max(fleck.g, .001));
	}
	ALBEDO = albedo * dye;
	bool metal = abs(piece - 2.) < .25;
	METALLIC = metal ? .39 : .0;
	ROUGHNESS = metal ? .46 : .88;
	if (piece > 6.5) {
		float power = 2.7;
		if (piece > 7.5) power = 1.15 + wind * .55 * sin(TIME * 1.8 + UV.y * 4.8);
		EMISSION = power * dye;
	}
}
"""
var rng := RandomNumberGenerator.new()
var _st := SurfaceTool.new()


static func material(region: StringName, calm: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(SHADER)
	var path := "res://assets/textures/kit/tex_wall_%s.png" % region
	var craft := CRAFT_TEXTURE
	mat.set_shader_parameter("craft", load(craft if ResourceLoader.exists(craft) else path))
	mat.set_shader_parameter("masonry", load(path))
	mat.set_shader_parameter("textile", load(TEXTILE_TEXTURE))
	mat.set_shader_parameter("wind", 0.0 if calm else 1.0)
	return mat


func _init(channel: int = 0) -> void:
	rng.seed = 19291 + channel * 8121
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish() -> ArrayMesh:
	_st.index()
	return _st.commit()


func _put(p: Vector3, uv: Vector2, part: int, breeze: float) -> void:
	_st.set_uv(uv)
	_st.set_uv2(Vector2(float(part), breeze))
	_st.add_vertex(p)


func quad(
	part: int,
	dye: Color,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	uv0 := Vector2.ZERO,
	uv1 := Vector2.ONE,
	start := 0.0,
	end := 0.0
) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.length_squared() < 0.1:
		normal = (d - a).cross(c - a).normalized()
	_st.set_normal(normal)
	_st.set_color(dye.srgb_to_linear())
	_put(a, uv0, part, start)
	_put(b, Vector2(uv1.x, uv0.y), part, start)
	_put(c, uv1, part, end)
	_put(a, uv0, part, start)
	_put(c, uv1, part, end)
	_put(d, Vector2(uv0.x, uv1.y), part, end)


## Three bevel courses and eight cut corners, with uninterrupted UVs per face.
func block(mid: Vector3, size: Vector3, part: int, dye := Color.WHITE, bevel := .045) -> void:
	var h := size * .5
	var e := minf(bevel, minf(h.x, minf(h.y, h.z)) * .47)
	var last: Array[Vector3] = []
	for row in 4:
		var cut := e * .71 if row == 0 or row == 3 else 0.
		var y: float = [-h.y, -h.y + e, h.y - e, h.y][row]
		var x := h.x - cut
		var z := h.z - cut
		var rim: Array[Vector3] = [
			Vector3(x - e, y, z),
			Vector3(-x + e, y, z),
			Vector3(-x, y, z - e),
			Vector3(-x, y, -z + e),
			Vector3(-x + e, y, -z),
			Vector3(x - e, y, -z),
			Vector3(x, y, -z + e),
			Vector3(x, y, z - e)
		]
		for i in 8:
			rim[i] += mid
		for i in 8:
			var j := (i + 1) % 8
			if row:
				var u := clampf(rim[i].distance_to(rim[j]) * .67, .06, 1.)
				var v := clampf(size.y * .94, .24, 1.)
				var top := 1. - (y + h.y) / size.y
				var bot := 1. - (last[i].y - mid.y + h.y) / size.y
				quad(
					part,
					dye,
					rim[i],
					rim[j],
					last[j],
					last[i],
					Vector2(0, top * v),
					Vector2(u, bot * v)
				)
		if row == 3:
			quad(part, dye, rim[0], rim[1], rim[4], rim[5])
			quad(part, dye, rim[1], rim[2], rim[3], rim[4], Vector2.ZERO, Vector2(.065, 1))
			quad(part, dye, rim[7], rim[0], rim[5], rim[6], Vector2.ZERO, Vector2(.065, 1))
		last = rim


func rod(
	a: Vector3, b: Vector3, ra: float, rb: float, part: int, dye := Color.WHITE, steps := 7
) -> void:
	var axis := (b - a).normalized()
	var ortho := Vector3.RIGHT if absf(axis.x) < .8 else Vector3.UP
	var aim := axis.cross(ortho).normalized()
	for i in steps:
		var u := aim.rotated(axis, TAU * i / steps)
		var v := aim.rotated(axis, TAU * (i + 1) / steps)
		quad(
			part,
			dye,
			a + ra * u,
			a + ra * v,
			b + rb * v,
			b + rb * u,
			Vector2(float(i) / steps, 1.),
			Vector2(float(i + 1) / steps, 0.)
		)


func hoop(
	center: Vector3,
	u: Vector3,
	v: Vector3,
	radius: float,
	part: int,
	dye := Color.WHITE,
	steps := 12
) -> void:
	var last := center + u
	for i in range(1, steps + 1):
		var angle := TAU * i / steps
		var at := center + u * cos(angle) + v * sin(angle)
		rod(last, at, radius, radius, part, dye, 5)
		last = at


## Five elliptical sections for round rivets, finials and moss cushions.
func bead(center: Vector3, radii: Vector3, part: int, dye: Color, sides := 7) -> void:
	for row in 4:
		var a := PI * (-.49 + float(row) * .245)
		var b := a + PI * .245
		var r := Vector3.UP * sin(a)
		var s := Vector3.UP * sin(b)
		for j in sides:
			var u := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / sides)
			var v := Vector3.RIGHT.rotated(Vector3.UP, TAU * (j + 1) / sides)
			quad(
				part,
				dye,
				center + radii * (r + cos(a) * u),
				center + radii * (r + cos(a) * v),
				center + radii * (s + cos(b) * v),
				center + radii * (s + cos(b) * u),
				Vector2(float(j) / sides, row * .25),
				Vector2(float(j + 1) / sides, (row + 1) * .25)
			)


func leaf(base: Vector3, tip: Vector3, spread: Vector3, tint: Color, breeze := .2) -> void:
	var stem := tip - base
	var heel := base + stem * .18
	var toe := base + stem * .65
	var vein := base + stem * .39 + Vector3.UP * spread.length() * .38
	for side: int in [-1, 1]:
		var dx := spread * side
		var shade := tint if side == 1 else tint.darkened(.11)
		quad(
			TINT,
			shade,
			base,
			heel + dx,
			toe + dx * .79,
			vein,
			Vector2.ZERO,
			Vector2(.5, .8),
			0.,
			breeze * .55
		)
		quad(
			TINT,
			shade,
			vein,
			toe + dx * .79,
			tip,
			tip - stem * .04,
			Vector2(.5, .6),
			Vector2.ONE,
			breeze * .55,
			breeze
		)
