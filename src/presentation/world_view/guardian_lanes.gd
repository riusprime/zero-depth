extends Node3D
## A small, reusable stage for either guardian's five-beat attack. The ground
## boundaries and the raised strands use the actual collision boxes.
const Fx := preload("regional_boss_fx.gd")
const LINE := """
uniform float span;
uniform float charge;
uniform float wisp;
uniform bool bloom;
uniform bool live;
void fragment() {
	float u = (plane.x + 1.) * 0.5 * span;
	float y = abs(plane.y);
	float edge = smoothstep(.83,.88,y);
	float inner = smoothstep(.66,.75,y);
	float stitch = smoothstep(.32,.43,abs(fract(u*.76 + .2*y)-.5));
	float veins = sin(4.*u+.8*sin(1.7*u));
	float thread = abs(y - (bloom ? .3+.16*veins : .38+.055*veins));
	float lace = 1.-smoothstep(.013,.079,thread);
	vec3 dye = bloom ? vec3(1.,.34,.04) : vec3(1.,.17,.35);
	vec3 hot = mix(dye,vec3(1.,.84,.48),charge);
	float ahead = step(-1.,wisp);
	float glow = 1.-smoothstep(.0,.84,length(vec2(u-wisp,plane.y*.7)));
	vec3 light = bloom ? vec3(.32,1.6,.64) : vec3(1.25,.78,.35);
	float pulse = live ? 1. : charge*.28;
	float pattern = max(stitch*inner,lace*.67);
	ALBEDO = mix(dye*.42,hot*1.6,max(edge,pattern)+pulse*.18)+light*glow*glow;
	float weight = live ? 1. : .54+.46*ahead;
	ALPHA = min(1., .11+.1*ahead+.18*charge+.5*pulse+max(edge*.77,pattern*.48)+glow*.53)*weight;
}
"""

var _roots := false
var _strands: Array[MeshInstance3D] = []
var _lines: Array[MeshInstance3D] = []
var _spark: MeshInstance3D
var _thorns: MultiMesh


func _init(roots: bool) -> void:
	name = "Lanes"
	visible = false
	_roots = roots
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for k in 5:
		_lines.append(Fx.ground(self, "Line%d" % k, LINE))
		_strands.append(Fx.tether(self))
	_spark = MeshInstance3D.new()
	_spark.name = "Wisp"
	var sphere := SphereMesh.new()
	sphere.radius = .145
	sphere.height = .37
	sphere.radial_segments = 12
	sphere.rings = 7
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.15, 2.4, .72) if roots else Color(2.4, 1.5, 1.04)
	sphere.material = glow
	_spark.mesh = sphere
	_spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spark)
	for k in 3:
		var ember := MeshInstance3D.new()
		ember.mesh = sphere
		ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ember.position = Vector3(-.25 - .15 * k, .085 * k, .05 if k == 1 else -.05)
		ember.scale = Vector3.ONE * (.52 - .12 * k)
		_spark.add_child(ember)
	if roots:
		var spikes := MultiMeshInstance3D.new()
		spikes.name = "Briar"
		spikes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bud := CylinderMesh.new()
		bud.bottom_radius = .14
		bud.top_radius = .014
		bud.height = 1.
		bud.radial_segments = 6
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color("#d0963e")
		bark.emission_enabled = true
		bark.emission = Color("#b14c16")
		bud.material = bark
		_thorns = MultiMesh.new()
		_thorns.transform_format = MultiMesh.TRANSFORM_3D
		_thorns.mesh = bud
		_thorns.instance_count = 64
		_thorns.visible_instance_count = 0
		spikes.multimesh = _thorns
		add_child(spikes)


func draw_lines(rows: Array, player: Vector2, still: bool) -> void:
	visible = not rows.is_empty()
	if not visible:
		return
	if _roots:
		_thorns.visible_instance_count = 0
	for k in 5:
		_lines[k].hide()
		_strands[k].hide()
	_spark.hide()
	for row: Dictionary in rows:
		var k: int = row.index
		var box: Obb = row.lane
		var left: int = row.left
		var charge := clampf(1. - left / 24., 0., 1.)
		var live := left <= 0
		var mark := _lines[k]
		mark.show()
		mark.position = SimPlane.to_3d(box.center, .053)
		mark.rotation.y = SimPlane.yaw_of(box.angle)
		mark.scale = Vector3(box.half.x, 1., box.half.y)
		var m := mark.material_override as ShaderMaterial
		m.set_shader_parameter("charge", charge)
		m.set_shader_parameter("span", 2. * box.half.x)
		m.set_shader_parameter("bloom", _roots)
		m.set_shader_parameter("live", live)
		var height := .11 + .12 * charge
		if live:
			height += .25 if still else .4 * sin((1 - left) * PI / 9.)
		var half := box.axis_u * box.half.x
		var strand := _strands[k]
		Fx.tie(
			strand,
			SimPlane.to_3d(box.center - half, height),
			SimPlane.to_3d(box.center + half, height),
			_roots
		)
		var rope := strand.material_override as ShaderMaterial
		rope.set_shader_parameter("thickness", (.082 if _roots else .033) + .043 * charge)
		rope.set_shader_parameter("bow", -.13 if _roots else -.055)
		if _roots and live:
			_bloom(box, height)
		if left > 0 and not _spark.visible:
			# Keep the warning near the player's section of long lanes.
			var focus := (player - box.center).dot(box.axis_u)
			var slide := 0. if still else 4.5 * charge - 2.25
			var offset := clampf(focus + slide, -box.half.x, box.half.x)
			_spark.position = SimPlane.to_3d(box.center + box.axis_u * offset, .61)
			m.set_shader_parameter("wisp", offset + box.half.x)
			_spark.rotation.y = mark.rotation.y
			_spark.scale = Vector3.ONE * (1.35 + charge * .56)
			_spark.show()
		else:
			m.set_shader_parameter("wisp", -3.)


func _bloom(box: Obb, height: float) -> void:
	var count := clampi(int(box.half.x * 3.4), 1, _thorns.instance_count)
	_thorns.visible_instance_count = count
	for j in count:
		var side := 1. if j % 2 == 0 else -1.
		var at := box.center + box.axis_u * box.half.x * (2. * (j + .5) / count - 1.)
		at += box.axis_v * side * .17
		var size := height * (1.68 + .28 * ((j * 17) % 4))
		var axes := Basis(SimPlane.to_3d(box.axis_u), -.35 * side).scaled_local(
			Vector3(1., size, 1.)
		)
		_thorns.set_instance_transform(j, Transform3D(axes, SimPlane.to_3d(at, size * .5)))
