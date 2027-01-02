extends Control
## Observe a new grant once. Continue on a spent floor must not replay the announcement.
const Trade := preload("event_trade.gd")
const DURATION := 120
const TOP := 116.0
const ENTER := 13.0
const EXIT := 9.0
var _pending := false
var _slide := 0.0
var _title_key: StringName
var _seen := -2
var _start := -1
var _icon := TextureRect.new()
var _title := HudStyle.label(24, true)


func _init() -> void:
	name = "BeaconPayout"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	size = Vector2(410, 78)
	position = Vector2(-size.x * 0.5, TOP)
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
	if stamp != _seen or _pending:
		# A fresh HUD can resume an unanswered swap, but must never repeat an old receipt.
		var live := _seen != -2
		_seen = stamp
		_start = -1
		_pending = reader.beacon_waiting()
		if live and not _pending:
			var code := reader.beacon_received()
			if code >= 0:
				_start = reader.run_ticks()
				var face := reader.card_info(code)
				_icon.texture = AstralCardArt.icon(face.id)
				_title_key = face.name_key
	var age := reader.run_ticks() - _start
	visible = _start >= 0 and age >= 0 and age < DURATION
	if visible:
		_title.text = tr(_title_key)
		var fade := smoothstep(DURATION - 23.0, DURATION, age)
		modulate.a = 1.0 - fade
		_slide = 0.0
		if not ViewPrefs.reduced_motion:
			_slide = ENTER * (1.0 - smoothstep(0, 12, age)) - fade * EXIT


## Use one stable footprint for the entire entrance and fade so the lines below never bounce.
func place_below(top: float) -> float:
	var rest := maxf(TOP, top + EXIT)
	position.y = rest + _slide
	return rest + size.y + ENTER


func _draw() -> void:
	Trade.frame(self, false)
