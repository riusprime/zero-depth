class_name ClothMesh
extends ArrayMesh
## Keep the last CPU vertex arrays while this piece of cloth is visible. A dash
## can freeze that pose without asking the rendering server to download it.
## Each newly drawn pose supplies fresh arrays. The material lives on its node.

var _pose: Array = []


func redraw(arrays: Array) -> void:
	clear_surfaces()
	_pose = arrays
	if not _pose.is_empty():
		add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pose)


func snapshot() -> ArrayMesh:
	var frozen := ArrayMesh.new()
	if not _pose.is_empty():
		frozen.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pose)
	return frozen
