extends Control
## Observe a new grant once. Continue on a spent floor must not replay the announcement.
const Trade := preload("event_trade.gd")
const DURATION := 120
var _seen := -2
var _start := -1
var _icon := TextureRect.new()
var _title := HudStyle.label(24, true)


func _init() -> void:
	name = "BeaconPayout"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	size = Vector2(410, 78)
	position = Vector2(-size.x * 0.5, 116)
	visible = false
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.size = Vector2(58, 58)
	_icon.position = Vector2(29, 10)
	add_child(_icon)
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.position = Vector2(88, 8)
	_title.size = Vector2(290, 62)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.font_color(_title, Trade.GOLD)
	add_child(_title)


func sync(reader: WorldReader) -> void:
	var stamp := reader.event_done_tick()
	if stamp != _seen:
		if stamp >= 0 and reader.tick() - stamp <= 1 and reader.challenge_swap():
			# Wait for the exchange. A skip never announces an unowned power.
			_seen = -1
			visible = false
			return
		var code := reader.beacon_received()
		_start = stamp if _seen != -2 and code >= 0 else -1
		_seen = stamp
		if _start >= 0:
			var face := reader.card_info(code)
			_icon.texture = AstralCardArt.icon(face.id)
			_title.text = tr(face.name_key)
	var age := reader.tick() - _start
	visible = _start >= 0 and age >= 0 and age < DURATION
	if visible:
		var fade := smoothstep(DURATION - 23.0, DURATION, age)
		modulate.a = 1.0 - fade
		if not ViewPrefs.reduced_motion:
			position.y = 116.0 + 13.0 * (1.0 - smoothstep(0, 12, age)) - fade * 9.0


func _draw() -> void:
	Trade.frame(self, false)
