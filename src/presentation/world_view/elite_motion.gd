extends RefCounted
## Combat poses use the simulation tick. The legs use distance travelled.
## The GLBs are authored at 60 Hz with the actor's travel removed.
const Rigged := preload("keeper_rig.gd")
const HEIGHTS := {
	WorldReader.KIND_IRON_DUELIST: 2.45,
	WorldReader.KIND_RAMPART: 1.65,
	WorldReader.KIND_STANDARD_BEARER: 3.15,
	WorldReader.KIND_HARPOONER: 2.15,
}
const COLORS := {
	WorldReader.KIND_IRON_DUELIST: Color("#FC8052"),
	WorldReader.KIND_RAMPART: Color("#FDB447"),
	WorldReader.KIND_STANDARD_BEARER: Color("#58E7B8"),
	WorldReader.KIND_HARPOONER: Color("#60D6FF"),
}
const MODELS := {
	WorldReader.KIND_IRON_DUELIST: &"iron_duelist",
	WorldReader.KIND_RAMPART: &"rampart",
	WorldReader.KIND_STANDARD_BEARER: &"standard_bearer",
	WorldReader.KIND_HARPOONER: &"harpooner",
}
const STRIDE_MPS := {
	WorldReader.KIND_IRON_DUELIST: 3.35,
	WorldReader.KIND_RAMPART: 3.15,
	WorldReader.KIND_STANDARD_BEARER: 2.75,
	WorldReader.KIND_HARPOONER: 2.95,
}

## The pointer should follow the moving flag, including the tail when it
## blows off the line of the crossbar. Project just the 3x5 bone grid.
const FLAG_ROWS := [
	[&"BannerTopL", &"BannerB1", &"BannerTopR"],
	[&"BannerA2", &"BannerB2", &"BannerC2"],
	[&"BannerA3", &"BannerB3", &"BannerC3"],
	[&"BannerA4", &"BannerB4", &"BannerC4"],
	[&"BannerHemL", &"BannerHemC", &"BannerHemR"],
]

var rig := Rigged.new()
var turn := 566
var travel := 0
var yaw := 0.0
var _tick := -1
var _clock := 0.0
var _stopped := 0.0
var _step := 0.0
var _walking := false
var _contact := -1


func build(avatar: EliteAvatar) -> bool:
	if not rig.mount(avatar, avatar.body, MODELS[avatar.kind], avatar.height):
		return false
	avatar.model = rig.model
	return true


func reset() -> void:
	rig.reset()
	turn = 566
	travel = 0
	yaw = 0.0
	_tick = -1
	_clock = 0.0
	_stopped = 0.0
	_step = 0.0
	_walking = false
	_contact = -1


func sync(avatar: EliteAvatar, reader: WorldReader, i: int) -> void:
	yaw = SimPlane.yaw_of(reader.actor_facing(i))
	if avatar.kind == WorldReader.KIND_IRON_DUELIST:
		turn = reader.duel_sweep_turn(i)
		travel = reader.duel_travel_ticks(i)
	var now := reader.tick()
	if now == _tick:
		return
	var dt := (now - _tick) / Rigged.RATE if _tick >= 0 else 0.0
	_tick = now
	if _attacking(avatar._state) and avatar._hold <= 0.0:
		attack(avatar, dt if dt <= .09 else 0.0)


static func _attacking(state: int) -> bool:
	return (
		state == WorldReader.STATE_WINDUP
		or state == WorldReader.STATE_ACTIVE
		or state == WorldReader.STATE_RECOVER
	)


func move(avatar: EliteAvatar, dt: float, distance: float) -> void:
	if _attacking(avatar._state) or avatar.dying():
		return
	_clock += dt * Rigged.RATE
	if distance > .0001 and distance < .75 and avatar._state == WorldReader.STATE_MOVE:
		_stopped = 0.0
		_walking = true
		_step += distance * Rigged.RATE / float(STRIDE_MPS[avatar.kind])
	else:
		_stopped += dt * Rigged.RATE
	if _walking:
		if _stopped < 3.0:
			rig.sample(&"walk", _step, dt, yaw)
			return
		if avatar.kind == WorldReader.KIND_STANDARD_BEARER and _stopped < 51.0:
			rig.sample(&"stop", _stopped - 3.0, dt, yaw)
			return
		_walking = false
		_clock = 0.0
	rig.sample(&"idle", _clock, dt, yaw)


func attack(avatar: EliteAvatar, dt: float) -> void:
	if not _attacking(avatar._state):
		return
	_walking = false
	_stopped = 0.0
	_clock = 0.0
	_step = 0.0
	var age := float(avatar._pose_age)
	var ability := avatar._pick == WorldReader.ELITE_ABILITY
	var winding := avatar._state == WorldReader.STATE_WINDUP
	var recover := avatar._state == WorldReader.STATE_RECOVER
	match avatar.kind:
		WorldReader.KIND_IRON_DUELIST:
			_duel(ability, winding, recover, age, dt)
		WorldReader.KIND_STANDARD_BEARER:
			if not ability:
				var at := age * 60.0 / 48.0 if winding else 60.0
				if recover:
					at += age * 84.0 / 30.0
				rig.sample(&"sweep", at, dt, yaw)
				_pivot(-.232, at, 60.0)
			elif winding:
				rig.sample(&"plant", age, dt, yaw)
			elif recover:
				# A broken standard leaves a long opening. An expired
				# guard simply lifts the staff back off the ground.
				if avatar._vulnerable:
					rig.sample(&"stagger", age, dt, yaw)
				else:
					rig.sample(&"plant", 60.0 - age * 2.0, dt, yaw)
			else:
				rig.sample(&"hold", age, dt, yaw)
		WorldReader.KIND_RAMPART:
			if recover:
				if avatar._vulnerable:
					rig.sample(&"slump", age, dt, yaw)
				else:
					rig.sample(&"idle", age, dt, yaw)
			elif ability:
				rig.sample(&"charge", age if winding else 63.0 + age, dt, yaw)
			else:
				rig.sample(&"bank", age if winding else 48.0 + age, dt, yaw)
		WorldReader.KIND_HARPOONER:
			if winding:
				rig.sample(&"cast", age, dt, yaw)
			elif not recover:
				rig.sample(&"cast", 60.0 + age, dt, yaw)
			elif avatar._vulnerable:
				rig.sample(&"miss", age, dt, yaw)
			else:
				rig.sample(&"cast", 116.0 + age * 81.0 / 30.0, dt, yaw)


func _duel(ability: bool, winding: bool, recover: bool, age: float, dt: float) -> void:
	var first := &"charged" if turn > 0 else &"rise"
	if ability:
		# Twenty advancing ticks and two five-tick plants. Keep the final
		# frames for actual travel even if the player is already up close.
		var at := age + 1.0
		if winding:
			_contact = -1
			var release := 84.0 - maxf(travel, 1.0)
			if at > 30.0:
				at = lerpf(30.0, release, (at - 30.0) / 54.0)
		elif recover:
			at = 84.0 + age
		else:
			if travel <= 0 and _contact < 0:
				_contact = int(age)
			at = 84.0 - travel
			if _contact >= 0:
				at += minf(4.0, age - _contact)
		rig.sample(first, at, dt, yaw)
		return
	# Both lunges hand off at the same guard. Preserve the follow-through
	# of the first attack inside the 48-tick warning of its return cut.
	if winding and age < 14.0:
		var join := 85.0
		if rig.clip == first:
			join = maxf(join, rig.at)
		rig.sample(first, maxf(join, 85.0 + age * 17.0 / 13.0), dt, yaw)
		return
	var at := (age - 14.0) * 48.0 / 34.0 if winding else 48.0
	if recover:
		at += age
	rig.sample(&"cut" if turn > 0 else &"reverse", at, dt, yaw)
	_pivot(.764 if turn > 0 else -.447, at, 48.0)


## Redirect the weapon across the announced flank. The angles compensate
## for the blade or staff's offset from the pelvis on the contact key.
## Leave both feet where the animator put them by turning above the hips.
func _pivot(angle: float, at: float, strike: float) -> void:
	var weight := smoothstep(strike - 27.0, strike - 2.0, at)
	weight *= 1.0 - smoothstep(strike + 6.0, strike + 37.0, at)
	if weight <= 0.0:
		return
	var bone := rig.skeleton.find_bone(&"Spine")
	var parent := rig.skeleton.get_bone_parent(bone)
	var up := rig.skeleton.get_bone_global_pose(parent).basis.inverse() * Vector3.UP
	var twist := Quaternion(up.normalized(), angle * weight)
	rig.skeleton.set_bone_pose_rotation(bone, twist * rig.skeleton.get_bone_pose_rotation(bone))


func flag_distance(xf: Transform3D, eye: Vector3, ray: Vector3) -> float:
	var nearest := INF
	var prev := PackedVector3Array()
	for row: Array in FLAG_ROWS:
		var strip := PackedVector3Array()
		for name: StringName in row:
			strip.append(xf * rig.socket(name))
		if not prev.is_empty():
			for j in 2:
				var upper: Variant = Geometry3D.ray_intersects_triangle(
					eye, ray, prev[j], prev[j + 1], strip[j]
				)
				var lower: Variant = Geometry3D.ray_intersects_triangle(
					eye, ray, strip[j], prev[j + 1], strip[j + 1]
				)
				if upper != null:
					nearest = minf(nearest, eye.distance_to(upper))
				if lower != null:
					nearest = minf(nearest, eye.distance_to(lower))
		prev = strip
	return nearest
