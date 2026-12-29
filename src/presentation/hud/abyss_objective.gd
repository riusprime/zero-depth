extends Control
## A short action cue under the Heart. The timer, release and tally are
## exclusively simulation values. A frame drop or pause costs no extra time.

const GOLD := Color("#FFDB83")
const LILAC := Color("#E6C7FF")
const LAST := Color("#FF967E")
const TALL := 36.0
const SPACE := 12.0
const RATE := 60

var glyph := InteractPrompt.GlyphView.new()
var instruction := Label.new()
var tally := Label.new()
var timer := Label.new()
var pad_active := false
var joy_name := ""
var urgent := false
var _amount := 0.0
var _used := 0.0
var _tone := GOLD
var _style := &""


func _init() -> void:
	name = "HeartObjective"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad_active = not Input.get_connected_joypads().is_empty()
	joy_name = Input.get_joy_name(0) if pad_active else ""
	for child: Control in [glyph, instruction, tally, timer]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		child.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		add_child(child)
	HudStyle.style_label(instruction, 18, true)
	HudStyle.style_label(tally, 18, true)
	HudStyle.style_label(timer, 18, true)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _input(event: InputEvent) -> void:
	var last := pad_active
	pad_active = AbilitySquares.pad_after(event, pad_active)
	if last != pad_active:
		joy_name = Input.get_joy_name(0) if pad_active else ""


func _key() -> void:
	var spec := InteractPrompt.glyph_spec(&"dash", pad_active, joy_name)
	if glyph.spec != spec:
		glyph.spec = spec
		glyph.update_minimum_size()
		glyph.queue_redraw()


func sync(info: Dictionary, width: float) -> void:
	var mode: StringName = info.get("state", &"")
	var action := mode == &"consume"
	var gift: bool = mode == &"victory" and info.first_clear and info.age >= info.burst_tick
	var open := not action and not gift and int(info.get("exposed", 0)) > 0
	visible = action or open or gift
	if not visible:
		return
	var live := action and bool(info.deadline_live)
	var left := int(info.remaining) if live else (int(info.exposed) if open else 0)
	var retry: bool = live and int(info.get("retry_remaining", 0)) > 0
	urgent = live and left <= RATE * 3
	var tone := LAST if urgent or retry else (LILAC if gift else GOLD)
	var key := &"UI_ABYSS_GIFT"
	if action:
		key = &"UI_ABYSS_BREAK" if live else &"UI_ABYSS_FALL"
		if retry:
			key = &"UI_ABYSS_RETRY"
	elif open:
		key = &"UI_ABYSS_OPEN"
	if instruction.text != tr(key):
		instruction.text = tr(key)
	glyph.visible = live and not retry
	if glyph.visible:
		_key()
	tally.visible = action
	if action:
		# Detached already counts. The last delivery can land after the bell.
		var released := 0
		for k in 4:
			released += (int(info.broken) >> k) & 1
		tally.text = "%d/%d" % [released, info.need]
	timer.visible = live or open
	if timer.visible:
		var tenths := maxi(0, (left + 5) / 6)
		var sep := "," if TranslationServer.get_locale().begins_with("es") else "."
		timer.text = "%d%s%d s" % [tenths / 10, sep, tenths % 10]
	var shade := float(left) / maxi(1, info.duration) if live else 0.0
	if _style != key or _tone != tone:
		_style = key
		_tone = tone
		instruction.add_theme_color_override(
			"font_color", tone if gift or retry else HudStyle.A_TEXT
		)
		tally.add_theme_color_override("font_color", GOLD)
		timer.add_theme_color_override("font_color", tone)
		queue_redraw()
	if _amount != shade:
		_amount = shade
		queue_redraw()
	_arrange(width)


func _arrange(width: float) -> void:
	size = Vector2(width, TALL)
	var row := [glyph, instruction, tally, timer]
	var required := -SPACE
	for part: Control in row:
		if not part.visible:
			continue
		var box := part.get_combined_minimum_size()
		if part == timer:
			box.x = maxf(69.0, box.x)
		elif part == tally:
			box.x = maxf(34.0, box.x)
		part.size = box
		required += box.x + SPACE
	var x := floorf((width - required) * 0.5)
	for part: Control in row:
		if part.visible:
			part.position = Vector2(x, roundf((TALL - part.size.y) * 0.5))
			x += part.size.x + SPACE
	if _used != required:
		_used = required
		queue_redraw()


func _draw() -> void:
	var center := size.x * 0.5
	var r := _used * 0.5 + 12.0
	var ink := Color(HudStyle.A_INK, 0.84)
	var veil := Color(ink, 0)
	var box := Rect2(center - r, 0, r * 2.0, TALL)
	draw_rect(box, ink)
	for side: int in [-1, 1]:
		var x := center + r * side
		var edge := x + side * 32.0
		draw_polygon(
			PackedVector2Array(
				[Vector2(x, 0), Vector2(x, TALL), Vector2(edge, TALL), Vector2(edge, 0)]
			),
			PackedColorArray([ink, ink, veil, veil])
		)
		AstralChrome.star4(self, Vector2(x + side * 7.0, TALL * 0.5), 4.0, _tone, 0.21)
	if _amount > 0.0:
		var span := r * clampf(_amount, 0, 1)
		draw_rect(Rect2(center - r, TALL, r * 2.0, 2), Color(GOLD, 0.18))
		draw_rect(Rect2(center - span, TALL, span * 2.0, 2), _tone)
