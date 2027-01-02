extends Control
## One reached floor. Each half-link is drawn only when the adjoining floor
## really exists. The Void dips below the track and uses an eye in a diamond.
const ICE := Color("#a5d4fa")
const LILAC := Color("#dcadff")
const GOLD := Color("#ffda93")
const INK := Color("#0a0e20")
const SHORT := [&"wispwood", &"belfry", &"hanging_market", &"night_rocks"]
const PALETTE := {
	&"red_canyon": Color("#ffa28a"),
	&"frozen_shore": Color("#90eeff"),
	&"starfall": Color("#fff1ab"),
	&"wispwood": Color("#87ebcb"),
	&"belfry": Color("#ffc998"),
	&"hanging_market": Color("#f6acbe"),
	&"night_rocks": Color("#c0b9ff"),
}
var _empty := true
var _void := false
var _deep := false
var _cleared := false
var _biome := &""
var _next := false
var _first := false
var _tint := ICE


func install(data: Dictionary, floor_no: int, following: bool) -> void:
	custom_minimum_size = Vector2(0, 65)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty = data.is_empty()
	if _empty:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	_first = floor_no == 1
	_next = following
	_cleared = data.get("cleared", false)
	_void = data.route == &"ROUTE_VOID"
	_deep = data.route == &"ROUTE_DEEP"
	_biome = data.biome
	_tint = LILAC if _void or _deep else PALETTE.get(_biome, ICE)
	var suffix := String(_biome).to_upper()
	var label := tr("BIOME_" + suffix) if _biome != &"" else "—"
	tooltip_text = "%02d · %s · %s" % [floor_no, label, tr(data.route)]
	if not _cleared:
		tooltip_text += " · " + tr("UI_RECAP_STOP")
	if _biome in SHORT:
		label = tr("UI_ROUTE_" + suffix)
	var y := 27 if _void else 20
	_text("%02d" % floor_no, -39, y, 34, 20, _tint)
	_text(label, 0, 54 if _void else 51, 156, 19, GOLD if not _cleared else Color("#e6ecff"))
	if not _cleared:
		_text(tr("UI_RECAP_STOP"), 49, y, 59, 15, GOLD)


func _text(copy: String, x: int, y: int, width: int, px: int, tint: Color) -> void:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font := AstralMenu.sans(true)
	while px > 11 and font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 1:
		px -= 1
	AstralMenu.body(l, px, tint, true)
	l.text = copy
	add_child(l)
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.size = Vector2(width, 22)
	l.position = Vector2(size.x * 0.5 + x - width * 0.5, y - l.size.y * 0.5)


func _draw() -> void:
	if _empty:
		return
	var mid := size.x * 0.5
	var at := Vector2(mid, 27 if _void else 20)
	var tint := _tint if _cleared else GOLD
	if not _first:
		_link(Vector2(-4, 20), Vector2(mid - 56, at.y))
	if _next:
		_link(Vector2(mid + (50 if _deep else 21), at.y), Vector2(size.x + 3, 20))
		if _deep:
			# Historical Deep floors retained their ordinary biome. Keep its icon.
			for drop in [0, 7]:
				_path(at + Vector2(35, drop), [Vector2(-7, -6), Vector2.ZERO, Vector2(7, -6)])
		else:
			var p := Vector2(size.x - 4, 20)
			draw_polyline(
				PackedVector2Array([p + Vector2(-6, -4), p, p + Vector2(-6, 4)]), ICE, 2, true
			)
	if _void:
		AstralChrome.dia(self, at, 19, tint, INK, 2.0)
		AstralChrome.dia(self, at, 15, Color(tint, 0.4), Color(tint, 0.12))
	else:
		draw_circle(at, 18, INK)
		draw_circle(at, 16, Color(_tint, 0.14))
		draw_circle(at, 18, tint, false, 1.8, true)
	if not _cleared:
		draw_arc(at, 21, -PI * 0.75, PI * 0.75, 36, GOLD, 2, true)
	_icon(at)


func _link(a: Vector2, b: Vector2) -> void:
	var tint := LILAC if _void else ICE
	var elbow := Vector2(lerpf(a.x, b.x, 0.4), a.y)
	var points := PackedVector2Array([a, elbow, Vector2(elbow.x + 11, b.y), b])
	draw_polyline(points, Color(tint, 0.15), 5, true)
	draw_polyline(points, Color(tint, 0.82), 1.6, true)


func _path(at: Vector2, points: PackedVector2Array) -> void:
	for i in points.size():
		points[i] += at
	draw_polyline(points, _tint, 2.2, true)


func _icon(p: Vector2) -> void:
	match _biome:
		&"void":
			_path(
				p, [Vector2(-12, 0), Vector2(0, -7), Vector2(12, 0), Vector2(0, 7), Vector2(-12, 0)]
			)
			draw_circle(p, 3.5, _tint)
		&"ruins":
			for x in [-7, 0, 7]:
				draw_line(p + Vector2(x, -4), p + Vector2(x, 7), _tint, 3)
			_path(p, [Vector2(-11, -4), Vector2(0, -10), Vector2(11, -4), Vector2(-11, -4)])
			draw_line(p + Vector2(-11, 9), p + Vector2(11, 9), _tint, 2)
		&"frozen_shore":
			for i in 6:
				var u := Vector2.UP.rotated(i * PI / 3)
				var v := u.orthogonal()
				draw_line(p, p + u * 12, _tint, 2, true)
				_path(p, [8 * u - 3 * v, 5 * u, 8 * u + 3 * v])
		&"starfall":
			for i in 4:
				var u := Vector2.UP.rotated(i * PI / 2)
				var v := u.orthogonal()
				draw_colored_polygon(
					PackedVector2Array([p, p + u * 3 - v * 3, p + u * 13, p + u * 3 + v * 3]), _tint
				)
		&"wispwood":
			_path(p, [Vector2(-11, 6), Vector2(0, -11), Vector2(11, 6), Vector2(-11, 6)])
			_path(p, [Vector2(-8, -1), Vector2(0, -11), Vector2(8, -1)])
			draw_line(p, p + Vector2(0, 11), _tint, 3)
		&"belfry":
			draw_arc(p + Vector2.UP, 7, PI, TAU, 12, _tint, 2.2, true)
			_path(p, [Vector2(-7, -1), Vector2(-10, 6), Vector2(10, 6), Vector2(7, -1)])
			draw_circle(p + Vector2(0, 9), 2.3, _tint)
		&"hanging_market":
			_path(p, [Vector2(-10, -2), Vector2(-7, -8), Vector2(7, -8), Vector2(10, -2)])
			for i in [-1, 0, 1]:
				draw_circle(p + Vector2(i * 7, -2), 3.3, _tint)
			_path(p, [Vector2(-8, 2), Vector2(-8, 8), Vector2(8, 8), Vector2(8, 2)])
		&"red_canyon":
			for side: int in [-1, 1]:
				_path(
					p,
					[
						Vector2(side * 12, 6),
						Vector2(side * 8, -7),
						Vector2(side * 4, -7),
						Vector2(side * 2, 8)
					]
				)
			draw_line(p + Vector2(-12, 8), p + Vector2(12, 8), _tint, 2)
		&"night_rocks":
			draw_circle(p + Vector2(0, -2), 9, _tint)
			draw_circle(p + Vector2(4, -5), 8, INK)
			_path(p, [Vector2(-10, 10), Vector2(0, 4), Vector2(10, 10)])
		_:
			AstralChrome.dia(self, p, 8, _tint, _tint)
