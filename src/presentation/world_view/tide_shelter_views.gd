extends Node3D
## Spectral breakwaters of the Tidecaller. The foam splits at the stone and leaves a gold
## pocket on the downstream side. A closing ring counts down to the reversal. The warm disc
## follows the same colour convention as High Tide, even on Low and with reduced motion.

const PAD := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float radius;
uniform float offset_m;
uniform float remaining;
uniform float inside;
uniform float reversal;
varying vec2 p;
void vertex() {
	p = VERTEX.xz;
}
void fragment() {
	vec2 d = p - vec2(offset_m, 0.0);
	float r = length(d) / radius;
	float t = clock;
	float n = texture(noise_tex, p * 0.42 - vec2(t * 0.17, 0.0)).r;
	float bend = smoothstep(-1.7, 0.8, p.x);
	float y = abs(p.y) - (0.32 + bend * 1.24);
	float stream = (1.0 - smoothstep(0.08, 0.62, abs(y))) * (1.0 - smoothstep(2.2, 3.8, abs(p.x)));
	float foam = smoothstep(0.40, 0.94, sin((p.x - t * 1.7) * 7.0 - y * 4.0 + n * 4.0));
	float arrow = abs(fract((p.x + abs(p.y) * 0.68 - t * 1.55) * 0.9) - 0.5);
	float arrows = (1.0 - smoothstep(0.04, 0.09, arrow)) * (1.0 - smoothstep(0.28, 0.55, abs(p.y)));
	arrows *= smoothstep(-3.9, -3.1, p.x) * (1.0 - smoothstep(-1.2, -0.5, p.x));
	vec3 aqua = mix(vec3(0.015, 0.26, 0.54), vec3(0.18, 0.84, 1.0), foam);
	float rim = 1.0 - smoothstep(0.015, 0.048, abs(r - 1.0));
	float soft = 1.0 - smoothstep(0.96, 1.04, r);
	float charge = 1.0 - smoothstep(0.018, 0.048, abs(r - (0.68 + remaining * 0.22)));
	float turns = atan(d.y, d.x) / 6.2831853 + 0.5;
	float timer = charge * step(turns, 1.0 - remaining) * step(0.001, remaining);
	float flare = 1.0 - smoothstep(0.0, 0.25, abs(r - 1.0));
	vec3 gold = mix(vec3(1.0, 0.60, 0.12), vec3(0.35, 1.0, 0.81), inside);
	vec3 fill = gold * (0.42 + 0.14 * n + 0.22 * inside);
	float outline = max(rim, timer);
	vec3 water = aqua + vec3(0.58, 0.95, 1.25) * arrows;
	ALBEDO = mix(water, fill + gold * (outline * 1.5 + flare * 0.4), max(soft, flare));
	float danger = reversal * (1.0 - remaining) * step(0.001, remaining);
	ALPHA = max(stream * (0.28 + foam * 0.44) + arrows * 0.92,
		max(outline, soft * (0.26 + danger * 0.18 + inside * 0.16) + flare * 0.3));
}
"""

var _posts: Array[Node3D] = []
var _pads: Array[MeshInstance3D] = []
var _gems: Array[MeshInstance3D] = []
var _water: Array[ShaderMaterial] = []
var _age := PackedFloat32Array()
var _stone := StandardMaterial3D.new()
var _metal := StandardMaterial3D.new()
var _glass := StandardMaterial3D.new()
var _plane := PlaneMesh.new()
var _parts := {}
var _time := 0.0
var _outward := false
var _live := 0


func _init() -> void:
	name = "TideShelters"
	_stone.albedo_color = Color("#18314A")
	_stone.roughness = 0.6
	_metal.albedo_color = Color("#CB924A")
	_metal.metallic = 0.65
	_metal.roughness = 0.31
	_glass.albedo_color = Color("#92F5ED")
	_glass.emission_enabled = true
	_glass.emission = Color("#39DED7")
	_glass.emission_energy_multiplier = 1.2
	_plane.size = Vector2(10.8, 5.0)
	for slot in 4:
		_make_post()
	_posts[0].set_meta(ShaderWarmup.WARM_META, true)
	_pads[0].set_meta(ShaderWarmup.WARM_META, true)


func _piece(
	post: Node3D, y: float, base: float, top: float, h: float, mat: Material, sides := 8
) -> MeshInstance3D:
	var key := Vector4(base, top, h, sides)
	if not _parts.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = base
		mesh.top_radius = top
		mesh.height = h
		mesh.radial_segments = sides
		mesh.rings = 1
		_parts[key] = mesh
	var piece := MeshInstance3D.new()
	piece.mesh = _parts[key]
	piece.material_override = mat
	piece.position.y = y
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.add_child(piece)
	return piece


func _make_post() -> void:
	var post := Node3D.new()
	post.visible = false
	post.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(post)
	_posts.append(post)
	_age.append(0.0)
	_piece(post, 0.11, 0.59, 0.51, 0.22, _stone)
	_piece(post, 0.24, 0.49, 0.44, 0.07, _metal)
	_piece(post, 0.33, 0.43, 0.40, 0.11, _glass)
	_piece(post, 0.89, 0.42, 0.30, 1.04, _stone)
	_piece(post, 1.43, 0.34, 0.38, 0.08, _metal)
	_piece(post, 1.53, 0.36, 0.39, 0.12, _glass)
	_piece(post, 1.64, 0.46, 0.51, 0.1, _stone)
	_piece(post, 1.73, 0.49, 0.29, 0.09, _metal)
	for k in 4:
		var a := TAU * k / 4.0
		var trim := _piece(post, 0.89, 0.075, 0.045, 1.09, _metal, 4)
		trim.position += Vector3(cos(a), 0.0, sin(a)) * 0.36
	var gem := _piece(post, 2.05, 0.23, 0.0, 0.36, _glass, 4)
	_piece(gem, -0.29, 0.0, 0.23, 0.22, _glass, 4)
	_gems.append(gem)
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(PAD)
	mat.set_shader_parameter("noise_tex", ProjectileMeshes.noise())
	mat.render_priority = 2
	var pad := MeshInstance3D.new()
	pad.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.mesh = _plane
	pad.material_override = mat
	pad.visible = false
	add_child(pad)
	_pads.append(pad)
	_water.append(mat)


func sync(tide: Dictionary) -> void:
	var slots: Array = tide.get("shelters", [])
	var outward := bool(tide.get("outward", false))
	var left := float(tide.get("warning", 0)) / maxf(1.0, tide.get("span", 1))
	for k in _posts.size():
		var post := _posts[k]
		var pad := _pads[k]
		if k >= slots.size():
			post.visible = false
			pad.visible = false
			continue
		var slot: Dictionary = slots[k]
		var at := SimPlane.to_3d(slot["post"])
		var downstream := SimPlane.to_3d(slot["centre"]) - at
		if not post.visible or not post.position.is_equal_approx(at):
			_age[k] = 0.0
		post.position = at
		post.visible = true
		pad.visible = true
		pad.position = at + Vector3.UP * 0.095
		pad.rotation.y = atan2(-downstream.z, downstream.x)
		var mat := _water[k]
		mat.set_shader_parameter("radius", slot["radius"])
		mat.set_shader_parameter("offset_m", downstream.length())
		mat.set_shader_parameter("remaining", left)
		mat.set_shader_parameter("inside", 1.0 if slot["inside"] else 0.0)
		mat.set_shader_parameter("reversal", 1.0 if outward else 0.0)
	_outward = outward
	_live = slots.size()


func advance(delta: float) -> void:
	if _live == 0:
		return
	var still := ViewPrefs.reduced_motion
	_time += 0.0 if still else delta
	for k in _live:
		_age[k] = 1.0 if still else minf(1.0, _age[k] + delta * 5.0)
		_posts[k].scale.y = lerpf(0.02, 1.0, smoothstep(0.0, 1.0, _age[k]))
		_gems[k].rotation.y = _time * 1.5
		_gems[k].position.y = 2.15 + 0.055 * sin(_time * 3.0 + k)
		_water[k].set_shader_parameter("clock", _time)
	_glass.emission = Color("#FFD480") if _outward else Color("#39DED7")
