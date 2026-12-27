extends RefCounted
## Reuse the spiked shell in the Mine Layer's hopper. The floor stamp marks
## only the idle trigger, leaving the armed fuse to the regular telegraph.
## One shared set of resources per floor. All motion follows reader ticks.
const HUSK := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin : source_color, hint_default_white;
uniform vec3 centre;
uniform vec3 extent;
instance uniform float heat = 0.0;
varying vec3 shell;
void vertex() { shell = (VERTEX-centre)/extent; }
void fragment() {
	float h = smoothstep(-0.74,0.84,shell.y);
	float tips = smoothstep(0.66,0.94,length(shell.xz));
	float bevel = 1.0-smoothstep(0.0,0.57,abs(dot(VIEW,NORMAL)));
	float shoulder = smoothstep(0.56,0.96,shell.y);
	vec3 brass = vec3(0.48,0.20,0.051);
	vec3 iron = vec3(0.049,0.050,0.068)+texture(skin,UV).rgb*1.14;
	ALBEDO = mix(iron,brass,tips*0.78+shoulder*0.12)*(0.35+0.65*h);
	METALLIC = 0.31;
	ROUGHNESS = 0.54;
	// Reflections of the signal lens on the raised rim, and cold light
	// on thin edges so the mine keeps its teeth on the darkest paving.
	EMISSION = vec3(0.063,0.073,0.092)*bevel*(0.24+h*0.50)
			+ vec3(0.51,0.092,0.011)*heat*(shoulder+0.13*h)
			+ vec3(0.18,0.065,0.009)*tips*(0.24+0.76*h);
}
"""
const SIGNAL := """
shader_type spatial;
render_mode unshaded;
instance uniform float heat = 0.0;
void fragment() {
	vec3 rim = vec3(1.48,0.043,0.017);
	vec3 lens = vec3(2.94,0.46,0.049);
	float top = max(0.0,(mat3(INV_VIEW_MATRIX)*NORMAL).y);
	ALBEDO = mix(rim,lens,top*0.86) * (0.32+0.96*heat);
}
"""
const FIELD := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform float heat = 0.0;
instance uniform float armed = 0.0;
instance uniform float metres = 1.0;
uniform vec4 ink : source_color;
void fragment() {
	vec2 p = (UV*2.0-1.0);
	float r = length(p);
	float d = r * metres;
	float aa = clamp(fwidth(r)*0.69,0.004,0.037);
	// A narrow brass rim, eight raised teeth and an inner tarnished lip.
	float turn = atan(p.y,p.x+0.000001)*1.27323954;
	float tooth = abs(fract(turn+0.5)-0.5);
	float unit = 1.0-smoothstep(0.0,0.080,tooth);
	float nick = smoothstep(0.068,0.109,tooth);
	float reach = 0.023 + 0.017*nick + 0.098*unit;
	float ring = smoothstep(1.0-reach-aa,1.0-reach+aa,r) * (1.0-smoothstep(1.0-aa,1.0,r));
	float inner = smoothstep(0.81,0.99,r) * (1.0-smoothstep(0.984,1.0,r));
	float tooth_light = 1.0-smoothstep(0.013,0.27,tooth);
	float rim = max(inner*0.30, ring*(0.62+0.28*tooth_light)) * (1.0-armed);
	// Keep the black contact under the mine throughout the handoff.
	float contact = (1.0-smoothstep(0.09,0.285,d))*0.82;
	float spill = (1.0-smoothstep(0.15,0.395,d))*smoothstep(0.09,0.21,d)*heat*0.35;
	vec3 brass = mix(ink.rgb,vec3(1.51,0.35,0.042),tooth_light*0.79);
	brass *= 0.48+0.28*heat+0.35*ring;
	vec3 close_up = mix(vec3(0.007,0.002,0.011),vec3(1.23,0.063,0.016),spill/(contact+spill+0.0001));
	ALBEDO = mix(close_up,brass,step(0.001,rim));
	ALPHA = max(rim,contact+spill);
}
"""
var _body: Mesh
var _lamp: CylinderMesh
var _ground: PlaneMesh
var _metal: ShaderMaterial
var _beacon: ShaderMaterial
var _stamp: ShaderMaterial


func _prepare() -> void:
	var model := EnemyModels.get_model(&"mine_layer")
	_metal = ShaderMaterial.new()
	_metal.shader = FxTextures.shader(HUSK)
	if model.get("parts", {}).has(&"mine"):
		_body = model.parts[&"mine"].mesh
		_metal.set_shader_parameter(&"skin", model.texture)
	else:
		_body = ArcCasterAvatar._frustum(0.2, 0.13, 0.12, 8)
	_metal.set_shader_parameter(&"centre", _body.get_aabb().get_center())
	_metal.set_shader_parameter(&"extent", _body.get_aabb().size * 0.5)
	_lamp = CylinderMesh.new()
	_lamp.bottom_radius = 0.084
	_lamp.top_radius = 0.041
	_lamp.height = 0.07
	_lamp.radial_segments = 8
	_lamp.rings = 0
	_beacon = ShaderMaterial.new()
	_beacon.shader = FxTextures.shader(SIGNAL)
	_ground = PlaneMesh.new()
	_stamp = ShaderMaterial.new()
	_stamp.shader = FxTextures.shader(FIELD)
	_stamp.set_shader_parameter(&"ink", ThemePalette.color(&"telegraph_hostile"))


func make(radius: float, tick: int) -> Node3D:
	if _body == null:
		_prepare()
	var root := Node3D.new()
	root.set_meta(&"dropped", tick)
	var drop := Node3D.new()
	drop.name = "Drop"
	root.add_child(drop)
	var shell := _piece(drop, "Shell", _body, _metal)
	var box := _body.get_aabb()
	var unit := 0.39 / maxf(maxf(box.size.x, box.size.z), 0.001)
	shell.scale = Vector3.ONE * unit
	shell.position.y = -box.position.y * unit - 0.014
	var cap := _piece(drop, "Lens", _lamp, _beacon)
	cap.position.y = box.size.y * unit - 0.012
	var stamp := _piece(root, "Foot", _ground, _stamp)
	stamp.position.y = 0.032
	stamp.scale = Vector3(radius, 1.0, radius)
	stamp.set_instance_shader_parameter(&"metres", radius)
	return root


func _piece(root: Node3D, label: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = label
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	return n


static func pose(n: Node3D, tick: int, id: int, fuse: int) -> void:
	var drop := n.get_child(0) as Node3D
	var shell := drop.get_child(0) as MeshInstance3D
	var cap := drop.get_child(1) as MeshInstance3D
	var stamp := n.get_child(1) as MeshInstance3D
	var calm := ViewPrefs.reduced_motion
	var t := clampf(float(tick - int(n.get_meta(&"dropped"))) / 12.0, 0.0, 1.0)
	var bounce := 0.0 if calm or t == 1.0 else sin(t * PI) * 0.083
	var flash := 0.0 if calm else 0.34 * sin((tick + id % 19) * 0.147)
	var armed := fuse >= 0
	var heat := 0.78 + float(fuse) * 0.00036 if armed else 0.51 + flash
	drop.rotation.y = float(id % 31) * 0.52 + bounce * 5.2
	drop.position.y = bounce
	shell.set_instance_shader_parameter(&"heat", heat)
	cap.set_instance_shader_parameter(&"heat", heat)
	stamp.set_instance_shader_parameter(&"heat", heat)
	stamp.set_instance_shader_parameter(&"armed", 1.0 if armed else 0.0)
