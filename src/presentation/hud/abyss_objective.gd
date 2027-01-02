extends Control
## A short action cue under the Heart. The timer, release and tally are
## exclusively simulation values. A frame drop or pause costs no extra time.

const GOLD := Color("#FFDB83")
const LILAC := Color("#E6C7FF")
const LAST := Color("#FF967E")
const TALL := 36.0
const SPACE := 12.0
const RATE := 60
const BRIEFING_TICKS := 4 * RATE
## The map's isometric projection in quarter turns, starting at +X.
const TARGET := [&"UI_PILLAR_SE", &"UI_PILLAR_NE", &"UI_PILLAR_NW", &"UI_PILLAR_SW"]

var compass := Control.new()
var flank := Control.new()
var glyph := InteractPrompt.GlyphView.new()
var instruction := Label.new()
var tally := Label.new()
var timer := Label.new()
var detail := HudStyle.label(18)
var pad_active := false
var joy_name := ""
var urgent := false
var _warning := 0
var _hunters := 0
var _second_count := 0
var _second_bearing := Vector2.ZERO
var _bearing := Vector2.ZERO
var _cracked := 0
var _lost := 0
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
	compass.custom_minimum_size = Vector2(42, 32)
	flank.custom_minimum_size = Vector2(52, 26)
	for child: Control in [compass, glyph, instruction, tally, timer, flank]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		child.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		add_child(child)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_color_override("font_color", LILAC)
	detail.hide()
	add_child(detail)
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
	var bonus := bool(info.get("bonus_pick", false))
	var gift: bool = (
		mode == &"victory" and (bonus or (info.first_clear and info.age >= info.burst_tick))
	)
	var open := not action and not gift and int(info.get("exposed", 0)) > 0
	var final_open := open and bool(info.get("broken_shell", false))
	var defend := mode == &"defense"
	var lost := mode == &"collapse"
	var evade: bool = info.get("absorbing", false) and not action and not defend and not lost
	visible = action or open or gift or defend or lost or evade
	if not visible:
		return
	var intro := (
		evade
		and int(info.get("cycle", 0)) == 1
		and int(info.get("clock", BRIEFING_TICKS)) < BRIEFING_TICKS
	)
	var side := int(info.get("defense_side", -1)) if defend else -1
	var defense := int(info.get("defense_left", 0)) if defend else 0
	var following := int(info.get("next_side", -1))
	var cleared := bool(info.get("lane_clear", false))
	var warning := int(info.get("warning_left", 0)) if side >= 0 else 0
	var focus := side >= 0
	_hunter_warning(info)
	compass.visible = defend
	if defend:
		var targeted := 1 << side if focus else 0
		if cleared:
			targeted = 1 << following if following >= 0 else 0
		if not focus:
			for mark: Dictionary in info.incursions:
				if mark.alive or mark.age < mark.tell:
					targeted |= 1 << int(mark.side)
		if _warning != targeted or _cracked != info.cracked or _lost != info.shattered:
			_warning = targeted
			_cracked = info.cracked
			_lost = info.shattered
			queue_redraw()
	var live := action and bool(info.deadline_live)
	var left := int(info.remaining) if live else (int(info.exposed) if open else 0)
	if defense > 0:
		left = defense
	elif warning > 0:
		left = warning
	var retry: bool = live and int(info.get("retry_remaining", 0)) > 0
	urgent = lost or (live and left <= RATE * 3) or (defend and info.intact == info.need)
	var tone := LAST if urgent or retry else (LILAC if gift else GOLD)
	var key := &"UI_ABYSS_BONUS" if bonus else &"UI_ABYSS_GIFT"
	if action:
		key = &"UI_ABYSS_BREAK" if live else &"UI_ABYSS_FALL"
		if retry:
			key = &"UI_ABYSS_RETRY"
	elif open:
		key = &"UI_ABYSS_FINISH" if final_open else &"UI_ABYSS_OPEN"
	elif defend:
		key = TARGET[side] if focus else &"UI_ABYSS_DEFEND"
		if cleared:
			key = TARGET[following] if following >= 0 else &"UI_ABYSS_EVADE"
	elif lost:
		key = &"UI_ABYSS_SWALLOWED"
	elif evade:
		key = &"UI_ABYSS_BRIEF" if intro else &"UI_ABYSS_EVADE"
	if instruction.text != tr(key):
		instruction.text = tr(key)
	glyph.visible = live and not retry
	if glyph.visible:
		_key()
	detail.visible = intro or focus
	if intro:
		detail.text = tr("UI_ABYSS_PLAN")
	elif focus:
		detail.text = tr("UI_PILLAR_KEEP") % [info.intact, info.need]
		if defense > 0 and following >= 0 and not cleared:
			var next := ["UI_NEXT_SE", "UI_NEXT_NE", "UI_NEXT_NW", "UI_NEXT_SW"]
			detail.text += "  ·  " + tr(next[following])
	tally.visible = action or (defend and not focus)
	if defend:
		tally.text = "%d/%d" % [info.intact, info.need]
	elif action:
		# Detached already counts. The last delivery can land after the bell.
		var released := 0
		for k in 4:
			released += (int(info.broken) >> k) & 1
		tally.text = "%d/%d" % [released, info.need]
	timer.visible = live or (open and not final_open) or warning > 0 or defense > 0
	if timer.visible:
		var tenths := maxi(0, (left + 5) / 6)
		var sep := "," if TranslationServer.get_locale().begins_with("es") else "."
		timer.text = "%d%s%d s" % [tenths / 10, sep, tenths % 10]
	var shade := float(left) / maxi(1, info.duration) if live else 0.0
	if defense > 0:
		shade = float(defense) / WorldReader.ABYSS_DEFENSE_TICKS
	var font_size := 21 if defense > 0 else (23 if detail.visible else 18)
	if _style != key or _tone != tone or instruction.get_theme_font_size("font_size") != font_size:
		instruction.add_theme_font_size_override("font_size", font_size)
		_style = key
		_tone = tone
		instruction.add_theme_color_override(
			"font_color", tone if detail.visible or gift or retry or urgent else HudStyle.A_TEXT
		)
		tally.add_theme_color_override("font_color", GOLD)
		timer.add_theme_color_override("font_color", tone)
		queue_redraw()
	if _amount != shade:
		_amount = shade
		queue_redraw()
	_arrange(width)


func _arrange(width: float) -> void:
	size = Vector2(width, TALL + (29 if detail.visible else 0))
	var row := [compass, glyph, instruction, tally, timer, flank]
	var gap := 8.0 if flank.visible else SPACE
	var required := -gap
	var count := 0
	for part: Control in row:
		if not part.visible:
			continue
		count += 1
		var box := part.get_combined_minimum_size()
		if part == timer:
			box.x = maxf(69.0, box.x)
		elif part == tally:
			box.x = maxf(34.0, box.x)
		part.size = box
		required += box.x + gap
	if required > width and count > 1:
		var tighter := maxf(4.0, gap - ceilf((required - width) / (count - 1)))
		required -= (gap - tighter) * (count - 1)
		gap = tighter
	# A wide custom key can exhaust even the compact gaps. Keep the
	# instruction and binding together and move all counters as a group.
	if required > width and glyph.visible and not detail.visible:
		var top := glyph.size.x + gap + instruction.size.x
		var bottom := required - top - gap
		size.y = TALL * 2.0
		_center_row([glyph, instruction], top, gap, 0.0)
		_center_row([tally, timer, flank], bottom, gap, TALL)
		required = maxf(top, bottom)
	else:
		_center_row(row, required, gap, 0.0)
	if detail.visible:
		var subsize := detail.get_combined_minimum_size()
		detail.size = subsize
		detail.position = Vector2(floorf((width - subsize.x) * 0.5), TALL)
		required = maxf(required, subsize.x)
	if _used != required:
		_used = required
		queue_redraw()


func _center_row(row: Array, span: float, gap: float, y: float) -> void:
	var x := floorf((size.x - span) * 0.5)
	for part: Control in row:
		if part.visible:
			part.position = Vector2(x, y + roundf((TALL - part.size.y) * 0.5))
			x += part.size.x + gap


func _draw() -> void:
	var center := size.x * 0.5
	var r := _used * 0.5 + 12.0
	var ink := Color(HudStyle.A_INK, 0.84)
	var veil := Color(ink, 0)
	var box := Rect2(center - r, 0, r * 2.0, size.y)
	draw_rect(box, ink)
	for side: int in [-1, 1]:
		var x := center + r * side
		var edge := x + side * 32.0
		draw_polygon(
			PackedVector2Array(
				[Vector2(x, 0), Vector2(x, size.y), Vector2(edge, size.y), Vector2(edge, 0)]
			),
			PackedColorArray([ink, ink, veil, veil])
		)
		AstralChrome.star4(self, Vector2(x + side * 7.0, size.y * 0.5), 4.0, _tone, 0.21)
	if compass.visible:
		_pillars(compass.get_rect().get_center())
	if flank.visible:
		var at := flank.get_rect().get_center()
		if _second_count > 0:
			# Stack the two warnings in the existing column. The longest
			# translated objective can use every other pixel in the bar.
			_flank(at - Vector2(0, 8), _bearing, _hunters, 0.66)
			_flank(at + Vector2(0, 8), _second_bearing, _second_count, 0.66)
		else:
			_flank(at, _bearing, _hunters)
	if _amount > 0.0:
		var span := r * clampf(_amount, 0, 1)
		draw_rect(Rect2(center - r, TALL, r * 2.0, 2), Color(GOLD, 0.18))
		draw_rect(Rect2(center - span, TALL, span * 2.0, 2), _tone)


## The rift can open behind the bar. Mirror its direction from the Heart
## and its reserved headcount here until the actual release tick.
func _hunter_warning(info: Dictionary) -> void:
	var count := 0
	var direction := Vector2.ZERO
	var other := 0
	var second := Vector2.ZERO
	for mark: Dictionary in info.get("incursions", []):
		if mark.get("hunters", 0) > 0 and mark.age < mark.tell:
			if count > 0:
				other = mark.hunters
				second = MinimapView.turn(mark.mouth - info.center).normalized()
				break
			count = mark.hunters
			direction = MinimapView.turn(mark.mouth - info.center).normalized()
	flank.visible = count > 0
	if other != _second_count or second != _second_bearing:
		_second_count = other
		_second_bearing = second
		flank.custom_minimum_size.y = 32 if other else 26
		queue_redraw()
	if count != _hunters or direction != _bearing:
		_hunters = count
		_bearing = direction
		queue_redraw()


func _flank(at: Vector2, bearing: Vector2, amount: int, factor := 1.0) -> void:
	var center := at - Vector2(15, 0)
	var wing := bearing.orthogonal() * (6.5 * factor)
	var tail := center - bearing * (6.0 * factor)
	var tip := center + bearing * (9.0 * factor)
	draw_circle(center, 11 * factor, Color("#7136AB", 0.55), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([tip, tail + wing, center, tail - wing]), LILAC)
	for k in amount:
		var point := at + Vector2(12 + (k - (amount - 1) * 0.5) * 7.5, 0)
		var base := point + Vector2.DOWN * (7.5 * factor)
		var apex := point - Vector2.DOWN * (7.5 * factor)
		var dx := Vector2.RIGHT * 3.0
		draw_colored_polygon(PackedVector2Array([base, point - dx, apex]), LILAC)
		draw_colored_polygon(PackedVector2Array([base, point + dx, apex]), Color("#AE72FF"))


## A compact plan aligned to the camera. Brighter, taller gems indicate the
## side under attack even if the hero is fighting at the opposite rim.
func _pillars(at: Vector2) -> void:
	draw_circle(at, 5.0, LILAC, true, -1.0, true)
	draw_circle(at, 3.5, Color("#130C25"), true, -1.0, true)
	for i in 4:
		var bit := 1 << i
		var point := at + MinimapView.turn(Kin.dir(i * 1024)) * 17.0
		if _lost & bit:
			draw_circle(point, 2.6, Color(LILAC, 0.34), false, 1.0, true)
			continue
		var alert := (_warning & bit) != 0
		var tone := LAST if _cracked & bit else (GOLD if alert else LILAC)
		var dy := Vector2.DOWN * (7.4 if alert else 4.5)
		var dx := Vector2.RIGHT * (5.0 if alert else 3.3)
		if alert:
			draw_circle(point, 8.1, Color(tone, 0.18), true, -1.0, true)
		var left := PackedVector2Array([point - dy, point - dx, point + dy])
		var right := PackedVector2Array([point - dy, point + dx, point + dy])
		draw_colored_polygon(left, tone.lightened(0.39))
		draw_colored_polygon(right, tone.darkened(0.28))
