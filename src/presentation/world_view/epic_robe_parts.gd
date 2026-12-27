class_name EpicRobeParts
extends RefCounted
## The epic robes' made-in-code parts for EpicRobeView: the crown, gem and halo-bead meshes (flat-shaded,
## the hood's frame), and the layered materials (a fresnel sheen shell, foil trim, the halo's ring glow,
## the trail's camera-facing sprites) with their shaders and textures, each made once. Presentation only (EI-07).

const SHEEN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.5;
uniform float power = 3.0;
uniform float push = 0.001;
void vertex() {
	VERTEX += NORMAL * push;
}
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	ALBEDO = tint.rgb;
	ALPHA = f * strength;
}
"""

const GLOW_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float energy = 1.5;
uniform float pulse = 1.0;
void vertex() {
	vec3 ink = COLOR.rgb;
	COLOR.rgb = mix(ink/12.92,pow((ink+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),ink));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.59;
	METALLIC = 0.28;
	SPECULAR = 0.22;
	EMISSION = COLOR.rgb * energy * pulse;
}
"""

const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float ring = 0.3;
uniform float width = 0.07;
uniform float strength = 1.0;
void fragment() {
	float r = length(UV - vec2(0.5));
	float d = (r - ring) / width;
	float glow = exp(-d * d);
	float core = exp(-d * d * 16.0);
	float inner = exp(-r * r * 30.0) * 0.18;
	// Transparent SubViewports need coverage for the menu composite.
	ALBEDO = tint.rgb;
	ALPHA = (glow * 0.55 + core * 0.9 + inner) * strength * (1.0 - smoothstep(0.4, 0.5, r));
}
"""

const SPRITE_SHADER := """
shader_type spatial;
render_mode unshaded, BLEND, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, hint_default_white;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 world = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = COLOR.rgb * t.rgb;
	ALPHA = COLOR.a * t.a;
}
"""

## A stepped coronet following the square Keeper cowl. Each row has a lip,
## a recessed seat and a bevel, with depth and a closed inner face. The old
## oval band vanished inside the corners of this hood at gameplay pitch.
const Cut := preload("heroes/cut.gd")
const BAND := [
	Vector3(0.271, 0.114, 0),
	Vector3(0.268, 0.127, 0.136),
	Vector3(0.128, 0.159, 0.197),
	Vector3(-0.035, 0.160, 0.201),
	Vector3(-0.149, 0.153, 0.188),
	Vector3(-0.212, 0.143, 0.131),
	Vector3(-0.219, 0.144, 0)
]

static var _shaders := {}
static var _textures := {}


static func crown_mesh(fallen: bool) -> ArrayMesh:
	var cut := Cut.new()
	var dark := Color("#281E3A") if fallen else Color("#79412E")
	var metal := Color("#544769") if fallen else Color("#D58A35")
	var light := Color("#9677AB") if fallen else Color("#F7C56A")
	var bright := Color("#CAA5E8") if fallen else Color("#FFEBB8")
	var seat := Cut.mirror(BAND)
	var last := seat
	var middle := Vector3.UP * 0.177
	for step: Array in [
		[1.018, 0.009, dark],
		[1.012, 0.018, light],
		[1.032, 0.059, metal],
		[1.052, 0.067, light],
		[1.046, 0.079, bright],
		[0.945, 0.079, metal],
		[0.877, 0.000, dark],
		[1.000, 0.000, dark],
	]:
		var row := []
		for p: Vector3 in seat:
			row.append(Vector3(p.x * step[0], p.y + step[1], p.z * step[0]))
		for i in row.size():
			var j := (i + 1) % row.size()
			var inside := middle
			if step[0] == 0.877:
				inside = (row[i] + row[j]) - middle
			elif step[0] == 1.0:
				inside = (seat[i] + seat[j]) * 0.5 + Vector3.UP
			elif step[0] == 0.945:
				inside = (row[i] + row[j]) * 0.5 + Vector3.DOWN
			cut.quad(last[i], last[j], row[j], row[i], inside, step[2])
		last = row
	# Point silhouette on both sides. The Fallen sweeps back like broken
	# battlements. The shorter gold fins leave a gap below the floating ring.
	for s: float in [-1, 1]:
		var mirror := Vector3(1, 1, s)
		_fin(
			cut,
			Vector3(0.261, 0.169, 0.136) * mirror,
			Vector3(0.76, 0, 0.65) * mirror,
			0.049,
			(Vector3(0.265, 0.303, 0.213) if fallen else Vector3(0.263, 0.331, 0.200)) * mirror,
			dark,
			metal,
			light
		)
		_fin(
			cut,
			Vector3(0.066, 0.212, 0.204) * mirror,
			Vector3(0, 0, s),
			0.070 if fallen else 0.055,
			(Vector3(-0.019, 0.409, 0.295) if fallen else Vector3(0.041, 0.321, 0.286)) * mirror,
			dark,
			metal,
			light
		)
		_fin(
			cut,
			Vector3(-0.144, 0.21, 0.185) * mirror,
			Vector3(-0.49, 0, 0.87) * mirror,
			0.046,
			(Vector3(-0.233, 0.333, 0.229) if fallen else Vector3(-0.211, 0.336, 0.225)) * mirror,
			dark,
			metal,
			light
		)
	_fin(
		cut,
		Vector3(-0.219, 0.207, 0),
		Vector3.LEFT,
		0.069,
		Vector3(-0.279, 0.316 if fallen else 0.304, 0),
		dark,
		metal,
		light
	)
	_fin(
		cut,
		Vector3(0.281, 0.165, 0),
		Vector3.RIGHT,
		0.081,
		Vector3(0.307, 0.366 if fallen else 0.322, 0),
		dark,
		metal,
		bright
	)
	cut.badge(Vector3(0.302, 0.184, 0), 0.065, 0.092, light, 0.014)
	cut.badge(Vector3(0.315, 0.184, 0), 0.052, 0.074, dark, 0.011)
	return cut.mesh()


## Two raked faces, split at a proud ridge. The undercut on one side of
## the ridge holds a dark value even with the bright carry lamp in front.
static func _fin(
	cut: Cut,
	root: Vector3,
	normal: Vector3,
	width: float,
	point: Vector3,
	dark: Color,
	metal: Color,
	light: Color
) -> void:
	var across := normal.cross(Vector3.UP).normalized() * width
	var inside := root.lerp(point, 0.26)
	var l := root - across
	var r := root + across
	var ridge := root.lerp(point, 0.28) + normal * 0.029
	var seat := root + normal * 0.014 + Vector3.DOWN * 0.012
	var back := root - normal * 0.025
	cut.tri(l, ridge, point, inside, light)
	cut.tri(r, ridge, point, inside, metal)
	cut.tri(l, seat, ridge, inside, metal)
	cut.tri(r, seat, ridge, inside, dark)
	cut.tri(l, back, point, inside, dark)
	cut.tri(r, back, point, inside, metal)
	cut.quad(l, back, r, seat, point, dark)


## The central stone is proud of the bezel. The mirrored stones are sunk
## directly into the flat sides instead of hovering over a circular band.
static func gem_mesh(fallen: bool) -> ArrayMesh:
	var cut := Cut.new()
	var low := Color("#9C2589") if fallen else Color("#E79637")
	var high := Color("#FF88D3") if fallen else Color("#FFFBE1")
	for i in 4:
		var outer := i == 0 or i == 2
		var point := (
			[
				Vector3(0.323, 0.184, 0),
				Vector3(0.032, 0.199, 0.214),
				Vector3(-0.233, 0.185, 0),
				Vector3(0.032, 0.199, -0.214)
			][i]
			as Vector3
		)
		var axis := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD][i] as Vector3
		var tangent := axis.cross(Vector3.UP)
		var k := 1.0 if i == 0 else (0.50 if outer else 0.43)
		var w := tangent * (0.033 * k)
		var h := Vector3.UP * (0.052 * k)
		var tip := point + axis * (0.023 * k)
		var base := point - axis * (0.017 * k)
		var loop := [point + w, point + h, point - w, point - h]
		for j in 4:
			cut.tri(loop[j], loop[(j + 1) % 4], tip, point, high if j in [0, 1] else low)
			cut.tri(loop[j], loop[(j + 1) % 4], base, point, low)
	return cut.mesh()


## Flat sun-disc, with a bright inset on the upper surface. Sixteen
## planes meet the facets on the diadem, even at the wardrobe distance.
static func halo_mesh(inner: float, outer: float, height: float) -> ArrayMesh:
	var cut := Cut.new()
	var n := 16
	for i in n:
		var u := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / n)
		var v := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i + 1) / n)
		var up := Vector3.UP * height
		cut.quad(u * outer, v * outer, v * outer + up, u * outer + up, Vector3.ZERO, Color.WHITE)
		cut.quad(u * inner, v * inner, v * inner + up, u * inner + up, u + v, Color.WHITE)
		cut.quad(
			u * inner + up,
			v * inner + up,
			v * outer + up,
			u * outer + up,
			Vector3.DOWN,
			Color.WHITE
		)
		cut.quad(u * inner, v * inner, v * outer, u * outer, Vector3.UP, Color.WHITE)
	return cut.mesh()


## A split-wing Keeper lens. All three prisms share the original visor's
## heat, firing and slump material. The gaps stay black at gameplay pitch.
static func divine_lens() -> ArrayMesh:
	var cut := Cut.new()
	for s: float in [-1, 1]:
		var shape := [
			Vector2(0.038 * s, 0.020),
			Vector2(0.112 * s, 0.032),
			Vector2(0.091 * s, -0.009),
			Vector2(0.042 * s, -0.021)
		]
		cut.shell(
			[Cut.plate(shape, Vector3.LEFT * 0.005), Cut.plate(shape, Vector3.RIGHT * 0.007)],
			[Color.WHITE]
		)
	cut.badge(Vector3.ZERO, 0.024, 0.048, Color.WHITE, 0.011)
	return cut.mesh()


## `count` small diamonds round a ring of `r` (the halo's beads), each `s` across.
static func bead_mesh(count: int, r: float, s: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in count:
		var a := TAU * i / count
		var c := Vector3(cos(a) * r, 0.022, sin(a) * r)
		var tangent := Vector3(-sin(a), 0, cos(a)) * s
		var radial := Vector3(cos(a), 0, sin(a)) * s * 0.5
		var up := Vector3.UP * s * 0.6
		var ring := [c + tangent, c + radial, c - tangent, c - radial]
		for k in 4:
			AvatarBase._tri(verts, normals, ring[k], ring[(k + 1) % 4], c + up, c)
			AvatarBase._tri(verts, normals, ring[k], ring[(k + 1) % 4], c - up, c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# --- materials ------------------------------------------------------------------------------------------------------


static func material(key: StringName, code: String) -> ShaderMaterial:
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = code
		_shaders[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[key]
	return m


## A fresnel sheen shell over `mesh`, pushed one millimetre along its normals.
static func shell(n: String, mesh: Mesh, c: Color, strength: float, power: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	var m := material(&"sheen", SHEEN_SHADER)
	m.set_shader_parameter(&"tint", c)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"power", power)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A soft additive glow (a camera-facing quad `size_m` across) in `c`.
static func glow_quad(n: String, c: Color, size_m: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var q := QuadMesh.new()
	q.size = Vector2(size_m, size_m)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false
	m.albedo_color = Color(c, 0.9)
	m.albedo_texture = texture(&"soft")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The trail's and the motes' sprite: fallen smoke (blended, a ragged soft blob), else light (additive, a soft dot).
## Its own camera-facing shader: each MultiMesh instance turned to the camera about its own centre, at its own scale.
static func sprite_material(smoke: bool) -> ShaderMaterial:
	var m := material(
		&"smoke" if smoke else &"spark",
		SPRITE_SHADER.replace("BLEND", "blend_mix" if smoke else "blend_add")
	)
	m.set_shader_parameter(&"tex", texture(&"smoke" if smoke else &"soft"))
	return m


## The sprites' textures, made once: "soft" a radial falloff, "smoke" a ragged blob (fixed-seed noise).
static func texture(key: StringName) -> Texture2D:
	if _textures.has(key):
		return _textures[key]
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.08
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			if key == &"smoke":
				a *= clampf(0.55 + 0.9 * noise.get_noise_2d(x, y), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex
