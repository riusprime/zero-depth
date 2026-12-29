class_name PowerRow
extends HBoxContainer
## Active counters for passives. Spells already have their own four clocks.
## Keep each glyph live only while its counter or actual visible progress changes.

var _tiles := {}


func _init() -> void:
	name = "PowerRow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 6)
	hide()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -CornerStack.MARGIN_RIGHT
	offset_right = -CornerStack.MARGIN_RIGHT


func sync(reader: WorldReader) -> void:
	if not reader.has_power_cards() and _tiles.is_empty():
		return
	var effects := reader.power_status()
	for id: StringName in _tiles.keys():
		if not effects.has(id):
			var old := tile(id)
			remove_child(old)
			old.queue_free()
			_tiles.erase(id)
	# Acquisition order stays fixed so the eye can follow short ready windows.
	for id: StringName in effects:
		if String(id).begins_with("spell_"):
			continue
		if not _tiles.has(id):
			var fresh := Counter.new(id)
			_tiles[id] = fresh
			add_child(fresh)
		var mark: Counter = _tiles[id]
		mark.sync(effects[id])
	visible = not _tiles.is_empty()


func tile(id: StringName) -> Control:
	return _tiles.get(id) as Control


class Counter:
	extends Control
	const SIDE := 45.0
	const PIP := Color("#F8DF99")
	const SKY := Color("#A5FBF6")
	const DUSK := Color("#7582A6", 0.72)
	const BACK := Color("#0A0D1D", 0.90)
	const CORNERS := [
		Vector2(6, 1),
		Vector2(39, 1),
		Vector2(44, 6),
		Vector2(44, 39),
		Vector2(39, 44),
		Vector2(6, 44),
		Vector2(1, 39),
		Vector2(1, 6)
	]
	var id: StringName
	var icon: Texture2D
	var number := ""
	var lit := false
	var fraction := -1
	var _frame := PackedVector2Array(CORNERS)
	var _border := PackedVector2Array(CORNERS)

	func _init(key: StringName) -> void:
		id = key
		name = "Power_%s" % key
		icon = AstralCardArt.icon(key)
		custom_minimum_size = Vector2(SIDE, SIDE + 3.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_border.append(_border[0])

	func sync(data: Dictionary) -> void:
		var ratio := 0.0
		var text := ""
		var ready := bool(data.ready)
		var value := int(data.current)
		var ticks := int(data.ticks)
		var limit := int(data.max)
		var remaining := float(ticks) / WorldReader.power_window(id)
		if limit > 0:
			ratio = float(value) / limit
		match id:
			&"bellringer":
				if ready:
					ratio = 1.0
			&"crossfire":
				if ready:
					ratio = remaining
				else:
					text = str(value)
			&"draw_cut":
				ratio = remaining
			&"passing_sentence":
				text = str(value)
				ratio = remaining
			&"pressure_valve":
				text = "!" if ready else str(value)
			&"treasure_fleet", &"bad_luck_charm":
				text = str(value) if value <= 999 else "999+"
				ratio = 1.0 if value > 0 else 0.0
			&"field_hospital":
				if ready:
					text = str(value)
				elif ticks > 0:
					ratio = 1.0 - remaining
					text = "0"
				else:
					ratio = 0.0
			_:
				text = str(value)
		var step := roundi(clampf(ratio, 0.0, 1.0) * 32.0)
		if number == text and lit == ready and fraction == step:
			return
		number = text
		lit = ready
		fraction = step
		queue_redraw()

	func _draw() -> void:
		var hot := PIP if id in [&"pressure_valve", &"draw_cut"] else SKY
		var tint := hot if lit else DUSK
		draw_colored_polygon(_frame, BACK)
		draw_polyline(_border, tint, 1.8 if lit else 1.0, true)
		if icon != null:
			var shade := Color.WHITE if lit else Color(0.78, 0.81, 0.88, 0.84)
			draw_texture_rect(icon, Rect2(3, 3, 39, 39), false, shade)
		if number != "":
			var font := get_theme_default_font()
			var px := HudStyle.MIN_LABEL if number.length() <= 2 else 14
			var width := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var at := Vector2(44.0 - width, 41)
			draw_string_outline(
				font, at, number, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, HudStyle.A_INK
			)
			draw_string(
				font, at, number, HORIZONTAL_ALIGNMENT_LEFT, -1, px, hot if lit else Color.WHITE
			)
		draw_rect(Rect2(6, 44, 33, 3), BACK)
		if fraction > 0:
			draw_rect(Rect2(6, 44, 33.0 * fraction / 32.0, 2.5), hot if lit else HudStyle.A_ACCENT)
