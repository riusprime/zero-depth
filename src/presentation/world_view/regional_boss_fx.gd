extends RefCounted
## Local-space masks. No TIME uniform, so pausing or restoring at any
## point in a sequence preserves exactly where a timing ring is.
const GROUND := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec2 plane;
void vertex(){ plane=VERTEX.xz; }
"""
## Shared soft contact for the floor fixtures and falling cargo. No light
## source is required, so the shape survives on shadow-free settings.
const CONTACT := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec2 point;
varying flat vec3 load_data;
void vertex() {
	point = VERTEX.xz;
	load_data = INSTANCE_CUSTOM.xyz;
}
void fragment() {
	vec2 q = abs(point);
	float form = mix(length(q),max(q.x,q.y),load_data.x);
	float ash = 1.0-smoothstep(0.13,0.98,form);
	float foot = 1.0-smoothstep(0.37,load_data.y,form);
	ALBEDO = vec3(0.019,0.009,0.017);
	ALPHA = clamp(0.36*ash+0.46*foot,0.0,1.0)*load_data.z;
}
"""
const RING := """
uniform vec4 tint : source_color;
uniform float time_left;
uniform float beat;
uniform bool lit;
uniform bool solved;
void fragment() {
	vec2 p = plane * 1.4;
	float r = length(p);
	float angle = atan(p.y,p.x) / 6.2831853;
	float a = fract(angle + 1.25);
	float rim = abs(r - 1.0);
	float aa = clamp(fwidth(r),0.007,0.06);
	float ink = 1.0 - smoothstep(0.071,0.071+aa,rim);
	float edge = 1.0 - smoothstep(0.028,0.028+aa,rim);
	float inside = smoothstep(1.0,1.08,r);
	float arc = (1.0-smoothstep(0.041,0.041+aa,abs(r-1.128))) * step(a,time_left);
	float d = abs(fract(4.0*angle+0.5)-0.5);
	float caret = abs(r - (1.207 + d*0.835 + 0.027*beat));
	float arrow = (1.0 - smoothstep(0.035,0.035+aa,caret)) * (1.0 - smoothstep(0.119,0.135,d));
	float mark = max(arc,arrow);
	vec3 c = tint.rgb;
	if(solved) {
		mark = 0.0;
		edge *= step(0.28,fract(a*12.0));
	}
	float k = lit ? 1.0 : 0.93;
	float bevel = smoothstep(0.40,0.90,cos(18.84956*angle+0.6));
	float notch = (1.0 - smoothstep(0.02,0.033+aa,abs(r-0.893))) * smoothstep(0.23,0.32,d);
	float gold = max(max(edge,mark),notch*0.77);
	ALBEDO = mix(vec3(0.019,0.013,0.01),c*(1.03+k*0.41+0.46*bevel),gold);
	float wash = lit ? (1.0-inside)*0.065 : 0.0;
	ALPHA = clamp(max(ink*0.94,max(mark,notch*0.72))*k + wash,0.0,1.0);
}
"""
const ROUTE := """
uniform float span;
uniform float shift;
uniform vec4 tint : source_color;
uniform bool wind;
void fragment(){
	float a = (plane.x+1.0)*0.5;
	float u = a * span;
	float p = abs(plane.y);
	float d = abs(fract(u-shift+0.19*p)-0.5);
	float fade = smoothstep(0.0,0.21,u)*smoothstep(0.0,0.32,span-u);
	if(wind){
		float row = floor(plane.y*2.35);
		float v = abs(fract(plane.y*2.35+0.5+0.052*sin(u+row))-0.5);
		float flow = fract(u*0.216 - shift + row*0.36);
		float gust = (1.0-smoothstep(0.008,0.031,v)) * smoothstep(0.32,0.95,flow);
		ALBEDO=tint.rgb;
		ALPHA=gust*fade*(1.0-smoothstep(0.72,1.0,p))*0.66;
	} else {
		float ink = (1.0-smoothstep(0.093,0.141,d)) * (1.0-smoothstep(0.63,0.81,p));
		float edge = (1.0-smoothstep(0.024,0.077,d)) * (1.0-smoothstep(0.49,0.68,p));
		ALBEDO = mix(vec3(0.01),tint.rgb*1.35,edge);
		ALPHA = ink*fade*0.85;
	}
}
"""
## The room-wide hazard is deliberately not a ring attack. The concentric
## lines are pinned to the walls, even when the boss is off centre.
const TOLL := """
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 bell;
uniform float time;
uniform vec2 size_m;
uniform float progress;
uniform float on_beat;
uniform float hit;
void fragment() {
	vec2 d = (1.0-abs(plane))*size_m*0.5;
	float rim = min(d.x,d.y);
	float line = 1.0-smoothstep(0.04,0.085,abs(rim-0.18));
	float echo = 1.0-smoothstep(0.012,0.068,abs(rim-0.51));
	float edge = max(line,echo*0.65);
	float boost = smoothstep(0.8,1.0,progress);
	vec2 local = plane*size_m*0.5-bell;
	float radius = length(local);
	float note = abs(fract((radius-time)*0.245)-0.5);
	float sound = (1.0-smoothstep(0.011,0.036,note))*smoothstep(1.34,2.1,radius);
	sound *= (1.0-smoothstep(8.7,13.8,radius))*(0.52+0.48*on_beat);
	vec2 p = plane*size_m*0.5;
	float grain = texture(noise_tex,p*0.31).r;
	float thread = (1.0-smoothstep(0.036,0.11,abs(note-0.073-0.042*grain)));
	float echo_mask = smoothstep(1.34,2.1,radius)*(1.0-smoothstep(8.7,13.8,radius));
	edge = max(edge, sound*(0.15+0.31*grain));
	edge = max(edge,thread*echo_mask*smoothstep(0.41,0.78,grain)*0.22);
	float along = d.x < d.y ? p.y : p.x;
	float tang = abs(fract(along * 0.70+0.5)-0.5);
	float studs = (1.0-smoothstep(0.075,0.106,tang+0.63*abs(rim-0.31)));
	edge = max(edge,studs*0.83);
	vec3 hot = vec3(1.0,0.23,0.04);
	hot = mix(hot,vec3(1.0,0.58,0.17),max(studs,echo*on_beat));
	ALBEDO = mix(vec3(0.68,0.041,0.006)*(0.54+0.93*grain),hot,edge+0.45*hit);
	ALPHA = clamp(0.027 + on_beat*0.033 + boost*0.043 + hit*0.12
		+ edge*(0.62+0.25*on_beat) + exp(-rim*1.91)*0.24,0.0,1.0);
}
"""
const VOLLEY := """
uniform float charge;
void fragment() {
	float t=plane.x*0.5+0.5;
	float p=abs(plane.y);
	float w=0.25-0.18*t;
	float blade=(1.0-smoothstep(w,w+0.15,p));
	float bar=abs(0.8-t-0.11*p);
	float tip=(1.0-smoothstep(0.012,0.052,bar))*(1.0-smoothstep(0.69,0.95,p));
	float rim=(1.0-smoothstep(w+0.15,w+0.38,p));
	float bright=max(tip,blade);
	vec3 dye=mix(vec3(0.96,0.13,0.032),vec3(1.0,0.72,0.245),charge*charge);
	ALBEDO=mix(vec3(0.094,0.014,0.01),dye*1.52,bright);
	ALPHA=max(rim*0.62,bright)*(0.55+charge*0.43)*(1.0-smoothstep(0.82,1.0,t));
}
"""
const CABLE := """
shader_type spatial;
render_mode cull_disabled;
uniform float span;
uniform float bow;
uniform float thickness;
uniform bool vine;
varying vec2 line;
void vertex(){
	float t = VERTEX.y+0.5;
	vec2 off = VERTEX.xz*thickness;
	off.y += 4.0*t*(1.0-t)*bow;
	if(vine){off.x += sin(t*14.0)*0.063;}
	VERTEX = vec3(off.x,t*span,off.y);
	line=vec2(t*span,UV.x);
}
void fragment(){
	float ridge = 0.5+0.5*cos(31.0*line.x - 18.8495*line.y);
	vec3 a=vine?vec3(0.077,0.136,0.021):vec3(0.036,0.007,0.017);
	vec3 b=vine?vec3(0.635,0.753,0.127):vec3(0.79,0.364,0.042);
	ALBEDO = mix(a,b,vine?ridge:pow(ridge,1.8));
	EMISSION = ALBEDO*0.36;
	ROUGHNESS = 0.89;
}
"""


## A single draw can cover both regional fixtures and a volley of cargo.
static func footing(parent: Node3D) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	node.name = "FixtureContact"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = PlaneMesh.new()
	mm.instance_count = 12
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(CONTACT)
	node.material_override = mat
	parent.add_child(node)
	return mm


static func ground(parent: Node3D, label: String, shader: String) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * 2.0
	return _piece(parent, label, mesh, GROUND + shader)


static func tether(parent: Node3D) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 27
	var part := _piece(parent, "Tether", mesh, CABLE)
	part.extra_cull_margin = 42.0
	return part


static func _piece(parent: Node3D, label: String, mesh: Mesh, code: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(code)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.visible = false
	return mi


static func tie(mi: MeshInstance3D, p: Vector3, q: Vector3, vine: bool) -> void:
	var direction := q - p
	var span := direction.length()
	mi.visible = span > 0.48
	if not mi.visible:
		return
	var axis := direction / span
	var lateral := Vector3.UP.cross(axis)
	if lateral.length_squared() < 0.001:
		lateral = Vector3.RIGHT
	lateral = lateral.normalized()
	mi.transform = Transform3D(Basis(lateral, axis, lateral.cross(axis)), p)
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("span", span)
	m.set_shader_parameter("vine", vine)
	m.set_shader_parameter("bow", minf(span * 0.037, 0.29))
	m.set_shader_parameter("thickness", 0.087 if vine else 0.083)


static func route(
	mi: MeshInstance3D, start: Vector2, finish: Vector2, color: Color, shift: float, wind := false
) -> void:
	var d := SimPlane.to_3d(finish - start)
	var span := d.length()
	mi.visible = span > 0.48
	if not mi.visible:
		return
	mi.position = SimPlane.to_3d(start.lerp(finish, 0.5), 0.033 if wind else 0.052)
	mi.rotation.y = atan2(-d.z, d.x)
	mi.scale = Vector3(span * 0.5, 1.0, 2.7 if wind else 0.34)
	var mat := mi.material_override as ShaderMaterial
	mat.set_shader_parameter("span", span)
	mat.set_shader_parameter("shift", shift)
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("wind", wind)
