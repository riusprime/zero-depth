extends RefCounted
## Assemble the colored facets of one moving part into a single draw.
## The red channel of UV is the amount of self illumination at a vertex.
const SURFACE := preload("facet_surface.gdshader")
var _tool := SurfaceTool.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish(parent: Node3D, label: String, offset := Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.position = offset
	_tool.index()
	# The summoner prepares one rigid surface per species. During that off-tree
	# pass keep the source arrays on the CPU, without uploading temporary meshes.
	if parent.has_meta(&"collect_facets"):
		piece.set_meta(&"collect_facets", _tool.commit_to_arrays())
		parent.add_child(piece)
		return piece
	piece.mesh = _tool.commit()
	# The material lives with the scene, shared down the hierarchy.
	var holder := parent
	while holder.get_parent() is Node3D and not holder.has_meta(&"facet_material"):
		holder = holder.get_parent()
	if not holder.has_meta(&"facet_material"):
		var mat := ShaderMaterial.new()
		mat.shader = SURFACE
		holder.set_meta(&"facet_material", mat)
	piece.material_override = holder.get_meta(&"facet_material")
	parent.add_child(piece)
	return piece


func face(a: Vector3, b: Vector3, c: Vector3, color: Color, shine := 0.0) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-14:
		return
	_tool.set_color(color.srgb_to_linear())
	_tool.set_uv(Vector2(shine, 0))
	_tool.set_normal(normal.normalized())
	# Godot's front face is clockwise.
	_tool.add_vertex(a)
	_tool.add_vertex(c)
	_tool.add_vertex(b)


## An elliptical cross-section transported down a spine. The two radii
## measure the extent along the projected pole and across it.
func sweep(
	path: Array, radii: Array, color: Color, shine := 0.0, sides := 8, pole := Vector3.UP
) -> void:
	var last := PackedVector3Array()
	var axis := pole
	for i in path.size():
		var at: Vector3 = path[i]
		var tangent: Vector3 = (
			(path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		)
		if absf(axis.dot(tangent)) > 0.996:
			axis = Vector3.RIGHT if absf(tangent.x) < 0.8 else Vector3.BACK
		var across := tangent.cross(axis).normalized()
		axis = across.cross(tangent)
		var radius: Vector2 = radii[i] if radii[i] is Vector2 else Vector2.ONE * float(radii[i])
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			ring.append(at + axis * cos(a) * radius.x + across * sin(a) * radius.y)
		for j in sides:
			var k := (j + 1) % sides
			if i == 0:
				face(at, ring[k], ring[j], color, shine)
			else:
				face(last[j], last[k], ring[k], color, shine)
				face(last[j], ring[k], ring[j], color, shine)
			if i == path.size() - 1:
				face(at, ring[j], ring[k], color, shine)
		last = ring


func gem(at: Vector3, size: Vector3, color: Color, shine := 0.0, sides := 8) -> void:
	var h := Vector3.UP * size.y
	sweep(
		[at - h, at, at + h],
		[0.001, Vector2(size.x, size.z), 0.001],
		color,
		shine,
		sides,
		Vector3.RIGHT
	)


func band(y: float, r: float, h: float, col: Color, shine := 0.0, sides := 12) -> void:
	var bevel := minf(h * 0.24, r * 0.12)
	sweep(
		[
			Vector3.UP * (y - h * 0.5),
			Vector3.UP * (y - h * 0.5 + bevel),
			Vector3.UP * (y + h * 0.5 - bevel),
			Vector3.UP * (y + h * 0.5)
		],
		[r - bevel, r, r, r - bevel],
		col,
		shine,
		sides,
		Vector3.RIGHT
	)
