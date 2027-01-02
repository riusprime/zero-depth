extends "menagerie.gd"
## Transfer the shared ground gait to the painted mesh in summon-local space.
const Surface := preload("summon_surface.gd")
const FLEECE := preload("res://assets/models/summons/ram.res")
const COAT := preload("res://assets/models/summons/ram.jpg")
const CHEST := Vector3(0, 0.468, 0)
const NECK := Vector3(0.17, 0.10, 0)
var _skeleton := Skeleton3D.new()


func _joint(parent: Node3D, pivot: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = pivot
	parent.add_child(joint)
	return joint


func _assemble(_forms: Dictionary, _writer: Object) -> void:
	fur = Color(Models.FUR[kind])
	light = Color(Models.LIGHT[kind])
	dark = Color(Models.DARK[kind])
	body = _joint(self, CHEST)
	head = _joint(body, NECK)
	for i in 4:
		var hip := Vector3(0.31 if i < 2 else -0.31, 0.005, 0.23 if i % 2 == 0 else -0.23)
		thighs.append(_joint(body, hip))
		shins.append(_joint(thighs[i], Vector3.DOWN * 0.257))
		paws.append(_joint(shins[i], Vector3.DOWN * 0.235))
	_skeleton.scale = Vector3.ONE * 0.85
	add_child(_skeleton)
	var ram := Surface.attach(_skeleton, "Ram", FLEECE, COAT)
	Surface.bind(_skeleton, ram, ["Body", "Head", "FrontL", "FrontR", "RearL", "RearR"])


func _ground(t: float, walk: float, bank: float, hit: float, leap: float, calm: bool) -> void:
	super._ground(t, walk, bank, hit, leap, calm)
	head.rotation.z *= 0.60
	_skeleton.set_bone_pose(0, body.transform.translated_local(-CHEST))
	_skeleton.set_bone_pose(1, (body.transform * head.transform).translated_local(-CHEST - NECK))
	for i in 4:
		var foot := body.transform * thighs[i].transform * shins[i].transform * paws[i].transform
		var pivot := thighs[i].position
		pivot.y = 0.063
		_skeleton.set_bone_pose(i + 2, foot.translated_local(-pivot))
