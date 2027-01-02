class_name OnboardingHints
extends Control
## The two menu tips and the short Vent exchange. Tracks the device even in the hub
## so the markings on the first floor already match when the hero lands.

signal bindings_changed
signal shown(id: StringName)

const W := 720.0
const TOP := 150.0
const STACK_GAP := 10.0
const LOW_BOTTOM := 82.0
const MAX_S := 9.0
const FADE_S := 0.25
const CONFIRM_S := 1.65

var store: HintStore
var header := HudStyle.label(13, true)
var line := HudStyle.label(20, true)
var device := InputRebind.KBM
var stack_under: Control
var _current := &""
var _queue: Array[StringName] = []
var _t := 0.0
var _covered := false
var _was_choosing := false
var _live := false
var _panel_open := false
var _rewards: Control
var _landing := false
var _boss := false
var _prompt := false
var _confirmation := 0.0


func _init() -> void:
	name = "OnboardingHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	visible = false
	header.name = "Header"
	HudStyle.serif_label(header, 13, 5, HudStyle.A_ACCENT)
	line.name = "Line"
	for l: Label in [header, line]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)


func setup(p_store: HintStore) -> void:
	store = p_store


func begin_floor(floor_index: int, reader: WorldReader) -> void:
	_was_choosing = false
	_live = true
	_landing = reader.arriving()
	_boss = reader.boss_alive()
	if floor_index > 1:
		_enqueue(&"codex")
	if _current == &"" and not _queue.is_empty() and not _boss:
		_next()
	else:
		_refresh()


## The deal and card flight still cover the controls after the simulation accepts a pick.
## Pausing visibility also pauses the tip's reading time without advancing its queue.
func follow_rewards(panel: Control) -> void:
	if is_instance_valid(_rewards):
		_rewards.visibility_changed.disconnect(_refresh)
	_rewards = panel
	if panel != null:
		panel.visibility_changed.connect(_refresh)
	_refresh()


func end_floor() -> void:
	_live = false
	_panel_open = false
	_prompt = false
	_confirmation = 0.0
	follow_rewards(null)


func observe(reader: WorldReader) -> void:
	var fighting := reader.boss_alive()
	if _landing != reader.arriving() or _boss != fighting:
		_landing = reader.arriving()
		_boss = fighting
		if not _boss and _current == &"" and not _queue.is_empty():
			_next()
		else:
			_refresh()
	if store == null or not store.enabled():
		return
	var choosing := reader.choosing() and not reader.swapping()
	_panel_open = (
		reader.choosing() or reader.shop_open() or reader.event_open() or reader.fusion_open()
	)
	if _was_choosing and not choosing and store.due(&"build"):
		if not reader.build()["slots"].is_empty():
			_enqueue(&"build")
	_was_choosing = choosing


func set_covered(on: bool) -> void:
	_covered = on
	if on and _current != &"":
		_next()
	_refresh()


func prompt_vent(on: bool) -> void:
	_prompt = on
	_confirmation = 0.0
	_refresh()


func dash_restored() -> void:
	_confirmation = CONFIRM_S
	_refresh()


func _enqueue(id: StringName) -> void:
	if store == null or not store.due(id) or id == _current or _queue.has(id):
		return
	_queue.append(id)
	if _current == &"":
		_next()


func _next() -> void:
	_current = &""
	_t = 0.0
	if not _queue.is_empty() and not _boss:
		_current = _queue.pop_front()
		store.mark(_current)
		shown.emit(_current)
	_refresh()


func _refresh() -> void:
	var lesson := _prompt or _confirmation > 0.0
	visible = (
		(lesson or _current != &"")
		and _live
		and not _covered
		and (_prompt or not is_instance_valid(_rewards) or not _rewards.visible)
		and not _landing
		and not _boss
		and store != null
		and store.enabled()
	)
	if not visible:
		return
	header.visible = not lesson
	header.text = tr("HINT_HEADER")
	header.position = Vector2(0, 10)
	header.size = Vector2(W, 22)
	var width := 540.0 if lesson else W
	offset_left = -width * 0.5
	offset_right = width * 0.5
	line.add_theme_font_size_override("font_size", 28 if _prompt else 20)
	line.add_theme_color_override(
		"font_color", HudStyle.A_HEAL if _confirmation > 0 else HudStyle.A_TEXT
	)
	line.text = hint_text(current_id())
	line.position = Vector2.ZERO if lesson else Vector2(0, 32)
	line.size = Vector2(width, 64 if lesson else 32)
	size = Vector2(width, 64 if lesson else 76)
	modulate.a = 1.0 if lesson else minf(_t / FADE_S, 1.0)
	_place()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or _prompt:
		return
	if _confirmation > 0:
		_confirmation = maxf(0.0, _confirmation - delta)
		modulate.a = minf(1.0, _confirmation / FADE_S)
		if _confirmation == 0:
			_refresh()
		return
	_t += delta
	if _t >= MAX_S:
		_next()
		return
	modulate.a = minf(1.0, minf(_t, MAX_S - _t) / FADE_S)
	_place()


func _place() -> void:
	var h := size.y
	var y := top_y()
	if _prompt:
		y = get_viewport_rect().size.y * 0.5 + 56
	elif _panel_open or _confirmation > 0:
		y = get_viewport_rect().size.y - LOW_BOTTOM - h
	offset_top = y
	offset_bottom = y + h


func top_y() -> float:
	var y := TOP
	if not is_instance_valid(stack_under) or not stack_under.is_visible_in_tree():
		return y
	for c in stack_under.get_children():
		if c is Control and (c as Control).visible:
			y = maxf(y, (c as Control).get_global_rect().end.y + STACK_GAP)
	return y


func is_low() -> bool:
	return _panel_open


func _input(event: InputEvent) -> void:
	var pad := AbilitySquares.pad_after(event, device == InputRebind.PAD)
	var next := InputRebind.PAD if pad else InputRebind.KBM
	if next != device:
		device = next
		refresh_bindings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_inside_tree():
		refresh_bindings()
	elif what == NOTIFICATION_WM_SIZE_CHANGED and visible and is_inside_tree():
		_place()


func refresh_bindings() -> void:
	if store != null and not store.enabled():
		_current = &""
		_queue.clear()
		_confirmation = 0.0
	_refresh()
	bindings_changed.emit()


func hint_text(id: StringName) -> String:
	match id:
		&"vent":
			return tr("VENT_LESSON") % key(&"vent", device)
		&"dash":
			return tr("VENT_DASH_READY") % key(&"dash", device)
	return tr("HINT_" + String(id).to_upper()) % key(&"pause", device)


static func key(action: StringName, dev: StringName) -> String:
	return "[%s]" % AbilitySquares.glyph_text(action, dev == InputRebind.PAD)


func _draw() -> void:
	AstralChrome.veil(self, Rect2(Vector2.ZERO, size), 110.0)


func current_id() -> StringName:
	if _prompt:
		return &"vent"
	return &"dash" if _confirmation > 0 else _current


func showing() -> bool:
	return visible


func text() -> String:
	return line.text
