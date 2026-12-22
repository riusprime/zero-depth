class_name DuelistAvatar
extends PlayerAvatar
## Reed (docs/art/concepts/characters-01/duelist.png, left pair). Local +X is forward,
## +Z the wearer's right. The Blade still drives the grip, lean, spin and hem lift.

const Scarf := preload("res://src/presentation/world_view/duelist_scarf.gd")
const TEAL := Color("#10516B")
const SCARF_LIGHT := 0.38
const COAT := Color("#30313A")
# The neck disappears into the wrap. One long corner of the mantle hangs by the left knee.
const NECK: Array[Vector3] = [
	Vector3(0.165, 0.631, 0),
	Vector3(0.124, 0.648, 0.12),
	Vector3(0, 0.678, 0.161),
	Vector3(-0.124, 0.652, 0.12),
	Vector3(-0.171, 0.65, 0),
	Vector3(-0.124, 0.654, -0.12),
	Vector3(0, 0.678, -0.161),
	Vector3(0.124, 0.65, -0.12),
]
const HEM: Array[Vector3] = [
	Vector3(0.21, 0.383, 0),
	Vector3(0.178, 0.259, 0.216),
	Vector3(0, 0.456, 0.268),
	Vector3(-0.167, 0.259, 0.21),
	Vector3(-0.216, 0.383, 0),
	Vector3(-0.17, 0.488, -0.189),
	Vector3(0, 0.442, -0.28),
	Vector3(0.171, 0.488, -0.191)
]
const HIP := Vector3.UP * HIP_Y

var _wrap: MeshInstance3D
var _coat: MeshInstance3D
var _tails := Scarf.new()


## A colour robe dyes the hat and mantle. The two full epic costumes already
## supply their own headgear and cloth. Keep their original rig.
static func wears(reader: WorldReader, look: Dictionary) -> bool:
	var build := reader.player_build()
	var epic_style := EpicRobeView.STYLES.has(look.get("style", &""))
	return build.has_blade and not build.has_gun and not epic_style


func setup() -> void:
	super.setup()
	var brim := hood.get_child(0) as MeshInstance3D
	brim.name = "ReedHat"
	brim.mesh = _hat()
	_hood_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_hood_mat.vertex_color_use_as_albedo = true
	runes.set_rune(0, Color.WHITE)
	face.mesh = _mask()
	var mask_mat := face.material_override as StandardMaterial3D
	mask_mat.albedo_color = Color("#12131A")
	mask_mat.metallic_specular = 0.05
	visor.position = Vector3(0.19, 0, 0)
	(visor.mesh as BoxMesh).size = Vector3(0.012, 0.094, 0.126)
	_wrap = _body_piece(self, _collar(), Vector3.ZERO, TEAL, false, "Scarf")
	_coat = _body_piece(self, _tunic(), Vector3.ZERO, COAT, false, "Tunic")
	_body_piece(self, _tails.mesh, Vector3.ZERO, TEAL, false, "Streamers")
	arms.idle_hands = [Vector3.ZERO, Vector3.ZERO]
	# Deep charcoal wool under the bright, overlapping mantle.
	for mat in body_materials:
		if mat.albedo_color == TEAL:
			# Preserve the signature teal under the warm hero light and after a hit flash.
			mat.emission = TEAL
			mat.emission_energy_multiplier = SCARF_LIGHT
			mat.set_meta(&"rest", [TEAL, SCARF_LIGHT])
		elif mat.albedo_color == HeroArms.CUFF_COLOR:
			mat.albedo_color = Color("#353944")
		elif mat.albedo_color == BOOT_COLOR:
			mat.albedo_color = Color("#414650")
		elif mat.albedo_color == LEG_COLOR:
			mat.albedo_color = Color("#272A34")
	for leg in legs:
		leg.scale = Vector3(0.90, 1, 0.75)
	_pose(0.0)
	_reset_springs()
	_rebuild_cloak()
	_drape(0.0)


func _build_cloak_rest() -> void:
	for i in CLOAK_SIDES:
		_top_rest.append(NECK[i] - HIP)
		_spring_rest.append(HEM[i] - HIP)
		_spring_pos.append(Vector3.ZERO)
		_spring_vel.append(Vector3.ZERO)
		_spring_target.append(Vector3.ZERO)


func _pose(dt: float) -> void:
	super._pose(dt)
	hood.position = Vector3(0.01, 0.836 - HIP_Y, 0)
	# Tilt with the swing, but keep the projecting brim clear of the visor.
	hood.rotation.z = (hood.rotation.z + HOOD_TILT) * 0.65 + 0.015
	if _wrap == null:
		return
	var xf := _cloak_frame()
	_wrap.transform = xf
	_coat.transform = xf
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var sway := sin(_phase) * _walk * side
		# Keep both boots planted and separated through the small breathing dip.
		if stride == null:
			legs[i].rotation.x *= -smoothstep(0.012, 0.12, absf(_pelvis.position.y - HIP_Y))
		arms.idle_hands[i] = Vector3(
			0.005 + 0.055 * sway - 0.11 * _dash, -0.123 + 0.034 * absf(sway), side * 0.245
		)


## The low left folds straddle the wrist. Keep the slit centred on the
## moving sleeve so the trailing cloth can't pull through a resting glove.
func _step_springs(dt: float, accel: Vector3) -> void:
	super._step_springs(dt, accel)
	if arms.idle_hands.is_empty() or arms.on_grip(0):
		return
	var xf := _cloak_frame()
	var inverse := xf.affine_inverse()
	var wrist := arms.idle_hands[0]
	for i in range(1, 4):
		var p := inverse * _spring_pos[i]
		var side := signf(HEM[i].x)
		var gap := (p.x - wrist.x) * side
		if i == 2:
			p.x = clampf(p.x, wrist.x - 0.025, wrist.x + 0.025)
			p.z = maxf(p.z, 0.28)
		elif gap < 0.142:
			p.x += side * (0.142 - gap)
		_spring_pos[i] = xf * p


func advance(delta: float) -> void:
	super.advance(delta)
	if _wrap != null and delta > 0.0:
		_drape(minf(delta, 0.05))


func _drape(dt: float) -> void:
	# The dark inner layer follows the outer hem with less travel.
	var lag := Vector3.ZERO
	for i in CLOAK_SIDES:
		lag += _spring_pos[i] - _spring_target[i]
	lag /= CLOAK_SIDES
	_coat.position += lag * 0.21
	_coat.scale = Vector3(1 + _dash * 0.08, 1 - _slump * 0.4, 1 + _dash * 0.12)
	_tails.advance(dt, _t, _wrap.transform, _vel_s, _slump, ViewPrefs.reduced_motion)


## A low, skewed folded roof. Separate top, lip and inside facets give the brim
## real thickness. From above the front fold is both higher and shorter than the back.
static func _hat() -> ArrayMesh:
	var apex := Vector3(-0.076, 0.398, -0.132)
	var rim := [
		Vector3(0.285, 0.183, -0.019),
		Vector3(0.012, -0.029, 0.482),
		Vector3(-0.397, 0.01, 0.125),
		Vector3(-0.006, 0.083, -0.472),
		Vector3(0.154, 0.139, -0.288),
	]
	var lip := Vector3.DOWN * 0.014
	var tris := []
	for i in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		tris.append([apex, a, b])
		tris.append([a, a + lip, b])
		tris.append([a + lip, b + lip, b])
		tris.append([apex + lip, b + lip, a + lip])
	return _shell(tris)


## Clockwise seen from outside. The inside of the folded brim is concave.
static func _shell(tris: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t: Array in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var normal := (c - a).cross(b - a).normalized()
		st.set_color(Color(0.13, 0.13, 0.17) if normal.y < -0.1 else Color.WHITE)
		st.set_normal(normal)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
	return st.commit()


static func _mask() -> ArrayMesh:
	var top := _section(0.182, 0.123, 0.174)
	# Tuck the high side of the mask up into the slanted roof.
	top[4].y = 0.152
	top[5].y = 0.212
	top[6].y = 0.212
	top[7].y = 0.19
	var cheek := _section(0.185, -0.06, 0.19)
	var chin := _section(0.133, -0.168, 0.146)
	# Flat face, angled temples and a jaw tucked into the scarf.
	for i in [0, 7]:
		top[i].x = 0.184
		cheek[i].x = 0.184
		cheek[i].y = -0.106
	return _solid([top, cheek, chin], Vector3.ZERO)


static func _collar() -> ArrayMesh:
	var upper := _section(0.203, 0.746, 0.198)
	var lower := _section(0.20, 0.625, 0.195)
	for ring: Array in [upper, lower]:
		for i in ring.size():
			var v: Vector3 = ring[i]
			v.y -= maxf(0, v.x) * 0.18
			ring[i] = v - HIP
	# A shallow V in the wrap follows the front seam of the mantle.
	for ring: Array in [upper, lower]:
		ring.insert(0, Vector3(0.218, ring[0].y - 0.025, 0))
	return _solid([upper, lower], Vector3.UP * 0.24)


static func _tunic() -> ArrayMesh:
	var neck := _section(0.108, 0.25, 0.118)
	var skirt := _section(0.178, -0.231, 0.205)
	return _solid([neck, skirt], Vector3.ZERO)


## Broad planar front and back with clipped corners.
static func _section(x: float, y: float, z: float) -> Array[Vector3]:
	return [
		Vector3(x, y, z * 0.67),
		Vector3(x * 0.42, y, z),
		Vector3(-x * 0.49, y, z),
		Vector3(-x, y, z * 0.65),
		Vector3(-x, y, -z * 0.65),
		Vector3(-x * 0.49, y, -z),
		Vector3(x * 0.42, y, -z),
		Vector3(x, y, -z * 0.67),
	]


static func _solid(sections: Array, centre: Vector3) -> ArrayMesh:
	var tris := []
	for j in range(1, sections.size()):
		var hi: Array = sections[j - 1]
		var lo: Array = sections[j]
		for i in hi.size():
			var k := (i + 1) % hi.size()
			tris.append([hi[i], hi[k], lo[i]])
			tris.append([hi[k], lo[k], lo[i]])
	for cap: Array in [sections.front(), sections.back()]:
		for i in range(1, cap.size() - 1):
			tris.append([cap[0], cap[i], cap[i + 1]])
	return AvatarBase.flat_mesh(tris, centre)
