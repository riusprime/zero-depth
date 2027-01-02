class_name BuildInspection
extends Control
## A compact build summary under the full map. Keep the full build in Pause.
## The source rows stay attached so pickup flights still know their targets.

const BADGES := 3
const FOOT := 48.0
const BADGE_SCALE := 0.7
var _panel := Panel.new()
var _title := HudStyle.label(17, true)
var _rows: Array[Control] = []
var _footer := HBoxContainer.new()
var _icons := Control.new()
var _shown: Control


func _init() -> void:
	name = "BuildInspection"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func build(rows: Array[Control]) -> void:
	_rows = rows
	_panel.name = "Summary"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.16, 0.23, 0.38)
	style.border_color = Color(1, 1, 1, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_footer.add_theme_constant_override("separation", 14)
	_panel.add_child(_footer)
	_footer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_footer.offset_left = 6.0
	_footer.offset_right = -6.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", Color("f5f6ff"))
	_title.add_theme_color_override("font_outline_color", Color("14141bba"))
	_title.add_theme_constant_override("outline_size", 3)
	_footer.add_child(_title)
	_footer.add_child(_icons)
	var reserve := Control.new()
	reserve.hide()
	add_child(reserve)
	for i in rows.size():
		var row := rows[i]
		if i >= 2:
			reserve.add_child(row)
			continue
		_icons.add_child(row)
		row.scale = Vector2.ONE * BADGE_SCALE
		row.add_theme_constant_override("h_separation", 6)
	for control in [_panel, _footer, _icons, _title, reserve]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE


func inspect(reader: WorldReader, held: bool) -> void:
	visible = held
	if not held:
		return
	_title.text = _form(reader)
	_badges(size.x - 42.0 - _title.get_combined_minimum_size().x)


## Show the latest synergies, or recent pickups until a combo is made.
func _badges(room: float) -> void:
	_shown = _rows[1] if _rows[1].get_child_count() > 0 else _rows[0]
	_rows[0].visible = _shown == _rows[0]
	_rows[1].visible = _shown == _rows[1]
	var n := _shown.get_child_count()
	var width := 0.0
	var height := 0.0
	for i in range(n - 1, -1, -1):
		var badge := _shown.get_child(i) as Control
		var minimum := badge.get_combined_minimum_size()
		var extra := minimum.x + (6.0 if width > 0 else 0.0)
		badge.visible = i >= n - BADGES and (width + extra) * BADGE_SCALE <= room
		if badge.visible:
			width += extra
			height = maxf(height, minimum.y)
	_icons.visible = width > 0.0
	_icons.custom_minimum_size = Vector2(ceilf(width * BADGE_SCALE), FOOT)
	_shown.size = Vector2(ceilf(width) + 1, height)
	_shown.position = Vector2(0, roundf((FOOT - height * BADGE_SCALE) * 0.5))


func _form(reader: WorldReader) -> String:
	var name_key := FormCardText.name_key_of(reader.attack_form_id())
	if name_key != &"":
		return tr(name_key)
	var weapon := reader.weapon_id()
	for a: Dictionary in reader.abilities():
		if a.id == weapon:
			return tr(a.name_key)
	return ""
