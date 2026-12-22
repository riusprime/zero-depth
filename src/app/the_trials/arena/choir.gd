extends Node3D
## Three staggered rows share one hooded spirit mesh. They face the
## Keeper, so the backs of the near hoods carry the same diamond rune.
const VEIL := preload("spirits.gdshader")
const INCENSE := preload("incense.gdshader")
const LITANY := preload("litany.gdshader")
const SIDES := 8
const INK := Color("#12122c")
const HOOD := Color("#282043")
const GLYPH := Color("#868fc0")

var _spirits := ShaderMaterial.new()
var _mist := ShaderMaterial.new()
var _inscription := ShaderMaterial.new()
var _tool := SurfaceTool.new()


func build(radius: float) -> void:
	name = "RuneSpirits"
	_spirits.shader = VEIL
	_mist.shader = INCENSE
	_inscription.shader = LITANY
	_inscription.render_priority = -20
	for mat: ShaderMaterial in [_spirits, _mist]:
		mat.set_shader_parameter(&"motion", 0.0 if ViewPrefs.reduced_motion else 1.0)
	_scribe(radius)
	var poses: Array[Transform3D] = []
	var variation: Array[Color] = []
	# A gap behind the Crown. A lower near gallery keeps the lip of the
	# playfield free when the spirits rise during Frenzy.
	var rows := 2 if ViewPrefs.effects_density == "low" else 3
	for row in rows:
		var reach := radius + 2.37 + row * 1.25
		var seats := roundi(TAU * reach / 1.07)
		for i in seats:
			var phase := i * 2.39996 + row * 17.0
			var a := TAU * (i + 0.39 * row + 0.13 * sin(phase)) / seats
			if absf(wrapf(a, -PI, PI)) < 0.205:
				continue
			var near := smoothstep(-0.15, 0.75, -cos(a))
			var span := reach + 0.14 * cos(phase)
			var p := Vector3(sin(a), 0.0, -cos(a)) * span
			p.y = (0.25 + 0.46 * row) - (1.51 + 0.68 * row) * near + 0.13 * cos(phase)
			var size := 0.89 + 0.12 * sin(phase * 2.7)
			var pose := Basis(Vector3.UP, -a + 0.15 * cos(phase)).scaled(Vector3.ONE * size)
			poses.append(Transform3D(pose, p))
			var brightness := (0.88 - row * 0.22) * (0.86 + 0.14 * cos(phase * 1.37))
			brightness *= 1.0 - 0.33 * near
			variation.append(Color(phase, brightness, 0.5 + 0.5 * sin(phase), 0.0))
	var gallery := MultiMesh.new()
	gallery.transform_format = MultiMesh.TRANSFORM_3D
	gallery.use_custom_data = true
	gallery.mesh = _spirit()
	gallery.instance_count = poses.size()
	for i in poses.size():
		gallery.set_instance_transform(i, poses[i])
		gallery.set_instance_custom_data(i, variation[i])
	var crowd := MultiMeshInstance3D.new()
	crowd.name = "Gallery"
	crowd.multimesh = gallery
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crowd.extra_cull_margin = 0.85
	add_child(crowd)


func set_palette(colors: Dictionary) -> void:
	_spirits.set_shader_parameter(&"shade_a", colors.spirits[0])
	_spirits.set_shader_parameter(&"shade_b", colors.spirits[1])
	_mist.set_shader_parameter(&"shade_a", colors.mist[0])
	_mist.set_shader_parameter(&"shade_b", colors.mist[1])
	_inscription.set_shader_parameter(&"inscription", colors.glyphs)


func react(fervor: float) -> void:
	_spirits.set_shader_parameter(&"fervor", fervor)
	_mist.set_shader_parameter(&"fervor", fervor)
	_inscription.set_shader_parameter(&"fervor", fervor)


func _spirit() -> ArrayMesh:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Points describe a cloak narrowing into a wisp and a raised collar.
	var profile := [
		Vector3(0.01, -0.10, -0.10),
		Vector3(0.20, 0.34, -0.04),
		Vector3(0.36, 0.64, -0.025),
		Vector3(0.37, 0.69, -0.025),
		Vector3(0.21, 0.78, 0.0),
		Vector3(0.265, 1.01, -0.025),
		Vector3(0.185, 1.17, -0.062),
		Vector3(0.0, 1.35, -0.15)
	]
	for i in SIDES:
		for k in range(profile.size() - 1):
			var a := _rim(profile[k], i)
			var b := _rim(profile[k], i + 1)
			var c := _rim(profile[k + 1], i + 1)
			var d := _rim(profile[k + 1], i)
			var tint := INK if k < 2 else HOOD
			var power := 0.052 if i % 2 == 0 else 0.085
			if k == 2:
				power = 0.67
			elif k in [4, 5] and i in [0, SIDES - 1]:
				tint = Color("#060415")
				power = 0.0
			elif k == 0:
				power = 0.31
			_face(a, b, d, tint, power)
			if k < profile.size() - 2:
				_face(b, c, d, tint, power)
	for side: int in [-1, 1]:
		# Slender luminous eyes under the hood and a matching mantle brooch.
		_face(
			Vector3(side * 0.025, 0.944, 0.223),
			Vector3(side * 0.155, 1.019, 0.168),
			Vector3(side * 0.073, 0.894, 0.208),
			GLYPH,
			3.2
		)
		_face(
			Vector3(0.0, 1.27, -0.207),
			Vector3(side * 0.085, 1.025, -0.24),
			Vector3(0.0, 0.93, -0.257),
			HOOD,
			0.75
		)
		var upper := Vector3(0.0, 0.81, side * 0.29)
		var lower := Vector3(0.0, 0.39, side * 0.24)
		var l := Vector3(-0.091, 0.605, side * 0.29)
		var r := Vector3(0.091, 0.605, side * 0.29)
		_face(upper, l, r, GLYPH, 0.76)
		_face(lower, l, r, HOOD, 0.43)
	_tool.index()
	var body := _tool.commit()
	body.surface_set_material(0, _spirits)
	if ViewPrefs.effects_density != "low":
		var quad := QuadMesh.new()
		quad.size = Vector2(1.59, 2.0)
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, quad.get_mesh_arrays())
		body.surface_set_material(1, _mist)
	return body


func _rim(p: Vector3, index: int) -> Vector3:
	var t := TAU * index / SIDES
	return Vector3(sin(t) * p.x, p.y, cos(t) * p.x * 0.78 + p.z)


func _face(a: Vector3, b: Vector3, c: Vector3, color: Color, power: float) -> void:
	_tool.set_color(color.srgb_to_linear())
	_tool.set_normal((b - a).cross(c - a).normalized())
	_tool.set_uv(Vector2(power, 0.0))
	for v in [a, c, b]:
		_tool.add_vertex(v)


## The alphabet is drawn once with chiselled strokes across the paving.
## Digits are points in a three-column, five-row grid, A through E the
## last five. The chisel sits beneath ground telegraphs.
func _scribe(radius: float) -> void:
	var alphabet := [
		"1D 042 687",
		"1D 317 75",
		"175 1A8",
		"17D 375 68A",
		"607D 287",
		"042 4D 6A8",
		"1D 375 7BE",
		"0D2 68 4A",
		"1D 07 27 9D",
		"26E 507",
		"4A 317D 975",
		"02 17D 68"
	]
	var words := SurfaceTool.new()
	words.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 64:
		var angle := TAU * (k + 0.5) / 64
		var frame := Basis(Vector3.UP, -angle)
		var at := frame * Vector3(0, 0.008, -radius * 0.90)
		for stroke: String in alphabet[k % alphabet.size()].split(" "):
			for i in range(1, stroke.length()):
				var a := at + frame * _letter(stroke[i - 1])
				var b := at + frame * _letter(stroke[i])
				if a == b:
					continue
				_stroke(words, a, b)
	words.index()
	var band := MeshInstance3D.new()
	band.name = "Litany"
	band.mesh = words.commit()
	band.material_override = _inscription
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(band)


func _stroke(words: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP)
	var length := a.distance_to(b)
	words.set_uv2(Vector2(length, 0.0))
	words.set_normal(Vector3.UP)
	for vertex: Vector2 in [
		Vector2(-0.1, 0.1),
		Vector2(-0.1, -0.1),
		Vector2(length + 0.1, 0.1),
		Vector2(length + 0.1, -0.1),
		Vector2(length + 0.1, 0.1),
		Vector2(-0.1, -0.1)
	]:
		words.set_uv(vertex)
		words.add_vertex(a + vertex.x * axis + vertex.y * side)


func _letter(digit: String) -> Vector3:
	var v := digit.hex_to_int()
	return Vector3((v % 3 - 1) * 0.18, 0.0, (floori(v / 3.0) - 2) * 0.146)
