extends Node3D
## Live support radius and slack line. No animation clock here. A hit stop
## freezes the tension, and loading mid-attack resumes the same pose.
var _rings: Array[MeshInstance3D] = []
var _ropes: Array[MeshInstance3D] = []
var _targets: Array[MeshInstance3D] = []


func begin() -> void:
	for ring in _rings:
		ring.visible = false
	for rope in _ropes:
		rope.visible = false
	for target in _targets:
		target.visible = false


func _take(pool: Array[MeshInstance3D], color: Color) -> MeshInstance3D:
	for mi in pool:
		if not mi.visible:
			mi.visible = true
			return mi
	var n := MeshInstance3D.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	n.material_override = m
	pool.append(n)
	add_child(n)
	return n


func standard(r: WorldReader, i: int) -> void:
	var strength: float = r.elite_special(i)
	if strength <= 0.0:
		return
	var radius: float = r.guard_radius(i)
	var n := _take(_rings, Color("#6BEAB3"))
	if n.mesh == null:
		var mesh := TorusMesh.new()
		mesh.inner_radius = .982
		mesh.outer_radius = 1.0
		mesh.rings = 64
		mesh.ring_segments = 5
		n.mesh = mesh
	n.position = SimPlane.to_3d(r.actor_pos(i), .065)
	n.scale = Vector3(radius, 1, radius)
	var mat := n.material_override as StandardMaterial3D
	mat.albedo_color = Color("#B6EBCF").lerp(Color("#39C986"), strength)
	# The entire small ring fits inside the bearer's hittable footprint.
	var target := _take(_targets, mat.albedo_color)
	if target.mesh == null:
		var marker := TorusMesh.new()
		marker.inner_radius = .105
		marker.outer_radius = .185
		marker.rings = 24
		marker.ring_segments = 6
		target.mesh = marker
	target.material_override = mat
	var facing := Basis(Vector3.UP, SimPlane.yaw_of(r.actor_facing(i)))
	target.position = n.position + facing.x * EliteAvatar.POLE_FORWARD


func tether(r: WorldReader, i: int, owner_avatar: EliteAvatar) -> void:
	var yaw := SimPlane.yaw_of(r.actor_facing(i))
	var origin := SimPlane.to_3d(r.actor_pos(i))
	var start := origin + Basis(Vector3.UP, yaw) * EliteAvatar.HOOK_START
	if owner_avatar != null and owner_avatar.posing != null:
		var point := owner_avatar.posing.rig.socket(&"HookTip")
		start = to_local(owner_avatar.body.to_global(point))
	var wrist := SimPlane.to_sim(start)
	var tip := r.harpoon_tip(i, wrist)
	if tip == Vector2.INF:
		return
	var tension := r.elite_special(i)
	var span := smoothstep(.0, 1.4, tip.distance_to(wrist))
	var end := SimPlane.to_3d(tip, lerpf(start.y, .66, span))
	var across := (end - start).cross(Vector3.UP).normalized() * .047
	var n := _take(_ropes, Color.WHITE)
	var mat := n.material_override as StandardMaterial3D
	mat.albedo_color = Color("#56C5E7").lerp(Color("#FFCE5A"), tension)
	if n.mesh == null:
		n.mesh = ImmediateMesh.new()
	var mesh := n.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for step in 13:
		var ratio := step / 12.0
		var point := start.lerp(end, ratio)
		point.y -= .69 * (1 - tension) * span * sin(PI * ratio)
		mesh.surface_add_vertex(point + across)
		mesh.surface_add_vertex(point - across)
	mesh.surface_end()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.surface_add_vertex(end + across * 3)
	mesh.surface_add_vertex(end - across * 3)
	mesh.surface_add_vertex(end + (end - start).normalized() * (.27 * span))
	mesh.surface_end()
