class_name RunDetails
extends Control
## The facing page of the results screen. Paging bounds the number of floor
## controls even on a run that has visited hundreds of loops.
const PAGE_SIZE := 4
const ROW_PITCH := 71.0
const FULL_BUILD_Y := 420.0
const PAGE := Vector2(964, 850)
const ICE := Color("#A5D4FA")
const LILAC := Color("#D7ACFF")
const GOLD := Color("#E7CA90")
const SILVER := Color("#CED6F0")
const DIM := Color("#969FC0")
const INK := Color("#101327", 0.6)
const GROUP_ORDER := [
	&"UI_RECAP_WAND",
	&"UI_RECAP_SPELLS",
	&"UI_RECAP_PASSIVES",
	&"UI_RECAP_FORTUNE",
	&"UI_RECAP_ASTRAL",
	&"UI_RECAP_PAIRS"
]

var journey: Array
var floor_count: int
var page := 0
var pages := 1
var _route := VBoxContainer.new()
var _earlier: Button
var _later: Button
var _number := Label.new()
var _detail := Label.new()
var _scroll := ScrollContainer.new()
var _cards := VBoxContainer.new()
var _first: Control
var _top_row: Array[Control] = []
var _restart: Button
var _build_title: Label
var _full_build_y := FULL_BUILD_Y
var _build_y := FULL_BUILD_Y
var _reserved_h := -1.0
var _detail_y := 784.0
var _content_h := 0.0


func _init(data: Dictionary) -> void:
	name = "RunDetails"
	size = PAGE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	journey = data.get("journey", [])
	floor_count = maxi(1, int(data.get("floors", 5)))
	pages = maxi(1, ceili(float(journey.size()) / (floor_count * PAGE_SIZE)))
	var rows := clampi(ceili(float(journey.size()) / floor_count), 1, PAGE_SIZE)
	_full_build_y -= (PAGE_SIZE - rows) * ROW_PITCH
	_heading("UI_RECAP_ROUTE_TITLE", 4)
	_earlier = _change("UI_RECAP_PREV", 326, -1)
	_later = _change("UI_RECAP_NEXT", 708, 1)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_number, Rect2(579, 9, 132, 30))
	AstralMenu.body(_number, 18, SILVER)
	_place(_route, Rect2(0, 62, PAGE.x, rows * ROW_PITCH - 6))
	_route.add_theme_constant_override("separation", 6)
	_build_title = _heading("UI_RECAP_BUILD_TITLE", _full_build_y - 52)
	_place(_scroll, Rect2(0, _build_y, PAGE.x, 348))
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 14)
	_scroll.add_child(_cards)
	_build(data.get("build", []))
	var content_h := 0.0
	for group in _cards.get_children():
		var grid: GridContainer = group.get_child(1)
		var count := ceili(float(grid.get_child_count()) / grid.columns)
		content_h += count * 74 + 6
	_content_h = content_h
	_place(_detail, Rect2(0, _detail_y, PAGE.x, 62))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	AstralMenu.body(_detail, 21, SILVER)
	set_page(pages - 1)
	fit_height(PAGE.y)


## Tall windows leave room for every group without cramming the route.
func fit_height(max_h: float) -> void:
	var visible_h := minf(_content_h, maxf(224, max_h - _full_build_y - 82))
	if is_equal_approx(visible_h, _reserved_h):
		return
	_reserved_h = visible_h
	# Keep the outside page and both controls anchored when the final page
	# has fewer rows. Only its build and description move into the gap.
	size.y = _full_build_y + _reserved_h + 82
	_layout_build()


func _layout_build() -> void:
	var rows := maxi(1, _route.get_child_count())
	_route.size.y = rows * ROW_PITCH - 6
	_build_y = FULL_BUILD_Y - (PAGE_SIZE - rows) * ROW_PITCH
	_build_title.position.y = _build_y - 52
	_scroll.position.y = _build_y
	_scroll.size.y = minf(_content_h, _reserved_h + _full_build_y - _build_y)
	_detail_y = _build_y + _scroll.size.y + 16
	_detail.position.y = _detail_y
	if is_inside_tree():
		# ScrollContainer computes the new scrollbar limits when it sorts.
		_reveal_focus.call_deferred()
	queue_redraw()


func _reveal_focus() -> void:
	if is_inside_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and _cards.is_ancestor_of(focused):
			_scroll.ensure_control_visible(focused)


func _place(c: Control, rect: Rect2) -> void:
	c.position = rect.position
	c.size = rect.size
	add_child(c)


func _heading(key: String, y: float) -> Label:
	var l := Label.new()
	l.text = tr(key)
	_place(l, Rect2(0, y, 320, 34))
	AstralMenu.caps(l, 22, AstralCardArt.TEXT, 600, 0.16)
	return l


func _change(key: String, x: float, shift: int) -> Button:
	var b := AstralButton.new(AstralButton.Kind.PLATE, 248)
	b.name = "Previous" if shift < 0 else "Next"
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = tr(key)
	b.pressed.connect(func() -> void: set_page(page + shift))
	_place(b, Rect2(x, 0, 248, 48))
	return b


func _draw() -> void:
	var separators := [51.0, _build_y - 11.0]
	if _first != null:
		separators.append(_detail_y - 7)
	for y in separators:
		AstralMenu.rs_rule(get_canvas_item(), PAGE.x * 0.5, y, PAGE.x * 0.5, Color(SILVER, 0.56))


func set_page(next: int) -> void:
	page = clampi(next, 0, pages - 1)
	_number.text = "%d  /  %d" % [page + 1, pages]
	var redirect_prev := _earlier.has_focus() and page == 0
	var redirect_next := _later.has_focus() and page == pages - 1
	_earlier.disabled = page == 0
	_later.disabled = page == pages - 1
	for part in [_earlier, _number, _later]:
		part.visible = pages > 1
	for old in _route.get_children():
		old.free()
	for k in PAGE_SIZE:
		var loop := page * PAGE_SIZE + k
		var first := loop * floor_count
		if first >= journey.size():
			break
		var line := HBoxContainer.new()
		line.name = "Loop%d" % (loop + 1)
		line.add_theme_constant_override("separation", 5)
		_route.add_child(line)
		var heading := Label.new()
		heading.custom_minimum_size.x = 113
		heading.text = tr("HUD_LOOP") % (loop + 1)
		AstralMenu.body(heading, 20, GOLD, true)
		line.add_child(heading)
		for f in floor_count:
			var idx := first + f
			var tile := Stop.new()
			line.add_child(tile)
			tile.install(journey[idx] if idx < journey.size() else {}, f + 1)
	if _reserved_h >= 0:
		_layout_build()
	if _restart != null:
		_link_route()
	if redirect_prev and not _later.disabled:
		_later.grab_focus()
	elif redirect_next and not _earlier.disabled:
		_earlier.grab_focus()


func _build(cards: Array) -> void:
	for group: StringName in GROUP_ORDER:
		var line: HBoxContainer
		var grid: GridContainer
		for e: Dictionary in cards:
			if e.group != group:
				continue
			if line == null:
				line = HBoxContainer.new()
				line.add_theme_constant_override("separation", 15)
				_cards.add_child(line)
				var title := Label.new()
				title.text = tr(group)
				title.custom_minimum_size = Vector2(156, 66)
				title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				title.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				AstralMenu.body(title, 19, SILVER, true)
				line.add_child(title)
				grid = GridContainer.new()
				grid.columns = 10
				grid.add_theme_constant_override("h_separation", 8)
				grid.add_theme_constant_override("v_separation", 8)
				line.add_child(grid)
			var card := Emblem.new(e)
			grid.add_child(card)
			var label := _description(e)
			card.tooltip_text = label
			card.focus_entered.connect(_describe.bind(card, label))
			card.mouse_entered.connect(_describe.bind(card, label))
			if _first == null:
				_first = card
				_detail.text = label
	if _first == null:
		_detail.text = tr("UI_RECAP_NO_ITEMS")


func _description(e: Dictionary) -> String:
	if e.has("fortune"):
		return tr(e.group) + "   ·   " + GambleIcons.summary(self, e.fortune, e.level)
	var name_text := tr(e.name_key)
	var number := "×%d" % e.level if e.copies else tr("UI_WAND_LEVEL") % e.level
	var text := "%s   ·   %s" % [name_text, number]
	if e.get("stacks", 0) > e.level:
		text += "   ·   " + tr("UI_RECAP_EFFECTIVE") % e.stacks
	if e.has("gain"):
		text += "   ·   " + tr(String(e.name_key) + "_GAIN") % e.gain
	if e.has("stat"):
		text += "   ·   " + StatCardRow.total_line(self, e.stat)
	if e.has("fusion"):
		var f: Dictionary = e.fusion
		var a := tr(String(f.get("primary_key", "ITEM_" + String(f.primary).to_upper())))
		var b := tr(String(f.get("secondary_key", "ITEM_" + String(f.secondary).to_upper())))
		text += "   ·   %s %d  +  %s %d" % [a, f.primary_level, b, f.secondary_level]
	return text


func _describe(card: Control, label: String) -> void:
	_detail.text = label
	if card.has_focus():
		_scroll.ensure_control_visible(card)


## Bidirectional pad access to the page controls and the icons without
## diverting the default selection away from Restart.
func _link_route() -> void:
	var first_target: Control = _earlier if not _earlier.disabled else _later
	if pages == 1:
		first_target = _first
	if first_target != null:
		_restart.focus_neighbor_right = _restart.get_path_to(first_target)
	_earlier.focus_neighbor_left = _earlier.get_path_to(_restart)
	_later.focus_neighbor_left = _later.get_path_to(_restart if _earlier.disabled else _earlier)
	_earlier.focus_neighbor_right = (
		_earlier.get_path_to(_later) if not _later.disabled else NodePath()
	)
	for card in _top_row:
		card.focus_neighbor_top = card.get_path_to(_restart if pages == 1 else first_target)


func link_actions(restart: Button, hub: Button) -> void:
	_restart = restart
	if _first != null:
		hub.focus_neighbor_right = hub.get_path_to(_first)
		for b: Button in [_earlier, _later]:
			b.focus_neighbor_bottom = b.get_path_to(_first)
	# Automatic directional focus can jump past a short row, especially
	# across group boundaries. Join visual rows before scrolling starts.
	_top_row.clear()
	var above: Array[Control] = []
	for line in _cards.get_children():
		var grid: GridContainer = line.get_child(1)
		for i in range(0, grid.get_child_count(), grid.columns):
			var row: Array[Control] = []
			for j in range(i, mini(i + grid.columns, grid.get_child_count())):
				row.append(grid.get_child(j))
			_link_row(above, row, hub)
			above = row
	_link_route()


func _link_row(above: Array[Control], row: Array[Control], hub: Button) -> void:
	row[0].focus_neighbor_left = row[0].get_path_to(hub)
	if above.is_empty():
		_top_row.assign(row)
		return
	for j in above.size():
		var below := row[mini(j, row.size() - 1)]
		above[j].focus_neighbor_bottom = above[j].get_path_to(below)
	for j in row.size():
		var previous := above[mini(j, above.size() - 1)]
		row[j].focus_neighbor_top = row[j].get_path_to(previous)


class Stop:
	extends Control
	var _colour: Color
	var _empty := true
	var _void := false
	var _cleared := false

	func install(data: Dictionary, floor_no: int) -> void:
		custom_minimum_size = Vector2(0, 65)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_empty = data.is_empty()
		if _empty:
			return
		_cleared = data.get("cleared", false)
		_void = data.route == &"ROUTE_VOID"
		_colour = ICE if data.route == &"ROUTE_NORMAL" else LILAC
		var caption := Label.new()
		caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var words := tr(data.route)
		if not _cleared:
			words += " · " + tr("UI_RECAP_STOP")
		caption.text = "%02d  %s" % [floor_no, words]
		AstralMenu.body(caption, 16, _colour, true)
		caption.position = Vector2(8, 2)
		add_child(caption)
		if not _cleared:
			resized.connect(_fit_last.bind(caption))
		var place := Label.new()
		place.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		place.text = tr("BIOME_" + String(data.biome).to_upper()) if data.biome != &"" else "—"
		AstralMenu.body(place, 18, AstralCardArt.TEXT)
		place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		place.set_anchors_preset(Control.PRESET_FULL_RECT)
		place.offset_left = 8
		place.offset_right = -4
		place.offset_top = 19
		place.offset_bottom = 0
		add_child(place)

	func _fit_last(caption: Label) -> void:
		var room := size.x - (29.0 if _void else 16.0)
		var font := caption.get_theme_font("font")
		var px := 16
		while (
			px > 12
			and font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room
		):
			px -= 1
		caption.add_theme_font_size_override("font_size", px)
		caption.reset_size()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.22 if _empty else 0.72))
		if _empty:
			return
		draw_rect(Rect2(0, 0, 3, size.y), _colour)
		if _void:
			var at := Vector2(size.x - 12, 12)
			AstralChrome.dia(self, at, 5, LILAC, LILAC)
		if not _cleared:
			draw_rect(Rect2(Vector2.ZERO, size), GOLD, false, 1.5)


class Emblem:
	extends Button
	var images: Array[Texture2D] = []
	var badge := ""
	var rim := SILVER

	func _init(e: Dictionary) -> void:
		name = "Card_" + String(e.id)
		custom_minimum_size = Vector2(66, 66)
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if e.has("fortune"):
			rim = GambleIcons.CORE
		elif e.has("fusion"):
			rim = GOLD
		elif e.group == &"UI_RECAP_SPELLS":
			rim = ICE
		elif e.group == &"UI_RECAP_ASTRAL":
			rim = LILAC
		if AstralCardArt.has_icon(e.id) or not e.has("parts"):
			images.append(AstralCardArt.icon(e.id))
		else:
			for id in e.parts:
				images.append(AstralCardArt.icon(id))
		if int(e.level) > 1:
			badge = ("×" if e.copies else "+") + str(e.level)
		for state in ["normal", "focus", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for signal_name in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
			connect(signal_name, queue_redraw)

	func _draw() -> void:
		var lit := has_focus() or is_hovered()
		var centre := size * 0.5
		draw_circle(centre, 31, INK)
		draw_arc(centre, 31, 0, TAU, 48, rim if lit else Color(rim, 0.55), 2 if lit else 1, true)
		if lit:
			draw_circle(centre, 29, Color(rim, 0.16))
		var side := 51.0 if images.size() == 1 else 34.0
		for i in images.size():
			var off := Vector2.ZERO if images.size() == 1 else Vector2(1, -0.75) * (i * 22 - 11)
			var wh := Vector2.ONE * side
			if images[i] != null:
				draw_texture_rect(images[i], Rect2(centre + off - wh / 2, wh), false)
		if badge.is_empty():
			return
		var face := AstralMenu.sans(true)
		var base := Vector2(
			64 - face.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 62
		)
		draw_string_outline(
			face, base, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color("#0D0B17")
		)
		draw_string(face, base, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, AstralCardArt.TEXT)
