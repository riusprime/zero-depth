class_name WardenLooks
extends RefCounted
## What the Twin Wardens' views share: their colours, the shaders of the floor (a danger circle, a lane strip), the
## Mirror Ward's curved wall of glass slabs (its mesh and material), and the pack forcefield's material that the held
## domes wear (PD-13: the pack's own effect, recoloured per body on a copy, never the vendor files). Looks only (EI-07).

const AMBER := Color("#FFB347")
const VIOLET := Color("#B98CFF")
## The burst's circle: a hot red-orange, far from the hero's cyan, so the end of the lane reads as "do not stand".
const DANGER := Color("#FF4A24")
const SHADOW := Color("#1E0A33")
## The sim's angles are 1/4096 turns.
const TURN := 4096.0
## The pack's forcefield scenes whose material the domes take a copy of, by look (each held dome wears its own copy,
## so two domes never share colours, whichever scene they come from).
## The domes' rim light (the scenes ship 0 to 0.2): a clear edge that shows on every floor.
const FIELD_FRESNEL := 0.35
const FIELD_SCENES := {
	&"amber": "res://assets/BinbunVFX/fire_effects/effects/Fire/fire_forcefield_01.tscn",
	&"violet": "res://assets/BinbunVFX/fire_effects/effects/Fire/fire_forcefield_04.tscn",
	&"full": "res://assets/BinbunVFX/fire_effects/effects/Fire/fire_forcefield_04.tscn",
}

## The hanging Shadow Swords have one shared, faceted silhouette. The
## narrow glowing fuller is part of the blade, with no additive shell.
const SWORD := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform vec4 steel : source_color;
uniform vec4 rim_light : source_color;
uniform float strength;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	float y = local.y;
	float x = abs(local.x);
	float blade = smoothstep(-0.355,-0.295,y);
	float guard = smoothstep(-0.485,-0.432,y)*(1.0-smoothstep(-0.352,-0.237,y));
	float pommel = 1.0-smoothstep(-0.771,-0.676,y);
	float taper = 1.0-smoothstep(0.073,0.93,y);
	float fuller = 1.0-smoothstep(0.009,0.034,x);
	float bevel = smoothstep(0.058*taper,0.129*taper+0.001,x);
	float jewel = (1.0-smoothstep(0.035,0.082,x+abs(y+0.388)*0.75))*guard;
	vec3 face = mix(steel.rgb*0.39,steel.rgb*1.52,blade);
	face = mix(face,vec3(0.44,0.21,0.073),max(guard,pommel));
	ALBEDO = mix(face,rim_light.rgb*1.20,bevel*blade);
	METALLIC = 0.21;
	ROUGHNESS = 0.56-0.17*blade;
	EMISSION = rim_light.rgb*strength*(0.075+blade*(0.23+0.67*fuller+0.78*bevel)+1.4*jewel+0.40*pommel);
}
"""

## A floor circle of radius 1 (the node's scale is the radius in metres): a bright edge ring, a broken fill, an
## inner fill that grows with `fill` (an armed burst counting down), dull while `locked` is 0 and flashing once it is 1.
const DISC_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.29, 0.14, 1.0);
uniform float alpha = 1.0;
uniform float locked = 0.0;
uniform float flash = 0.0;
uniform float fill = 0.0;
uniform float share = 1.0;
uniform float clock = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec2 tile;
void vertex() { tile = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz; }

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float turn = fract(atan(q.x, -q.y) / 6.2831853 + 1.0);
	float grain = texture(noise_tex,tile*0.49).r;
	float aa = clamp(fwidth(r),0.008,0.038);
	float edge = (1.0-smoothstep(0.013,0.041+aa,abs(r-0.953))) * step(turn,share);
	float kerf = (1.0-smoothstep(0.024,0.076+aa,abs(r-0.881-0.029*grain))) * step(turn,share);
	float ticks = abs(fract(turn*12.0+0.5)-0.5);
	float inner = (1.0-smoothstep(0.016,0.035+aa,abs(r-0.795))) * smoothstep(0.15,0.25,ticks) * 0.39;
	float hatch = (1.0-smoothstep(0.017,0.075,abs(grain-0.52))) * 0.21;
	float grow = step(r, fill) * (0.25+0.31*grain);
	float pulse = 0.75 + 0.25 * sin(clock * (6.0 + 8.0 * locked));
	float lit = edge * (0.55 + 0.45 * locked) * pulse + inner + flash * 0.6;
	vec3 base = mix(tint.rgb*(0.39+0.81*grain),vec3(0.034,0.013,0.012),kerf*0.82);
	ALBEDO = mix(base,vec3(1.0,0.95,0.85),clamp(flash + 0.43*edge*locked,0.0,1.0))*(1.0+lit);
	float body = (hatch * (0.4 + 0.6 * locked) + grow + 0.06) * step(r, 0.96);
	ALPHA = clamp(alpha * (lit + body + kerf * 0.62), 0.0, 0.95) * step(r, 1.0);
}
"""
## A lane on the floor (a unit plane along +X, scaled to the lane): a glowing core, chevrons running out along it.
const STRIP_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float alpha = 0.0;
uniform float glow = 1.0;
uniform float length_m = 10.0;
uniform float clock = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec2 tile;
void vertex() { tile = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz; }

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float grain = texture(noise_tex,tile*0.57).r;
	float body = 1.0 - smoothstep(0.26+grain*0.34, 1.0, across);
	float core = 1.0 - smoothstep(0.02, 0.17+grain*0.09, across);
	float ray = UV.x * length_m;
	float cut = abs(fract(ray*0.51-clock*1.72+across*0.26)-0.5);
	float chev = (1.0-smoothstep(0.026,0.091,cut))*(0.32+0.83*grain);
	float trailing = 1.0-smoothstep(0.015,0.098,abs(across-0.39-0.15*grain));
	float fade = smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.94, 1.0, UV.x));
	ALBEDO = tint.rgb * (0.81 + glow*(1.21*core+chev+0.51*trailing));
	ALPHA = clamp(alpha*fade*(body*(0.13+0.24*grain)+core*0.44*glow+chev*body*0.4+trailing*0.23),0.0,1.0);
}
"""

## The glass is cut into low, inward-facing facets within the old corners.
## UV is width and height on one pane, UV2 its cut type and arc position.
const GLASS := """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, specular_schlick_ggx;
uniform vec4 glass : source_color;
uniform vec4 violet : source_color;
uniform vec4 amber : source_color;
uniform float alpha = 0.88;
uniform float clock = 0.0;
uniform vec3 keeper;

void fragment() {
	float x = UV.x-0.5;
	float y = UV.y;
	float bearing = UV2.y+x*0.277;
	float facet = UV2.x;
	float ledge = step(0.5,facet);
	float side = step(1.5,facet);
	float cap = step(2.5,facet);
	float small = clamp(fwidth(y)*0.55,0.006,0.036);
	float bevel = 1.0-smoothstep(0.015,0.113,0.5-abs(x));
	float foot = 1.0-smoothstep(0.02,0.15,y);
	float fresnel = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.6);

	// One reflected band crossing the wall, with a second, dimmer cut
	// behind the glass. The pane angles and the room supply the other light.
	float slant = y-bearing*0.34+0.027*sin(clock*1.7+bearing);
	float sky = smoothstep(0.24,0.27,slant)*(1.0-smoothstep(0.31,0.52,slant));
	float echo = 1.0-smoothstep(0.001,small+0.009,abs(slant-0.54));
	float gleam = (0.50*sky+0.30*echo) * (1.0-side);
	float tint = 0.5+0.5*sin(UV2.y*13.0+1.6);
	vec3 body = mix(vec3(0.021,0.011,0.072),glass.rgb,0.20+0.22*y+0.15*tint);
	body *= 1.0-0.52*foot-0.22*side;
	body += violet.rgb*(0.15*gleam+0.13*ledge+0.10*bevel+0.23*fresnel);

	// The horizontal incision spans adjoining panes. The central lozenge
	// and short bronze tips echo the metalwork on the hanging blades.
	float z = y-(0.48+0.085*abs(bearing));
	float groove = (1.0-smoothstep(0.02,0.034+small,abs(z)))*(1.0-side);
	float vein = (1.0-smoothstep(0.004,0.011+small,abs(z)))*(1.0-side);
	float seal = abs(bearing)*0.70 + abs(y-0.48)*1.24;
	float gold_seal = 1.0-smoothstep(0.009,0.021+small,abs(seal-0.081));
	float shadow = 1.0-smoothstep(0.074,0.13,seal);
	float lip = 1.0-smoothstep(0.005,0.022+small,abs(y-0.926));
	float edge = max(foot*0.39,lip) * (1.0-side);
	float gold = max(gold_seal,max(edge*0.88,cap*0.57));
	float violet_cut = max(vein*(1.0-shadow),1.0-smoothstep(0.002,0.035,seal));
	vec3 surface = mix(body,vec3(0.009,0.006,0.023),max(groove,shadow)*0.89);
	surface = mix(surface,violet.rgb,violet_cut*0.71);
	ALBEDO = mix(surface,amber.rgb*0.84,gold);
	ROUGHNESS = 0.39+0.19*foot-0.11*ledge;
	METALLIC = 0.08+0.44*gold;
	EMISSION = violet.rgb*(0.048+gleam*0.16+0.075*ledge+violet_cut*0.35+0.14*fresnel)
		+ amber.rgb*gold*0.27;
	// Thin the near pane only where it would hide the Keeper. UV and
	// the view-space position are independent of the wall's rise or sink.
	vec3 focus = (VIEW_MATRIX*vec4(keeper,1.0)).xyz;
	float over = length((VERTEX.xy-focus.xy)/vec2(0.57,0.88));
	float cover = (1.0-smoothstep(0.56,1.32,over))*smoothstep(-0.15,0.11,VERTEX.z-focus.z);
	float opacity = 0.69+0.15*ledge+0.08*bevel+0.11*foot+0.10*gold+0.11*groove;
	ALPHA = alpha * clamp(opacity,0.0,1.0) * (1.0-0.78*cover);
}
"""
const SLAB := Color("#7A55C4")
const SLAB_ALPHA := 0.88
## A slab's width along the arc (m, about), its thickness and the gap between two.
const SLAB_W := 0.62
const SLAB_T := 0.16
const SLAB_GAP := 0.07

static var _disc: Shader
static var _sword: ArrayMesh
static var _strip: Shader
static var _plane: PlaneMesh
static var _fields := {}
static var _arcs := {}


## A sim angle (1/4096 turns) as a direction on the sim plane.
## A double bevel, two guard shoulders and a hanging pommel. Preserve
## the old sword's 1.7 m length, pivot, +Y point and shadow volume.
static func sword(steel: Color, strength: float) -> ArrayMesh:
	if _sword != null:
		return _sword
	# Each row holds height, half width, and ridge height.
	var cuts := [
		Vector3(-0.85, 0.008, 0.008),
		Vector3(-0.78, 0.088, 0.066),
		Vector3(-0.70, 0.046, 0.044),
		Vector3(-0.49, 0.046, 0.044),
		Vector3(-0.425, 0.236, 0.070),
		Vector3(-0.364, 0.254, 0.043),
		Vector3(-0.325, 0.100, 0.051),
		Vector3(-0.197, 0.132, 0.055),
		Vector3(0.091, 0.113, 0.046),
		Vector3(0.558, 0.072, 0.033),
		Vector3(0.85, 0.001, 0.001)
	]
	var tris := []
	var last := []
	for cut: Vector3 in cuts:
		var row := [
			Vector3(cut.y, cut.x, 0),
			Vector3(0, cut.x, cut.z),
			Vector3(-cut.y, cut.x, 0),
			Vector3(0, cut.x, -cut.z)
		]
		if not last.is_empty():
			for i in 4:
				var j := (i + 1) % 4
				tris.append([last[i], last[j], row[i]])
				tris.append([last[j], row[j], row[i]])
		last = row
	_sword = AvatarBase.flat_mesh(tris, Vector3.ZERO)
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(SWORD)
	mat.set_shader_parameter("steel", steel)
	mat.set_shader_parameter("rim_light", VIOLET)
	mat.set_shader_parameter("strength", strength)
	_sword.surface_set_material(0, mat)
	return _sword


static func dir_of(angle: int) -> Vector2:
	return Vector2.from_angle(TAU * float(angle) / TURN)


## A unit plane on the floor (1 m a side; the node's scale sizes it).
static func plane() -> PlaneMesh:
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2.ONE
	return _plane


## A hidden floor mesh under `parent` wearing its own copy of `code`'s shader.
static func floor_mesh(parent: Node3D, disc: bool, tint: Color) -> MeshInstance3D:
	if _disc == null:
		_disc = Shader.new()
		_disc.code = DISC_SHADER
		_strip = Shader.new()
		_strip.code = STRIP_SHADER
	var m := ShaderMaterial.new()
	m.shader = _disc if disc else _strip
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("noise_tex", ProjectileMeshes.noise())
	m.render_priority = -1
	var mi := MeshInstance3D.new()
	mi.mesh = plane()
	if disc:
		mi.mesh = PlaneMesh.new()
		(mi.mesh as PlaneMesh).size = Vector2.ONE * 2.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	parent.add_child(mi)
	return mi


static func param(mi: MeshInstance3D, key: StringName, value: Variant) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(key, value)


## Lays strip `mi` along `from` → `to` (sim plane), `width` metres across, at `height`.
static func lay_strip(
	mi: MeshInstance3D, from: Vector2, to: Vector2, width: float, height: float
) -> void:
	var a := SimPlane.to_3d(from, height)
	var b := SimPlane.to_3d(to, height)
	var length := a.distance_to(b)
	var along := (b - a) / length if length > 0.0001 else Vector3.RIGHT
	var side := along.cross(Vector3.UP)
	mi.transform = Transform3D(
		Basis(along * maxf(length, 0.05), Vector3.UP, side * width), (a + b) * 0.5
	)
	param(mi, &"length_m", length)


## The pack forcefield's material (a copy) in `main` / `edge` / `glow`, for the scene of `which` (one per colour, so
## two domes never share their colours); null without the pack.
static func field_material(
	which: StringName, main: Color, edge: Color, glow: Color
) -> ShaderMaterial:
	var key := "%s:%s:%s" % [which, main.to_html(), glow.to_html()]
	if _fields.has(key):
		return _fields[key]
	var scene := (
		load(FIELD_SCENES[which]) as PackedScene
		if ResourceLoader.exists(FIELD_SCENES[which])
		else null
	)
	if scene == null:
		return null
	var n := scene.instantiate() as Node3D
	var mi := n.get_node_or_null("FieldMesh") as MeshInstance3D
	var src: ShaderMaterial = null
	if mi != null and mi.mesh != null:
		src = mi.mesh.surface_get_material(0) as ShaderMaterial
	n.free()
	if src == null:
		return null
	var m := src.duplicate() as ShaderMaterial
	m.set_shader_parameter(&"main_color", main)
	m.set_shader_parameter(&"edge_color", edge)
	m.set_shader_parameter(&"glow_color", glow)
	m.set_shader_parameter(&"fresnel_multiplier", FIELD_FRESNEL)
	_fields[key] = m
	return m


## Puts `m` on every mesh of a held pack forcefield (once per node: its own copy, not the scene's shared one).
static func wear(node: Node3D, m: ShaderMaterial, tag: StringName) -> void:
	if node == null or m == null or node.get_meta(&"tw_wear", &"") == tag:
		return
	node.set_meta(&"tw_wear", tag)
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m


## A curved wall of glass slabs `half_arc` (1/4096 turns) each side of +X, `radius` m out from the centre, at most
## `height` m tall: flat-shaded, each slab its own height and slanted top (the same for the same arc, built once).
static func arc_wall(half_arc: int, radius: float, height: float) -> ArrayMesh:
	var key := "%d:%.2f:%.2f" % [half_arc, radius, height]
	if _arcs.has(key):
		return _arcs[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # flat: every face its own normal
	var half := TAU * float(half_arc) / TURN
	var n := maxi(3, roundi(2.0 * half * radius / SLAB_W))
	var gap := SLAB_GAP / radius
	for k in n:
		var a0 := -half + 2.0 * half * float(k) / n + gap * 0.5
		var a1 := -half + 2.0 * half * float(k + 1) / n - gap * 0.5
		var h := height * lerpf(0.78, 1.0, _hash(k, 1))
		var slant := height * lerpf(-0.12, 0.12, _hash(k, 2))
		var lean := lerpf(-0.06, 0.1, _hash(k, 3))  # its top tipped a little in or out
		_slab(st, a0, a1, radius, h, slant, lean)
	st.generate_normals()
	var mesh := st.commit()
	_arcs[key] = mesh
	return mesh


## One slab from angle `a0` to `a1`, `h` tall at its middle, its top `slant` higher at a1's end than a0's.
static func _slab(
	st: SurfaceTool, a0: float, a1: float, r: float, h: float, slant: float, lean: float
) -> void:
	var ri := r - SLAB_T * 0.5
	var ro := r + SLAB_T * 0.5
	var d0 := Vector3(cos(a0), 0.0, -sin(a0))
	var d1 := Vector3(cos(a1), 0.0, -sin(a1))
	var h0 := h - slant * 0.5
	var h1 := h + slant * 0.5
	# Bottom (b) and top (t) corners: inner/outer at each end; the top moved out by `lean`.
	var bi0 := d0 * ri
	var bo0 := d0 * ro
	var bi1 := d1 * ri
	var bo1 := d1 * ro
	var ti0 := d0 * (ri + lean) + Vector3(0, h0 - 0.06, 0)
	var to0 := d0 * (ro + lean) + Vector3(0, h0, 0)
	var ti1 := d1 * (ri + lean) + Vector3(0, h1 - 0.06, 0)
	var to1 := d1 * (ro + lean) + Vector3(0, h1, 0)
	var azimuth := (a0 + a1) * 0.5
	var inward := -(d0 + d1).normalized() * 0.029
	# Keep every original corner. Facets are recessed within the shell.
	_pane(st, [bo0, bo1, to1, to0], inward, azimuth)
	_pane(st, [bi1, bi0, ti0, ti1], -inward, -azimuth)
	var corners := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	_cut(st, [bi0, bo0, to0, ti0], corners, Vector2(2.0, a0))
	_cut(st, [bo1, bi1, ti1, to1], corners, Vector2(2.0, a1))
	_cut(st, [to0, to1, ti1, ti0], corners, Vector2(3.0, azimuth))


## The bevel narrows each pane at the top. A shallow ridge in the centre
## gives opposite halves different normals in the light of the room.
static func _pane(st: SurfaceTool, p: Array, inward: Vector3, azimuth: float) -> void:
	var corners := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	var bevel := [
		Vector2(0.10, 0.11), Vector2(0.90, 0.11), Vector2(0.81, 0.93), Vector2(0.19, 0.93)
	]
	var inset: Array[Vector3] = []
	for uv: Vector2 in bevel:
		var low: Vector3 = p[0].lerp(p[1], uv.x)
		var high: Vector3 = p[3].lerp(p[2], uv.x)
		inset.append(low.lerp(high, uv.y) + inward)
	var middle := (inset[0] + inset[1] + inset[2] + inset[3]) * 0.25 - inward * 0.89
	for i in 4:
		var j := (i + 1) % 4
		_cut(
			st,
			[p[i], p[j], inset[j], inset[i]],
			[corners[i], corners[j], bevel[j], bevel[i]],
			Vector2(1.0, azimuth)
		)
		_cut(
			st,
			[inset[i], inset[j], middle],
			[bevel[i], bevel[j], Vector2(0.5, 0.52)],
			Vector2(0.0, azimuth)
		)


## Clockwise outward winding lets the front pane show the actor behind it
## without blending the same glass a second time through the back face.
static func _cut(st: SurfaceTool, p: Array, coords: Array, style: Vector2) -> void:
	for j in range(1, p.size() - 1):
		for index: int in [0, j + 1, j]:
			st.set_uv(coords[index])
			st.set_uv2(style)
			st.add_vertex(p[index])


static func _hash(k: int, salt: int) -> float:
	return VfxCore.h(k * 97 + 13, salt)


## Each view owns its fade and Keeper position. The shader and meshes are shared.
static func arc_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(GLASS)
	mat.set_shader_parameter(&"glass", SLAB)
	mat.set_shader_parameter(&"violet", VIOLET)
	mat.set_shader_parameter(&"amber", AMBER)
	mat.set_shader_parameter(&"alpha", SLAB_ALPHA)
	return mat


## Transform: `scale` uniform at `pos`.
static func at(pos: Vector3, scale: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * scale), pos)
