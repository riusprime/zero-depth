class_name StarboundHud
extends HBoxContainer
## Echo Cast shows its stacks. Rising Edge and Fervour show count, current bonus and
## remaining combat time. HUD ticks come from the same paused clock as the simulation.

const ICON := 32.0
## The cards shown, in order (WorldReader.STARBOUND_*).
const SHOWN: Array[int] = [
	WorldReader.STARBOUND_RISING_EDGE,
	WorldReader.STARBOUND_ECHO_CAST,
	WorldReader.STARBOUND_FERVOUR
]

var _icons: Array[TextureRect] = []
var _counts: Array[Label] = []
var _timers: Array[Label] = []
var _boxes: Array[HBoxContainer] = []


func _init() -> void:
	name = "StarboundRow"
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 12)
	for k in SHOWN.size():
		var box := HBoxContainer.new()
		box.name = "Starbound%d" % SHOWN[k]
		box.add_theme_constant_override("separation", 4)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(ICON, ICON)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = AstralCardArt.STARBOUND_BLUE.lerp(Color.WHITE, 0.4)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var count := Label.new()
		count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a number
		count.add_theme_font_size_override("font_size", HudStyle.MIN_LABEL)
		count.add_theme_color_override("font_color", AstralCardArt.STARBOUND_BLUE.lightened(0.3))
		count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		count.add_theme_constant_override("outline_size", 3)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		box.add_child(count)
		var timer := Label.new()
		timer.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		HudStyle.style_label(timer, HudStyle.MIN_LABEL)
		timer.add_theme_color_override("font_color", AstralCardArt.TEXT)
		box.add_child(timer)
		_timers.append(timer)
		box.visible = false
		add_child(box)
		_icons.append(icon)
		_counts.append(count)
		_boxes.append(box)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -28
	offset_right = -28


func sync(reader: WorldReader) -> void:
	var sb := reader.starbound()
	var cards: Array = sb["cards"]
	for k in SHOWN.size():
		var card := SHOWN[k]
		var n := 0
		var id := &""
		if card < cards.size():
			var c: Dictionary = cards[card]
			id = c["id"]
			if int(c["picks"]) > 0:
				match card:
					WorldReader.STARBOUND_RISING_EDGE:
						n = int(sb["crits"])
					WorldReader.STARBOUND_FERVOUR:
						n = int(sb["kills"])
					_:
						n = int(c["stacks"])
		_boxes[k].visible = n > 0
		if n > 0:
			if _icons[k].texture == null:
				_icons[k].texture = AstralCardArt.icon(id)
			_counts[k].text = str(n)
			_timers[k].text = _timer_text(reader, sb, card)
			_timers[k].visible = not _timers[k].text.is_empty()


## Card `card`'s number shown now ("" when hidden; the tests).
func count_text(card: int) -> String:
	var k := SHOWN.find(card)
	return _counts[k].text if k >= 0 and _boxes[k].visible else ""


## Tenths round up, so the final refreshable tick still reads 0.1 s.
func timer_text(card: int) -> String:
	var k := SHOWN.find(card)
	return _timers[k].text if k >= 0 and _boxes[k].visible else ""


func _timer_text(reader: WorldReader, sb: Dictionary, card: int) -> String:
	if card == WorldReader.STARBOUND_ECHO_CAST:
		return ""
	var rising := card == WorldReader.STARBOUND_RISING_EDGE
	var amount := int(sb["crit_bonus" if rising else "haste_bonus"])
	var left := int(sb["crit_ticks" if rising else "kill_ticks"])
	var hz := maxi(1, int(sb["ticks_per_second"]))
	var tenths := (10 * left + hz - 1) / hz
	var separator := "," if TranslationServer.get_locale().begins_with("es") else "."
	var time := "%d%s%d s" % [tenths / 10, separator, tenths % 10]
	if rising:
		return "+%s%%  %s" % [CardGain.local_percent(amount), time]
	var gain := reader.fervour_gain(amount)
	var gains := PackedStringArray()
	if gain.x > 0:
		gains.append(tr("UI_FERVOUR_RATE") % CardGain.local_percent(gain.x))
	if gain.y > 0:
		gains.append(tr("UI_FERVOUR_POWER") % CardGain.local_percent(gain.y))
	gains.append(time)
	return "  ".join(gains)
