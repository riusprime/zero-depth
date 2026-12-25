extends RefCounted
## The three guardians send real 3D objects through the usual hostile bolt
## pool. Flight and impact run on the simulation clock, including hit stop.
const Forge := preload("device_forge.gd")
const TREE := WorldReader.KIND_GRAFTHEART
const BELL := WorldReader.KIND_TOLLMASTER
const MANTA := WorldReader.KIND_SILK_LEVIATHAN
const SKINS := {
	TREE: [Color("#ff6640"), Color("#ffdf51"), 0.96],
	BELL: [Color("#ff9d26"), Color("#fff9bf"), 1.22],
	MANTA: [Color("#ee2354"), Color("#ffebc1"), 1.53]
}
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LIFE := 21
const MAX_IDLE := 24

# The same dark lip surrounds each silhouette even on the sunlit market tiles.
const OUTLINE := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
void vertex(){ VERTEX *= 1.145; }
void fragment(){ ALBEDO = vec3(0.026,0.006,0.017); }
"""

# Project the streamers onto a plane along the flight vector, facing the camera.
const SPOOL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 dye : source_color;
uniform vec4 hot : source_color;
uniform int shape;
uniform float span;
uniform float age;
void vertex() {
	vec3 axis=normalize(MODELVIEW_MATRIX[0].xyz);
	vec3 normal=normalize(cross(axis,vec3(0.,0.,1.)));
	vec3 start=MODELVIEW_MATRIX[3].xyz;
	VERTEX=start-axis*span*UV.x+normal*(UV.y-.5)*.8;
	POSITION=PROJECTION_MATRIX*vec4(VERTEX,1.);
}
void fragment(){
	float u=UV.x;
	float v=UV.y*2.-1.;
	float fade=(1.-smoothstep(.1,1.,u))*smoothstep(0.,.16,u);
	float glow=exp(-abs(v)*5.);
	float line=0.;
	if(shape==0) {
		// A thin pollen trail breaks up into seeds behind the barbed head.
		float spots=abs(fract(u*4.-age)-.5);
		float dust=length(vec2(spots*1.1,v-.32*sin(u*13.-age*6.28)));
		line=glow+(1.-smoothstep(.012,.19,dust));
	} else if(shape==1) {
		// Three sound fronts follow each peal.
		float arc=abs(fract(u*3.1-v*v*.59-sin(age*6.283)*.1)-.5);
		line=(1.-smoothstep(.042,.132,arc))*(1.-smoothstep(.43,.92,abs(v)));
	} else {
		// Two coloured scarf ends flutter separately in the slipstream.
		float a=.32*sin(u*8.6-age*6.283)*u+.27;
		float b=.37*sin(u*11.1-age*6.283)*u-.22;
		line=1.-smoothstep(.052,.19,min(abs(v-a),abs(v-b)));
	}
	ALBEDO=mix(dye.rgb*1.25,hot.rgb*1.8,glow*(1.-u));
	ALPHA=clamp(fade*(.38*glow+line),0.,.95);
}
"""
const BURST := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 dye : source_color;
uniform vec4 hot : source_color;
uniform int shape;
uniform float t;
uniform bool still;
void vertex() {
	vec3 q=MODELVIEW_MATRIX[3].xyz + vec3(VERTEX.xy,0.);
	POSITION=PROJECTION_MATRIX*vec4(q,1.);
}
void fragment() {
	vec2 p=UV*2.-1.;
	float r=length(p);
	float angle=atan(p.y,p.x);
	float s=still ? .38 : (1.-pow(1.-t,2.));
	float ring=.17+.69*s;
	float a=abs(r-ring);
	float glow=exp(-r*6.)*max(0.,1.-t*3.);
	float wave=1.-smoothstep(.011,.051,a);
	float f=fract(angle*(shape==2 ? 1.114 : 1.59155)+.5)-.5;
	float spark=length(vec2(f*1.85,r-.17-s*.53));
	float trail;
	if(shape==1) {
		trail=max(wave,1.-smoothstep(.015,.056,abs(r-ring*.63)));
	} else if(shape==0) {
		vec2 leaf=vec2(f*6.*max(.18,r),r-ring*.81);
		trail=1.-smoothstep(.089,.145,abs(leaf.x)+abs(leaf.y)*.65);
	} else {
		float strand=fract(angle*.796+r*s*1.36+.5)-.5;
		trail=(1.-smoothstep(.022,.072,abs(strand)))*(1.-smoothstep(.03,.24,a));
	}
	float fleck=1.-smoothstep(.024,.095,spark);
	float ink=max(max(fleck,trail),wave*.28);
	ALBEDO=mix(dye.rgb*1.3,hot.rgb*2.35,clamp(fleck+glow*2.+wave*.47,0.,1.));
	ALPHA=(1.-smoothstep(.26,1.,t))*clamp(ink+glow*2.4,0.,1.);
}
"""

var _model := {}
var _idle := {}
var _wake := {}
var _cloth := {}
var _burst := {}
var _sparks: Array[MeshInstance3D] = []


## Prepare only the guardians selected for this encounter. Retain the actual
## bolt, its trail and the contact shader. Age updates begin on first launch.
func prepare(kinds: PackedInt32Array) -> void:
	for kind in kinds:
		if SKINS.has(kind):
			_ensure(kind)


func _ensure(kind: int) -> void:
	if _model.has(kind):
		return
	_model[kind] = _carve(kind)
	_idle[kind] = []
	var cloth := _material(kind, SPOOL)
	cloth.set_shader_parameter("span", SKINS[kind][2])
	_cloth[kind] = cloth
	_burst[kind] = _material(kind, BURST)


func warm_looks() -> Array:
	var samples := []
	for kind: int in _model:
		var mesh: ArrayMesh = _model[kind]
		samples.append([mesh, mesh.surface_get_material(0)])
		samples.append([QuadMesh.new(), _cloth[kind]])
		samples.append([QuadMesh.new(), _burst[kind]])
	return samples


func make(kind: int) -> Node3D:
	if not SKINS.has(kind):
		return null
	if not _wake.has(kind):
		_ensure(kind)
		_wake[kind] = _cloth[kind]
	var pool: Array = _idle[kind]
	if not pool.is_empty():
		var reused: Node3D = pool.pop_back()
		reused.visible = true
		return reused
	var holder := Node3D.new()
	holder.set_meta(&"guardian_kind", kind)
	var shell := MeshInstance3D.new()
	shell.name = "Bolt"
	shell.mesh = _model[kind]
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(shell)
	var ribbon := _billboard(1.0)
	ribbon.name = "Trail"
	ribbon.material_override = _wake[kind]
	holder.add_child(ribbon)
	return holder


func recycle(n: Node3D) -> bool:
	if not n.has_meta(&"guardian_kind"):
		return false
	var pool: Array = _idle[n.get_meta(&"guardian_kind")]
	if pool.size() >= MAX_IDLE:
		n.queue_free()
	else:
		n.visible = false
		pool.append(n)
	return true


func advance(tick: int) -> void:
	for kind: int in _wake:
		var material := _wake[kind] as ShaderMaterial
		material.set_shader_parameter(
			"age", 0.0 if ViewPrefs.reduced_motion else float(tick % 36) / 36.0
		)
	for flash in _sparks:
		if not flash.visible:
			continue
		var age: int = tick - flash.get_meta(&"start")
		flash.visible = age >= 0 and age < LIFE
		if flash.visible:
			(flash.material_override as ShaderMaterial).set_shader_parameter("t", float(age) / LIFE)


## Hits are the simulation's actual contacts. Range expiry, a cleared phase,
## and a wall of bolts being erased by a sword never create false hit flashes.
func impact(reader: WorldReader, parent: Node3D, e: SimEvent) -> void:
	var owner := reader.actor_index(e.owner_id)
	if owner < 1 or reader.tick() - e.tick >= LIFE:
		return
	var kind := reader.actor_kind(owner)
	if not SKINS.has(kind):
		return
	var piece: MeshInstance3D
	for flash in _sparks:
		if not flash.visible:
			piece = flash
			break
	if piece == null:
		if _sparks.size() >= 6:
			return
		piece = _billboard(2.35)
		piece.name = "GuardianContact"
		parent.add_child(piece)
		_sparks.append(piece)
	if piece.get_meta(&"kind", -1) != kind:
		# Overlapping impacts have independent start times and phases.
		_ensure(kind)
		piece.material_override = (_burst[kind] as ShaderMaterial).duplicate()
		piece.set_meta(&"kind", kind)
	piece.visible = true
	piece.set_meta(&"start", e.tick)
	piece.position = SimPlane.to_3d(e.pos, SimPlane.CORE_HEIGHT)
	var mat := piece.material_override as ShaderMaterial
	mat.set_shader_parameter("t", 0.0)
	mat.set_shader_parameter("still", ViewPrefs.reduced_motion)


func _material(kind: int, shader: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(shader)
	mat.set_shader_parameter("dye", SKINS[kind][0])
	mat.set_shader_parameter("hot", SKINS[kind][1])
	mat.set_shader_parameter("shape", SKINS.keys().find(kind))
	return mat


func _billboard(size: float) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	display.mesh = quad
	display.extra_cull_margin = 2.
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return display


func _carve(kind: int) -> ArrayMesh:
	var f := Forge.new()
	var heat: Color = SKINS[kind][1]
	var dye: Color = SKINS[kind][0]
	match kind:
		TREE:
			f.oval(X * .099, .623, .132, heat, X, 2.65)
			f.disc(-X * .074, .154, .086, Color("#85342e"), X, .18, .31)
			for k in 5:
				var v := Y.rotated(X, k * TAU / 5.)
				var axis := (-X + v * .45).normalized()
				f.oval(v * .172 - X * .138, .462, .072, dye, axis, 1.43)
				f.oval(v * .21 - X * .237, .194, .042, Color("#b9dc43"), axis, 1.32)
		BELL:
			f.lathe(
				Vector3.ZERO,
				[[-.209, .09], [-.158, .187], [.035, .199], [.16, .154], [.213, .064]],
				Color("#b75a19"),
				X,
				12,
				.54,
				.5
			)
			f.disc(-X * .17, .245, .068, heat, X, .4, 2.)
			f.disc(X * .073, .202, .078, dye, X, .41, 1.64)
			f.oval(X * .189, .204, .102, heat, X, 3.8)
			for k in 6:
				var v := Y.rotated(X, k * TAU / 6.)
				f.oval(v * .166 - X * .047, .212, .049, heat, X, 1.58)
		MANTA:
			f.oval(Vector3.ZERO, .747, .119, heat, X, 2.91)
			f.disc(-X * .091, .136, .047, Color("#ac6734"), X, .58, .54)
			for sign_x: float in [-1, 1]:
				var side := Z * sign_x
				var wing := (side * .69 - X).normalized()
				f.oval(-X * .083 + side * .143, .477, .094, dye, wing, 1.55)
				f.oval(-X * .136 + side * .192, .432, .038, Color("#ffa544"), wing, 1.32)
	var body := f.finish()
	var outline := ShaderMaterial.new()
	outline.shader = FxTextures.shader(OUTLINE)
	body.surface_get_material(0).next_pass = outline
	return body
