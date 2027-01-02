extends "menagerie.gd"
## Runtime deformation only. All travel, hit and return times come from the live summon.
const Surface := preload("summon_surface.gd")
const MODELS := {
	Kind.CAT:
	[
		preload("res://assets/models/summons/cat.res"),
		preload("res://assets/models/summons/cat.jpg"),
		1.41,
		"SaberCat"
	],
	Kind.WOLF:
	[
		preload("res://assets/models/summons/wolf.res"),
		preload("res://assets/models/summons/wolf.jpg"),
		1.33,
		"Wolf"
	],
	FOX:
	[
		preload("res://assets/models/summons/fox.res"),
		preload("res://assets/models/summons/fox.jpg"),
		1.1,
		"Fox"
	],
	Kind.SENTINEL:
	[
		preload("res://assets/models/summons/sentinel.res"),
		preload("res://assets/models/summons/sentinel.jpg"),
		1.31,
		"Sentinel"
	],
	Kind.HOUND:
	[
		preload("res://assets/models/summons/hound.res"),
		preload("res://assets/models/summons/hound.jpg"),
		1.05,
		"Hound"
	],
	Kind.MOTH:
	[
		preload("res://assets/models/summons/moth.res"),
		preload("res://assets/models/summons/moth.jpg"),
		1.36,
		"Moth"
	],
	Kind.SPIDER:
	[
		preload("res://assets/models/summons/spider.res"),
		preload("res://assets/models/summons/spider.jpg"),
		0.98,
		"Spider"
	],
	Kind.SHADE:
	[
		preload("res://assets/models/summons/shade.res"),
		preload("res://assets/models/summons/shade.jpg"),
		1.19,
		"Shade"
	],
}
const FEET := ["Body", "Head", "Tail", "FrontL", "FrontR", "RearL", "RearR"]
const WINGS := ["Body", "Left", "Right", "LeftTip", "RightTip"]
const CLOTH := [
	"Hood", "Left", "Right", "Fold1", "Fold2", "Fold3", "Fold4", "Fold5", "Fold6", "Fold7"
]
const LEGS := ["Body", "LeftA", "LeftB", "LeftC", "RightA", "RightB", "RightC"]
var crouch := false
var _lift := 0.0
var _impact := 0.0
var _bones := Skeleton3D.new()


func _assemble(_forms: Dictionary, _writer: Object) -> void:
	var model: Array = MODELS[kind]
	fur = Color(Models.FUR[kind])
	light = Color(Models.LIGHT[kind])
	dark = Color(Models.DARK[kind])
	body = _bones
	add_child(body)
	body.scale = Vector3.ONE * model[2]
	var part := Surface.attach(_bones, model[3], model[0], model[1])
	var labels := FEET
	if kind == Kind.SPIDER:
		labels = LEGS
	elif kind == Kind.SHADE:
		labels = CLOTH
	elif kind == FOX:
		labels = FEET + ["Brush"]
	elif kind == Kind.MOTH:
		labels = WINGS
	Surface.bind(_bones, part, labels)


func _pose_joint(
	index: int,
	pivot: Vector3,
	rotation_offset: Vector3,
	offset: Vector3,
	root := Transform3D.IDENTITY
) -> void:
	var local_pose := Transform3D(Basis.from_euler(rotation_offset), pivot + offset)
	_bones.set_bone_pose(index, root * local_pose.translated_local(-pivot))


# Distance drives the short throw to a newly posted position. Once planted,
# the next pulse owns the anticipation, even if the last ring hit no enemy.
func windup(left: int, since: int, distance := 0.0) -> void:
	_lift = (1.0 - smoothstep(7, 25, left)) * smoothstep(0, 7, left)
	if distance > 0.0:
		_lift = smoothstep(0, 1.56, distance)
	_impact = (1.0 - smoothstep(0, 10, since)) if since >= 0 else 0.0


func _ground(t: float, walk: float, bank: float, hit: float, leap: float, calm: bool) -> void:
	var rock := kind == Kind.SENTINEL
	var stride := 0.083 if rock else (0.105 if kind == FOX else 0.123)
	var air := leap / body.scale.x
	var breath := 0.0 if calm else sin(t * 3.47) * 0.008
	var dip := absf(sin(_phase)) * walk * 0.024 + breath
	var raise := 0.0 if calm else _lift
	var slam := 0.0 if calm else _impact
	var coil := 0.0 if calm or not crouch else 1.0
	dip += 0.042 * raise - 0.046 * slam - 0.058 * coil
	if rock:
		hit = 0.0
	var chest := Vector3(0, 0.385, 0)
	_pose_joint(
		0,
		chest,
		Vector3(-0.15 * bank, 0, -0.095 * hit + 0.23 * raise - 0.14 * slam - 0.1 * coil),
		Vector3(0.045 * hit + 0.033 * slam - 0.044 * raise, dip + air - 0.032 * hit, 0)
	)
	var root := _bones.get_bone_pose(0)
	var neck := Vector3(0.13, 0.49 if kind == Kind.HOUND else 0.342, 0)
	_pose_joint(
		1,
		neck,
		Vector3(0, bank * 0.1, breath * 3.0 - 0.104 * hit - 0.055 * walk),
		Vector3.ZERO,
		root
	)
	if not rock:
		var sway := 0.0 if calm else 0.125 * sin(t * 4.8) - bank * 0.21
		var base := Vector3(-0.32, 0.4, 0) if kind == Kind.CAT else Vector3(-0.21, 0.31, 0)
		_pose_joint(2, base, Vector3(0, sway, breath * 5.0 - air * 0.88), Vector3.ZERO, root)
		if kind == FOX:
			var brush := 0.0 if calm else 0.22 * sin(t * 4.8 - 1.1) - bank * 0.24
			_pose_joint(
				7,
				Vector3(-0.31, 0.44, 0),
				Vector3(brush * 0.62, brush, breath * 8.0),
				Vector3.ZERO,
				_bones.get_bone_pose(2)
			)
	# Opposite feet share a stance. Recover the hoof smoothly, then plant
	# it on the ground through the second half of the step.
	for i in 4:
		var phase := _phase + (PI if i == 1 or i == 2 else 0.0)
		var swing := sin(phase) * walk
		var lift := maxf(0.0, cos(phase)) * walk
		var delta := Vector3(swing * stride, air + 0.082 * lift, 0)
		var pivot := Vector3(0.22 if i < 2 else -0.22, 0.05, 0)
		var angle := 0.11 * lift
		if rock and i < 2:
			var side := 1.0 if i == 0 else -1.0
			var shoulder := Vector3(-0.062, 0.464, 0.28 * side)
			var drive := Vector3(0.026 * slam, 0.0, 0.038 * side * raise)
			var turn := Vector3(side * 0.19 * raise, 0.0, 1.56 * raise)
			_pose_joint(3 + i, shoulder, turn, delta * (1.0 - maxf(raise, slam)) + drive)
			continue
		if kind == Kind.CAT:
			var front := 1.0 if i < 2 else -1.0
			var bound := _bound if not calm else 0.0
			var reach := sin(_phase + 0.29 * (i % 2)) * front
			delta.x += front * (0.39 * air + 0.034 * coil) + bound * (0.112 * reach - delta.x)
			delta.y += 0.052 * bound * maxf(0, cos(_phase) * front)
			angle += front * air
		_pose_joint(3 + i, pivot, Vector3(0, 0, angle), delta)


func _flight(t: float, walk: float, bank: float, hit: float, calm: bool) -> void:
	var motion := 0.0 if calm else 1.0
	if kind == Kind.SHADE:
		_drift(t, walk, bank, hit, motion)
		return
	var beat := 16.4 * t + 0.39 * sin(2.1 * t)
	var stroke := (sin(beat) + 0.14 * sin(2.0 * beat)) * motion
	body.position.y = 0.94 + motion * 0.04 * sin(3.1 * t) + 0.057 * stroke - 0.08 * hit
	_pose_joint(
		0, Vector3.ZERO, Vector3(-0.32 * bank, 0, -0.09 * walk - 0.06 * stroke), Vector3.ZERO
	)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var hinge := Vector3(0, 0.033, 0.059 * side)
		var flap := 0.39 + 0.93 * stroke
		var sweep := -0.07 * walk + 0.11 * cos(beat) * motion
		_pose_joint(
			1 + i,
			hinge,
			Vector3(side * flap, side * sweep, 0.0),
			Vector3.ZERO,
			_bones.get_bone_pose(0)
		)
		var flex := -0.41 * cos(beat - 0.19) * motion
		_pose_joint(
			3 + i,
			Vector3(0, 0.108, 0.257 * side),
			Vector3(side * flex, 0, 0),
			Vector3.ZERO,
			_bones.get_bone_pose(1 + i)
		)


func _drift(t: float, walk: float, bank: float, hit: float, motion: float) -> void:
	var tide := 3.43 * t
	var sway := sin(tide) * motion
	body.position.y = 0.87 + sway * 0.113 + 0.05 * walk - 0.11 * hit
	_pose_joint(
		0,
		Vector3.UP * 0.18,
		Vector3(-0.28 * bank, 0.09 * sway, -0.18 * walk - 0.19 * hit + 0.07 * sway),
		Vector3.ZERO
	)
	var root := _bones.get_bone_pose(0)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var wave := sin(tide - 0.98 + side * 0.69) * motion
		var hang := 0.86 + wave * 0.25 - 0.23 * walk
		var trail := -0.37 - walk * 0.46 + 0.17 * wave
		_pose_joint(
			1 + i,
			Vector3(0, 0.115, 0.078 * side),
			Vector3(side * hang, side * trail, 0),
			Vector3.ZERO,
			root
		)
	for j in 7:
		var lane := (j - 3) * 0.125
		var phase := tide - 1.68 + j * 1.17
		var curl := motion * sin(phase)
		var drift := Vector3(
			-0.054 - 0.125 * walk + 0.054 * curl,
			0.049 * curl + 0.043 * walk,
			0.061 * motion * cos(phase * 0.8) - bank * 0.135
		)
		_pose_joint(
			3 + j,
			Vector3(0, 0, lane),
			Vector3(0.14 * sway, 0.19 * curl, -0.24 * walk + 0.15 * curl),
			drift,
			root
		)


func _crawl(walk: float, bank: float, hit: float) -> void:
	var lift := 0.026 * absf(sin(_phase)) * walk
	_pose_joint(
		0,
		Vector3.UP * 0.55,
		Vector3(-bank * 0.16, 0, -0.22 * hit),
		Vector3(0.055 * hit, lift - 0.06 * hit, 0)
	)
	for i in 6:
		var phase := _phase + (i % 2) * PI
		var step := Vector3(0.082 * sin(phase), 0.103 * maxf(0.0, cos(phase)), 0) * walk
		_pose_joint(1 + i, Vector3.ZERO, Vector3.ZERO, step)
