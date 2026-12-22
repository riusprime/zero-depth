extends CanvasLayer
## The workbench edits a local copy. Only Apply or a draft pick changes combat.
## A card's number identifies it in the catalogue. Slot numbers show strike order.

signal applied(row: Array, form: int)
signal change_kit
signal drafted(id: int)
signal room_requested
signal dismissed

const Hunt := preload("hunt.gd")
const Parts := preload("workshop.gd")
const WHITE := Color("#F3F4FC")
const MUTED := Color("#AFBDD2")
const GOLD := Color("#FFC267")
const SLATE := Color("#182337")
const EDGE := Color("#314664")
const BASE := Vector2(1376, 994)
const ICE := Color("#73EAFF")

var spirit := false
var form := 0
var picking := false
var row: Array[int] = []
var _forms: Array[Button] = []
var _guide: Label
var _data: GDScript
var _sheet: Panel
var _catalog: Array[Button] = []
var _slots: Array[Button] = []
var _options: Array[int] = []
var _note: Label


func _ready() -> void:
	layer = 52
	var shade := ColorRect.new()
	shade.color = Color("#050915AF")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet = Panel.new()
	add_child(_sheet)
	_sheet.add_theme_stylebox_override("panel", _style(Color("#0C1424FC"), EDGE))
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	hide()


static func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(10)
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	return box


func _text(parent: Control, words: String, rect: Rect2, sz: int, c: Color, wrap := false) -> Label:
	var t := Label.new()
	parent.add_child(t)
	t.position = rect.position
	t.size = rect.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_size_override("font_size", sz)
	t.add_theme_color_override("font_color", c)
	if wrap:
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.text = words
	return t


func _button(
	words: String, rect: Rect2, action: Callable, tint := MUTED, filled := false
) -> Button:
	var b := Button.new()
	_sheet.add_child(b)
	b.text = words
	b.position = rect.position
	b.size = rect.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color("#101823") if filled else WHITE)
	b.add_theme_color_override("font_hover_color", WHITE)
	b.add_theme_color_override("font_focus_color", Color("#101823") if filled else WHITE)
	b.add_theme_stylebox_override(
		"normal", _style(tint if filled else SLATE, tint if filled else EDGE)
	)
	b.add_theme_stylebox_override("hover", _style(SLATE.lightened(0.1), tint))
	b.add_theme_stylebox_override("pressed", _style(SLATE.lightened(0.2), WHITE))
	b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, WHITE))
	b.pressed.connect(action)
	return b


func open(
	installed: Array, offer: Array, boss: bool, active: bool, summoner: bool, kind: int
) -> void:
	for child in _sheet.get_children():
		child.free()
	_catalog.clear()
	_slots.clear()
	_forms.clear()
	spirit = summoner
	_data = Hunt if spirit else Parts
	form = kind
	row.assign(installed)
	picking = not offer.is_empty()
	_options.assign(offer if picking else range(_data.NAMES.size()))
	var height := 536.0 if picking else (918.0 if spirit else BASE.y)
	_sheet.size = Vector2(BASE.x, height)
	_sheet.position = (get_viewport().get_visible_rect().size - _sheet.size) * 0.5
	var accent := ICE if spirit else GOLD
	var sub := "SUMMONER     /     CRESCENT" if spirit else "ENGINEER     /     WORKSHOP"
	sub += "     /     " + ("GATEKEEPER" if boss else "BREACH")
	if picking:
		sub = (
			("SUMMONER" if spirit else "ENGINEER")
			+ "     /     SIX WAVES     /     PICK %d OF 3" % (row.size() + 1)
		)
	_text(_sheet, sub, Rect2(44, 18, 790, 28), 17, accent)
	_text(_sheet, "Choose a part" if picking else "Attack form", Rect2(42, 43, 580, 59), 39, WHITE)
	if not picking:
		_button(
			"Switch to Workshop" if spirit else "Switch to Summoner",
			Rect2(554, 40, 248, 53),
			_switch_kit,
			GOLD if spirit else ICE
		)
		_button("Reset parts", Rect2(815, 40, 160, 53), _clear)
		_button("6-wave draft", Rect2(988, 40, 183, 53), _draft, accent)
		_button("Resume" if active else "Play", Rect2(1184, 40, 148, 53), _apply, accent, true)
		for i in 6:
			var b := _button(
				_data.FORMS[i], Rect2(44 + 216 * i, 115, 207, 58), _select.bind(i), accent
			)
			_forms.append(b)
		_guide = _text(_sheet, "", Rect2(44, 181, 1290, 40), 21, WHITE)
	else:
		_text(
			_sheet,
			(
				_data.FORMS[form]
				+ "     /     Each pick fills the next slot. Your attack form stays locked for the run."
			),
			Rect2(44, 125, 1290, 38),
			21,
			MUTED
		)
	var y := 177 if picking else 236
	for i in Parts.LIMIT:
		var slot := _button("", Rect2(44 + 434 * i, y, 420, 57), _prioritize.bind(i))
		if picking:
			slot.focus_mode = Control.FOCUS_NONE
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slots.append(slot)
	if not picking and not spirit:
		_text(_sheet, "PRESETS", Rect2(44, 318, 135, 34), 17, GOLD)
		for i in Parts.PRESETS.size():
			_button(Parts.PRESET_NAMES[i], Rect2(180 + 232 * i, 309, 219, 47), _preset.bind(i))
	var top := 268 if picking else (316 if spirit else 372)
	for i in _options.size():
		var id := _options[i]
		var col := Color(_data.COLORS[id])
		var columns := 3 if picking else (4 if spirit else 5)
		var stride := 434 if picking else (326 if spirit else 261)
		var rect := Rect2(44 + stride * (i % columns), top + 153 * (i / columns), stride - 14, 142)
		var button := _button("", rect, _toggle.bind(id), col)
		_catalog.append(button)
		var art := TextureRect.new()
		art.texture = AstralCardArt.icon(
			StringName("%s_%02d" % ["summoner" if spirit else "engineer", 6 + id])
		)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.position = Vector2(rect.size.x - 67, 8)
		art.size = Vector2(54, 54)
		button.add_child(art)
		_text(button, "%02d    %s" % [i + 1, _data.LABELS[id]], Rect2(20, 10, 310, 23), 15, col)
		_text(
			button,
			_data.NAMES[id],
			Rect2(19, 31, rect.size.x - 83, 35),
			20 if columns == 5 else 23,
			WHITE
		)
		_text(
			button,
			_data.INFO[id],
			Rect2(19, 64, rect.size.x - 34, 73),
			14 if columns == 5 else 16,
			MUTED,
			true
		)
	_note = _text(
		_sheet,
		"",
		Rect2(44, height - 98 if picking else (629 if spirit else 827), 1290, 36),
		19,
		accent
	)
	if not picking:
		var tip := "Q   Shield / ram    •    E   Roll / blast    •    Mint cells add lightning to machines."
		if spirit:
			tip = "Q    Place a decoy to lure enemies. Press Q again within 3.5 s to swap places with it."
			_text(
				_sheet,
				"E    Recall both spirits. Hits charge them. Six charges call the guardian to your feet.",
				Rect2(44, 681, 1290, 42),
				20,
				WHITE
			)
			_text(
				_sheet,
				"Crystal drops shorten Q recovery by 1 s per pickup. You can save up to 3 s while Q is ready.",
				Rect2(44, 780, 1290, 37),
				19,
				MUTED
			)
		_text(_sheet, tip, Rect2(44, 727 if spirit else 870, 1290, 40), 20, WHITE)
	var hint := (
		"1 – 3    Choose    /    D-pad + A    Select    /    Esc    Leave draft"
		if picking
		else ("Z X C V N M   Form    •    Click cards to fit, slots to move first    •    Enter   Play    •    B   Room")
	)
	_text(_sheet, hint, Rect2(44, height - 61, 1290, 32), 18, MUTED)
	_refresh()
	show()
	if picking:
		_catalog[0].grab_focus()
	else:
		_forms[form].grab_focus()


func _select(kind: int) -> void:
	form = kind
	_refresh()
	_forms[form].grab_focus()


func _switch_kit() -> void:
	change_kit.emit()


func _refresh() -> void:
	if not picking:
		_guide.text = _data.DESCRIPTIONS[form]
		for i in 6:
			var tint := ICE if spirit else GOLD
			var active := i == form
			var bg := SLATE.lerp(tint, 0.22) if active else SLATE
			_forms[i].text = ("◆   " if active else "") + _data.FORMS[i]
			_forms[i].add_theme_color_override("font_color", tint if active else MUTED)
			_forms[i].add_theme_stylebox_override("normal", _style(bg, tint if active else EDGE))
	for i in _slots.size():
		var button := _slots[i]
		var id := row[i] if i < row.size() else -1
		var accent := Color(_data.COLORS[id]) if id >= 0 else EDGE
		button.text = "%02d      %s" % [i + 1, _data.NAMES[id] if id >= 0 else "Empty"]
		button.add_theme_stylebox_override("normal", _style(SLATE.darkened(0.28), accent))
	for i in _catalog.size():
		var id := _options[i]
		var tint := Color(_data.COLORS[id])
		var bg := SLATE.lerp(tint, 0.12) if id in row else SLATE
		_catalog[i].add_theme_stylebox_override("normal", _style(bg, tint if id in row else EDGE))
	if picking:
		_note.text = "Pick once before waves 1, 3 and 5. The final three waves have tougher enemies."
	else:
		_note.text = _summary()


func _summary() -> String:
	if not spirit:
		return _machine_summary()
	if form == Hunt.Form.MOONWHEEL and Hunt.Rune.BROOD in row and Hunt.Rune.SCENT in row:
		return "Hold to steer the wheel. The smaller orbits hunt marked prey. Move past the pack and press E to cut back."
	if Hunt.Rune.ECHO in row:
		var prefix := PackedStringArray()
		for id in row:
			if id == Hunt.Rune.ECHO:
				break
			if id in [Hunt.Rune.THREAD, Hunt.Rune.TRAIL, Hunt.Rune.REINS, Hunt.Rune.LANTERNS]:
				prefix.append(Hunt.NAMES[id])
		return (
			"Phantoms copy the path only."
			if prefix.is_empty()
			else "Phantoms also copy " + " + ".join(prefix) + "."
		)
	return "Choose up to three runes. Echo pack copies the path and earlier hit effects."


func _machine_summary() -> String:
	if form == Parts.Form.SAW and Parts.Part.JUNCTION in row and Parts.Part.SPLITTER in row:
		return "Aim down the other path. The smaller orb goes straight. Ram an orb with the shield to reverse it."
	if Parts.Part.ECHO in row:
		var earlier := PackedStringArray()
		for id in row:
			if id == Parts.Part.ECHO:
				break
			if (
				id
				in [
					Parts.Part.MAGNET,
					Parts.Part.HYDRAULICS,
					Parts.Part.COOLANT,
					Parts.Part.SHATTER,
					Parts.Part.RELAY
				]
			):
				earlier.append(_data.NAMES[id])
		if earlier.is_empty():
			return "Aftershock repeats only the base attack. Move a hit effect ahead of it to repeat that too."
		return "Aftershock repeats the attack and " + " + ".join(earlier) + "."
	if Parts.Part.COOLANT in row and Parts.Part.SHATTER in row:
		return (
			"Frost Rune primes Shatter on this strike. Reverse them to save frost for the next hit."
			if row.find(Parts.Part.COOLANT) < row.find(Parts.Part.SHATTER)
			else "Shatter uses frost from a previous strike. Frost Rune then primes the next one."
		)
	if Parts.Part.RELAY in row:
		return "Place machines within 8 m of each other and power one to electrify the link."
	var tip := "Dash near a machine to repair a plate. Install a mint cell to restore every plate."
	if Parts.Part.MEDIC in row:
		tip = "Dash within 5 m of a foe for repairs. Your mender needs 6 s to recharge."
	elif Parts.Part.GUN_DRONE in row or Parts.Part.BOMBER in row:
		tip = "Flying glyphs follow you. Hold attack to focus fire on enemies closest to your aim."
	return tip


func _toggle(id: int) -> void:
	if picking:
		drafted.emit(id)
		return
	if row.has(id):
		row.erase(id)
	elif row.size() < Parts.LIMIT:
		row.append(id)
	else:
		_note.text = "Slots full. Remove one of the highlighted parts before fitting another."
		return
	_refresh()


func _prioritize(idx: int) -> void:
	if picking or idx >= row.size():
		return
	var item := row[idx]
	row.remove_at(idx)
	row.push_front(item)
	_refresh()


func _clear() -> void:
	row.clear()
	_refresh()


func _preset(index: int) -> void:
	row.assign(Parts.PRESETS[index])
	_refresh()


func _apply() -> void:
	applied.emit(row.duplicate(), form)


func _draft() -> void:
	room_requested.emit()


func shortcut(key: int) -> void:
	if not picking and key in [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_N, KEY_M]:
		_select([KEY_Z, KEY_X, KEY_C, KEY_V, KEY_N, KEY_M].find(key))
	elif key >= KEY_1 and key < KEY_1 + mini(9, _options.size()):
		_toggle(_options[key - KEY_1])
	elif not picking and key in [KEY_0, KEY_MINUS] and _options.size() > 9 + int(key == KEY_MINUS):
		_toggle(_options[9 + int(key == KEY_MINUS)])
	elif key in [KEY_ESCAPE, KEY_TAB]:
		dismissed.emit()
	elif key in [KEY_ENTER, KEY_KP_ENTER] and not picking:
		_apply()
	elif key == KEY_BACKSPACE and not picking:
		_clear()
