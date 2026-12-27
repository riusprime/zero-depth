extends SceneTree
## Project the normalized stage meshes into four linear coverage masks.
## This is an offline geometry bake. No texture readback in the player.
const Contact := preload("res://src/presentation/world_view/scatter_contact.gd")
const CELL := 128
const RES := CELL * 4


func _initialize() -> void:
	bake.call_deferred()


func bake() -> void:
	var atlas := Image.create_empty(RES, RES, false, Image.FORMAT_RGBA8)
	for n in Contact.KIT.size():
		var id: StringName = Contact.KIT[n]
		var piece := StageKit.piece_of(id)
		if piece.is_empty():
			push_error("Missing kit piece " + id)
			quit(1)
			return
		var mesh: Mesh = KitModels.decor_mesh(piece["mesh"])
		var layers := _project(mesh)
		var offset := Vector2i(n % 4, floori(n / 4.0)) * CELL
		for i in CELL * CELL:
			atlas.set_pixelv(
				offset + Vector2i(i % CELL, floori(i / float(CELL))),
				Color(layers[0][i], layers[1][i], layers[2][i], layers[3][i])
			)
		print(id, " ", mesh.get_aabb())
	atlas.generate_mipmaps()
	var asset := ImageTexture.create_from_image(atlas)
	if ResourceSaver.save(asset, Contact.MAP, ResourceSaver.FLAG_COMPRESS) != OK:
		quit(1)
		return
	quit()


func _project(mesh: Mesh) -> Array:
	var out: Array[PackedFloat32Array] = []
	for i in 4:
		var layer := PackedFloat32Array()
		layer.resize(CELL * CELL)
		out.append(layer)
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array
		if arr[Mesh.ARRAY_INDEX] != null:
			idx = arr[Mesh.ARRAY_INDEX]
		else:
			idx = PackedInt32Array(range(v.size()))
		for i in range(0, idx.size(), 3):
			var a := v[idx[i]]
			var b := v[idx[i + 1]]
			var c := v[idx[i + 2]]
			var p := _uv(a)
			var q := _uv(b)
			var r := _uv(c)
			var area := (q - p).cross(r - p)
			if absf(area) < .00001:
				continue
			var start := Vector2i(p.min(q).min(r).floor().max(Vector2.ZERO))
			var end := Vector2i(p.max(q).max(r).ceil().min(Vector2(CELL, CELL)))
			for y in range(start.y, end.y):
				for x in range(start.x, end.x):
					var d := Vector2(x + .5, y + .5) - p
					var t := d.cross(r - p) / area
					var u := (q - p).cross(d) / area
					if minf(t, u) < 0 or t + u > 1:
						continue
					var h := a.y + (b.y - a.y) * t + (c.y - a.y) * u
					var k := y * CELL + x
					out[0][k] = maxf(out[0][k], 1.0 - smoothstep(.065, .43, h))
					out[1][k] = maxf(out[1][k], 1.0 - smoothstep(.39, .70, h))
					out[2][k] = maxf(out[2][k], smoothstep(.26, .62, h))
					out[3][k] = maxf(out[3][k], 1.0 - .68 * h)
	for i in 4:
		var r: int = [3, 3, 5, 10][i]
		for pass_index in 3:
			out[i] = _blur(out[i], r)
	return out


func _uv(v: Vector3) -> Vector2:
	return (Vector2(v.x, v.z) / 1.6 + Vector2(.5, .5)) * CELL


func _blur(v: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var scratch := PackedFloat32Array()
	scratch.resize(CELL * CELL)
	for direction in 2:
		for y in CELL:
			var sum := 0.0
			for x in range(-radius, CELL):
				if x + radius < CELL:
					sum += v[y * CELL + x + radius]
				if x > radius:
					sum -= v[y * CELL + x - radius - 1]
				if x >= 0:
					scratch[x * CELL + y] = sum / (2 * radius + 1)
		var tmp := v
		v = scratch
		scratch = tmp
	return v
