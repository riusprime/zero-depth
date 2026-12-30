class_name BuildInspection
extends Control
## One held map action. No pause, focus change or gameplay button on release.
const SECTIONS := ["KIT_ITEMS", "KIT_SYNERGIES", "KIT_POWERS", "KIT_STARS", "KIT_STATS"]
const GOLD := Color("#F7D69B")
const ICE := Color("#ACE9E5")
var scroll := ScrollContainer.new()
var _rows: Array[Control] = []
var _headers: Array[Label] = []
var _title := HudStyle.label(27, true)
var _empty := HudStyle.label(18, false)
var _hint := HudStyle.label(15, false)
var _direction := 0.0
var _fraction := 0.0


func _init() -> void:
	name = "BuildInspection"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


func build(rows: Array[Control]) -> void:
	_rows = rows
	var background := ColorRect.new()
	background.color = Color("#0608196A")
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.anchor_right = 0.41
	panel.anchor_top = 0.15
	panel.anchor_bottom = 0.81
	panel.offset_left = 28
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0C1126E8")
	style.border_color = Color("#8C7895")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	panel.add_child(stack)
	_title.add_theme_color_override("font_color", GOLD)
	_title.clip_text = true
	stack.add_child(_title)
	stack.add_child(HSeparator.new())
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	list.add_child(_empty)
	for i in rows.size():
		var label := HudStyle.label(17, true)
		label.add_theme_color_override("font_color", ICE)
		_headers.append(label)
		list.add_child(label)
		var row := rows[i]
		row.add_theme_constant_override("v_separation", 7)
		row.add_theme_constant_override("h_separation", 9)
		list.add_child(row)
	_hint.add_theme_color_override("font_color", GOLD)
	stack.add_child(_hint)


func inspect(reader: WorldReader, held: bool) -> void:
	if not held:
		hide()
		return
	if not visible:
		scroll.scroll_vertical = 0
		_direction = 0
		_fraction = 0.0
		show()
	var challenge := reader.challenge_id()
	_title.text = (
		tr("KIT_TITLE") if challenge == &"" else tr("CHALLENGE_" + String(challenge).to_upper())
	)
	_empty.text = tr("KIT_EMPTY")
	_hint.text = tr("KIT_SCROLL")
	var any := false
	for i in _rows.size():
		var row := _rows[i]
		var live := row.visible and row.get_children().any(func(c: Node) -> bool: return c.visible)
		_headers[i].text = tr(SECTIONS[i])
		_headers[i].visible = live
		any = any or live
	_empty.visible = not any
	_hint.visible = scroll.get_v_scroll_bar().visible


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			scroll.scroll_vertical += 74 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -74
			get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_RIGHT_Y:
		_direction = event.axis_value if absf(event.axis_value) > 0.35 else 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dir := _direction
	if Input.is_key_pressed(KEY_PAGEDOWN):
		dir = 1.0
	elif Input.is_key_pressed(KEY_PAGEUP):
		dir = -1.0
	if dir != 0.0:
		_fraction += dir * 640.0 * delta
		scroll.scroll_vertical += int(_fraction)
		_fraction -= int(_fraction)
