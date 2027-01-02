extends RefCounted
## Low-poly pattern pieces. One vertex-coloured mesh per moving part.
## Local +X is forward. Each section is (height, half-depth, half-width, offset).
const IVORY := Color("#EFE0C8")
const UNDER := Color("#B49780")
const GOLD := Color("#D89B4F")
const LIGHT := Color("#FFE1A0")
const NIGHT := Color("#202130")
const RUBBER := Color("#252331")
const SOLE := Color("#171927")
const EDGE := Color("#737284")
const AQUA := Color("#28DFF7")
const Z := Vector3.ZERO

var _st := SurfaceTool.new()


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Append to an existing mesh when a model uses several material layers.
## Reading a temporary GPU surface back to the CPU stalls every frame in flight.
func mesh(into: ArrayMesh = null) -> ArrayMesh:
	_st.index()
	return _st.commit(into)


func attach(actor: PlayerAvatar, parent: Node3D, label: String, at := Z) -> MeshInstance3D:
	var piece := actor._body_piece(parent, mesh(), at, Color.WHITE, true, label)
	var mat := piece.material_override as StandardMaterial3D
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.83
	return piece


## Match the Divine mantle's soft edge in the Wardrobe. In the field
## ActorLight dresses these same two meshes with the stage's moving light.
static func finish_cloth(actor: PlayerAvatar) -> void:
	if not ArtLayers.has(ArtLayers.ACTORS):
		return
	for mat: StandardMaterial3D in [actor._hood_mat, actor._cloak_mat]:
		mat.roughness = 0.9
		mat.metallic_specular = 0.085
		mat.rim_enabled = true
		mat.rim = 0.055
		mat.rim_tint = 0.6


func tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, dye: Color) -> void:
	_fold_tri(a, b, c, inside, dye, dye)


func _fold_tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, dye: Color, tip: Color) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-16:
		return
	if normal.dot(a - inside) < 0:
		normal = -normal
		var tmp := b
		b = c
		c = tmp
	_st.set_normal(normal.normalized())
	_st.set_color(tip)
	_st.add_vertex(a)
	if tip != dye:
		_st.set_color(dye)
	_st.add_vertex(b)
	_st.add_vertex(c)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, dye: Color) -> void:
	tri(a, b, d, inside, dye)
	tri(d, b, c, inside, dye)


## A folded slope with the original four boundary edges. The darker top
## sits under the cowl, the crease catches light as the wearer turns.
func fold(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, dye: Color) -> void:
	if not ArtLayers.has(ArtLayers.ACTORS):
		quad(a, b, c, d, inside, dye)
		return
	var point := a.lerp(b, 0.47).lerp(d.lerp(c, 0.47), 0.56)
	point += (point - inside).normalized() * 0.014
	var ridge := dye.lightened(0.08)
	_fold_tri(point, a, b, inside, dye.darkened(0.24), dye)
	_fold_tri(point, b, c, inside, dye.darkened(0.07), ridge)
	_fold_tri(point, c, d, inside, dye, ridge)
	_fold_tri(point, d, a, inside, dye.darkened(0.135), dye)


func gather(top: Array, hem: Array, dye: Color) -> void:
	var centre := middle(top).lerp(middle(hem), 0.5)
	for i in top.size():
		var j := (i + 1) % top.size()
		fold(top[i], top[j], hem[j], hem[i], centre, dye)


static func middle(ring: Array) -> Vector3:
	var centre := Z
	for v: Vector3 in ring:
		centre += v
	return centre / ring.size()


func stitch(a: Array, b: Array, color: Color, stripe := Color.TRANSPARENT) -> void:
	var centre := middle(a).lerp(middle(b), 0.5)
	for i in a.size():
		var j := (i + 1) % a.size()
		var dye := stripe if stripe.a > 0 and i in [0, a.size() - 1] else color
		quad(a[i], a[j], b[j], b[i], centre, dye)


func cap(ring: Array, inside: Vector3, color: Color) -> void:
	var mid := middle(ring)
	for i in ring.size():
		tri(ring[i], ring[(i + 1) % ring.size()], mid, inside, color)


func shell(rings: Array, colors: Array, stripe := Color.TRANSPARENT) -> void:
	for i in range(1, rings.size()):
		stitch(rings[i - 1], rings[i], colors[mini(i - 1, colors.size() - 1)], stripe)
	cap(rings.front(), middle(rings[1]), colors.front())
	cap(rings.back(), middle(rings[-2]), colors.back())


## Positive power below 1 gives a broad flat panel and clipped corners.
static func section(row: Vector4, n: int, power := 1.0, phase := 0.0) -> Array:
	var ring := []
	for i in n:
		var a := TAU * i / n + phase
		var x := signf(cos(a)) * pow(absf(cos(a)), power)
		var z := signf(sin(a)) * pow(absf(sin(a)), power)
		ring.append(Vector3(row.w + row.y * x, row.x, row.z * z))
	return ring


func turn(rows: Array, colors: Array, n := 12, power := 1.0, offset := Z) -> void:
	var rings := []
	for row: Vector4 in rows:
		var ring := section(row, n, power)
		for i in n:
			ring[i] += offset
		rings.append(ring)
	shell(rings, colors)


## Pin, pipe or setting. The two bevels catch light at glancing angles.
func pin(a: Vector3, b: Vector3, r: float, color: Color, n := 10, bevel := 0.15) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.UP if absf(axis.y) < 0.97 else Vector3.RIGHT
	var edge := axis.cross(ref).normalized() * r
	var h := minf(r * bevel, a.distance_to(b) * 0.26)
	var rings := []
	for point: Vector3 in [a, a + h * axis, b - h * axis, b]:
		var radius := 1.0 - bevel if point == a or point == b else 1.0
		var ring := []
		for i in n:
			ring.append(point + radius * edge.rotated(axis, TAU * i / n))
		rings.append(ring)
	shell(rings, [color])


## Face-normal section. Points are (right, up) in the character's local space.
static func plate(edge: Array, at: Vector3, scale_yz := Vector2.ONE) -> Array:
	var ring := []
	for p: Vector2 in edge:
		ring.append(at + Vector3(0, p.y * scale_yz.y, p.x * scale_yz.x))
	return ring


func badge(at: Vector3, width: float, height: float, dye: Color, depth := 0.012) -> void:
	var points := [Vector2(0, height), Vector2(width, 0), Vector2(0, -height), Vector2(-width, 0)]
	var rim := plate(points, at)
	var tip := at + Vector3.RIGHT * depth
	var base := at - Vector3.RIGHT * depth
	for i in 4:
		tri(rim[i], rim[(i + 1) % 4], tip, at, dye)
		tri(rim[i], rim[(i + 1) % 4], base, at, dye.darkened(0.23))


## Keep the real heat-reactive visor, pushed back into a lip in the mask.
static func visor(actor, at: Vector3, size: Vector2) -> void:
	actor.visor.position = at
	var pane := BoxMesh.new()
	pane.size = Vector3(0.008, size.y, size.x)
	actor.visor.mesh = pane
	actor.face.material_override.albedo_color = Color("#070914")
	actor.face.material_override.metallic_specular = 0.02
	# Keep the tiny dark recess and bright visor legible through biome haze.
	actor.face.material_override.disable_fog = true
	actor._visor_mat.disable_fog = true
	actor._visor_mat.albedo_color = AQUA.darkened(0.73)
	actor._visor_mat.emission = AQUA


static func glove(side: float) -> ArrayMesh:
	var mitt := new()
	mitt.turn(
		[
			Vector4(0.021, 0.049, 0.043, 0.0),
			Vector4(-0.027, 0.058, 0.045, 0.003),
			Vector4(-0.071, 0.043, 0.039, 0.008),
			Vector4(-0.083, 0.027, 0.03, 0.013)
		],
		[Color("#332E39"), Color("#26212E"), Color("#211F2A")],
		7,
		0.65
	)
	mitt.pin(
		Vector3(0.037, 0.004, -0.024 * side),
		Vector3(0.054, -0.04, -0.023 * side),
		0.02,
		Color("#302941"),
		5,
		0.08
	)
	return mitt.mesh()


## A cutout shell lofted from half-sections. All faces around the opening
## meet the dark face plane behind the leading edge, including in profile.
static func mirror(edge: Array) -> Array:
	var rim := edge.duplicate()
	for i in range(edge.size() - 2, 0, -1):
		rim.append(edge[i] * Vector3(1, 1, -1))
	return rim


static func cowl(
	actor, profiles: Array, lens_at: Vector3, size: Vector2, flat_back := false
) -> void:
	var cloth := new()
	var rim := mirror(profiles[0])
	var inner := []
	var back := []
	for p: Vector3 in rim:
		inner.append(Vector3(lens_at.x - 0.008, p.y * 1.004, p.z * 1.004))
		back.append(Vector3(0, p.y * 0.8, p.z * 0.81))
	var mask := new()
	mask.shell([back, inner], [Color.WHITE])
	actor.face.mesh = mask.mesh()
	visor(actor, lens_at, size)
	for i in rim.size():
		var j := (i + 1) % rim.size()
		cloth.quad(rim[i], rim[j], inner[j], inner[i], rim[i] * 1.5, Color("#746575"))
	for k in range(1, profiles.size()):
		var end := mirror(profiles[k])
		if ArtLayers.has(ArtLayers.ACTORS):
			# Pinch the brow in toward the face, keep the planes catching
			# sky light clean and tuck cool shade under the hood's belly.
			var centre := middle(rim).lerp(middle(end), 0.5)
			for i in rim.size():
				var j := (i + 1) % rim.size()
				var y: float = (rim[i].y + rim[j].y + end[i].y + end[j].y) * 0.25
				var fold := smoothstep(-0.15, 0.17, y)
				var tone := Color("#958AA1").lerp(Color("#FFFDF8"), fold)
				if k == 1:
					tone = tone.darkened(0.13)
				if k in [2, 3] and i in [0, rim.size() - 1]:
					cloth.fold(rim[i], end[i], end[j], rim[j], centre, tone)
				else:
					cloth.quad(rim[i], rim[j], end[j], end[i], centre, tone)
		else:
			cloth.stitch(rim, end, Color.WHITE)
		rim = end
	var lining := Color("#D9D5E1") if ArtLayers.has(ArtLayers.ACTORS) else Color.WHITE
	if flat_back:
		# Join matching left and right seams directly. Both tips are single points.
		var half := rim.size() / 2
		cloth.tri(rim[0], rim[1], rim[-1], Z, lining)
		for i in range(1, half - 1):
			cloth.quad(rim[i], rim[i + 1], rim[-i - 1], rim[-i], Z, lining)
		cloth.tri(rim[half - 1], rim[half], rim[half + 1], Z, lining)
	else:
		cloth.cap(rim, Z, lining)
	var hood: MeshInstance3D = actor.hood.get_child(0)
	hood.mesh = cloth.mesh()
	actor._hood_mat.vertex_color_use_as_albedo = true
	actor._hood_mat.vertex_color_is_srgb = true
	actor._hood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


## Stepped arch repeated on the cowl, the basalt cuffs, and the keystone.
func glyph(at: Vector3, up: Vector3, across: Vector3, dye: Color, width := 0.14) -> void:
	var normal := up.cross(across).normalized()
	var back := at - normal
	for s: float in [-1, 1]:
		var a := across * s
		var h := width * 0.5
		var path := [
			Vector2(0, 1), Vector2(0.52, 1), Vector2(0.52, 0.5), Vector2(1, 0.5), Vector2(1, 0)
		]
		for i in 4:
			var p: Vector2 = path[i]
			var q: Vector2 = path[i + 1]
			var start := at + p.x * a + p.y * up
			var finish := at + q.x * a + q.y * up
			var edge := (up if p.y == q.y else a) * h
			var ext := (a if p.y == q.y else -up) * h
			quad(start - edge, start + edge, finish + edge + ext, finish - edge + ext, back, dye)
