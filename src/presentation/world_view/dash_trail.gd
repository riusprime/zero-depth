class_name DashTrail
extends Node3D
## A short wake follows the actual dash, with slim white edges, a low curl
## over the ground and fading poses of the player's current costume.
const LIFE_S := 0.30
const GHOST_LIFE_S := 0.22
const GHOST_EVERY := 3
const WHITE := Color(1.5, 1.58, 1.65)
const WAKE := preload("dash_wake.gdshader")

var actors: ActorViews
var ribbon := MeshInstance3D.new()
var wake := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()
var _sheet := ImmediateMesh.new()
var _ghost_template := _unlit()
var _arc := slip_mesh()
var _points := PackedVector3Array()
var _ages := PackedFloat32Array()
var _ghosts: Array = []
var _was_dashing := false
var _last_pos := Vector3.ZERO
var _last_tick := -1
var _dash_ticks := 0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var white := _unlit()
	white.vertex_color_use_as_albedo = true
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	white.albedo_color = WHITE
	ribbon.mesh = _mesh
	ribbon.material_override = white
	var silk := ShaderMaterial.new()
	silk.shader = WAKE
	silk.render_priority = -2
	wake.mesh = _sheet
	wake.material_override = silk
	for part: MeshInstance3D in [ribbon, wake]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func sync(reader: WorldReader) -> void:
	var tick := reader.tick()
	var pos := SimPlane.to_3d(reader.player_pos())
	if tick == _last_tick and pos == _last_pos:
		return
	var dashing := reader.is_dashing()
	if dashing:
		if not _was_dashing or tick < _last_tick:
			_points.clear()
			_ages.clear()
			_dash_ticks = 0
			if _last_tick >= 0 and tick > _last_tick and tick - _last_tick <= 2:
				_sample(_last_pos)
		if _points.is_empty() or pos != _points[-1]:
			_sample(pos)
			if (
				_dash_ticks % GHOST_EVERY == 0
				and not ViewPrefs.reduced_motion
				and ViewPrefs.effects_density != "low"
			):
				_ghost(pos, reader)
			_dash_ticks += 1
	_was_dashing = dashing
	_last_pos = pos
	_last_tick = tick


func _sample(at: Vector3) -> void:
	_points.append(at)
	_ages.append(0.0)


func point_count() -> int:
	return _points.size()


func ghost_count() -> int:
	return _ghosts.size()


func _process(delta: float) -> void:
	if _points.is_empty() and _ghosts.is_empty():
		return
	var dt := minf(delta, 1.0 / 30.0)
	for i in _ages.size():
		_ages[i] += dt
	# Keep the entire stroke parameterised until its tip expires. Removing
	# dead samples one by one makes every ripple jump towards the player.
	if not _ages.is_empty() and _ages[-1] >= LIFE_S:
		_ages.clear()
		_points.clear()
	for k in range(_ghosts.size() - 1, -1, -1):
		var g: Array = _ghosts[k]
		g[2] += dt
		var t: float = g[2] / GHOST_LIFE_S
		(g[1] as StandardMaterial3D).albedo_color.a = 0.23 * (1.0 - t) * (1.0 - t)
		if t >= 1.0:
			(g[0] as Node).queue_free()
			_ghosts.remove_at(k)
	_rebuild()


func _rebuild() -> void:
	_mesh.clear_surfaces()
	_sheet.clear_surfaces()
	if _points.size() < 2:
		return
	var dir := (_points[-1] - _points[0]).normalized()
	if dir.is_zero_approx():
		return
	var side := Vector3.UP.cross(dir)
	var quiet := ViewPrefs.reduced_motion or ViewPrefs.effects_density == "low"
	var spans := (_points.size() - 1) * (2 if quiet else 5)
	# Roll the second band sideways so a dash towards the camera also reads.
	for band in 1 if quiet else 2:
		_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in spans + 1:
			var t := float(j) / spans
			var sample := t * (_points.size() - 1)
			var i := mini(int(sample), _points.size() - 2)
			var at := _points[i].lerp(_points[i + 1], sample - i)
			var age := lerpf(_ages[i], _ages[i + 1], sample - i) / LIFE_S
			var life := maxf(0, 1.0 - age)
			var arch := sin(PI * t)
			var roll := 0.0 if quiet else sin(4.4 * t + age * 2.7) * 0.45
			var up := Vector3.UP
			var cross_section := up + side * roll
			var center := at + up * (0.39 + 0.19 * arch) + side * (arch * roll * 0.47)
			var width := (0.13 + 0.51 * arch + 0.08 * t) * (0.47 + 0.53 * life)
			var opacity := 0.64 if quiet else 1.0
			if band == 1:
				cross_section = side - up * roll * 0.45
				center = at + up * (0.13 + 0.14 * t) + side * (0.15 - 0.31 * arch)
				opacity = 0.66
			_sheet.surface_set_color(Color(opacity, 1, 1, life))
			_mesh.surface_set_color(Color(0.8, 0.96, 1.0, life * arch * opacity))
			var strand := (
				center + cross_section * width * (0.49 + 0.21 * sin(5.2 * t + band + age * 4.8))
			)
			for edge in 2:
				var s := 2.0 * edge - 1.0
				_sheet.surface_set_uv(Vector2(t, edge))
				_sheet.surface_add_vertex(center + cross_section * s * width)
				_mesh.surface_add_vertex(strand + cross_section * 0.041 * life * arch * s)
		_sheet.surface_end()
		_mesh.surface_end()
	if not quiet and ViewPrefs.effects_density == "high":
		_spray(dir, side)


func _spray(dir: Vector3, side: Vector3) -> void:
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 13:
		var j := int((k * 0.618 - floorf(k * 0.618)) * _points.size())
		var t := clampf(_ages[j] / LIFE_S, 0.0, 1.0)
		var s := 1.0 if k % 2 == 0 else -1.0
		var v := side * s * (0.32 + 0.22 * cos(k * 4.0)) + Vector3.UP * (0.18 + 0.31 * sin(k * 7.7))
		var at := _points[j] + Vector3.UP * 0.33 + v * (0.6 + t) - dir * t * 0.42
		var edge := (side * 0.65 + Vector3.UP) * (1.0 - t) * 0.026
		var tail := (dir * 0.44 - v * 0.34) * (1.0 - t * t)
		_mesh.surface_set_color(Color(0.65, 0.94, 1.0, 0.0))
		_mesh.surface_add_vertex(at - tail)
		_mesh.surface_set_color(Color(1, 1, 1, 1.0 - t))
		_mesh.surface_add_vertex(at + edge)
		_mesh.surface_add_vertex(at - edge)
	_mesh.surface_end()


func _ghost(at: Vector3, reader: WorldReader) -> void:
	var mat := _ghost_template.duplicate() as StandardMaterial3D
	mat.albedo_color = Color(WHITE, 0.23)
	var pose := Node3D.new()
	add_child(pose)
	pose.position = at
	var hero := actors.actor_node(reader.actor_id(0)) if actors else null
	if hero and hero.has_meta(&"avatar"):
		var avatar := hero.get_meta(&"avatar") as PlayerAvatar
		if avatar and avatar.is_inside_tree():
			# Freeze joint transforms, reusing the actual meshes. Skip lights,
			# outlines, trails and other effects attached to the actor.
			var local := hero.global_transform.affine_inverse()
			var robe := avatar.epic.cape if avatar.epic != null else avatar.cloak
			_stamp(pose, mat, robe, local, true)
			_stamp(pose, mat, avatar.hood.get_child(0) as MeshInstance3D, local)
			for leg in avatar.legs:
				var boot := leg.get_node_or_null("Knee/Ankle/Gaiter") as MeshInstance3D
				if not boot:
					boot = leg.get_node_or_null("Gaiter") as MeshInstance3D
				_stamp(pose, mat, boot if boot else leg.get_child(1), local)
			for part in avatar.find_children("*", "MeshInstance3D", true, false):
				if (
					part.name
					in [
						&"BellSleeve",
						&"VotiveMantle",
						&"Crescent",
						&"Diamond",
						&"VotiveCuff",
						&"Gauntlet",
						&"Gauntlet0",
						&"Gauntlet1",
						&"Gauntlet2",
						&"Palm",
						&"Fingers",
						&"Thigh",
						&"Shin",
						&"ShoulderWrap",
						&"Scarf",
						&"Streamers",
						&"Sleeve",
						&"Forearm",
						&"Mantle",
						&"Helmet",
						&"Tunic"
					]
				):
					_stamp(pose, mat, part, local, part.name == &"Streamers")
	if pose.get_child_count() == 0:
		var n := MeshInstance3D.new()
		n.mesh = _arc
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pose.add_child(n)
		pose.rotation.y = SimPlane.yaw_of(reader.aim_angle())
	_ghosts.append([pose, mat, 0.0])


func _stamp(
	parent: Node3D, mat: Material, part: MeshInstance3D, local: Transform3D, freeze := false
) -> void:
	if not part or not part.is_visible_in_tree() or not part.mesh:
		return
	var copy := MeshInstance3D.new()
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Dynamic meshes are rebuilt in place. A ghost must retain the old folds.
	if freeze and part.mesh is ClothMesh:
		copy.mesh = (part.mesh as ClothMesh).snapshot()
	else:
		copy.mesh = part.mesh.duplicate() if freeze else part.mesh
	copy.material_override = mat
	copy.transform = local * part.global_transform
	parent.add_child(copy)


## Swept arcs for Kinetic Dash and for previews without a player rig.
static func slip_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1, 1]:
		var last_a := Vector3.ZERO
		var last_b := Vector3.ZERO
		for i in 19:
			var t := i / 18.0
			var span := sin(t * PI)
			var p := Vector3(
				0.26 * span - 0.31 * (1.0 - t), 0.065 + 1.04 * t, side * (0.13 + 0.24 * span)
			)
			var a := p - Vector3.RIGHT * 0.185 * span
			var b := p + Vector3(0.08, 0.03, -side * 0.066) * span
			if i > 0:
				for v: Vector3 in [last_a, last_b, a, a, last_b, b]:
					st.add_vertex(v)
			last_a = a
			last_b = b
	return st.commit()


static func _unlit() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = -1
	return m
