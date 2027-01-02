extends Node3D
## +X points into the Heart. Each socket is independent of the reaction
## shaders and collision, so the stonework can be replaced with a model.
const Forge := preload("device_forge.gd")
const ROCK := Color("#433a64")
const DARK := Color("#201931")
const GOLD := Color("#ce9168")
const LILAC := Color("#c999ff")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const VEIL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float time;
uniform float dissolve;
uniform vec3 locks;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float swirl = sin(6.7*p.x + 1.9*sin(4.0*p.y - time) + time);
	float mist = sin(13.0*p.x + swirl*1.7 + 4.0*p.y - time*1.3);
	float grain = sin(33.0*p.x + mist*2.7 + 6.0*p.y + time*2.0);
	float smoke = 0.5 + 0.23*swirl + 0.16*mist + 0.1*grain;
	float edge = max(abs(p.x), abs(p.y) + 0.10*smoke);
	float gap = 1.7*dissolve - abs(p.x) - smoke*0.44;
	vec3 ink = mix(vec3(0.005,0.001,0.016), vec3(0.21,0.035,0.46), pow(smoke,3.0));
	ink += vec3(0.32,0.11,0.7)*smoothstep(0.74,1.05,edge);
	for (int i=0; i<3; i++) {
		float slot = float(i) - 1.0;
		float arc = (1.0-p.x*p.x)*sin(5.0*p.x+time*1.8+slot*2.2);
		float strand = abs(p.y - slot*0.55 + arc*0.099);
		float sparks = pow(max(0.0,cos(12.0*p.x + time*3.0 + slot)),8.0);
		vec3 light = vec3(1.6,0.75,2.1)*exp(-strand*72.0);
		light += vec3(0.46,0.13,0.85)*exp(-strand*13.0)*(1.0+sparks);
		ink += light * locks[i];
	}
	ink += vec3(0.49,0.9,1.5)*exp(-abs(gap)*26.0)*step(0.01,dissolve);
	ALBEDO = ink;
	ALPHA = (1.0-smoothstep(0.95,1.08,edge))*(1.0-smoothstep(-0.02,0.075,gap));
}
"""
const CIRCLE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float charge;
uniform float time;
void fragment() {
	vec2 p = (UV - 0.5)*2.12;
	float r = length(p);
	float angle = atan(p.x,p.y+0.00001);
	float sweep = step(fract(angle/6.2831853+0.5),charge);
	float outer = 1.0-smoothstep(0.009,0.023,abs(1.0-r));
	float marks = step(0.91,cos(angle*36.0)) * (1.0-smoothstep(0.02,0.035,abs(0.94-r)));
	float lit = step(0.999,charge);
	float pulse = 0.5+0.5*cos(17.0*r-time*2.6);
	float inner = 1.0-smoothstep(0.019,0.031,abs(0.88-r));
	vec3 hue = mix(vec3(0.71,0.28,1.0),vec3(0.18,1.0,0.8),lit);
	ALBEDO = hue*(0.62+0.65*sweep+0.75*outer+0.55*marks);
	ALPHA = min(1.0,outer+marks+inner*(0.2+0.8*sweep)+
		(1.0-smoothstep(0.86,1.0,r))*(0.055+sweep*(0.1+0.075*pulse)));
}
"""
var _veil := ShaderMaterial.new()
var _rings: Array[ShaderMaterial] = []
var _cores: Array[Node3D] = []
var _stones: Array[Node3D] = []
var _gate := Node3D.new()
var _tracking := false
var _origin := Vector3.ZERO


func setup(r: WorldReader) -> void:
	name = "VoidBarrier"
	_gate.name = "Gate"
	add_child(_gate)
	_gate.position = SimPlane.to_3d(r.boss_door_center())
	_gate.rotation.y = SimPlane.yaw_of(r.boss_door_angle())
	var width := r.boss_door_width()
	var thick := r.boss_door_half_thickness()
	_gate.position -= _gate.basis.x * maxf(0.0, thick - 0.32)
	_frame(width, minf(thick, 0.32))
	_veil.shader = FxTextures.shader(VEIL)
	var field := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(width + 0.26, 3.25)
	field.mesh = sheet
	field.position.y = 1.54
	field.rotation.y = PI / 2.0
	field.material_override = _veil
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gate.add_child(field)
	var base := _pillar()
	var gem := _crystal()
	for room in r.pillar_rooms():
		var socket := MeshInstance3D.new()
		socket.name = "Pillar%d" % room
		socket.mesh = base
		socket.position = SimPlane.to_3d(r.floor_room(room).get_center())
		add_child(socket)
		var core := MeshInstance3D.new()
		core.mesh = gem
		socket.add_child(core)
		_cores.append(core)
		var ring := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * WorldReader.PILLAR_RADIUS * 2.12
		ring.mesh = plane
		ring.position.y = 0.047
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = FxTextures.shader(CIRCLE)
		ring.material_override = material
		socket.add_child(ring)
		_rings.append(material)


func _frame(width: float, depth: float) -> void:
	for side: float in [-1, 1]:
		var sill := Forge.new()
		var pivot := side * Z * (width * 0.5 + 0.24)
		sill.block(pivot + Y * 0.18, Vector3(depth * 2.0 + 0.5, 0.36, 0.67), ROCK)
		sill.block(pivot + Y * 0.36, Vector3(depth * 2.0 + 0.53, 0.05, 0.68), GOLD)
		sill.put(_gate, "Socket")
		for i in 4:
			var stone := Forge.new()
			var mid := pivot + Y * (0.78 + 0.7 * i)
			var tilt := Basis(X, side * (0.09 if i % 2 == 0 else -0.13))
			stone.block(mid, Vector3(depth * 2.0 + 0.26, 0.54, 0.56), ROCK, tilt)
			for face: float in [-1, 1]:
				var pin := mid + X * face * (depth + 0.13)
				stone.block(pin, Vector3(0.16, 0.39, 0.39), DARK, Basis(X, PI / 4.0))
				stone.oval(pin + X * face * 0.084, 0.32, 0.084, LILAC, Y, 1.4)
				if i == 3:
					stone.pole(pin, pin + Y * 0.73 - Z * side * 0.38, 0.18, ROCK, 0.012)
			_stones.append(stone.put(_gate, "Fragment"))


static func _pillar() -> ArrayMesh:
	var f := Forge.new()
	f.lathe(Vector3.ZERO, [[0, 0.7], [0.12, 0.7], [0.22, 0.54], [0.38, 0.46]], ROCK, Y, 8)
	f.disc(Y * 0.22, 0.56, 0.051, GOLD, Y, 0.67)
	f.lathe(Vector3.ZERO, [[0.35, 0.43], [0.71, 0.29], [1.41, 0.38], [1.6, 0.48]], DARK, Y, 6)
	for i in 6:
		var arm := X.rotated(Y, i * TAU / 6.0)
		var foot := arm * 0.48 + Y * 0.3
		var point := arm * 0.46 + Y * 1.57
		f.pole(foot, point, 0.135, ROCK, 0.088)
		f.pole(point, point + Y * 0.54 - arm * 0.12, 0.12, GOLD, 0.007, 0.67)
		f.pole(foot + arm * 0.12, point + arm * 0.09, 0.026, LILAC, 0.009)
	f.disc(Y * 1.54, 0.51, 0.086, GOLD, Y, 0.62)
	f.disc(Y * 1.63, 0.39, 0.054, LILAC, Y, 0.0, 0.78)
	return f.finish()


static func _crystal() -> ArrayMesh:
	var f := Forge.new()
	f.oval(Vector3.ZERO, 1.22, 0.32, Color("#6effea"), Y, 1.45)
	for i in 3:
		var p := X.rotated(Y, i * TAU / 3.0) * 0.45
		f.oval(p, 0.36, 0.08, LILAC, Y, 1.3)
	return f.finish()


func sync(r: WorldReader, rig: IsoRig) -> void:
	var t := 0.0 if ViewPrefs.reduced_motion else float(r.tick()) / 60.0
	var locks := Vector3.ZERO
	for i in _rings.size():
		var amount := r.pillar_charge(i)
		locks[i] = float(amount < 1.0)
		_rings[i].set_shader_parameter("charge", amount)
		_rings[i].set_shader_parameter("time", t)
		var core := _cores[i]
		core.position.y = 1.93 + 0.59 * amount + sin(t * 2.1 + i) * 0.06
		core.scale = Vector3.ONE * (0.36 + amount * 0.64)
		core.rotation.y = t * (0.6 + amount)
	for i in _stones.size():
		_stones[i].position.y = 0.047 * sin(t * 1.7 + i * 2.4)
	var progress := r.boss_door_progress()
	var opening := 0.0 if r.boss_door_sealed() else (1.0 if progress < 0.0 else progress)
	_veil.set_shader_parameter("time", t)
	_veil.set_shader_parameter("locks", locks)
	_veil.set_shader_parameter("dissolve", smoothstep(0.28, 0.87, opening))
	if r.pillar_pan() and not ViewPrefs.reduced_motion:
		if not _tracking:
			_origin = rig.position
			_tracking = true
		var weight := smoothstep(0.0, 0.31, opening) * (1.0 - smoothstep(0.69, 1.0, opening))
		rig.snap_to(_origin.lerp(_gate.position + Y, weight))
		rig.reveal_zoom = 1.0 + 0.36 * weight
	elif _tracking:
		rig.snap_to(_origin)
		rig.target = SimPlane.to_3d(r.player_pos())
		rig.reveal_zoom = 1.0
		_tracking = false
