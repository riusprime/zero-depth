extends MultiMeshInstance3D
## One draw for nearby hostile rounds, including enemy shots with a custom look.
## Only the Summoner mounts this layer. Never reveal threats behind a wall.
const MARK := preload("danger_shots.gdshader")
const RANGE_M := 12.0


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = MARK
	mat.render_priority = 125
	material_override = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = 32
	multimesh.visible_instance_count = 0


func _visible(w: World, me: Vector2) -> PackedInt32Array:
	var shots := w.projectiles
	# A last-tick door change can precede the native cache refresh. Never read a
	# stale wall layout or modify simulation caches from the view.
	if (
		shots.size() >= 5
		and w.queries != null
		and int(w.queries.get_meta(&"wall_rev", -1)) == w._wall_rev
	):
		return w.queries.visible_threats(
			me, shots.team, shots.pos_x, shots.pos_y, ActorStore.TEAM_PLAYER, RANGE_M
		)
	var ids := PackedInt32Array()
	for i in shots.size():
		if shots.team[i] == ActorStore.TEAM_PLAYER:
			continue
		var point := Vector2(shots.pos_x[i], shots.pos_y[i])
		if point.distance_squared_to(me) <= RANGE_M * RANGE_M and w.sees(me, point):
			ids.append(i)
	return ids


func sync(w: World) -> void:
	var shots := w.projectiles
	var me := w.player_pos()
	var count := 0
	if shots.size() > multimesh.instance_count:
		multimesh.instance_count = maxi(shots.size(), multimesh.instance_count * 2)
	for i in _visible(w, me):
		var point := Vector2(shots.pos_x[i], shots.pos_y[i])
		var diameter := clampf(shots.radius[i] * 2.35, 0.36, 0.68)
		var tf := Transform3D(
			Basis.IDENTITY.scaled(Vector3.ONE * diameter),
			SimPlane.to_3d(point, SimPlane.CORE_HEIGHT)
		)
		multimesh.set_instance_transform(count, tf)
		count += 1
	multimesh.visible_instance_count = count
