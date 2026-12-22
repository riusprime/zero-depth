extends Node3D
## A short column of light, a crest and a pool on the actual destination.
## The two seed destinations sit beyond the pods so baiting the boss is visible.
const Fx := preload("regional_boss_fx.gd")
const Forge := preload("device_forge.gd")
const TREE := &"graftheart"
const MANTA := &"silk_leviathan"
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const GILT := Color("#ffd978")
const WHITE := Color("#fff9d6")
const INK := Color("#3d2930")
const COLUMN := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 dye : source_color;
uniform float flow;
uniform float strength;
void fragment() {
	float u=UV.x;
	float h=1.-UV.y;
	float shine=pow(max(0.,1.-h),2.);
	float contour=pow(1.-abs(dot(NORMAL,VIEW)),2.3);
	float wave=fract(h-flow+floor(u*16.)*.41);
	float drift=sin(u*6.283*8.+h*1.6-flow*4.)*.5+.5;
	float shard=abs(fract(u*16.)-.5)*8.+abs(wave-.5)*8.;
	float spark=1.-smoothstep(.15,.55,shard);
	float fade=1.-smoothstep(.25,1.,h);
	ALBEDO=dye.rgb*(1.4+contour*.54+spark*1.15);
	ALPHA=strength*(shine*(.04+drift*drift*.096+contour*.18)+fade*spark*.91);
}
"""
const FLOOR := """
uniform vec4 dye : source_color;
uniform float flow;
uniform float strength;
uniform bool seed;
void fragment(){
	vec2 p=plane*1.29;
	float r=length(p);
	float arc=atan(p.y,p.x)*1.90986;
	float angle=abs(fract(arc)-.5);
	float wave=1.-smoothstep(.007,.062,abs(r-.33-.62*fract(flow)));
	float inner=1.-smoothstep(.89,.99,r);
	float edge=1.-smoothstep(.014,.047,abs(r-.965));
	float rim=1.-smoothstep(.037,.081,abs(r-.965));
	float aura=exp(-abs(r-.95)*7.)*(1.-smoothstep(1.11,1.28,r));
	float leaf=seed ? 1.-smoothstep(.17,.28,angle+abs(r-.69)*1.49):0.;
	float ring=max(edge,leaf);
	vec3 light=dye.rgb*(1.29+ring*.94+wave*.16);
	ALBEDO=mix(light,vec3(.014,.009,.017),(1.-edge)*rim*.89);
	ALPHA=strength*clamp(inner*(.19+wave*.18)+aura*.39+ring+rim*.59,0.,1.);
}
"""
var _id: StringName
var _pool: MeshInstance3D
var _pillar: MeshInstance3D
var _seal: MeshInstance3D


func _init(id: StringName) -> void:
	name = "Destination"
	_id = id
	_pool = Fx.ground(self, "Glow", FLOOR)
	_pool.visible = true
	(_pool.material_override as ShaderMaterial).set_shader_parameter("seed", id == TREE)
	var tube := CylinderMesh.new()
	tube.top_radius = .80
	tube.bottom_radius = 1.
	tube.height = 2.
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 32
	_pillar = Fx._piece(self, "Beacon", tube, COLUMN)
	_pillar.visible = true
	_seal = _emblem(id).put(self, "Crest")
	_seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func show_target(
	offset: Vector2, radius: float, tint: Color, tick: int, near: bool, still: bool, player: Vector2
) -> void:
	visible = true
	position = SimPlane.to_3d(offset)
	var wave := 0.0 if still else sin(tick * .079)
	var flow := .52 if still else float(tick % 72) / 72.
	var strength := .56 if near else 1.
	var h := 1.52 if _id == TREE else 2.10
	_pool.position.y = .225 if _id == &"tollmaster" else .053
	_pool.scale = Vector3(radius * 1.29, 1., radius * 1.29)
	_pillar.position.y = h * .5
	_pillar.scale = Vector3(radius, h * .5, radius)
	for part: MeshInstance3D in [_pool, _pillar]:
		var mat := part.material_override as ShaderMaterial
		mat.set_shader_parameter("dye", tint)
		mat.set_shader_parameter("flow", flow)
		mat.set_shader_parameter("strength", strength)
	_seal.visible = not near
	_seal.position.y = h + .32 + wave * .081
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	_seal.basis = global_basis.inverse() * camera.global_basis if camera else Basis.IDENTITY
	if camera and _seal.visible:
		# A crest behind a seed can overlap a character on the near side in
		# the isometric view. Preserve the pool but clear the player's outline.
		var eye := SimPlane.to_3d(player, .77)
		var gap := camera.global_basis.inverse() * (_seal.global_position - eye)
		_seal.visible = Vector2(gap.x, gap.y).length() > 1.1


func _emblem(id: StringName) -> Forge:
	var f := Forge.new()
	# A dark enamel backing lets the ornament read against pale market paving.
	f.lathe(Vector3.ZERO, [[-.064, .285], [-.015, .405], [.039, .365]], GILT, Z, 8, .35, .28)
	f.disc(Z * .04, .338, .043, INK, Z, .08)
	var front := Z * .09
	match id:
		TREE:
			f.pole(front - Y * .21, front + Y * .11, .028, GILT)
			for k: float in [-1, 1]:
				var axis := (X * k + Y * .84).normalized()
				f.oval(front + X * k * .108 - Y * .013, .287, .058, WHITE, axis, 1.6)
			f.oval(front + Y * .128, .245, .079, Color("#baff68"), Y, 1.8)
		MANTA:
			f.pole(front - Y * .235, front + Y * .152, .035, WHITE)
			f.pole(front + Y * .097 - X * .104, front + Y * .097 + X * .104, .027, GILT)
			for k: float in [-1, 1]:
				var end := front + X * k * .21 - Y * .083
				f.pole(front - Y * .21, end, .032, WHITE)
				f.oval(end + Y * .014, .151, .053, GILT, (X * k * .49 + Y).normalized(), 1.7)
			f.disc(front + Y * .184, .062, .047, GILT, Z, .15, 1.64)
		_:
			f.lathe(
				front,
				[[-.13, .208], [-.06, .146], [.082, .125], [.15, .079]],
				GILT,
				Y,
				10,
				.4,
				1.33
			)
			f.disc(front - Y * .143, .212, .048, WHITE, Y, .3, 1.7)
			f.disc(front + Y * .162, .045, .099, WHITE, Y, .32, 1.3)
			f.oval(front - Y * .201, .112, .053, GILT, Y, 1.05)
	return f
