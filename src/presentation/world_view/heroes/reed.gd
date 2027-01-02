extends DuelistAvatar
## The long point of the diagonal wrap, the scarf knot and the low corner
## of the hat hang on the same side of the sword arm.
const Cut := preload("cut.gd")
const GOLD := Color("#DB9E47")
const DEEP := Color("#113939")
const REEF := Color("#1C565B")
const SHADE := Color("#20202F")

var display_guard := false


func _pose(dt: float) -> void:
	super._pose(dt)
	if display_guard:
		arms.idle_hands[0] = Vector3(0.073, -0.022, 0.287)


func setup() -> void:
	super.setup()
	_fit(0.113)
	_dyed(hood.get_child(0), _folded_hat())
	var mask := Cut.new()
	mask.turn(
		[
			Vector4(-0.177, 0.091, 0.099, 0.023),
			Vector4(-0.075, 0.168, 0.151, 0.009),
			Vector4(0.111, 0.181, 0.173, 0)
		],
		[Color.WHITE],
		8,
		0.58
	)
	face.mesh = mask.mesh()
	Cut.visor(self, Vector3(0.186, 0.011, 0), Vector2(0.134, 0.056))
	_dyed(_wrap, _winding())
	var wrap := _wrap.material_override as StandardMaterial3D
	wrap.emission = Color("#10515D")
	wrap.emission_energy_multiplier = 0.42
	wrap.set_meta(&"rest", [wrap.emission, 0.42])
	_dyed(_coat, _layers())
	var pin := Cut.new()
	pin.pin(Vector3.ZERO, Vector3.RIGHT * 0.027, 0.044, GOLD, 6, 0.23)
	pin.attach(self, _wrap, "ReedPin", Vector3(0.208, 0.197, -0.057)).rotation.y = 0.32
	_gloves()
	Cut.finish_cloth(self)
	_rebuild_cloak()


func _dyed(part: MeshInstance3D, model: ArrayMesh) -> void:
	part.mesh = model
	var mat := part.material_override as StandardMaterial3D
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic_specular = 0.09
	mat.roughness = 0.94


func _dye_hood() -> void:
	# Its dye is already baked into the hat's vertices. The source stays
	# white even if a stage shader currently dresses the mesh.
	if _wrap != null:
		(hood.get_child(0) as MeshInstance3D).mesh = _folded_hat()
	_hood_mat.albedo_color = Color.WHITE


func _folded_hat() -> ArrayMesh:
	var hat := Cut.new()
	var apex := Vector3(-0.074, 0.393, 0.084)
	var rim := [
		Vector3(0.297, 0.173, -0.096),
		Vector3(0.241, 0.132, 0.216),
		Vector3(0.009, -0.017, 0.431),
		Vector3(-0.354, 0.007, 0.186),
		Vector3(-0.393, 0.066, -0.139),
		Vector3(-0.009, 0.161, -0.441)
	]
	# The bound edge stays dark against fire. Keep the gold inlay above
	# the binding so a glint cannot merge the lit fold into the face.
	var lip := Vector3.DOWN * 0.021
	var binding := SHADE.lerp(cloak_color, 0.14)
	# A small pitched crown breaks the uninterrupted slope of the brim.
	var fold := Vector3(0.0, -0.041, 0.0)
	for i in rim.size():
		var j := (i + 1) % rim.size()
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[j]
		var p := a.lerp(apex, 0.052)
		var q := b.lerp(apex, 0.052)
		var u := a.lerp(apex, 0.082)
		var v := b.lerp(apex, 0.082)
		var r := apex.lerp(u, 0.29) + fold
		var t := apex.lerp(v, 0.29) + fold
		hat.tri(apex, r, t, Vector3.ZERO, cloak_color)
		# Bias the hat's broad outer slope toward the teal lining and
		# press a ridge out of the brim without touching its bound edge.
		hat.fold(r, t, v, u, Vector3.ZERO, cloak_color.lerp(REEF, 0.095))
		hat.quad(u, v, q, p, Vector3.ZERO, GOLD)
		hat.quad(a, b, q, p, Vector3.ZERO, binding)
		hat.quad(a, a + lip, b + lip, b, Vector3.UP * 0.074, SHADE)
		hat.tri(apex + lip, t + lip, r + lip, Vector3.UP, SHADE)
		hat.quad(r + lip, t + lip, b + lip, a + lip, Vector3.UP, SHADE)
	return hat.mesh()


func _winding() -> ArrayMesh:
	var cloth := Cut.new()
	var rows := []
	for row: Vector4 in [
		Vector4(0.608, 0.192, 0.186, 0),
		Vector4(0.662, 0.205, 0.202, 0),
		Vector4(0.674, 0.216, 0.211, 0),
		Vector4(0.724, 0.202, 0.193, 0)
	]:
		var ring := Cut.section(row, 8, 0.7)
		for j in 8:
			var p: Vector3 = ring[j]
			p.y += p.z * (0.18 if rows.size() >= 2 else -0.063) - HIP_Y
			p.y -= maxf(0.0, p.x) * 0.14
			ring[j] = p
		rows.append(ring)
	cloth.shell(rows, [DEEP, Color("#0C2432"), REEF])
	return cloth.mesh()


func _layers() -> ArrayMesh:
	var coat := Cut.new()
	coat.turn(
		[
			Vector4(-0.154, 0.161, 0.194, 0),
			Vector4(0.003, 0.137, 0.164, 0),
			Vector4(0.215, 0.135, 0.146, 0)
		],
		[Color("#30303B"), SHADE],
		8,
		0.65
	)
	return coat.mesh()


func _gloves() -> void:
	var sleeve := Cut.new()
	sleeve.turn([Vector4(0.0, 0.068, 0.068, 0), Vector4(0.322, 0.079, 0.077, 0)], [SHADE], 6)
	var upper_arm := sleeve.mesh()
	for arm in arms._upper:
		for n: Node3D in arm.get_children():
			n.hide()
		_dyed(_body_piece(arm, upper_arm, Vector3.ZERO, Color.WHITE, true, "Sleeve"), upper_arm)
	var cuff := Cut.new()
	cuff.turn(
		[
			Vector4(0, 0.067, 0.067, 0),
			Vector4(0.126, 0.069, 0.069, 0),
			Vector4(0.13, 0.079, 0.079, 0),
			Vector4(0.197, 0.078, 0.078, 0),
			Vector4(0.201, 0.064, 0.064, 0),
			Vector4(0.323, 0.076, 0.073, 0),
			Vector4(0.407, 0.055, 0.058, 0),
			Vector4(0.429, 0.035, 0.047, 0)
		],
		[SHADE, SHADE, Color("#524852"), SHADE, Color("#342E39"), Color("#2E2934"), SHADE],
		7,
		0.64
	)
	cuff.pin(Vector3(0.042, 0.282, 0), Vector3(0.074, 0.366, 0), 0.029, Color("#38333F"), 5)
	var glove := cuff.mesh()
	for fore in arms._fore:
		for n: Node3D in fore.get_children():
			n.hide()
		_dyed(_body_piece(fore, glove, Vector3.ZERO, Color.WHITE, true, "Gauntlet"), glove)


func _weave() -> void:
	var top := fabric.top
	var hem := fabric.hem
	# Split at both sleeve openings, with a second short layer pinned at the collar.
	for i in CLOAK_SIDES:
		var j := (i + 1) % CLOAK_SIDES
		var a := top[i]
		var b := top[j]
		var p := fabric.vertex(i, 0.32, NECK[i].lerp(HEM[i], 0.36))
		var q := fabric.vertex(j, 0.32, NECK[j].lerp(HEM[j], 0.36))
		var fold := Vector3(1.212, 1.0, 1.39)
		if i in [0, 3, 4, 7]:
			fabric.border(a, b, hem[j], hem[i], cloak_color, GOLD)
		if i in [0, 4]:
			p.y += 0.036
		if j in [0, 4]:
			q.y += 0.036
		if i in [2, 6]:
			p.y = minf(p.y, 0.539)
		if j in [2, 6]:
			q.y = minf(q.y, 0.539)
		fabric.pleat(a, b, q * fold, p * fold, cloak_color)
	fabric.end(self, top[4], hem[4])
