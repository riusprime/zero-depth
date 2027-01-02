extends Node3D
## One MultiMesh per visible mesh of a held projectile. The scene root still
## owns its pose, interpolation and lifetime. Only static, mesh-only scenes
## qualify. Particles, moving parts and concurrent different tints stay separate.

var members: Array[Node3D] = []
var _layers: Array[MultiMesh] = []
var _offsets: Array[Transform3D] = []
var _materials: Array[ShaderMaterial] = []
var _names: Array[StringName] = []
var _colors := {}
var _speed := 1.0


func _init() -> void:
	process_priority = 1001
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false


## A different look can replace an empty batch. While two overlap the
## incoming shots use their original meshes until the old look has drained.
func matches(colors: Dictionary) -> bool:
	return colors == _colors


func attach(node: Node3D, colors: Dictionary, capacity: int, playback: float) -> bool:
	if not _layers.is_empty() and (not matches(colors) or playback != _speed):
		return false
	if members.size() >= capacity:
		return false
	var pieces := _pieces(node)
	if pieces.is_empty():
		return false
	if _layers.is_empty():
		_colors = colors.duplicate()
		_speed = playback
		for piece in pieces:
			_add_layer(piece, capacity)
	else:
		if pieces.size() != _layers.size():
			return false
		for k in pieces.size():
			var piece := pieces[k]
			if (
				piece.name != _names[k]
				or piece.mesh != _layers[k].mesh
				or piece.transform != _offsets[k]
			):
				return false
	for piece in pieces:
		piece.visible = false
	members.append(node)
	if node.is_physics_interpolated_and_enabled():
		# Prime the history after placement so a reused node starts here.
		node.get_global_transform_interpolated()
		node.reset_physics_interpolation()
	set_process(true)
	return true


func _add_layer(piece: MeshInstance3D, capacity: int) -> void:
	var layer := MultiMesh.new()
	layer.transform_format = MultiMesh.TRANSFORM_3D
	layer.mesh = piece.mesh
	layer.instance_count = capacity
	layer.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = layer
	mi.layers = piece.layers
	mi.cast_shadow = piece.cast_shadow
	mi.sorting_offset = piece.sorting_offset
	mi.sorting_use_aabb_center = piece.sorting_use_aabb_center
	var material := piece.material_override.duplicate() as ShaderMaterial
	mi.material_override = material
	add_child(mi)
	_names.append(piece.name)
	_materials.append(material)
	_layers.append(layer)
	_offsets.append(piece.transform)


func detach(node: Node3D) -> void:
	for part in _names:
		node.get_node(NodePath(part)).visible = true
	members.erase(node)
	if members.is_empty():
		visible = false
		set_process(false)


func pause(held: bool) -> void:
	for m in _materials:
		m.set_shader_parameter(&"time_scale", 0.0 if held else _speed)


func _process(_delta: float) -> void:
	var count := 0
	for node in members:
		if not node.is_visible_in_tree():
			continue
		var xf := node.global_transform
		if node.is_physics_interpolated_and_enabled():
			xf = node.get_global_transform_interpolated()
		for k in _layers.size():
			_layers[k].set_instance_transform(count, xf * _offsets[k])
		count += 1
	for layer in _layers:
		if layer.visible_instance_count != count:
			layer.visible_instance_count = count
	visible = count > 0


static func _pieces(node: Node3D) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	for child in node.get_children():
		if child is AnimationPlayer or child is Light3D:
			continue
		var piece := child as MeshInstance3D
		if piece == null or piece.get_child_count() > 0 or not piece.visible:
			return []
		if piece.mesh == null or not piece.material_override is ShaderMaterial:
			return []
		pieces.append(piece)
	return pieces
