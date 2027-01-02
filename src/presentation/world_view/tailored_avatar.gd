extends PlayerAvatar
## Shared tailoring for the Summoner and Engineer. The coat is in the turning hip
## frame. Its eight hem springs live in the stationary player frame as usual.
## Local +X is forward, +Z is the wearer's right. Heights are measured from the floor.

const HIP := Vector3.UP * HIP_Y
const INK := Color("#282731")
const FLOURISH_TIME := 2.4

var torso: Node3D
var gesture := FLOURISH_TIME
var channel := 0.0
var recall := 0.0
var cast_side := 1
var _in_combat := false
var _holding := false
var _returning := false
var _throw_angle := -1
var _cloth := SurfaceTool.new()


func setup() -> void:
	super.setup()
	runes.set_rune(0, Color.WHITE)
	torso = Node3D.new()
	torso.name = "Costume"
	add_child(torso)
	_hood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	(face.material_override as StandardMaterial3D).albedo_color = Color("#10131A")
	(cloak.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	for mat in body_materials:
		if mat.albedo_color == LEG_COLOR:
			mat.albedo_color = INK
		elif mat.albedo_color == BOOT_COLOR:
			mat.albedo_color = Color("#625B5B")
	for leg in legs:
		# Keep the sole at ground level, with more shin showing above a low boot.
		var shin := leg.get_child(0) as Node3D
		var boot := leg.get_child(1) as Node3D
		shin.scale.y = 1.12
		shin.position.y *= 1.12
		boot.scale.y = 0.6
		boot.position.y = -LEG_LEN + 0.045
		leg.scale = Vector3(0.86, 1, 0.68)
		leg.position.z *= 0.87
	_tailor()
	_pose(0.0)
	_reset_springs()
	_rebuild_cloak()


## Only the Summoner's and Engineer's small fittings. The materials are
## already per-piece. Their rest emission and flashing remain independent.
func _body_piece(
	parent: Node3D, mesh: Mesh, at: Vector3, c: Color, vertex_colors := false, piece_name := ""
) -> MeshInstance3D:
	var piece := super._body_piece(parent, mesh, at, c, vertex_colors, piece_name)
	if ArtLayers.has(ArtLayers.ACTORS):
		var mat := piece.material_override as StandardMaterial3D
		match piece_name:
			"Setting", "Vent", "Bearing", "Axle", "Link", "Knuckle", "Spanner", "Crescent":
				mat.metallic = 0.29
				mat.roughness = 0.53
			"Diamond", "Echo0", "Echo1", "Inlay":
				mat.roughness = 0.28
				mat.metallic_specular = 0.69
	return piece


## A visual gesture on the model, independent of input, weapons or skill state.
func play_flourish() -> void:
	_in_combat = false
	_holding = false
	_returning = false
	_throw_angle = -1
	gesture = 0.0


## A short command, followed by a held pose while steering or building.
## Repeated casts can follow through before the next windup.
func command(held: bool, pulse: bool, returning: bool, throw_angle := -1) -> void:
	_in_combat = true
	_holding = held
	_returning = returning
	if pulse and (gesture >= 1.46 or throw_angle >= 0):
		_throw_angle = throw_angle
		gesture = 0.0
		cast_side = -cast_side


func _tailor() -> void:
	pass


func _animate(_dt: float) -> void:
	pass


func _pose(dt: float) -> void:
	# While commanding a familiar or placing a glyph, turn the torso to
	# the aim. Keep the legs free to follow travel and release on a dash.
	var kit_aim := _face_aim
	var cursor_yaw := _aim_yaw
	if _in_combat and not _dashing and (_holding or gesture < 1.46):
		_face_aim = true
		if _throw_angle >= 0 and gesture < 1.46:
			_aim_yaw = SimPlane.yaw_of(_throw_angle)
	super._pose(dt)
	_aim_yaw = cursor_yaw
	_face_aim = kit_aim
	if torso == null:
		return
	gesture = (
		FLOURISH_TIME if _dead else minf(FLOURISH_TIME, gesture + dt * (5.0 if _in_combat else 1.0))
	)
	channel = move_toward(channel, float(_holding and not _dead), dt * 6.0)
	recall = move_toward(recall, float(_returning and not _dead), dt * 9.0)
	if stride == null:
		for leg in legs:
			leg.rotation.x *= -smoothstep(0.012, 0.12, absf(_pelvis.position.y - HIP_Y))
	torso.transform = _cloak_frame().translated_local(-HIP)
	hood.rotation.z += HOOD_TILT
	_animate(dt)


func _head(shell: Mesh, mask: Mesh, eye_at: Vector3, eye_size: Vector2) -> void:
	(hood.get_child(0) as MeshInstance3D).mesh = shell
	face.mesh = mask
	var core := Color("#00BFE3")
	_visor_mat.albedo_color = core.darkened(0.65)
	_visor_mat.emission = core
	visor.position = eye_at
	(visor.mesh as BoxMesh).size = Vector3(0.012, eye_size.y, eye_size.x)


## Front, diagonal, side, diagonal, back. Reflect the remaining three folds.
func _cut(neck: Array[Vector3], hem: Array[Vector3]) -> void:
	for i in CLOAK_SIDES:
		var k := mini(i, CLOAK_SIDES - i)
		var mirror := Vector3(1, 1, 1 if i <= 4 else -1)
		_top_rest.append(neck[k] * mirror - HIP)
		_spring_rest.append(hem[k] * mirror - HIP)
		_spring_pos.append(Vector3.ZERO)
		_spring_vel.append(Vector3.ZERO)
		_spring_target.append(Vector3.ZERO)


func _rebuild_cloak() -> void:
	if fabric != null:
		super._rebuild_cloak()
		return
	if torso == null:
		return
	var hem: Array[Vector3] = []
	var top: Array[Vector3] = []
	var inv := torso.transform.affine_inverse()
	for i in CLOAK_SIDES:
		var rest := _spring_rest[i] + HIP
		var p := inv * _spring_pos[i]
		# Keep the long coat clear of the legs in a sharp turn. Loose cloth
		# can stream further out than in, and lifts as it swings sideways.
		var radial := Vector3(rest.x, 0, rest.z).normalized()
		p += radial * maxf(0, (rest - p).dot(radial) - 0.048)
		p.y += (_spring_pos[i] - _spring_target[i]).length_squared() * 1.6
		p.y = maxf(p.y, 0.045 + _slump * 0.22)
		top.append(_top_rest[i] + HIP)
		hem.append(p)
	_place_back_rune(_cloak_frame(), torso.transform * top[4], torso.transform * hem[4])
	cloak.transform = torso.transform
	_cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sew(top, hem)
	_cloak_mesh.clear_surfaces()
	_cloth.commit(_cloak_mesh)
	_cloth.clear()


func _sew(_top: Array[Vector3], _hem: Array[Vector3]) -> void:
	pass


func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_cloth.set_color(color)
	_facet(a, b, d)
	_facet(b, c, d)


func _facet(a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(Vector3(a.x + b.x + c.x, 0, a.z + b.z + c.z)) < 0:
		normal = -normal
		var swap := b
		b = c
		c = swap
	_cloth.set_normal(normal)
	_cloth.add_vertex(a)
	_cloth.add_vertex(b)
	_cloth.add_vertex(c)


## Join corresponding corners of convex cross sections, closing both ends.
static func _loft(rings: Array) -> ArrayMesh:
	var tris := []
	var middle := Vector3.ZERO
	for j in rings.size():
		var hi: Array = rings[j]
		for p: Vector3 in hi:
			middle += p
		if j == 0:
			continue
		var lo: Array = rings[j - 1]
		for i in hi.size():
			var k := (i + 1) % hi.size()
			tris.append([hi[i], hi[k], lo[i]])
			tris.append([hi[k], lo[k], lo[i]])
	for cap: Array in [rings.front(), rings.back()]:
		for i in range(1, cap.size() - 1):
			tris.append([cap[0], cap[i], cap[i + 1]])
	return AvatarBase.flat_mesh(tris, middle / (rings.size() * rings[0].size()))


## Shield with a flat face, clipped temples and a recessed, pointed chin.
static func _shield(x: float, brow: Vector2, cheek: Vector2, chin: float) -> ArrayMesh:
	var rim := [
		Vector3(x, brow.y, brow.x),
		Vector3(x, cheek.y, cheek.x),
		Vector3(x, chin, 0),
		Vector3(x, cheek.y, -cheek.x),
		Vector3(x, brow.y, -brow.x)
	]
	var seat := []
	for p: Vector3 in rim:
		seat.append(Vector3(0, p.y * 0.74, p.z * 0.82))
	return _loft([rim, seat])


static func _box(x: float, y: float, z: float) -> Array[Vector3]:
	return [Vector3(x, y, z), Vector3(-x, y, z), Vector3(-x, y, -z), Vector3(x, y, -z)]


static func _pivot(parent: Node3D, at: Vector3, label: String) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	parent.add_child(joint)
	joint.position = at
	return joint


static func _beat(t: float, start: float, peak: float, end: float, rest: float) -> float:
	return smoothstep(start, peak, t) - smoothstep(end, rest, t)
