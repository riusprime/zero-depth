extends Control
## The two sockets share their emblems with the wand and the result with its card and Codex
## entry. Only the local selection is animated. The physical shrine owns the final merge.

const A := preload("res://src/presentation/hud/astral_card_art.gd")
const C := preload("res://src/presentation/hud/astral_chrome.gd")
const GOLD := Color("#F0CD93")
const DIM := Color("#9398B6")
const PAGE := Vector2(1440, 900)
const LIST := Rect2(36, 166, 664, 600)
const PITCH := 60.0
const VISIBLE_ROWS := 10
const BACK := Rect2(830, 791, 176, 54)
const ACTION := Rect2(1056, 791, 304, 54)
const CX := 1080.0
const CORE := Vector2(CX, 251)

var first_row := 0
var _rows: Array[Dictionary] = []
var _icons := {}
var _focus := 0
var _side := 0
var _first := &""
var _confirm := false
var _over_back := false
var _over_action := false
var _ready_count := 0
var _phase := 0.0


func _init() -> void:
	name = "RecipeBook"
	set_anchors_preset(PRESET_CENTER)
	offset_left = -PAGE.x * 0.5
	offset_top = -PAGE.y * 0.5
	offset_right = PAGE.x * 0.5
	offset_bottom = PAGE.y * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)


func load_book(rows: Array[Dictionary]) -> void:
	_rows = rows
	first_row = 0
	_ready_count = 0
	_over_back = false
	_over_action = false
	_icons[&"shrine_fusion"] = A.icon(&"shrine_fusion")
	for row in _rows:
		if row.reason == &"":
			_ready_count += 1
		for id: StringName in [row.id, row.primary.id, row.secondary.id]:
			if not _icons.has(id) and A.has_icon(id):
				_icons[id] = A.icon(id)


func close_book() -> void:
	set_process(false)
	_icons.clear()
	_rows = []


func select(index: int, side: int, first: StringName, confirm: bool) -> void:
	_focus = index
	first_row = clampi(first_row, maxi(0, index - VISIBLE_ROWS + 1), index)
	_side = side
	_first = first
	_confirm = confirm
	_phase = 1.0 if HudStyle.reduced_motion else 0.0
	set_process(_phase < 1.0)
	queue_redraw()


func hover(p: Vector2) -> void:
	var back := back_rect().has_point(p)
	var action := ACTION.has_point(p)
	if back != _over_back or action != _over_action:
		_over_back = back
		_over_action = action
		queue_redraw()


func _process(dt: float) -> void:
	_phase = minf(1.0, _phase + dt * 4.0)
	if _phase >= 1.0:
		set_process(false)
	queue_redraw()


func back_rect() -> Rect2:
	return Rect2(632, 650, 176, 54) if _rows.is_empty() else BACK


func _draw() -> void:
	C.veil(self, Rect2(Vector2.ZERO, PAGE), 130.0)
	C.sigil(self, Vector2(720, 5), 14, GOLD)
	_line(tr("FUSION_TITLE"), Vector2(720, 49), 940, 34, A.TEXT, true)
	_line(tr("FUSION_INTRO"), Vector2(720, 94), 1000, 21, A.METAL)
	C.rule(self, 720, 124, 682, Color(A.LINE, 0.72), 10)
	C.dia(self, Vector2(720, 124), 5, GOLD, GOLD)
	if _rows.is_empty():
		_icon(&"shrine_fusion", Vector2(720, 332), 202)
		_line(tr("FUSION_NO_MATCH"), Vector2(720, 490), 890, 30, GOLD, true)
		_paragraph(tr("FUSION_RETURN"), Vector2(720, 567), 680, 23, A.TEXT)
		C.plate(self, back_rect(), _over_back)
		_line(tr("FUSION_LEAVE"), back_rect().get_center(), 114, 16, A.METAL, true)
		return
	C.vline(self, 720, 136, 772, Color(A.LINE, 0.4))
	_index()
	_result(_rows[_focus])
	_buttons(_rows[_focus])
	_line(tr("FUSION_HINT"), Vector2(368, 818), 650, 16, A.DIM)
	C.rule(self, 720, 870, 680, Color(A.LINE, 0.55), 12)
	C.star4(self, Vector2(720, 870), 7, GOLD)


func _index() -> void:
	_icon(&"shrine_fusion", Vector2(64, 146), 37)
	_line(tr("FUSION_BOOK"), Vector2(221, 146), 270, 15, A.METAL, true, HORIZONTAL_ALIGNMENT_LEFT)
	var available := (
		tr("FUSION_READY_ONE") if _ready_count == 1 else tr("FUSION_READY") % _ready_count
	)
	_line(available, Vector2(558, 146), 250, 18, GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	if _rows.size() > VISIBLE_ROWS:
		var track := LIST.size.y
		var handle := track * VISIBLE_ROWS / _rows.size()
		var top := LIST.position.y + first_row * track / _rows.size()
		draw_rect(Rect2(LIST.end.x + 3, LIST.position.y, 3, track), Color(A.LINE, 0.3))
		draw_rect(Rect2(LIST.end.x + 3, top, 3, handle), GOLD)
	for k in range(first_row, mini(_rows.size(), first_row + VISIBLE_ROWS)):
		var row := _rows[k]
		var y := LIST.position.y + (k - first_row + 0.5) * PITCH
		var active := k == _focus
		var ready: bool = row.reason == &""
		var pinned: bool = _first in [&"", row.primary.id, row.secondary.id]
		var hue := GOLD if ready else A.ACCENT
		if active:
			_wash(Rect2(LIST.position.x, y - 28, LIST.size.x, 56), hue)
			C.star4(self, Vector2(42, y), 7, hue)
		C.rule(self, 368, y + 29, 330, Color(hue, 0.72 if active else 0.17), 3)
		_ingredient(row.primary, Vector2(80, y), 0, active, pinned)
		_ingredient(row.secondary, Vector2(424, y), 1, active, pinned)
		var pair_color := GOLD if ready and pinned else C.FAINT
		C.dia(self, Vector2(368, y), 5, pair_color, pair_color if ready else Color.TRANSPARENT)


func _ingredient(card: Dictionary, p: Vector2, side: int, active: bool, pinned: bool) -> void:
	var held := bool(card.held)
	var locked: bool = card.id == _first or (_confirm and active)
	var hot := active and (locked or _side == side)
	var ink := A.TEXT if held else DIM
	if not pinned:
		ink = Color(ink, 0.44)
	if hot:
		C.dia(self, p, 27, GOLD if held else A.ACCENT, Color(C.FILL_HI, 0.7), 1.5)
	elif held:
		C.dia(self, p, 23, Color(GOLD, 0.43 if pinned else 0.14), C.FILL)
	_icon(card.id, p, 37, 1.0 if held and pinned else (0.46 if pinned else 0.19))
	var title := tr(card.name_key)
	_line(title, p + Vector2(119, 0), 168, 20, ink, false, HORIZONTAL_ALIGNMENT_LEFT)
	var state := tr("UI_WAND_LEVEL") % card.level if held else tr("FUSION_EMPTY")
	var col := GOLD if held and pinned else Color(ink, ink.a * 0.84)
	_line(state, p + Vector2(231, 0), 58, 16, col, false, HORIZONTAL_ALIGNMENT_RIGHT)


func _result(row: Dictionary) -> void:
	var ready: bool = row.reason == &""
	var col := GOLD if ready else A.ACCENT
	_socket(row.primary, -1.0)
	_socket(row.secondary, 1.0)
	_emblem(row, col)
	_line(tr(row.name_key), Vector2(CX, 401), 620, 30, col, true)
	_paragraph(tr(row.desc_key), Vector2(CX, 464), 582, 21, A.TEXT)
	C.rule(self, CX, 520, 285, Color(A.LINE, 0.52), 112)
	if row.gain_key == &"":
		C.dia(self, Vector2(CX, 520), 5, GOLD, GOLD)
		_line(tr("FUSION_JOURNAL"), Vector2(CX, 556), 605, 19, A.ACCENT)
	else:
		_line(tr("FUSION_UPGRADE"), Vector2(CX, 520), 214, 13, DIM, true)
		_line(tr(row.gain_key), Vector2(CX, 556), 605, 19, A.ACCENT)
	C.rule(self, CX, 593, 292, Color(A.LINE, 0.45), 10)
	C.dia(self, Vector2(CX, 593), 4, A.LINE_HI, Color(A.LINE, 0.45))
	if ready:
		var retained := tr("FUSION_PRESERVE") % tr(row.primary.name_key)
		_line(retained, Vector2(CX, 629), 620, 20, A.TEXT)
		var freed := tr("FUSION_FREE") % [row.secondary.position, tr(row.slot)]
		_line(freed, Vector2(CX, 664), 610, 22, GOLD)
		var counts := tr("FUSION_KEEP_COUNTS") % [row.spells, row.pairs, row.cuts]
		_line("%s  ·  %s" % [tr("FUSION_KEEP"), counts], Vector2(CX, 703), 610, 18, A.METAL)
	else:
		var why := tr(row.reason)
		if _ready_count == 0 and row.reason == &"FUSION_MISSING":
			why = tr("FUSION_AWAIT")
		_paragraph(why, Vector2(CX, 658), 570, 20, A.POOR)


func _buttons(row: Dictionary) -> void:
	var card: Dictionary = row.primary if _side == 0 else row.secondary
	var can_take: bool = card.held if _first == &"" else row.reason == &""
	var status := ""
	if _confirm:
		status = tr("FUSION_LOCKED")
	elif _first != &"":
		var first: Dictionary = row.primary if row.primary.id == _first else row.secondary
		status = tr("FUSION_PINNED") % tr(first.name_key)
	_line(status, Vector2(CX, 751), 600, 18, GOLD if _confirm else A.DIM)
	var action := tr("FUSION_PICK" if _first == &"" else "FUSION_MATCH") % tr(card.name_key)
	if _confirm:
		action = tr("FUSION_CONFIRM")
	C.plate(self, BACK, _over_back)
	C.plate(self, ACTION, can_take and (_over_action or _confirm), can_take)
	var key := "FUSION_LEAVE" if _first == &"" else "UI_BACK"
	_line(tr(key), BACK.get_center(), 114, 16, A.METAL, true)
	_line(action, ACTION.get_center(), 240, 16, GOLD if can_take else DIM, true)


func _socket(card: Dictionary, side: float) -> void:
	var chosen: bool = _first == card.id or _confirm
	var p := CORE + Vector2(224 * side, 0)
	var col := GOLD if chosen else (A.METAL if card.held else C.FAINT)
	C.hline(self, minf(CX, p.x), maxf(CX, p.x), p.y, Color(col, 0.36))
	for n in 3:
		var q := CORE + Vector2(side * (123 + n * 16), 0)
		C.dia(self, q, 4 - n, col, col)
	var pulse := sin(_phase * PI) if chosen else 0.0
	C.dia(self, p, 58, Color(col, 0.38), C.FILL)
	C.dia(self, p, 50, col, Color(col, 0.1))
	_icon(card.id, p, 68 - 10 * pulse, 1.0 if card.held else 0.45)
	_line(tr(card.name_key), p + Vector2(0, 78), 202, 19, A.TEXT if card.held else DIM)
	var level := tr("UI_WAND_LEVEL") % card.level if card.held else tr("FUSION_EMPTY")
	_line(level, p + Vector2(0, 103), 180, 17, col if card.held else DIM)


func _emblem(row: Dictionary, col: Color) -> void:
	var pulse := 1.0 - _phase
	for k in 6:
		draw_circle(CORE, 124 - k * 11, Color(col, 0.025))
	draw_circle(CORE, 94, C.FILL_HI)
	for side: float in [-1, 1]:
		var a := PI if side < 0 else 0.0
		for k in 2:
			var r := 88.0 + k * 8 + pulse * 4
			draw_arc(CORE, r, a - 1.35, a + 1.35, 40, Color(col, 0.86 - k * 0.44), 1.3, true)
		C.dia(self, CORE + Vector2(0, side * 96), 7, col, col)
		C.star4(self, CORE + Vector2(side * 96, 0), 13, col)
	if row.id == &"":
		_icon(&"shrine_fusion", CORE, 133 - pulse * 10, 0.6)
		_line("?", CORE, 109, 78, GOLD, true)
	elif _icons.has(row.id):
		_icon(row.id, CORE, 153 - pulse * 10, 1.0)
	else:
		# An incomplete development art set still presents the actual two ingredients.
		_icon(row.primary.id, CORE - Vector2(24, 19), 95)
		_icon(row.secondary.id, CORE + Vector2(29, 23), 91)


func _icon(id: StringName, p: Vector2, d: float, opacity := 1.0) -> void:
	var tex: Texture2D = _icons.get(id)
	if tex == null:
		return
	var xy := tex.get_size()
	xy *= d / maxf(xy.x, xy.y)
	draw_texture_rect(tex, Rect2(p - xy * 0.5, xy), false, Color(Color.WHITE, opacity))


func _wash(r: Rect2, col: Color) -> void:
	var c := Color(col, 0.16)
	var f := Color(col, 0.02)
	draw_polygon(
		PackedVector2Array(
			[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		),
		PackedColorArray([c, f, f, c])
	)


func _line(
	value: String,
	p: Vector2,
	width: float,
	px: int,
	col: Color,
	caps := false,
	align := HORIZONTAL_ALIGNMENT_CENTER
) -> void:
	if value.is_empty():
		return
	var text := value.to_upper() if caps else value
	var face := A.serif(600, 2) if caps else HudStyle.font(false)
	while px > 12 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var at := p + Vector2(-width * 0.5, (face.get_ascent(px) - face.get_descent(px)) * 0.5)
	draw_string(face, at.round(), text, align, width, px, col)


func _paragraph(value: String, p: Vector2, width: float, px: int, col: Color) -> void:
	var font := HudStyle.font(false)
	var align := HORIZONTAL_ALIGNMENT_CENTER
	var h := font.get_multiline_string_size(value, align, width, px).y
	var start := p + Vector2(-width * 0.5, -h * 0.5 + font.get_ascent(px))
	draw_multiline_string(font, start.round(), value, align, width, px, -1, col)
