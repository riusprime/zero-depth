extends RefCounted
## A short eruption, anchored to the basalt cone and advanced by its reader
## tick. One reusable, unlit surface. UV is distance along a strip and face
## brightness. UV2 selects the material and a fixed angular seed.
const DURATION_TICKS := 35
const GLOW_TICKS := 23
const PROGRAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
instance uniform float age = 0.0;
instance uniform float fuse = 0.0;
instance uniform float motion = 1.0;
instance uniform float amount = 1.0;
varying vec4 molten;
void vertex() {
	float u = UV.x;
	float seed = UV2.y;
	float kind = UV2.x;
	float s = dot(vec2(seed, seed*seed), vec2(39.1, 21.3));
	float p = fract(s);
	float q = fract(16.2*s);
	vec3 soot = vec3(0.044,0.013,0.018);
	vec3 crust = vec3(0.29,0.048,0.013);
	vec3 lava = vec3(2.1,0.205,0.017);
	vec3 gold = vec3(3.21,1.04,0.115);
	vec3 colour;
	float opacity;
	if (fuse > 0.0) {
		// The perimeter stays at the simulated radius. Uneven seams race
		// into the throat as the priest's raised staff reaches its apex.
		float light = smoothstep(0.0,0.12,fuse);
		float lock = smoothstep(0.7,1.0,fuse);
		colour = crust;
		opacity = 0.0;
		if (kind > 0.5 && kind < 1.5) {
			float r = u > 0.8 ? 1.0 : (u > 0.2 ? 0.966-0.037*q : 0.87-0.14*p-0.21*fuse);
			VERTEX.xz = normalize(VERTEX.xz)*r;
			float lip = 1.0-abs(2.0*u-1.0);
			colour = mix(crust,mix(lava,gold,0.22+lock*0.68),lip)*UV.y;
			opacity = light * (0.50+fuse*0.48) * (0.90*lip + 0.06);
		} else if (kind > 3.5) {
			float t = smoothstep(0.02+p*0.43,0.75+0.24*q,fuse);
			VERTEX.xz = normalize(VERTEX.xz)*mix(0.925,length(VERTEX.xz),t);
			colour = mix(crust,mix(lava,gold,t*(0.68+0.21*u)),UV.y);
			opacity = t*(0.65+lock*0.33);
		}
	} else if (kind > 3.5) {
		colour = crust;
		opacity = 0.0;
	} else if (kind < 0.5) {
		// Broken sheets lift together, then draw back into separate points.
		float t = clamp((age - q*0.077)/(0.52+0.27*p),0.0,1.0);
		float lift = pow(max(0.0,sin(3.141593*pow(t,0.73))),0.76);
		float ribbon = mix(0.3,1.0,1.0-smoothstep(0.40,0.98,t));
		VERTEX.xz *= (0.32 + 0.68 * lift) * (0.62+0.38*ribbon);
		VERTEX.y = 0.035 + VERTEX.y * lift * motion;
		colour = mix(gold,lava,smoothstep(0.06,0.66,u));
		colour = mix(colour,crust,smoothstep(0.45,1.04,u));
		colour *= UV.y*(0.78+0.28*q);
		opacity = (1.0-smoothstep(0.50,0.97,t))*smoothstep(0.0,0.055,t)*(1.0-0.42*u);
	} else if (kind < 1.5) {
		// Warm, uneven floor seam with a short illuminated leading edge.
		float t = clamp(age*1.83,0.0,1.0);
		VERTEX.xz *= 0.42+0.57*(1.0-pow(1.0-t,3.0));
		colour = mix(crust,lava,1.0-abs(2.0*u-1.0))*UV.y;
		opacity = (1.0-smoothstep(0.15,1.0,t))*0.74*(1.0-abs(2.0*u-1.0));
	} else {
		// The dark chips and thinner cinders travel separate ballistic arcs.
		float t = clamp((age-q*0.122)/(0.52+0.35*p),0.0,1.0);
		float phi = 6.283185*seed;
		float spin = t*motion*(4.0+4.0*p);
		VERTEX.xy = mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin))) * VERTEX.xy;
		float throw_r = (0.12 + t*(0.39+0.47*q))*motion;
		VERTEX.xz += vec2(cos(phi),sin(phi))*throw_r;
		VERTEX.y += (4.0*t*(1.0-t)*(0.48+0.94*p))*motion-0.13*t;
		colour = mix(soot,mix(lava,crust,t),UV.y);
		if (kind > 2.5) {
			colour = mix(gold,lava,0.57*t+0.28*u);
		}
		opacity = smoothstep(0.0,0.04,t)*(1.0-smoothstep(0.72,1.0,t));
		if (q > amount) { opacity = 0.0; }
	}
	molten = vec4(colour,opacity);
}
void fragment() {
	ALBEDO = molten.rgb;
	ALPHA = molten.a;
}
"""

var _surface := SurfaceTool.new()


static func visibility_tick(since: int) -> bool:
	return since >= 0 and since < DURATION_TICKS


static func glow(since: int) -> float:
	if since < 0 or since >= GLOW_TICKS:
		return 0.0
	var left := 1.0 - float(since) / GLOW_TICKS
	return left * left


static func pose(node: MeshInstance3D, since: int, radius: float, fuse: float) -> void:
	node.visible = fuse > 0.0 or visibility_tick(since)
	if not node.visible:
		return
	# Keep the floor at a constant height for all encounter radii.
	node.scale = Vector3(radius, 1.0, radius)
	var calm := ViewPrefs.reduced_motion
	var density := 0.30 if ViewPrefs.effects_density == "low" else 0.58
	if ViewPrefs.effects_density == "high":
		density = 1.0
	node.set_instance_shader_parameter(&"age", float(since) / DURATION_TICKS)
	node.set_instance_shader_parameter(&"fuse", fuse)
	node.set_instance_shader_parameter(&"motion", 0.48 if calm else 1.0)
	node.set_instance_shader_parameter(&"amount", minf(density, 0.22) if calm else density)


func build() -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		_jet(i)
	for i in 22:
		_seam(i)
	for i in 24:
		_chip(i)
	for i in 12:
		_fissure(i)
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(PROGRAM)
	mat.render_priority = 1
	_surface.set_material(mat)
	var mesh := _surface.commit()
	mesh.custom_aabb = AABB(Vector3(-1.1, -0.23, -1.1), Vector3(2.2, 2.1, 2.2))
	return mesh


func _point(pos: Vector3, u: float, light: float) -> void:
	_surface.set_uv(Vector2(u, light))
	_surface.add_vertex(pos)


func _tri(a: Vector3, b: Vector3, c: Vector3, light: float) -> void:
	_point(a, 0.0, light)
	_point(b, 0.0, light)
	_point(c, 1.0, light)


func _jet(i: int) -> void:
	var phase := i / 9.0
	_surface.set_uv2(Vector2(0, phase + 0.021))
	var out := Vector3(cos(phase * TAU), 0, sin(phase * TAU))
	var wing := out.cross(Vector3.UP)
	var h := 0.66 + 0.18 * cos(4.93 * i)
	var lean := 0.37 + 0.13 * sin(7.71 * i)
	if i % 3 == 0:
		h *= 1.81
		lean *= 0.39
	var foot := out * 0.13
	var left := foot - wing * 0.10
	var right := foot + wing * 0.11
	var ridge := out * (0.18 + 0.24 * lean) + Vector3.UP * h * 0.43
	var tip := out * lean + wing * (0.09 * cos(3.51 * i)) + Vector3.UP * h
	_point(left, 0.0, 0.95)
	_point(right, 0.0, 0.74)
	_point(ridge, 0.43, 0.91)
	_point(left, 0.0, 1.0)
	_point(ridge, 0.43, 1.12)
	_point(tip, 1.0, 0.80)
	_point(ridge, 0.43, 0.64)
	_point(right, 0.0, 0.58)
	_point(tip, 1.0, 0.33)


func _seam(i: int) -> void:
	_surface.set_uv2(Vector2(1, i / 22.0))
	var a := i * TAU / 22.0
	var b := a + (0.74 + 0.18 * sin(i * 8.46)) * TAU / 22.0
	var ra := Vector3(cos(a), 0, sin(a))
	var rb := Vector3(cos(b), 0, sin(b))
	var floor_y := Vector3.DOWN * 0.116
	var shoulder := 0.91 + 0.035 * cos(7.2 * i)
	for pair: Vector4 in [Vector4(0.59, shoulder, 0.0, 0.5), Vector4(shoulder, 1.0, 0.5, 1.0)]:
		for corner: int in [0, 1, 2, 2, 1, 3]:
			var pos := ra if corner % 2 == 0 else rb
			_point(
				floor_y + pos * (pair.x if corner < 2 else pair.y),
				pair.z if corner < 2 else pair.w,
				0.79 + 0.21 * sin(i * 3.52)
			)


func _fissure(i: int) -> void:
	var phase := i / 12.0 + 0.018 * cos(i * 7.7)
	var radial := Vector3(cos(phase * TAU), 0, sin(phase * TAU))
	var width := radial.cross(Vector3.UP)
	var floor_y := Vector3.DOWN * 0.111
	var a := floor_y + radial * 0.94
	var b := floor_y + radial * 0.725 + width * (0.078 * cos(i * 1.39))
	var c := floor_y + radial * (0.52 + 0.10 * sin(i * 2.35))
	_surface.set_uv2(Vector2(4, phase))
	_tri(a, b + width * 0.025, b - width * 0.009, 0.83)
	_tri(b + width * 0.025, b - width * 0.009, c, 0.56)


func _chip(i: int) -> void:
	var seed := fposmod(0.618034 * i + 0.43, 1.0)
	var r := 0.035 + 0.018 * sin(3.64 * i)
	if i % 2 == 0:
		_surface.set_uv2(Vector2(2, seed))
		var a := Vector3(-1, -1, 0) * r
		var b := Vector3(0.6, -0.5, -1) * r
		var c := Vector3(0.5, 0.1, 0.7) * r
		var d := Vector3(-0.2, 1.9, 0.1) * r
		_tri(a, b, c, 0.95)
		_tri(a, b, d, 0.15)
		_tri(a, d, c, 0.05)
		_tri(d, c, b, 0.52)
	else:
		_surface.set_uv2(Vector2(3, seed))
		_tri(Vector3.LEFT * 0.018, Vector3.RIGHT * 0.017, Vector3.UP * r * 3.0, 1.0)
		_tri(Vector3.FORWARD * 0.018, Vector3.BACK * 0.017, Vector3.UP * r * 3.0, 1.0)
