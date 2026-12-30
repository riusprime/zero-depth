class_name PowerPanel
extends PanelContainer
## Snapshot the loadout at pause so changing the language cannot consume timers.

var _owned := {}
var _states := {}
var _column := VBoxContainer.new()


func _init() -> void:
	name = "PowerPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudStyle.side_panel_box(Vector2(17, 13)))
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_theme_constant_override("separation", 5)
	add_child(_column)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and not _owned.is_empty():
		_build()


func _draw() -> void:
	HudStyle.draw_side_panel(self, HudStyle.A_ACCENT)


func show_for(reader: WorldReader) -> void:
	_owned = reader.power_cards_taken()
	_states = reader.power_status()
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -28
	offset_right = -28
	offset_bottom = -28
	offset_top = -28
	_build()


func _build() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	visible = not _owned.is_empty()
	var title := _label(tr("POWER_TITLE"), 18, HudStyle.A_TEXT)
	HudStyle.serif_label(title, 18, 4, HudStyle.A_TEXT)
	_column.add_child(title)
	for id: StringName in _owned:
		var copies := int(_owned[id])
		var key := "POWER_" + String(id).to_upper()
		var row := HBoxContainer.new()
		row.name = "Power_%s" % id
		row.add_theme_constant_override("separation", 11)
		var art := TextureRect.new()
		art.texture = AstralCardArt.icon(id)
		art.custom_minimum_size = Vector2(38, 38)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -3)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(_label("%s ×%d" % [tr(key), copies], 17, HudStyle.A_TEXT))
		var gain := tr(key + "_GAIN") % WorldReader.power_gain(id, copies)
		text.add_child(_label(gain, 16, HudStyle.A_ACCENT))
		var state: Dictionary = _states.get(id, {})
		var detail := _status(id, state)
		row.add_child(art)
		row.add_child(text)
		if detail != "":
			row.add_child(_label(detail, 16, HudStyle.A_HEAL if state.ready else HudStyle.A_DIM))
		_column.add_child(row)


func _label(words: String, px: int, tint: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = words
	HudStyle.style_label(label, px)
	label.add_theme_color_override("font_color", tint)
	return label


func _status(id: StringName, s: Dictionary) -> String:
	if s.is_empty() or (id == &"field_hospital" and not s.ready and s.ticks <= 0):
		return ""
	if id in [&"treasure_fleet", &"bad_luck_charm"]:
		return tr("POWER_BANK") % s.current
	if id == &"pressure_valve" and s.ready:
		return tr("POWER_VENT")
	if id in [&"bellringer", &"draw_cut"] or (id == &"crossfire" and s.ready):
		return tr("POWER_COUNTER") if s.ready else ""
	return tr("POWER_AVAILABLE") % [s.current, s.max]
