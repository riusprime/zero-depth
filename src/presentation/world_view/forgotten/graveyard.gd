extends Node3D
## Loose cloth, split pilgrim masks and ruined tools. Everything here is
## scenery. The physical barriers belong to the simulation.

const Forge := preload("../device_forge.gd")
const Energy := preload("energy_ball.gd")
const INK := Color("#20192F")
const TRIM := Color("#C79663")
const STEEL := Color("#696588")
const BONE := Color("#D9CAAC")
const LILAC := Color("#C89AFD")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PH := WorldReader.FORGOTTEN_PHASE
const SEAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float time;
uniform float seal;
uniform float strength;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float y = p.y;
	float border = 1.0-smoothstep(0.8,1.0,abs(p.x));
	float thread = sin(9.0*p.x+time) * sin(7.0*y-time*2.0);
	float veil = sin(16.0*p.x+thread*2.0+time*0.61);
	float folded = 1.0 - abs(p.x);
	float front = folded - seal*1.14;
	float edge = exp(-24.0*abs(front));
	float hem = exp(-13.0*abs(1.0-y));
	float needles = pow(max(0.0,veil), 9.0);
	float raised = 1.0-smoothstep(0.0,0.12,front);
	float body = raised * smoothstep(-1.0,-0.5,y)*seal;
	ALBEDO = vec3(0.095,0.019,0.22) + vec3(0.57,0.19,1.05) * (edge*seal+0.32*veil+1.6*hem);
	ALBEDO += vec3(0.69,0.47,1.0) * (edge*seal+hem*0.76+needles*0.36);
	ALPHA = strength*border*clamp(body*(0.62+needles*0.36+edge)+hem*1.55,0.0,1.0);
}
"""
var rests: Array[Vector3] = []
var _shrouds: Array[Node3D] = []
var _seams: Array[ShaderMaterial] = []
var _masks: Array[Node3D] = []
var _flags: Array[MeshInstance3D] = []
var _focus := Vector2.INF


func setup(z: Dictionary) -> void:
	name = "Graveyard"
	for door in z.doors:
		_threshold(door)
	for k in 3:
		var shroud := Node3D.new()
		shroud.name = "Remains%d" % k
		add_child(shroud)
		_shrouds.append(shroud)
		_remains(shroud, k)
	_place(z)


func _place(z: Dictionary) -> void:
	_focus = z.spawn
	var axis: Vector2 = z.doors[0]["in"]
	var nearest := INF
	for door in z.doors:
		var distance := _focus.distance_squared_to(door.pos)
		if distance < nearest:
			axis = door["in"]
			nearest = distance
	var bounds: Rect2 = z.rect.grow(-1.05)
	rests.clear()
	for k in 3:
		var dir := axis.rotated([0.22, 2.01, -1.89][k])
		var pos: Vector2 = (_focus + dir * [2.63, 2.78, 2.42][k]).clamp(bounds.position, bounds.end)
		var n := _shrouds[k]
		n.position = SimPlane.to_3d(pos, 0.019)
		n.rotation.y = (_focus - pos).angle()
		rests.append(n.position + SimPlane.to_3d((_focus - pos).normalized() * 0.32))


func sync(r: WorldReader, z: Dictionary) -> void:
	if _focus != z.spawn:
		_place(z)
	var t := 0.0 if ViewPrefs.reduced_motion else float(r.tick()) / 60.0
	var seal := 1.0 if z.sealed else 0.0
	if z.phase == PH.INTRO:
		seal = smoothstep(0.0, 24.0, z.elapsed)
	elif z.phase == PH.REVEAL:
		seal = 1.0 - smoothstep(WorldReader.SOUL_REVEAL - 18.0, WorldReader.SOUL_REVEAL, z.elapsed)
	var waiting: bool = z.phase == PH.WAIT
	for k in _seams.size():
		var ink := _seams[k]
		_flags[k].visible = z.phase != PH.CLEAR
		ink.set_shader_parameter("strength", 0.86 if waiting else 1.0)
		ink.set_shader_parameter("seal", seal)
		ink.set_shader_parameter("time", t)
		var mask := _masks[k]
		mask.visible = waiting or (z.phase == PH.INTRO and z.elapsed < 22)
		if mask.visible:
			mask.position.y = 0.94 + 0.062 * sin(t * 2.3)
			mask.scale = Vector3.ONE * maxf(0.015, 1.0 - seal)


func _threshold(door: Dictionary) -> void:
	var gate := Node3D.new()
	gate.name = "AshenThreshold"
	add_child(gate)
	var axis: Vector2 = door["in"]
	gate.position = SimPlane.to_3d(door.pos + axis * door.depth * 0.41, 0.027)
	gate.rotation.y = axis.angle()
	var veil := QuadMesh.new()
	veil.size = Vector2(door.width + 0.18, 1.92)
	var ink := ShaderMaterial.new()
	ink.shader = FxTextures.shader(SEAM)
	_seams.append(ink)
	var flag := Energy.piece(gate, veil, ink)
	flag.rotation.y = -PI * 0.5
	flag.position.y = 0.962
	_flags.append(flag)
	var marker := Node3D.new()
	gate.add_child(marker)
	marker.position.y = 0.95
	_masks.append(marker)
	var f := Forge.new()
	# Two displaced bone halves, an open zigzag and a single slit.
	for side: float in [-1, 1]:
		var root := Z * side * 0.143 + Y * (0.02 if side > 0.0 else -0.035)
		f.block(root + Y * 0.136, Vector3(0.1, 0.18, 0.232), BONE, Basis(X, side * -0.23))
		f.block(
			root - X * 0.047 + Y * 0.01, Vector3(0.03, 0.032, 0.218), LILAC, Basis(X, -side * 0.17)
		)
		f.block(root - Y * 0.127, Vector3(0.07, 0.186, 0.18), STEEL, Basis(X, side * -0.4))
		f.pole(
			root + Y * 0.13 + Z * side * 0.104,
			root + Y * 0.38 + Z * side * 0.23,
			0.051,
			TRIM,
			0.002,
			0.56
		)
	f.oval(X * -0.077 + Y * 0.012, 0.11, 0.028, LILAC, Y, 2.8)
	f.put(marker, "SplitMask")
	var lintel := Forge.new()
	for side: float in [-1, 1]:
		var root: Vector3 = Z * side * (door.width * 0.5 - 0.09)
		lintel.block(root + Y * 0.135, Vector3(0.28, 0.27, 0.16), INK)
		lintel.block(root + Y * 0.266, Vector3(0.31, 0.048, 0.19), TRIM)
		lintel.oval(root + Y * 0.43, 0.37, 0.082, LILAC, Y, 0.36)
		for j in 3:
			var p := root - Z * side * (0.12 + 0.17 * j)
			lintel.block(p, Vector3(0.28 - 0.049 * j, 0.037, 0.067), STEEL, Basis(Y, -0.6 * side))
	lintel.put(gate, "Seam")
	var robes := Node3D.new()
	gate.add_child(robes)
	robes.position = X * 0.9 + Z * (door.width * 0.5 + 0.36)
	robes.rotation.y = 0.32
	robes.scale = Vector3.ONE * 0.82
	_cloth(robes, Color("#795B83"))


func _remains(parent: Node3D, k: int) -> void:
	var dye: Color = [Color("#775364"), Color("#374A60"), Color("#625380")][k]
	_cloth(parent, dye)
	var f := Forge.new()
	# Cowl, buried faceplate, folded arms and cold bronze cuffs.
	f.lathe(
		X * 0.31 + Y * 0.136,
		[[-0.22, 0.16], [-0.11, 0.276], [0.12, 0.233], [0.188, 0.15]],
		dye,
		X,
		9
	)
	f.disc(X * 0.505 + Y * 0.15, 0.164, 0.028, INK, X)
	f.oval(Vector3(0.52, 0.175, 0.005), 0.237, 0.076, BONE, Z)
	f.block(Vector3(0.54, 0.212, 0.0), Vector3(0.052, 0.032, 0.204), INK)
	for side: float in [-1, 1]:
		var arm := Vector3(0.09, 0.092, 0.25 * side)
		var wrist := Vector3(0.35 + 0.14 * side, 0.069, 0.44 * side)
		f.pole(arm, wrist, 0.134, dye, 0.081)
		f.pole(wrist, wrist + X * 0.073, 0.089, TRIM, 0.078, 0.65)
		f.pole(wrist + X * 0.071, wrist + X * 0.24, 0.066, STEEL, 0.04, 0.52)
	if k == 0:
		var a := Vector3(-0.88, 0.069, -0.73)
		var b := Vector3(0.12, 0.091, -0.57)
		var c := Vector3(0.91, 0.089, -0.84)
		f.pole(a, b, 0.039, TRIM)
		f.pole(b + X * 0.165, c, 0.043, TRIM)
		f.lathe(c, [[-0.14, 0.09], [0.0, 0.061], [0.088, 0.122]], STEEL, X, 7, 0.71)
		f.oval(c + X * 0.159, 0.28, 0.072, Color("#B19AB4"), X)
	elif k == 1:
		var at := Vector3(-0.12, 0.11, 0.49)
		var axis := Vector3(0.16, 1.0, 0.31).normalized()
		f.lathe(
			at,
			[[-0.027, 0.448], [0.029, 0.456], [0.079, 0.206], [0.046, 0.045]],
			TRIM,
			axis,
			10,
			0.76
		)
		f.disc(at + axis * 0.082, 0.379, 0.063, STEEL, axis, 0.65)
		f.oval(at + axis * 0.126, 0.212, 0.123, TRIM, axis)
		f.block(at + axis * 0.123, Vector3(0.69, 0.03, 0.038), INK, Basis(Y, 0.26))
	else:
		f.block(Vector3(-0.29, 0.061, -0.64), Vector3(0.92, 0.07, 0.16), STEEL, Basis(Y, 0.13), 0.6)
		f.block(Vector3(0.167, 0.099, -0.696), Vector3(0.065, 0.1, 0.42), TRIM, Basis(Y, -0.18))
		f.pole(Vector3(0.15, 0.088, -0.703), Vector3(0.51, 0.074, -0.764), 0.05, INK)
	for j in 6:
		var v := X.rotated(Y, 1.43 + j * 1.71 + k) * (.72 + 0.084 * j)
		f.block(
			v + Y * 0.031,
			Vector3(0.045 + j * 0.012, 0.048, 0.058),
			STEEL if j % 3 else TRIM,
			Basis(Y, float(j))
		)
	f.put(parent, "BrokenEquipment")


## Each strip fans away from the head, alternating high and low folds.
func _cloth(parent: Node3D, dye: Color) -> void:
	var f := Forge.new()
	for i in range(-4, 5):
		var length := 1.06 + 0.095 * cos(i * 3.1)
		var rotation := Basis(Y, i * 0.102) * Basis(Z, 0.054 + 0.016 * absf(i))
		var at := rotation * (-X * length * 0.35) + Y * (0.12 + 0.035 * cos(3 * i))
		f.block(at, Vector3(length, 0.087, 0.264), dye.lightened(0.065 * abs(i % 2)), rotation)
		if abs(i) == 4 or i == 0:
			f.block(at + Y * 0.049, Vector3(length * 0.92, 0.022, 0.03), TRIM, rotation)
		f.block(
			at - rotation.x * (length * 0.408) + Y * 0.044,
			Vector3(0.034, 0.021, 0.166),
			STEEL,
			rotation
		)
	f.put(parent, "AbandonedMantle")
