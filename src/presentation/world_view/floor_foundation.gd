extends RefCounted
## A continuous plinth under the existing room, doorway and wall footprints.
## One shared masonry surface per visibility group. No collisions or new wall IDs.
const UPPER := -0.008
const LIP := StarVoid.ROCK_LIP
const FOOT := StarVoid.ROCK_FOOT
const OUT := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
# Horizontal extension, height, face value. The cut under the lip and a darker
# lower course break up the vertical face without another material or draw.
const SECTION := [
	Vector3(0, UPPER, 1.0),
	Vector3(LIP, UPPER, 1.25),
	Vector3(LIP, -0.18, 1.02),
	Vector3(0.055, -0.25, 0.63),
	Vector3(0.055, -1.66, 0.84),
	Vector3(0.095, -1.70, 0.68),
	Vector3(0.095, -1.83, 0.72),
	Vector3(0.00, FOOT, 0.48),
]


static func queue(
	q: ViewBuildQueue,
	stage: Node3D,
	ground: Array,
	hidden: Dictionary,
	kit: StageKit,
	conceal: Callable
) -> MeshInstance3D:
	var groups := hidden.duplicate()
	groups[-1] = ground
	var layers := {}
	var main := MeshInstance3D.new()
	main.name = "Foundation"
	stage.add_child(main)
	q.add_next_worker("foundation_layout", _prepare.bind(groups, kit.masonry_tiles, layers))
	q.add_next_surface("foundation_surface", _mount.bind(main, kit.masonry, layers, conceal))
	return main


static func _prepare(groups: Dictionary, tiles: Vector2, layers: Dictionary) -> void:
	for room: int in groups:
		var rects: Array = groups[room]
		if not rects.is_empty():
			layers[room] = surface(rects, tiles)


static func _mount(
	main: MeshInstance3D, material: Material, layers: Dictionary, conceal: Callable
) -> void:
	for room: int in layers:
		var surface_node := main
		if room >= 0:
			surface_node = MeshInstance3D.new()
			surface_node.name = "HiddenFoundation%d" % room
			main.add_child(surface_node)
			conceal.call(surface_node, room)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, layers[room])
		surface_node.mesh = mesh
		surface_node.material_override = material
		surface_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func surface(rects: Array, tiles: Vector2) -> Array:
	var b := ProceduralWall.Buf.new()
	b.face_w = tiles.x
	b.top_w = tiles.y
	for r: Rect2 in rects:
		if not r.has_area():
			continue
		var prev := PackedVector3Array()
		for section: Vector3 in SECTION:
			var a := SimPlane.to_3d(r.position, section.y)
			var c := SimPlane.to_3d(r.end, section.y)
			var left := minf(a.x, c.x) - section.x
			var right := maxf(a.x, c.x) + section.x
			var front := minf(a.z, c.z) - section.x
			var back := maxf(a.z, c.z) + section.x
			var ring := PackedVector3Array(
				[
					Vector3(left, section.y, front),
					Vector3(right, section.y, front),
					Vector3(right, section.y, back),
					Vector3(left, section.y, back)
				]
			)
			if not prev.is_empty():
				var tint := Color.WHITE * section.z
				for i in 4:
					var j := (i + 1) % 4
					# UVs stay locked to world space across all adjoining rectangles.
					var normal: Vector3 = Vector3.UP if section.y == UPPER else OUT[i]
					ProceduralWall._quad(b, prev[i], prev[j], ring[j], ring[i], normal, tint)
			prev = ring
	return b.arrays()
