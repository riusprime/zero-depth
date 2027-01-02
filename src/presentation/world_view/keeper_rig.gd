extends RefCounted
## The owner's GLBs are already skinned. Keep their Skeleton3D and imported
## local keys intact. Sample at the combat clock so hit-stop, slow and a
## restored windup all show the right frame. Only a change of clip blends.
const DIR := "res://assets/models/keeper/"
const LOOPS := [&"idle", &"walk", &"heal", &"heal_walk", &"hold"]
const BLEND := 5.0 / 60.0
const SETTLE := 11.0 / 60.0
const RATE := 60.0

var model: Node3D
var skeleton: Skeleton3D
var mesh: MeshInstance3D
var clip: StringName
var at := 0.0
var _clips := {}
var _from_rot: Array[Quaternion] = []
var _from_pos := PackedVector3Array()
var _blend := 0.0
var _settle := 0.0
var _cloth := false
var _yaw := 0.0
var _facing_set := false
var _drag := 0.0
var _hem := 0.0


class Take:
	var keys: Animation
	var bones := PackedInt32Array()
	var bends := PackedVector3Array()
	var gains := PackedFloat32Array()

	func _init(animation: Animation, rig: Skeleton3D) -> void:
		keys = animation
		for i in animation.get_track_count():
			var path := animation.track_get_path(i)
			var joint := path.get_subname(0)
			var bone := rig.find_bone(joint)
			bones.append(bone)
			var gain := _fabric(joint)
			gains.append(gain)
			var axis := Vector3.ZERO
			if gain > 0.0:
				# Bending around the radial axis makes a vertical strip
				# lag tangentially. Twisting around Y only spins it in place.
				axis = rig.get_bone_global_rest(bone).origin
				axis.y = 0.0
				axis = axis.normalized()
			bends.append(axis)

	## Cloth folds and vertical motion are in the authored keys. A live
	## change of heading adds drag toward the hem without moving the seam.
	static func _fabric(joint: String) -> float:
		var row := joint.right(1)
		if not row.is_valid_int():
			return 0.0
		if joint.begins_with("Hood"):
			return 0.04 * int(row)
		for prefix: String in ["Cape", "Banner", "Robe"]:
			if joint.begins_with(prefix):
				return 0.08 + 0.04 * int(row)
		return 0.0


func mount(actor: AvatarBase, body: Node3D, id: StringName, height: float) -> bool:
	var path := DIR + String(id) + ".glb"
	if not ResourceLoader.exists(path):
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		return false
	model = scene.instantiate() as Node3D
	skeleton = model.get_node("Skeleton3D") as Skeleton3D
	mesh = skeleton.get_child(0) as MeshInstance3D
	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	player.active = false
	for key in player.get_animation_list():
		_clips[key] = Take.new(player.get_animation(key), skeleton)
	for i in skeleton.get_bone_count():
		_from_pos.append(skeleton.get_bone_pose_position(i))
		_from_rot.append(skeleton.get_bone_pose_rotation(i))
	# GLB authors face +Z. ActorViews aims along +X.
	model.rotation.y = PI * 0.5
	model.scale = Vector3.ONE * height
	body.add_child(model)
	var atlas := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	_cloth = id == &"standard_bearer" or id == &"mender"
	var mat := actor.shared_body(int(actor.get(&"kind")), Color.WHITE, atlas.albedo_texture, _cloth)
	if id != &"mender" and ArtLayers.has(ArtLayers.ACTORS):
		mat = EnemyLooks.elite_plate(mat)
	mesh.material_override = mat
	mesh.extra_cull_margin = 1.8
	actor.set_meta(&"owner_skeleton", true)
	actor._hit_pieces.append(mesh)
	reset()
	return true


func reset() -> void:
	skeleton.reset_bone_poses()
	clip = &""
	_facing_set = false
	_drag = 0.0
	_hem = 0.0
	_blend = 0.0
	_settle = 0.0
	sample(&"idle", 0.0, 0.0)


func socket(key: StringName) -> Vector3:
	var bone := skeleton.find_bone(key)
	assert(bone >= 0)
	return model.transform * (skeleton.transform * skeleton.get_bone_global_pose(bone).origin)


func sample(key: StringName, frame: float, dt: float, yaw := 0.0) -> void:
	var take: Take = _clips[key]
	var duration := take.keys.length
	var t := maxf(0.0, frame) / RATE
	t = fposmod(t, duration) if key in LOOPS else minf(t, duration)
	at = t * RATE
	if key != clip:
		var live := dt > 0.0 and clip != &""
		var entering := key != &"hold" and (key in LOOPS or frame < 8.0)
		_blend = BLEND if live and entering else 0.0
		# The pole plants immediately. Only the free strips take longer
		# to hand off from the downward swing to the wind in the hold.
		_settle = SETTLE if live and _cloth else 0.0
		if _blend > 0.0 or _settle > 0.0:
			for i in skeleton.get_bone_count():
				_from_pos[i] = skeleton.get_bone_pose_position(i)
				_from_rot[i] = skeleton.get_bone_pose_rotation(i)
		clip = key
	_blend = maxf(0.0, _blend - dt)
	var mix := 1.0 - smoothstep(0.0, BLEND, _blend)
	_settle = maxf(0.0, _settle - dt)
	var cloth_mix := 1.0 - smoothstep(0.0, SETTLE, _settle)
	if dt > 0.0 and _facing_set and not ViewPrefs.reduced_motion:
		_drag = clampf((_drag - angle_difference(_yaw, yaw)) * exp(-8.5 * dt), -0.5, 0.5)
		_hem = lerpf(_hem, _drag, 1.0 - exp(-16.0 * dt))
	else:
		_drag = 0.0
		_hem = 0.0
	_facing_set = dt > 0.0
	_yaw = yaw
	for k in take.bones.size():
		var bone := take.bones[k]
		match take.keys.track_get_type(k):
			Animation.TYPE_ROTATION_3D:
				var turn := take.keys.rotation_track_interpolate(k, t)
				if take.gains[k] > 0.0 and absf(_hem) > .0001 and take.bends[k] != Vector3.ZERO:
					turn = Quaternion(take.bends[k], take.gains[k] * _hem) * turn
				if _settle > 0.0 and take.gains[k] > 0.0:
					turn = _from_rot[bone].slerp(turn, cloth_mix)
				elif _blend > 0.0:
					turn = _from_rot[bone].slerp(turn, mix)
				skeleton.set_bone_pose_rotation(bone, turn)
			Animation.TYPE_POSITION_3D:
				var place := take.keys.position_track_interpolate(k, t)
				if _blend > 0.0:
					place = _from_pos[bone].lerp(place, mix)
				skeleton.set_bone_pose_position(bone, place)
