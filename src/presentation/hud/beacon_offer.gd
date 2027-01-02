extends VBoxContainer
## A timed objective. The exact prize comes from the same roll the event reserves.

const WIDTH := 544.0
const Trade := preload("event_trade.gd")
var _task: Label
var _prize: Label
var _blocked: Label


func _init(lines: Dictionary, seconds: int) -> void:
	name = "BeaconOffer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	custom_minimum_size = Vector2(WIDTH, 154)
	add_theme_constant_override("separation", 6)
	_task = _line(self, "Charge", tr("UI_BEACON_TIME") % seconds, 21, Trade.TEXT)
	var gain := HBoxContainer.new()
	gain.alignment = BoxContainer.ALIGNMENT_CENTER
	gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gain.add_theme_constant_override("separation", 12)
	add_child(gain)
	var tag := _line(gain, "Gain", tr("UI_BEACON_GAIN"), 17, Trade.ICE)
	tag.uppercase = true
	_task.add_theme_font_override("font", AstralUi.serif(600, 21))
	tag.add_theme_font_override("font", AstralUi.serif(600, 17))
	var icon := TextureRect.new()
	icon.name = "Power"
	icon.texture = AstralCardArt.icon(lines.reward_icon)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(58, 58)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gain.add_child(icon)
	var prize: String = lines.power_name if not lines.power_name.is_empty() else lines.reward
	_prize = _line(gain, "Reward", prize, 22, lines.color)
	_blocked = _line(self, "Block", lines.block, 16, Trade.COST)
	_blocked.visible = not lines.block.is_empty()


func _line(row: Control, key: String, copy: String, px: int, ink: Color) -> Label:
	var l := HudStyle.label(px, true)
	l.name = key
	l.text = copy
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return l


func copy_for(key: String) -> String:
	match key:
		"Cost":
			return _task.text
		"Reward", "RewardTitle":
			return _prize.text
		"Block":
			return _blocked.text
	return ""


func _draw() -> void:
	Trade.frame(self, false)
	var mid := Vector2(size.x * 0.5, 65)
	for i in 10:
		draw_circle(Vector2(size.x * 0.43, 102), 49 - i * 4, Color(Trade.ICE, 0.012))
	for side in [-1, 1]:
		draw_line(mid + Vector2(9 * side, 0), mid + Vector2(146 * side, 0), Color(Trade.ICE, 0.35))
	Trade._diamond(self, mid, 4, Trade.ICE)
