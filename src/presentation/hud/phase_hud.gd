class_name PhaseHud
extends VBoxContainer
## The difficulty phase on the HUD (v0.4.0 TU, owner D1–D2 and "distribute presenting them through the first 3
## floors"): a small, dim line under the top plate naming the floor's phase ("Calm", "The hunt"…), and for a few
## seconds a brighter line when a new phase begins or an enemy kind the run hasn't met yet first appears ("New:
## Sniper"). Reads WorldReader only (phase, phase_name_key, new_kinds, kind_alive); it decides nothing. Hidden on a
## floor without a curve.
## The queue and the line on screen keep translation keys, not text, and are translated again on every
## sync, so a language switch while "New: Charger" shows turns it into "Nuevo: Cargador" at once.
## The announcement sits in a stone plaque (v0.8.0 MU; the banner's gold, Plaques.USE_FAMILY); the
## plaque's plain middle stretches to the line's width.
## UI style Astral: the phase line is letter-spaced Cinzel small caps (the mock's
## "CALM") and the announcement sits on the store window's veil (AstralChrome.veil) instead of the stone plaque, in
## Cinzel, silver-white.

const ANNOUNCE_SECONDS := 4.0
## The phase line's top when nothing is over it (px at the 1920 x 1080 base; Hud stacks it lower
## under the boss bar or a room banner).
const TOP := 150.0
const NEW_COLOR := Color("#FFD27A")
## The banner plaque's height (px at the 1920 x 1080 base).
const BANNER_H := 96.0

var phase_label := HudStyle.label(14)
var announce := HudStyle.label(18, true)
## The plaque behind the announcement (shown with it).
var banner := PanelContainer.new()
var _phase := -1
var _announced := {}
## Enemy kinds the profile had met before this floor began (kind -> true): no "New:" line for them. Empty announces
## every kind the run hasn't met, as a run that fills no Codex does.
var _known_kinds := {}
## The surges already announced on this floor.
var _surges := 0
## Waiting announcements, each [format key, argument key] ("" when the key is the whole line).
var _queue: Array[PackedStringArray] = []
## The announcement on screen (empty when none).
var _current := PackedStringArray()
var _left := 0.0


func _init() -> void:
	name = "PhaseHud"
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	alignment = BoxContainer.ALIGNMENT_CENTER
	offset_top = TOP
	add_theme_constant_override("separation", 8)  # The veil's star clears the larger phase line
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Label in [phase_label, announce]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(phase_label)
	banner.name = "Banner"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	banner.add_theme_stylebox_override(
		"panel", Plaques.box(Plaques.of_use(&"banner"), BANNER_H, 6.0)
	)
	banner.add_child(announce)
	banner.visible = false
	add_child(banner)
	phase_label.add_theme_color_override("font_color", Color(HudStyle.text_color(), 0.7))
	announce.add_theme_color_override("font_color", NEW_COLOR)
	HudStyle.serif_label(phase_label, 12, 4, HudStyle.A_DIM)
	HudStyle.serif_label(announce, 20, 4, HudStyle.A_LINE_HI)
	var box := StyleBoxEmpty.new()
	box.content_margin_left = 120
	box.content_margin_right = 120
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	banner.add_theme_stylebox_override("panel", box)
	banner.draw.connect(
		func() -> void: AstralChrome.veil(banner, Rect2(Vector2.ZERO, banner.size), 110.0)
	)
	announce.visible = false
	visible = false


## Sets the enemy kinds already met before this floor; the Codex unlocks a kind as it comes into sight, so the set
## is taken at the floor's start, before the first sighting is recorded.
func set_known_kinds(kinds: Dictionary) -> void:
	_known_kinds = kinds


func sync(reader: WorldReader) -> void:
	# N17's shots: hidden while an event panel is open, whose title sits where its line would show
	if not reader.has_curve() or not reader.has_floor() or reader.event_open():
		visible = false
		return
	visible = true
	var p := reader.phase()
	phase_label.text = tr(reader.phase_name_key())
	if p != _phase:
		if _phase >= 0 and p > _phase:
			_queue.append(PackedStringArray([String(reader.phase_name_key()), ""]))
		_phase = p
	for kind in reader.new_kinds():
		if not _announced.has(kind) and not _known_kinds.has(kind) and reader.kind_alive(kind):
			_announced[kind] = true
			_queue.append(PackedStringArray(["HUD_NEW_ENEMY", String(reader.enemy_name_key(kind))]))
	# A horde surge's line goes first (it is happening now)
	var surges := reader.surges_started()
	if surges < _surges:  # a new floor
		_surges = surges
	if surges > _surges:
		_surges = surges
		_queue.insert(0, PackedStringArray(["HUD_SURGE", ""]))
	var names := reader.pairing_names()
	for i in names.size():  # An enemy duo's first appearance in the run
		var key := names[i]
		if not _announced.has(key):
			_announced[key] = true
			if _all_known(reader.pairing_kinds(i)):
				continue
			_queue.append(PackedStringArray(["HUD_NEW_ENEMY", String(key)]))
	if _left <= 0.0 and not _queue.is_empty():
		_current = _queue.pop_front()
		_left = ANNOUNCE_SECONDS
	announce.visible = _left > 0.0
	banner.visible = announce.visible
	if announce.visible:
		announce.text = line(_current)
	# A phase transition briefly gets the larger banner. Keep only one copy of its name.
	phase_label.visible = not announce.visible or _current[0] != String(reader.phase_name_key())


## True when every kind in `kinds` was met before this floor (an empty list is not).
func _all_known(kinds: PackedInt32Array) -> bool:
	if kinds.is_empty():
		return false
	for k in kinds:
		if not _known_kinds.has(k):
			return false
	return true


## An announcement's text in the language now: [key, ""] is tr(key); [format key, name key] fills the name in.
func line(entry: PackedStringArray) -> String:
	if entry.is_empty():
		return ""
	if entry[1].is_empty():
		return tr(entry[0])
	return tr(entry[0]) % tr(entry[1])


## The announcement on screen now ("" when none).
func announcement() -> String:
	return announce.text if announce.visible else ""


## The keys of the announcement on screen ([key, name key]; empty when none), for tests.
func current_entry() -> PackedStringArray:
	return _current if announce.visible else PackedStringArray()


func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and announce != null and not _current.is_empty():
		announce.text = line(_current)  # the language changed between syncs (a menu over a paused run)
