extends Node3D
## Swept brass exhausts hinged under the cowl. The vents, steam and body
## pressure use the same local axes even while the poncho twists in a combo.
const Cut := preload("heroes/cut.gd")
const RELEASE := 0.4
const MOUTH := Vector3(-0.039, 0.006, 0.308)
const SIDES := [-1.0, 1.0]

# Only mesh data is shared. Each viewport has its own moving hinges and fire.
static var _dies: Array[Mesh] = []
var warning := false
var spill := 0.0
var exhale := 0.0
var spent := false
var release_left := 0.0
var brace := 0.0
var lean := 0.0
var _ports: Array[Node3D] = []
var _fire := StandardMaterial3D.new()
var _time := 0.0
var _lift := 0.0
var _hot := false
var _stress := 0.0
var _stall_left := 0.0


func _init() -> void:
	name = "VentCollar"
	visible = false
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.vertex_color_is_srgb = true
	enamel.roughness = 0.57
	_fire.vertex_color_use_as_albedo = true
	_fire.vertex_color_is_srgb = true
	_fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fire.disable_fog = true
	for k in 2:
		var port := Node3D.new()
		port.position = Vector3(-0.016, 0.216, 0.156 * SIDES[k])
		add_child(port)
		_ports.append(port)
		if _dies.size() <= k * 2:
			_forge(SIDES[k])
		for j in 2:
			var piece := MeshInstance3D.new()
			piece.mesh = _dies[k * 2 + j]
			piece.material_override = enamel if j == 0 else _fire
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			port.add_child(piece)


## Cold folds away. The final marked tier reveals the ribs, then the
## HUD's actual danger window raises the vents even between light pulses.
func set_state(s: Dictionary, release: bool, dead: bool) -> void:
	var tier := HeatLooks.tier_of(s)
	_hot = tier == HeatLooks.TIER_OVERCLOCK
	spent = tier == HeatLooks.TIER_OVERHEAT
	warning = _hot and s["can_stall"] and s["heat"] >= s["perfect_from"]
	_stress = HeatLooks.glow_share(s) if warning else 0.0
	if spent:
		_stall_left = float(s["stall"]) / maxf(1.0, s["stall_total"])
		release_left = 0.0
	elif release:
		release_left = RELEASE
	if dead or s.is_empty():
		_hot = false
		warning = false
		spent = false
		release_left = 0.0
		_lift = 0.0
	advance(0.0)


func advance(dt: float) -> void:
	spill = 0.0
	exhale = 0.0
	brace = 0.0
	lean = 0.0
	release_left -= dt
	if release_left < 0.00001:
		release_left = 0.0
	var released := release_left > 0.0
	visible = _hot or spent or released
	if not visible:
		_lift = 0.0
		_time = 0.0
		return

	var calm := ViewPrefs.reduced_motion
	_time += dt
	var effort := 0.5 - 0.5 * cos(_time * 9.0)
	var opening := 0.39
	var fire := Color("#FF6A23")
	if warning:
		spill = 0.88 if calm else 0.73 + effort * 0.27
		opening = 0.95 if calm else 0.88 + 0.12 * effort
		fire = Color("#FFBD42").lerp(Color("#FFF1BB"), _stress)
		if not calm:
			brace = 0.16 + 0.14 * effort
			lean = 0.05 + 0.05 * effort
	if spent:
		exhale = 0.40 if calm else smoothstep(0.65, 1.0, _stall_left)
		spill = -0.75 if calm else -0.87 * smoothstep(0.0, 0.39, _stall_left)
		fire = Color("#545560").lerp(Color("#ABCFD8"), exhale)
		opening = 0.07
		if not calm:
			brace = 0.44 + 0.53 * exhale
			lean = 0.14 + 0.13 * exhale
	if released:
		var u := 1.0 - release_left / RELEASE
		var decay := 1.0 - smoothstep(0.30, 1.0, u)
		opening = 0.90 if calm else (0.25 + 0.75 * decay)
		spill = 0.57 * (1.0 - smoothstep(0.0, 0.46, u))
		fire = Color("#9ED5EE").lerp(Color("#FFE391"), 1.0 - smoothstep(0.05, 0.53, u))
		if not calm:
			# Set the weight into both feet, spring up, then settle.
			brace = (0.5 + 0.5 * smoothstep(0.0, 0.11, u)) * (1.0 - smoothstep(0.14, 0.53, u))
			lean = (0.17 * brace - 0.12 * smoothstep(0.11, 0.33, u)) * decay
	_fire.albedo_color = fire
	_lift = opening if calm else move_toward(_lift, opening, dt * (16.0 if released else 6.8))
	for k in 2:
		var port := _ports[k]
		port.rotation.x = SIDES[k] * (0.49 - 0.76 * _lift)
		port.scale.z = 0.84 + 0.21 * _lift


## World-space source for a pressure jet, just beyond the last hot aperture.
func nozzle(k: int) -> Vector3:
	return _ports[k].global_transform * Vector3(MOUTH.x, MOUTH.y, MOUTH.z * SIDES[k])


func exhaust(k: int) -> Vector3:
	var d := global_basis * Vector3(-0.23, 0.0, SIDES[k])
	return Vector3(d.x, 0.0, d.z).normalized()


## Diamond-cut cross section with a raised keel, swept back as it tapers.
static func _rim(side: float, z: float, width: float, h: float) -> Array:
	var ring := []
	for p: Vector2 in [
		Vector2(0, 1),
		Vector2(0.8, 0.68),
		Vector2(1, -0.07),
		Vector2(0.56, -0.78),
		Vector2(-0.64, -0.78),
		Vector2(-1, -0.07),
		Vector2(-0.81, 0.68)
	]:
		ring.append(Vector3(-0.13 * z + p.x * width, z * 0.018 + p.y * h, z * side))
	return ring


static func _forge(side: float) -> void:
	var metal := Cut.new()
	var hot := Cut.new()
	var bronze := Color("#BD7E41")
	var ink := Color("#302937")
	metal.shell(
		[
			_rim(side, 0.012, 0.081, 0.054),
			_rim(side, 0.073, 0.145, 0.079),
			_rim(side, 0.092, 0.141, 0.077),
			_rim(side, 0.258, 0.104, 0.060),
			_rim(side, 0.281, 0.103, 0.059),
			_rim(side, 0.303, 0.085, 0.049)
		],
		[ink, bronze, ink, bronze, ink],
		Color("#584358")
	)
	# Two raked vents in the roof of each shoulder, with an unbroken
	# bronze lip. The open end tapers around a recessed glowing throat.
	for lane: float in [-1, 1]:
		var inner := _rim(side, 0.107, 0.138, 0.081)
		var outer := _rim(side, 0.243, 0.109, 0.067)
		var edge := 1 if lane > 0 else 6
		var a: Vector3 = inner[0].lerp(inner[edge], 0.21)
		var b: Vector3 = inner[0].lerp(inner[edge], 0.85)
		var c: Vector3 = outer[0].lerp(outer[edge], 0.72)
		var d: Vector3 = outer[0].lerp(outer[edge], 0.29)
		hot.quad(a, b, c, d, Vector3.ZERO, Color.WHITE)
		hot.tri(b, c, (outer[edge] + inner[edge]) * 0.5, Vector3.ZERO, Color("#FF6E36"))
	hot.shell([_rim(side, 0.297, 0.071, 0.032), _rim(side, MOUTH.z, 0.067, 0.030)], [Color.WHITE])
	_dies.append(metal.mesh())
	_dies.append(hot.mesh())
