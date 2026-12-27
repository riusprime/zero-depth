extends RefCounted
## Model-space sockets for the three hand-posed enemies. X is forward, Z is
## the right side. The original triangulated panels keep their UVs and paint.
## A parent carries the next joint, so the wrist always follows the shoulder.
const BREAKER := {
	"body": ["", Vector3(0, .88, 0)],
	"head": ["body", Vector3(.26, 1.83, 0)],
	"back_slab": ["body", Vector3(-.44, 1.74, 0)],
	"arm_r": ["body", Vector3(.06, 1.64, .70)],
	"elbow_r": ["arm_r", Vector3(.14, 1.18, .96)],
	"arm_l": ["body", Vector3(.02, 1.66, -.80)],
	"elbow_l": ["arm_l", Vector3(-.06, 1.17, -1.08)],
	"leg_l": ["", Vector3(.04, .81, -.41)],
	"knee_l": ["leg_l", Vector3(.25, .41, -.50)],
	"leg_r": ["", Vector3(-.12, .81, .34)],
	"knee_r": ["leg_r", Vector3(-.20, .41, .30)],
}
const HUNTER := {
	"body": ["", Vector3(-.08, .95, 0)],
	"head": ["body", Vector3(.12, 1.51, 0)],
	"shards": ["body", Vector3(-.30, 1.62, 0)],
	"blade_r": ["body", Vector3(.02, 1.39, .31)],
	"elbow_r": ["blade_r", Vector3(-.04, 1.12, .53)],
	"blade_l": ["body", Vector3(.03, 1.39, -.31)],
	"elbow_l": ["blade_l", Vector3(-.04, 1.12, -.53)],
	"leg_l": ["", Vector3(-.12, .99, -.17)],
	"knee_l": ["leg_l", Vector3(-.17, .61, -.43)],
	"leg_r": ["", Vector3(-.12, .99, .17)],
	"knee_r": ["leg_r", Vector3(-.25, .61, .45)],
}
const CONDUIT := {
	"body": ["", Vector3(0, .93, 0)],
	"hem": ["body", Vector3(0, .75, 0)],
	"head": ["body", Vector3(.0, 1.60, 0)],
	"ring": ["body", Vector3(-.01, 1.41, .02)],
	"shards": ["body", Vector3(0, 1.5, 0)],
	"staff": ["body", Vector3(.242, 1.20, -.37)],
}
const TIP := {
	"arm_r": "elbow_r",
	"arm_l": "elbow_l",
	"blade_l": "elbow_l",
	"blade_r": "elbow_r",
	"leg_l": "knee_l",
	"leg_r": "knee_r",
}


static func joints(kind: int) -> Dictionary:
	match kind:
		WorldReader.KIND_BREAKER:
			return BREAKER
		WorldReader.KIND_RIFT_HUNTER:
			return HUNTER
	return CONDUIT


static func make_chain(model: Node3D, kind: int, parts: Dictionary, scale: float) -> void:
	var layout := joints(kind)
	for name: String in layout:
		var parent: String = layout[name][0]
		var socket: Vector3 = layout[name][1]
		var joint := Node3D.new()
		joint.name = name
		if parent.is_empty():
			model.add_child(joint)
		else:
			parts[parent].add_child(joint)
			socket -= layout[parent][1] as Vector3
		joint.position = socket / scale
		parts[name] = joint


static func mount(
	kind: int, parts: Dictionary, piece: MeshInstance3D, name: String, pivot: Vector3, scale: float
) -> void:
	var socket: String = TIP.get(name, name)
	if kind == WorldReader.KIND_CONDUIT and name == "body":
		socket = "hem"
	parts[socket].add_child(piece)
	piece.position = pivot - (joints(kind)[socket][1] as Vector3) / scale


## Packed skin weights are built offline from the final imported triangle
## order. Validate the bind and sample every 113th vertex before accepting a
## bake. A different kit should never be bound to the wrong bones.
static func attach(avatar: EliteAvatar, arrays: Array) -> void:
	var path := "res://assets/models/enemies/%s_weights.res" % avatar.MODEL_IDS[avatar.kind]
	if not ResourceLoader.exists(path):
		return
	var asset := load(path) as Resource
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sample: PackedVector3Array = asset.get_meta(&"sample")
	var targets: Dictionary = asset.get_meta(&"joints")
	var bones: PackedInt32Array = asset.get_meta(&"indices")
	var weights: PackedFloat32Array = asset.get_meta(&"weights")
	var ok := (
		v.size() == int(asset.get_meta(&"count"))
		and sample.size() == ceili(float(v.size()) / 113.0)
		and bones.size() == v.size() * 4
		and weights.size() == bones.size()
	)
	for name: String in targets:
		var number: int = targets[name]
		ok = (
			ok
			and avatar.parts.has(name)
			and number >= 0
			and number < avatar.merged_rig.nodes.size()
			and avatar.merged_rig.nodes[number] == avatar.parts[name]
		)
	for i in sample.size():
		ok = ok and sample[i].distance_squared_to(v[i * 113]) < 0.000001
	if not ok:
		push_warning("Elite mesh changed. Rebuild weights with scripts/assets/elite_skin.gd.")
		return
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	avatar.merged_rig.set_meta(&"weighted", true)
