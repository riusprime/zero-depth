class_name EpicRobeView
extends Node3D
## The Keeper wears either epic robe over its regular animated garment.
## The hood, visor socket, gait, pose, shot and rune stay on the original
## rig. The cloak follows a second ring of heavier springs. EpicRobeCut
## draws the mantle, skirt folds, foil borders, clasp and hanging panel.
##
## Fallen hides the blue visor, lights two cut eyes and trails dark wisps.
## Divine keeps the active visor under a crown of rays and a turning halo.
## Effects density Low retains all identifying shapes and drops trails,
## motes and local lights. Reduced motion also stills the halo, glints and
## drifting puffs. These pieces only read the simulation through the avatar.

const STYLES: Array[StringName] = [&"fallen", &"divine", &"firmament"]
## The robe's columns, all round from the front (cloak-frame angles, +Z the right); BACK is the back's middle.
const COLUMNS := 16
const BACK := 8
## Keeper-specific half pattern, reflected around the centre seam.
const PROF := [
	Vector3(0.315, 0.216, 0.0),
	Vector3(0.300, 0.250, 0.118),
	Vector3(0.262, 0.187, 0.243),
	Vector3(0.136, 0.248, 0.329),
	Vector3(0.000, 0.202, 0.424),
	Vector3(-0.141, 0.222, 0.354),
	Vector3(-0.286, 0.149, 0.307),
	Vector3(-0.356, 0.186, 0.169),
	Vector3(-0.444, 0.155, 0.000),
]
const HEM_K := 82.0
const HEM_C := 8.6
const HEM_INERTIA := 0.34
const HEM_DRAG := 1.15
const HEM_MAX := 0.24
const Pattern := preload("epic_robe_cut.gd")
## The trails: puffs in the pool at High (Medium half, Low none), spawned per second while moving.
const TRAIL_CAP := 40
const TRAIL_RATE := 55.0
const MOTES := 10
## The halo over the head (hood frame), and its turn (radians a second).
const HALO_AT := Vector3(-0.043, 0.455, 0.0)
const HALO_SPIN := 0.5
## The jagged hem of the fallen robe: each tooth between two hem points (> 0: a point that much lower; < 0: a slit
## torn up that fraction toward the upper ring), and each hem point's own length change.
const TEETH := [
	0.018,
	0.046,
	-0.29,
	0.025,
	0.061,
	-0.31,
	0.062,
	0.021,
	0.051,
	-0.21,
	0.044,
	0.033,
	-0.23,
	0.054,
	0.017,
	0.024
]
const JITTER := [
	0.0,
	0.02,
	-0.02,
	0.04,
	0.01,
	-0.03,
	0.05,
	0.02,
	0.04,
	-0.02,
	0.03,
	0.0,
	-0.03,
	0.02,
	0.01,
	-0.02
]

const LOOKS := {
	&"firmament":
	{
		"hi": Color("#8874FF"),
		"mid": Color("#372591"),
		"lo": Color("#141444"),
		"in": Color("#0E0A31"),
		"trim": Color("#DF9346"),
		"trim_hot": Color("#FFF5BA"),
		"sheen": Color("#73C6FF"),
		"metal": Color("#EBAF49"),
		"gem": Color("#94F5FF"),
		"eye": Color("#8AFFFD"),
		"trail": Color("#7780FD")
	},
	&"fallen":
	{
		"hi": Color("#66557A"),
		"mid": Color("#383054"),
		"lo": Color("#1E1A30"),
		"in": Color("#161122"),
		"trim": Color("#653BA6"),
		"trim_hot": Color("#BF9AFB"),
		"sheen": Color("#5B3594"),
		"metal": Color("#1D1923"),
		"gem": Color("#C23C9E"),
		"eye": Color("#EB3498"),
		"trail": Color("#4E3B68"),
	},
	&"divine":
	{
		"hi": Color("#FFFDF8"),
		"mid": Color("#DFDACC"),
		"lo": Color("#ABA5A4"),
		"in": Color("#51404A"),
		"trim": Color("#A85C27"),
		"trim_hot": Color("#FFE9C3"),
		"sheen": Color("#E0B04A"),
		"metal": Color("#D9A441"),
		"gem": Color("#FFF6DE"),
		"eye": Color("#FFF6DE"),
		"trail": Color("#FFE2A0"),
	},
}

var style := &""
var avatar: PlayerAvatar
## The pieces (tests read them): the cloth and its layers, the head's pieces (under `head`, which follows the hood).
var cape: MeshInstance3D
var fabric_mat: StandardMaterial3D
var sheen: MeshInstance3D
var trim: MeshInstance3D
var head := Node3D.new()
var crown: MeshInstance3D
var gems: MeshInstance3D
var eyes: MeshInstance3D
var eye_glow: Array[MeshInstance3D] = []
var halo: Node3D
var halo_motes: MultiMeshInstance3D
var light: OmniLight3D
var trail: MultiMeshInstance3D
var trail_cap := 0
## The fresnel sheen laid over the avatar's own hood (freed with this view: dispose()).
var hood_sheen: MeshInstance3D
var reach := 0.0
var _plain_visor: Mesh
var _divine_lens: ArrayMesh
var _crown_mat: StandardMaterial3D
var _look := {}
var _pattern := Pattern.new()
var _mesh := ClothMesh.new()
var _trim_mesh := ClothMesh.new()
var _trim_mat: ShaderMaterial
var _hem_pos: Array[Vector3] = []
var _hem_vel: Array[Vector3] = []
var _hem_target: Array[Vector3] = []
var _mid: Array[Vector3] = []
var _top: Array[Vector3] = []
var _xf := Transform3D.IDENTITY
var _fresh := true
var _prev_vel := Vector3.ZERO
var _t := 0.0
var _emit := 0.0
var _emit_k := 0
var _p_pos := PackedVector3Array()
var _p_age := PackedFloat32Array()
var _p_seed := PackedFloat32Array()


## Builds `p_style`'s pieces on `p_avatar`.
func build(p_avatar: PlayerAvatar, p_style: StringName) -> void:
	name = "EpicRobe"
	avatar = p_avatar
	style = p_style
	_look = LOOKS.get(style, LOOKS[&"fallen"])
	for _j in COLUMNS:
		_hem_pos.append(Vector3.ZERO)
		_hem_vel.append(Vector3.ZERO)
		_hem_target.append(Vector3.ZERO)
		_mid.append(Vector3.ZERO)
		_top.append(Vector3.ZERO)
	# The cloth: hit-flashed with the body (the avatar's pieces), a velvet rim on it.
	cape = avatar._body_piece(self, _mesh, Vector3.ZERO, Color.WHITE, true, "Cape")
	var cm := cape.material_override as StandardMaterial3D
	fabric_mat = cm
	cm.vertex_color_is_srgb = true
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.roughness = 0.9
	cm.rim_enabled = true
	cm.rim = 0.12 if style == &"fallen" else 0.055
	cm.metallic_specular = 0.085
	cm.rim_tint = 0.6
	cape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if style == &"divine":  # radiant: a soft warm-white light of its own (the hit flash comes back to it)
		cm.set_meta(&"rest", [Color("#FFF2D6"), 0.024])
		cm.emission = Color("#FFF2D6")
		cm.emission_energy_multiplier = 0.024
	sheen = EpicRobeParts.shell(
		"Sheen", _mesh, _look["sheen"], 0.28 if style == &"fallen" else 0.14, 3.0
	)
	add_child(sheen)
	trim = MeshInstance3D.new()
	trim.name = "Trim"
	trim.mesh = _trim_mesh
	_trim_mat = EpicRobeParts.material(&"glow", EpicRobeParts.GLOW_SHADER)
	_trim_mat.set_shader_parameter(&"energy", 0.31 if style == &"fallen" else 0.15)
	trim.material_override = _trim_mat
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trim)
	# The poncho stays in the physics (the robe's waist rides its springs) but this robe is drawn in its place.
	avatar.cloak.visible = false
	# The owner (2026-10-24): "if it has the red eyes it should not have the blue square": The Fallen's eyes are its
	# only face; the hero's blue visor comes back with any other robe (PlayerAvatar._set_epic).
	avatar.visor.visible = style != &"fallen"
	head.name = "Head"
	add_child(head)
	var shell := avatar.hood.get_child(0) as MeshInstance3D
	if shell != null:
		hood_sheen = EpicRobeParts.shell(
			"HoodSheen", shell.mesh, _look["sheen"], 0.39 if style == &"fallen" else 0.14, 2.5
		)
		shell.add_child(hood_sheen)
	if style != &"firmament":
		_build_crown()
	if style == &"fallen":
		_build_eyes()
	elif style == &"firmament":
		_build_constellation()
	else:
		fit_visor()
		_build_halo()
	_build_extras()
	_follow_head()
	_step_cloth(0.0)
	_rebuild()


func fit_visor() -> void:
	if style != &"divine" or avatar.visor.mesh == _divine_lens:
		return
	_plain_visor = avatar.visor.mesh
	if _divine_lens == null:
		_divine_lens = EpicRobeParts.divine_lens()
	avatar.visor.mesh = _divine_lens


## Restore the exact previous hood and lens when the player changes robe.
func dispose() -> void:
	# Wardrobe browsing can replace these pieces hundreds of times.
	avatar.body_materials.erase(fabric_mat)
	avatar.body_materials.erase(_crown_mat)
	if _plain_visor != null:
		avatar.visor.mesh = _plain_visor
	if hood_sheen != null and is_instance_valid(hood_sheen):
		hood_sheen.get_parent().remove_child(hood_sheen)
		hood_sheen.free()
	hood_sheen = null


## Frame time: the cloth's springs, the head's pieces, the halo, the trail.
func advance(dt: float) -> void:
	if avatar == null:
		return
	_t += dt
	_follow_head()
	_step_cloth(dt)
	_rebuild()
	var calm := ViewPrefs.reduced_motion
	if halo != null:
		halo.position = HALO_AT + Vector3(0, 0.0 if calm else sin(_t * 1.6) * 0.014, 0)
		if not calm:
			halo.rotate_object_local(Vector3.UP, HALO_SPIN * dt)
		_place_motes(calm)
	for g in eye_glow:
		var f := 1.0 if calm else 0.9 + 0.1 * sin(_t * 7.3 + g.position.z * 40.0)
		g.scale = Vector3.ONE * f
	_trim_mat.set_shader_parameter(&"pulse", 1.0 if calm else 0.88 + 0.12 * sin(_t * 2.4))
	_advance_trail(dt, calm)


## The pieces built (tests): their node names.
func pieces() -> Array[String]:
	var out: Array[String] = []
	for n: Node in [cape, sheen, trim, crown, gems, eyes, halo, halo_motes, light, trail]:
		if n != null:
			out.append(String(n.name))
	return out


## The hem's spring points (avatar frame; a copy).
func hem() -> Array[Vector3]:
	return _hem_pos.duplicate()


## The hem springs' largest distance from their rest targets (0 once the robe has settled).
func hem_offset() -> float:
	var worst := 0.0
	for j in _hem_pos.size():
		worst = maxf(worst, _hem_pos[j].distance_to(_hem_target[j]))
	return worst


## Puffs alive in the trail.
func trail_alive() -> int:
	return _p_pos.size()


# --- the cloth ------------------------------------------------------------------------------------------------------


func _angle(j: int) -> float:
	return TAU * float(j) / float(COLUMNS)


## The poncho's hem at cloak-frame angle `a` (its 8 springs, front first, round through the right).
static func _poncho_at(ring: Array, a: float) -> Vector3:
	var f := fposmod(a, TAU) / (TAU / 8.0)
	var k := int(floor(f)) % 8
	return (ring[k] as Vector3).lerp(ring[(k + 1) % 8], f - floor(f))


## A second hanging ring inherits the live poncho's movement. The direction
## of a hem point stays attached to its shoulder during a sharp turn, even
## when the spring on the underlying garment crosses the body's centreline.
func _step_cloth(dt: float) -> void:
	var d := avatar.cloth_drive()
	var xf: Transform3D = d[0]
	var ring: Array = d[1]
	var vel: Vector3 = d[2]
	var dash: float = d[3]
	var slump: float = d[4]
	_xf = xf
	var calm := ViewPrefs.reduced_motion
	var speed := clampf(Vector2(vel.x, vel.z).length() / PlayerAvatar.WALK_SPEED, 0.0, 1.0)
	var opening := (0.022 * speed + 0.073 * dash) * (0.52 if calm else 1.0)
	for j in COLUMNS:
		var k := mini(j, COLUMNS - j)
		var heading := _angle(j)
		var dir := Vector3(cos(heading), 0, sin(heading))
		var front := maxf(0.0, dir.x)
		var ty := 0.378 - 0.116 * front * front
		_top[j] = xf * Vector3(dir.x * 0.193, ty * (1.0 - 0.35 * slump), dir.z * 0.196)
		var movement := _poncho_at(ring, heading) - _poncho_at(avatar._spring_target, heading)
		var point: Vector3 = PROF[k] * Vector3(1, 1, 1 if j <= BACK else -1)
		var cut := Vector3(point.x, 0, point.z)
		var radius := 0.246 + 0.056 * absf(dir.z) + 0.016 * float(j % 2 == 0)
		var lift := reach * maxf(0.0, 1.0 - absf(float(j) - 2.0) * 0.46)
		var waist := dir * radius + Vector3.UP * (0.037 + 0.065 * absf(dir.z))
		waist.y += 0.099 * lift
		waist.x -= 0.044 * lift
		_mid[j] = xf * waist + movement * 0.32
		var amount := 1.0 + 0.34 * slump
		point = cut * amount + dir * opening + Vector3.UP * (point.y - PlayerAvatar.HIP_Y)
		point.y += 0.101 * lift
		point.x -= 0.087 * lift
		point.y += float(JITTER[j]) if style == &"fallen" else 0.0
		_hem_target[j] = xf * point + movement * 0.49
		_hem_target[j].y = maxf(0.038, _hem_target[j].y)
	if _fresh or dt <= 0.0:
		if _fresh:
			for j in COLUMNS:
				_hem_pos[j] = _hem_target[j]
				_hem_vel[j] = Vector3.ZERO
		_fresh = false
		_prev_vel = vel
		return
	var accel := ((vel - _prev_vel) / dt).limit_length(80.0)
	_prev_vel = vel
	var n := ceili(dt / PlayerAvatar.SUB_STEP)
	var step := dt / n
	var push := -accel * HEM_INERTIA - vel * HEM_DRAG * (1.0 + dash)
	push *= 0.36 if calm else 1.0
	var limit := HEM_MAX * (0.54 if calm else 1.0)
	for j in COLUMNS:
		var a := _angle(j)
		var radial := xf.basis * Vector3(cos(a), 0, sin(a))
		var tangent := radial.cross(xf.basis.y)
		var off := _hem_pos[j] - _hem_target[j]
		for _i in n:
			var acc := -off * HEM_K - _hem_vel[j] * HEM_C + push
			_hem_vel[j] += acc * step
			off += _hem_vel[j] * step
			var inward := off.dot(radial)
			if inward < -0.065:
				off += radial * (-0.065 - inward)
				_hem_vel[j] -= radial * minf(0.0, _hem_vel[j].dot(radial))
			var twist := off.dot(tangent)
			off += tangent * (clampf(twist, -0.136, 0.136) - twist)
			if off.length_squared() > limit * limit:
				off = off.limit_length(limit)
				_hem_vel[j] *= 0.5
		_hem_pos[j] = _hem_target[j] + off
		_hem_pos[j].y = maxf(_hem_pos[j].y, 0.035)


## The hem as drawn: each spring point lifted as a pendulum swung out (the poncho's rule) and kept off the floor.
func _hem_drawn(j: int) -> Vector3:
	var p := _hem_pos[j]
	var off := p - _hem_target[j]
	p.y += Vector2(off.x, off.z).length_squared() * 1.2
	p.y = maxf(p.y, 0.032)
	return p


## The tooth between hem points j and the next: fallen a jagged point or a slit torn up; divine a scallop's rise.
func _tooth(j: int, a: Vector3, b: Vector3) -> Vector3:
	var k := (j + 1) % COLUMNS
	var base := (a + b) * 0.5
	var mid := (_mid[j] + _mid[k]) * 0.5
	if style != &"fallen":
		var scallop := base.lerp(mid, -0.052)
		scallop.y = maxf(scallop.y, 0.026)
		return scallop
	var v: float = TEETH[j]
	if v < 0.0:
		return base.lerp(mid, -v)
	var down := (base - mid).normalized()
	var p := base + down * v
	p.y = maxf(p.y, 0.024)
	return p


func _rebuild() -> void:
	var hems: Array[Vector3] = []
	for j in COLUMNS:
		hems.append(_hem_drawn(j))
	_pattern.sew(self, _top, _mid, hems)


# --- the head: crown, eyes, halo ------------------------------------------------------------------------------------


## `head` takes the hood's pose in the avatar's frame each frame, so the crown, eyes and halo ride the hood.
func _follow_head() -> void:
	var hood := avatar.hood
	if hood == null:
		return
	var t := hood.transform
	var n := hood.get_parent() as Node3D
	while n != null and n != avatar:
		t = n.transform * t
		n = n.get_parent() as Node3D
	head.transform = t


func _build_crown() -> void:
	var fallen := style == &"fallen"
	crown = avatar._body_piece(
		head, EpicRobeParts.crown_mesh(fallen), Vector3.ZERO, Color.WHITE, true, "Crown"
	)
	var m := crown.material_override as StandardMaterial3D
	_crown_mat = m
	m.vertex_color_is_srgb = true
	m.metallic = 0.3 if fallen else 0.44
	m.metallic_specular = 0.31
	m.roughness = 0.53 if fallen else 0.41
	# Keep the bright cut metal and the shadowed seat distinct, even behind a ward.
	var rest := [_look["trim"], 0.046] if fallen else [Color("#E8B04A"), 0.091]
	m.set_meta(&"rest", rest)
	m.emission = rest[0]
	m.emission_energy_multiplier = rest[1]
	crown.add_child(
		EpicRobeParts.shell("CrownSheen", crown.mesh, _look["sheen"], 0.31 if fallen else 0.22, 3.2)
	)
	gems = MeshInstance3D.new()
	gems.name = "Gems"
	gems.mesh = EpicRobeParts.gem_mesh(fallen)
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.vertex_color_is_srgb = true
	gm.roughness = 0.29
	gm.emission_enabled = true
	gm.emission = _look["gem"]
	gm.emission_energy_multiplier = 0.78 if fallen else 0.54
	gems.material_override = gm
	gems.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(gems)


## Pair the rising slits inside the visor recess. Leave breathing room below
## the brow when seen through the high orthographic camera.
func _build_eyes() -> void:
	var c: Color = _look["eye"]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var x := avatar.visor.position.x + 0.006
	for side: float in [-1, 1]:
		var inner := Vector3(x, -0.024, 0.016 * side)
		var outer := Vector3(x, 0.037, 0.112 * side)
		var top := Vector3(x, 0.021, 0.048 * side)
		var bot := Vector3(x, -0.017, 0.084 * side)
		var front := Vector3(x + 0.005, 0.003, 0.064 * side)
		var behind := Vector3(-1, 0.003, 0.064 * side)
		AvatarBase._tri(verts, normals, inner, top, front, behind)
		AvatarBase._tri(verts, normals, top, outer, front, behind)
		AvatarBase._tri(verts, normals, outer, bot, front, behind)
		AvatarBase._tri(verts, normals, bot, inner, front, behind)
		var g := EpicRobeParts.glow_quad("EyeGlow", c, 0.146)
		g.position = front + Vector3.RIGHT * 0.008
		head.add_child(g)
		eye_glow.append(g)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	eyes = MeshInstance3D.new()
	eyes.name = "Eyes"
	eyes.mesh = m
	var em := StandardMaterial3D.new()
	em.disable_fog = true
	em.albedo_color = c.lightened(0.13)
	em.metallic_specular = 0.0
	em.emission_enabled = true
	em.emission = c
	em.emission_energy_multiplier = 1.65
	eyes.material_override = em
	eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(eyes)


## Two intersecting tilted orbits and five gilded stars over the hood.
func _build_constellation() -> void:
	halo = Node3D.new()
	halo.name = "Firmament"
	halo.position = HALO_AT
	head.add_child(halo)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = _look["metal"]
	gold.emission_enabled = true
	gold.emission = _look["trim_hot"]
	gold.emission_energy_multiplier = 0.6
	var ice := gold.duplicate() as StandardMaterial3D
	ice.emission = _look["gem"]
	ice.emission_energy_multiplier = 1.8
	for side in [-1, 1]:
		var hoop := MeshInstance3D.new()
		hoop.mesh = EpicRobeParts.halo_mesh(0.288, 0.295, 0.006)
		hoop.rotation.z = float(side) * 0.38
		hoop.material_override = gold
		hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.add_child(hoop)
	var jewel := PrismMesh.new()
	jewel.size = Vector3(0.063, 0.077, 0.055)
	for n in 5:
		var theta := TAU * n / 5.0
		var point := Vector3(cos(theta), 0.0, sin(theta)) * 0.292
		for pole in [-1, 1]:
			var gem := MeshInstance3D.new()
			gem.mesh = jewel
			gem.position = point + Vector3.UP * 0.038 * float(pole)
			gem.rotation = Vector3(0, -theta, PI if pole == -1 else 0.0)
			gem.material_override = ice
			gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			halo.add_child(gem)


## The divine halo over the head: a gold band, a bright core ring above it, beads round it that show its turn, a soft
## glow under them (the motes and a warm light from Medium up: _build_extras).
func _build_halo() -> void:
	halo = Node3D.new()
	halo.name = "Halo"
	halo.position = HALO_AT
	halo.rotation = Vector3(0, 0, 0.06)  # a slight tilt clears the brow
	head.add_child(halo)
	var band := MeshInstance3D.new()
	band.name = "HaloBand"
	band.mesh = EpicRobeParts.halo_mesh(0.244, 0.274, 0.016)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#D9A23C")
	bm.metallic = 0.44
	bm.roughness = 0.22
	bm.emission_enabled = true
	bm.emission = Color("#D9A23C")
	bm.emission_energy_multiplier = 0.33
	bm.rim_enabled = true
	bm.rim = 0.13
	band.material_override = bm
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.add_child(band)
	var core := MeshInstance3D.new()
	core.name = "HaloCore"
	core.mesh = EpicRobeParts.halo_mesh(0.253, 0.265, 0.006)
	var km := StandardMaterial3D.new()
	km.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	km.albedo_color = Color("#FFF6E0")
	km.emission_enabled = true
	km.emission = Color("#FFF3D6")
	km.emission_energy_multiplier = 1.86
	core.material_override = km
	core.position.y = 0.015
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.add_child(core)
	var beads := MeshInstance3D.new()
	beads.name = "HaloBeads"
	beads.mesh = EpicRobeParts.bead_mesh(8, 0.259, 0.028)
	beads.material_override = km
	beads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.add_child(beads)
	var glow := MeshInstance3D.new()
	glow.name = "HaloGlow"
	var q := QuadMesh.new()
	q.size = Vector2(0.84, 0.84)
	q.orientation = PlaneMesh.FACE_Y
	glow.mesh = q
	var gm := (
		EpicRobeParts.material(&"ring", EpicRobeParts.RING_SHADER).duplicate() as ShaderMaterial
	)
	gm.set_shader_parameter(&"tint", Color("#FFD98A"))
	gm.set_shader_parameter(&"ring", 0.308)
	gm.set_shader_parameter(&"width", 0.053)
	gm.set_shader_parameter(&"strength", 0.54)
	glow.material_override = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.add_child(glow)


# --- effects: density-gated ------------------------------------------------------------------------------------------


## Effects density: the trail pool, the halo's motes and the lights from Medium up (Low keeps every shape).
func _build_extras() -> void:
	var dens := ViewPrefs.effects_density
	if dens == "low":
		trail_cap = 0
		return
	trail_cap = TRAIL_CAP if dens == "high" else TRAIL_CAP / 2
	trail = MultiMeshInstance3D.new()
	trail.name = "Trail"
	trail.top_level = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = trail_cap
	mm.visible_instance_count = 0
	var q := QuadMesh.new()
	var fallen := style == &"fallen"
	q.size = Vector2.ONE
	q.material = EpicRobeParts.sprite_material(fallen)
	mm.mesh = q
	trail.multimesh = mm
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	light = OmniLight3D.new()
	light.name = "Light"
	light.shadow_enabled = false
	if fallen:
		light.light_color = _look["eye"]
		light.light_energy = 0.096
		light.omni_range = 0.7
		light.position = Vector3(PlayerAvatar.FACE_X + 0.12, 0.08, 0)
	else:
		light.light_color = Color("#FFE0A0")
		light.light_energy = 0.13
		light.omni_range = 1.12
		light.position = HALO_AT + Vector3(0, 0.05, 0)
	head.add_child(light)
	if halo != null:
		halo_motes = MultiMeshInstance3D.new()
		halo_motes.name = "HaloMotes"
		var hm := MultiMesh.new()
		hm.transform_format = MultiMesh.TRANSFORM_3D
		hm.use_colors = true
		hm.instance_count = MOTES if dens == "high" else MOTES / 2
		var mq := QuadMesh.new()
		mq.size = Vector2.ONE
		mq.material = EpicRobeParts.sprite_material(false)
		hm.mesh = mq
		halo_motes.multimesh = hm
		halo_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.add_child(halo_motes)
		_place_motes(ViewPrefs.reduced_motion)


## The motes circle the halo, bobbing (reduced motion: they hold still where they are).
func _place_motes(calm: bool) -> void:
	if halo_motes == null:
		return
	var mm := halo_motes.multimesh
	var t := 0.0 if calm else _t
	for i in mm.instance_count:
		var a := TAU * i / mm.instance_count + t * 0.7
		var r := 0.290 + 0.031 * sin(i * 1.7 + t * 1.3)
		var y := 0.03 + 0.035 * sin(i * 2.3 + t * 2.0)
		var s := 0.023 + 0.010 * sin(i * 3.1 + t * 3.0)
		mm.set_instance_transform(
			i, Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(cos(a) * r, y, sin(a) * r))
		)
		mm.set_instance_color(i, Color(1.0, 0.93, 0.75, 0.85))


## The trail: puffs spawned at the hem while the hero moves (at most trail_cap alive: the pool's frame cap), each
## living TRAIL_LIFE; fallen dark smoke that swells and rises, divine gold light that shrinks and drifts up.
func _advance_trail(dt: float, calm: bool) -> void:
	if trail == null:
		return
	var life := 1.2 if style == &"fallen" else 0.8
	var k := 0
	while k < _p_pos.size():
		_p_age[k] += dt
		if _p_age[k] >= life:
			_p_pos.remove_at(k)
			_p_age.remove_at(k)
			_p_seed.remove_at(k)
			continue
		if not calm:
			_p_pos[k] += Vector3(0, (0.22 if style == &"fallen" else 0.38) * dt, 0)
		k += 1
	var d := avatar.cloth_drive()
	var vel: Vector3 = d[2]
	var dash: float = d[3]
	var speed := Vector2(vel.x, vel.z).length()
	if speed > 1.0 or dash > 0.1:
		_emit += dt * TRAIL_RATE * float(trail_cap) / TRAIL_CAP * clampf(speed / 5.0, 0.5, 1.6)
	else:
		_emit = 0.0
	var to_world := avatar.global_transform if avatar.is_inside_tree() else avatar.transform
	while _emit >= 1.0:
		_emit -= 1.0
		if _p_pos.size() >= trail_cap:
			continue
		_emit_k = (_emit_k + 7) % COLUMNS
		var seed := fposmod(
			sin(float(_p_seed.size() + _emit_k) * 12.9898 + _t * 3.7) * 43758.5453, 1.0
		)
		var at := _hem_drawn(_emit_k).lerp(_mid[_emit_k], 0.15 + 0.2 * seed)
		_p_pos.append(to_world * at)
		_p_age.append(0.0)
		_p_seed.append(seed)
	var mm := trail.multimesh
	var base: Color = _look["trail"]
	for i in _p_pos.size():
		var u := _p_age[i] / life
		var s := 0.0
		var c := base
		if style == &"fallen":
			s = lerpf(0.24, 0.6, u) * (0.8 + 0.4 * _p_seed[i])
			c.a = 0.8 * sin(PI * minf(1.0, u * 1.25)) * (1.0 - u * 0.4)
		else:
			s = lerpf(0.11, 0.04, u) * (0.7 + 0.6 * _p_seed[i])
			c = base.lerp(Color("#FFF8E8"), _p_seed[i])
			c.a = 1.0 - u
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), _p_pos[i]))
		mm.set_instance_color(i, c)
	mm.visible_instance_count = _p_pos.size()
