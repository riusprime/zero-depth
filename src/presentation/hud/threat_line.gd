class_name ThreatLine
extends HBoxContainer
## Threat T on the HUD, top left, with no window: the word "Threat" and its tier in red, then one small icon per
## curse held (the card icon of the curse, the fallback icon when it has none). One compact line; the pause menu
## keeps the full list (ThreatPanel). Reads only.

const COLOR := Color("#E0566C")
## A curse icon's side (px).
const ICON := 26.0

var _title := HudStyle.label(20, true)
var _icons := HBoxContainer.new()
var _shown := PackedInt32Array([-1])


func _init() -> void:
	name = "Threat"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 12)
	_title.add_theme_color_override("font_color", COLOR)
	_title.add_theme_constant_override("outline_size", 6)
	_icons.add_theme_constant_override("separation", 4)
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	add_child(_icons)


## Anchors the line to the top-left corner, `top` px down.
func place_top_left(top: float) -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 28
	offset_top = top


func sync(reader: WorldReader) -> void:
	_title.text = tr("UI_THREAT") % reader.threat()
	var now := reader.curses_owned()
	if now == _shown:
		return
	_shown = now.duplicate()
	for c in _icons.get_children():
		_icons.remove_child(c)
		c.queue_free()
	for c in now:
		var t := TextureRect.new()
		t.texture = AstralCardArt.icon(reader.curse_id(c))
		t.custom_minimum_size = Vector2(ICON, ICON)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icons.add_child(t)


func title_text() -> String:
	return _title.text


## Curse icons shown, for tests.
func icon_count() -> int:
	var n := 0
	for c in _icons.get_children():
		if not c.is_queued_for_deletion():
			n += 1
	return n


## Icon k's texture, for tests.
func icon_texture(k: int) -> Texture2D:
	return (_icons.get_child(k) as TextureRect).texture
