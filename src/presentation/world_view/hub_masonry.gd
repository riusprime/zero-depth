extends RefCounted
## Cut stone and bronze fittings built in plan space. All visible faces share a
## surface, including the luminous enamel. The joints follow the bent wall
## segments and the threshold widths come from the collision plan.

const PLINTH_Y := 0.185
const SLATE := Color("#67616c")
const BASALT := Color("#39313f")
const EDGE := Color("#979095")
const BRASS := Color("#d49951")
const BLUE := Color("#45dfff", 1.0)
const GOLD := Color("#ffb049", 1.0)
const STONE_SHADER := """
shader_type spatial;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 tile;
void vertex() {
	vec3 n = abs(NORMAL);
	tile = (n.y > 0.62 ? VERTEX.xz : vec2(VERTEX.x + VERTEX.z, VERTEX.y)) * 0.14;
}
void fragment() {
	vec3 grain = texture(rock,tile).rgb;
	vec3 wear = 0.32 + grain*3.1;
	ALBEDO = COLOR.rgb * wear;
	ROUGHNESS = 0.76;
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * 2.0;
}
"""

var stone := SurfaceTool.new()
var shade := SurfaceTool.new()


func build(plan: Node3D, hub: HubDefinition) -> void:
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ramparts(hub)
	_thresholds(hub)
	_foundations(hub)
	_compass()
	var m := ShaderMaterial.new()
	m.shader = HubProps._shader(STONE_SHADER)
	if ResourceLoader.exists(HubDressing.GROUND_TEX):
		m.set_shader_parameter(&"rock", load(HubDressing.GROUND_TEX))
	HubProps.mesh(plan, "Masonry", stone.commit(), m, Vector3.ZERO)
	var shadow := StandardMaterial3D.new()
	shadow.vertex_color_use_as_albedo = true
	shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.render_priority = -4
	var mi := HubProps.mesh(plan, "FootShadows", shade.commit(), shadow, Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ramparts(hub: HubDefinition) -> void:
	var r := hub.radius_m + 1.03
	var span := TAU / HubDressing.SEGMENTS
	for k in HubDressing.SEGMENTS:
		if k == 3 or (k == 9 and hub.training_door_half_m > 0):
			continue
		var a := span * k
		var y := HubDressing.SOUTH_SHOWS if sin(a) < -0.3 else HubDressing.WALL_H
		# Individual coping stones over a recessed bed, with an inset brass fillet.
		for i in 6:
			var b := a + (i - 2.5) * span / 6.0
			var at := Vector2.from_angle(b) * r
			var w := r * tan(span / 12.0)
			_block(at, b - PI / 2, Vector2(w, 0.84), y - 0.18, y + 0.07, BASALT)
			_block(
				at,
				b - PI / 2,
				Vector2(w - 0.023, 0.79),
				y + 0.07,
				y + 0.21,
				SLATE.lightened(0.055 * ((k + i) % 3)),
				0.935
			)
			_block(
				at - Vector2.from_angle(b) * 0.46,
				b - PI / 2,
				Vector2(w - 0.06, 0.04),
				y + 0.21,
				y + 0.235,
				BRASS,
				1.0,
				0.14
			)
		var seam := a + span / 2
		if k in [2, 3, 8, 9]:
			continue
		var joint := Vector2.from_angle(seam) * r
		_finial(joint, seam - PI / 2, y, 1.0 if y > 2 else 0.52)


func _finial(p: Vector2, yaw: float, y: float, size: float) -> void:
	var foot := Vector2(0.87, 1.19) * size
	_block(p, yaw, foot, y - 0.4, y + 0.38, SLATE, 0.85)
	_block(p, yaw, foot * 0.9, y + 0.38, y + 0.47, BRASS)
	_block(p, yaw, foot * 0.97, y + 0.47, y + 0.65, EDGE, 0.85)
	_block(p, yaw, Vector2.ONE * 0.61 * size, y + 0.65, y + 0.65 + 1.29 * size, SLATE, 0.72)
	var top := y + 0.65 + 1.29 * size
	var face := p + Vector2(0, -0.51 * size).rotated(yaw)
	_block(face, yaw, Vector2(0.055, 0.12) * size, y + 0.65, top, BRASS)
	_block(p, yaw, Vector2.ONE * 0.64 * size, y + 0.66, y + 0.78, EDGE)
	_block(p, yaw, Vector2.ONE * 0.53 * size, top - 0.18, top - 0.08, SLATE)
	_block(p, yaw, Vector2.ONE * 0.5 * size, top, top + 0.11, BRASS)
	_block(p, yaw, Vector2.ONE * 0.48 * size, top + 0.11, top + 0.11 + 0.9 * size, EDGE, 0.01)
	_block(
		p,
		yaw,
		Vector2.ONE * 0.29 * size,
		top + 0.12 + 0.38 * size,
		top + 0.16 + 0.9 * size,
		BRASS,
		0.01
	)


func _thresholds(hub: HubDefinition) -> void:
	var r := hub.radius_m + hub.wall_m * 0.5
	for side: float in [-1.0, 1.0]:
		var north := Vector2(side * 3.67, r + 0.78)
		_block(north, 0, Vector2(1.34, 1.16), -0.1, 4.9, SLATE)
		_finial(north, 0, 4.65, 1.14)
		for y: float in [0.35, 3.8, 4.48]:
			_block(north, 0, Vector2(1.4, 1.23), y, y + 0.17, EDGE, 0.94)
		# The low parapet leaves the walkway and its end light visible.
		if hub.training_door_half_m <= 0.0:
			continue
		var post := Vector2(side * (hub.training_door_half_m + 0.75), -r)
		_block(post, 0, Vector2.ONE * 0.86, 1.38, 1.84, SLATE, 0.9)
		_block(post, 0, Vector2.ONE * 0.81, 1.84, 1.94, BRASS)
		_block(post, 0, Vector2.ONE * 0.87, 1.94, 2.13, EDGE, 0.82)
		_block(post, PI / 4, Vector2.ONE * 0.48, 2.13, 2.25, BASALT)
		_block(post, PI / 4, Vector2.ONE * 0.31, 2.25, 2.69, BLUE, 0.01, 0.95)
		var join := Vector2(side * 3.65, -r + 0.23)
		_block(join, side * 0.2, Vector2(0.96, 0.98), 0, 1.63, SLATE, 0.94)
		_block(join, side * 0.2, Vector2(0.95, 1.04), 1.63, 1.78, EDGE, 0.94)
		var lane := Vector2(
			side * (hub.training_door_half_m + 0.3),
			-r - hub.wall_m * 0.5 - hub.training_lane_m * 0.5
		)
		_block(lane, 0, Vector2(0.36, hub.training_lane_m * 0.5), 0.94, 1.14, SLATE)
		_block(lane, 0, Vector2(0.05, hub.training_lane_m * 0.47), 1.14, 1.16, BLUE, 1.0, 0.55)


func _foundations(hub: HubDefinition) -> void:
	_shadow(Vector2.ZERO, Vector2(4.4, 3.8))
	for p in hub.pillars:
		_shadow(p, Vector2(1.86, 1.66))
	for prop in hub.props:
		_shadow(prop["at"], prop.get("half", Vector2.ONE) * 1.8)
	for s in hub.stations:
		var rot := HubLayout.facing(s.at)
		_shadow(s.at, s.half * 1.65)
		_block(s.at, rot, s.half + Vector2.ONE * 0.18, 0, 0.083, BASALT)
		_block(s.at, rot, s.half + Vector2.ONE * 0.1, 0.083, 0.12, BRASS)
		_block(s.at, rot, s.half + Vector2.ONE * 0.06, 0.12, PLINTH_Y, SLATE, 0.98)
		var front := s.at + Vector2(0, -s.half.y - 0.05).rotated(rot)
		_block(front, rot + PI / 4, Vector2.ONE * 0.25, 0.028, 0.19, BRASS)
		_block(front, rot + PI / 4, Vector2.ONE * 0.16, 0.19, 0.205, GOLD, 1, 0.46)


func _compass() -> void:
	for i in 64:
		var a := TAU * i / 64
		var dir := Vector2.from_angle(a)
		var yaw := a - PI / 2
		_block(dir * 3.83, yaw, Vector2(0.185, 0.2), 0.015, 0.034, BASALT)
		_block(dir * 4.04, yaw, Vector2(0.195, 0.034), 0.025, 0.05, BRASS, 1.0, 0.17)
		_block(dir * 3.62, yaw, Vector2(0.174, 0.029), 0.025, 0.05, BLUE, 1.0, 0.24)
		if i % 8 == 0:
			_block(dir * 3.84, yaw + PI / 4, Vector2.ONE * 0.21, 0.05, 0.072, BRASS)
			_block(dir * 3.84, yaw + PI / 4, Vector2.ONE * 0.125, 0.072, 0.08, BLUE, 1.0, 0.95)
		else:
			_block(
				dir * 3.83,
				yaw,
				Vector2(0.026, 0.15 if i % 2 == 0 else 0.08),
				0.034,
				0.046,
				BRASS,
				1.0,
				0.12
			)


## A chamfered plinth with planar normals. All coordinates in the hub plan.
func _block(
	p: Vector2,
	yaw: float,
	half: Vector2,
	low: float,
	high: float,
	tint: Color,
	taper := 1.0,
	emission := 0.0
) -> void:
	var base := PackedVector3Array()
	var cap := PackedVector3Array()
	var cut := minf(half.x, half.y) * 0.27
	var x := half.x
	var z := half.y
	for point: Vector2 in [
		Vector2(-x + cut, -z),
		Vector2(x - cut, -z),
		Vector2(x, -z + cut),
		Vector2(x, z - cut),
		Vector2(x - cut, z),
		Vector2(-x + cut, z),
		Vector2(-x, z - cut),
		Vector2(-x, -z + cut)
	]:
		var offset := point.rotated(-yaw)
		var origin := Vector3(p.x, 0, -p.y)
		var edge := Vector3(offset.x, 0, offset.y)
		base.append(origin + edge + Vector3.UP * low)
		cap.append(origin + edge * taper + Vector3.UP * high)
	stone.set_color(Color(tint.srgb_to_linear(), 1.0 - emission))
	for i in 0 if high - low < 0.035 else 8:
		var j := (i + 1) % 8
		stone.set_normal((base[i] - cap[j]).cross(cap[i] - cap[j]).normalized())
		for pt: Vector3 in [cap[j], cap[i], base[i], base[i], base[j], cap[j]]:
			stone.add_vertex(pt)
	stone.set_normal(Vector3.UP)
	for i in range(1, 7):
		stone.add_vertex(cap[0])
		stone.add_vertex(cap[i])
		stone.add_vertex(cap[i + 1])


## Feather the contact patch outwards from under the footprint even on low.
func _shadow(p: Vector2, half: Vector2) -> void:
	var angle := HubLayout.facing(p)
	var mid := Vector3(p.x, 0.023, -p.y)
	var dark := Color(0.004, 0.002, 0.018, 0.84)
	shade.set_normal(Vector3.UP)
	for i in 20:
		var a := (Vector2.from_angle(i * TAU / 20) * half).rotated(-angle)
		var b := (Vector2.from_angle((i + 1) * TAU / 20) * half).rotated(-angle)
		var u := Vector3(a.x, 0, a.y)
		var v := Vector3(b.x, 0, b.y)
		shade.set_color(dark)
		for point: Vector3 in [mid, mid + u * 0.52, mid + v * 0.52, mid + v * 0.52, mid + u * 0.52]:
			shade.add_vertex(point)
		shade.set_color(Color(dark, 0))
		shade.add_vertex(mid + u)
		shade.add_vertex(mid + u)
		shade.add_vertex(mid + v)
		shade.set_color(dark)
		shade.add_vertex(mid + v * 0.52)
