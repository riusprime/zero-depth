extends RefCounted
## One VAT batch per sculpted part. Instances never keep a simulation object or
## an animation player alive. The same six rigs feed the offline table bake.
enum Kind { BEETLE, HAND, GUN, CHEST, BOLT, DIE }
const PropRig := preload("../prop_vat.gd")
const Beetle := preload("beetle_rig.gd")
const Hand := preload("clock_rig.gd")
const Gun := preload("recoil_rig.gd")
const Chest := preload("salvo_rig.gd")
const Bolt := preload("rocket_rig.gd")
const Die := preload("die_rig.gd")
const RIGS := [Beetle, Hand, Gun, Chest, Bolt, Die]
# Three active 12-tick rockets at four-tick spacing. Leave one extra visible
# instance to cover a restarted burst. Eight hands cover motion on both sides
# of the contact frame plus the shortest allowed echo interval.
const LIMIT := [1, 8, 6, 1, 4, 6]
const BY_CARD := {
	&"spell_rune_beetle": [Kind.BEETLE],
	&"spell_second_hand": [Kind.HAND],
	&"crossfire": [Kind.GUN],
	&"treasure_fleet": [Kind.CHEST, Kind.BOLT],
	&"bad_luck_charm": [Kind.DIE],
}
var batches := {}
var _used := PackedInt32Array()
var _boxes: Array[AABB] = []
var _first := Color.TRANSPARENT
var _second := Color.TRANSPARENT


func _init() -> void:
	_used.resize(RIGS.size())
	_boxes.resize(RIGS.size())


static func make(kind: int) -> MultiMeshInstance3D:
	var rig = RIGS[kind]
	return PropRig.draw_set(rig.KEY, rig.build, LIMIT[kind], rig.BOUNDS, "", kind == Kind.BEETLE)


func prepare(host: Node3D, id: StringName) -> void:
	for kind: int in BY_CARD.get(id, []):
		if not batches.has(kind):
			var node := make(kind)
			batches[kind] = node
			host.add_child(node)


func inlays(first: Color, second: Color) -> void:
	if _first == first and _second == second:
		return
	var model: MultiMeshInstance3D = batches[Kind.BEETLE]
	var mat := model.material_override as ShaderMaterial
	mat.set_shader_parameter("zd_first", first)
	mat.set_shader_parameter("zd_second", second)
	_first = first
	_second = second


func begin() -> void:
	_used.fill(0)


func put(kind: int, pose: Transform3D, drive: Vector4, power: float) -> void:
	var i := _used[kind]
	if i >= int(LIMIT[kind]):
		return
	var node: MultiMeshInstance3D = batches[kind]
	PropRig.set_pose(node, i, pose, drive, power)
	var bounds: AABB = pose * RIGS[kind].BOUNDS
	_boxes[kind] = bounds if i == 0 else _boxes[kind].merge(bounds)
	_used[kind] += 1


func end() -> void:
	for k: int in batches:
		var mm: MultiMesh = batches[k].multimesh
		if _used[k] > 0:
			mm.custom_aabb = _boxes[k]
		if mm.visible_instance_count != _used[k]:
			mm.visible_instance_count = _used[k]


func hide_all() -> void:
	begin()
	end()
