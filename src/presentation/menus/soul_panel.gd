extends VBoxContainer
## Build is paused. Asking, inspecting and cancelling never touch the run.
## A single confirmed quote goes through the same input latch as a wand move.

signal confirmed(pick: int, from: Vector2)

const COLOR := Color("#C7ACFF")
var action := Button.new()
var modal := ColorRect.new()
var cancel := Button.new()
var consume := Button.new()
var _title := Label.new()
var _effect := Label.new()
var _choice := HBoxContainer.new()
var _why := Label.new()
var _ask := Label.new()
var _loss := Label.new()
var _combos := Label.new()
var _reader: WorldReader
var _quote := {}
var _card := {}
var _source: Control
var _sent := false


func _init() -> void:
	name = "Soul"
	add_theme_constant_override("separation", 7)
	AstralUi.caps(_title, 18, COLOR)
	add_child(_title)
	AstralUi.body(_effect, 20)
	add_child(_effect)
	add_child(_choice)
	_choice.add_theme_constant_override("separation", 16)
	action.name = "Devour"
	AstralUi.plate_button(action, 270)
	action.focus_mode = Control.FOCUS_NONE
	action.pressed.connect(ask)
	_choice.add_child(action)
	AstralUi.body(_why, 19)
	_why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_choice.add_child(_why)
	hide()


func attach(page: Control) -> void:
	# Sibling of the column, so the veil also swallows pointer events for every tile.
	modal.name = "DevourConfirmation"
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.color = Color("#060719E8")
	modal.z_index = 4
	page.add_child(modal)
	modal.hide()
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HudStyle.side_panel_box(Vector2(50, 40)))
	panel.draw.connect(HudStyle.draw_side_panel.bind(panel, COLOR))
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	panel.add_child(col)
	var soul := Label.new()
	AstralUi.caps(soul, 18, COLOR)
	soul.text = "SOUL_DEVOURER_NAME"
	col.add_child(soul)
	col.add_child(AstralUi.LeftRule.new(670))
	AstralUi.title(_ask, 27)
	col.add_child(_ask)
	var lose := Label.new()
	AstralUi.caps(lose, 16, COLOR)
	lose.text = "DEVOUR_LOSE"
	col.add_child(lose)
	for line in [_loss, _combos]:
		AstralUi.body(line, 22)
		col.add_child(line)
	var warning := Label.new()
	AstralUi.body(warning, 21, Color("#FFBFAE"))
	warning.text = "DEVOUR_PERMANENT"
	col.add_child(warning)
	for line: Label in [_ask, _loss, _combos, warning]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 740.0
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 22)
	col.add_child(buttons)
	for b: Button in [cancel, consume]:
		b.text = "DEVOUR_CANCEL" if b == cancel else "DEVOUR_CONFIRM"
		AstralUi.plate_button(b, 260)
		buttons.add_child(b)
	cancel.pressed.connect(dismiss)
	consume.pressed.connect(_confirm)


func open(reader: WorldReader) -> void:
	_reader = reader
	_sent = false
	modal.hide()
	visible = reader != null and reader.has_soul()


func inspect(cards: Array, row: WandRow) -> void:
	if not visible or _reader == null:
		return
	var s := _reader.bound_soul()
	var status := SoulStyle.status(s)
	_title.text = tr(SoulStyle.title(s.id)) + ("   ·   " + tr(status) if status else "")
	HudStyle.font_color(_title, SoulStyle.color(s.id))
	_effect.text = tr(SoulStyle.detail(s.id))
	_effect.visible = not s.spent
	_choice.visible = s.id == &"devourer"
	if not _choice.visible:
		return
	_card = cards[row.focus] if row.focus >= 0 and row.focus < cards.size() else {}
	_source = row.tile(row.focus) if not _card.is_empty() else null
	_quote = _reader.devour_quote(_card.get("code", -1), row.focus)
	if row.held >= 0:
		_quote = {"reason": &"DEVOUR_HOLD"}
	action.disabled = _quote.reason != &""
	action.text = "%s   [D]   [%s]" % [tr("DEVOUR_ACTION"), tr("UI_PAD_Y")]
	_why.text = tr(_quote.reason) if action.disabled else _question()
	HudStyle.font_color(_why, HudStyle.A_DIM if action.disabled else HudStyle.A_TEXT)
	if modal.visible:
		_word_modal()


func _question() -> String:
	var name_and_level := tr(_quote.name) + " " + tr("UI_WAND_LEVEL") % _quote.level
	return tr("DEVOUR_ASK") % [name_and_level, _quote.credit]


func _word_modal() -> void:
	_ask.text = _question()
	_loss.text = tr(_quote.effect)
	if _card.get("character", false):
		for level in range(2, mini(_card.level, _card.base_max) + 1):
			var key := "%s_L%d" % [_card.name_key, level]
			if tr(key) != key:
				_loss.text += " " + tr(key)
		if _card.level > _card.base_max:
			var key := "HERO_LOCAL_NOW" if _card.personal_payload else "HERO_WEAPON_NOW"
			_loss.text += " " + tr(key) % (_card.over_step * (_card.level - _card.base_max) / 10)
	elif _quote.detail.has("detail"):
		var face := {"gain": _quote.detail}
		CardGain.wand_face(self, face)
		_loss.text += "   " + face.form_line
	var lost := PackedStringArray()
	for key in _quote.combos:
		lost.append(tr(key))
	_combos.text = tr("DEVOUR_NONE") if lost.is_empty() else tr("DEVOUR_COMBOS") % ", ".join(lost)


func ask() -> void:
	if _sent or not _choice.is_visible_in_tree() or action.disabled or modal.visible:
		return
	_word_modal()
	modal.show()
	cancel.grab_focus()


func dismiss() -> void:
	if modal.visible:
		modal.hide()


func _confirm() -> void:
	if _sent or not modal.visible or action.disabled:
		return
	_sent = true
	modal.hide()
	confirmed.emit(_quote.pick, _source.get_global_rect().get_center())


func handle(event: InputEvent, d: PanelInput) -> bool:
	if not is_visible_in_tree() or not _choice.visible:
		return false
	if modal.visible:
		match d.kind:
			PanelInput.Kind.CANCEL:
				dismiss()
			PanelInput.Kind.CONFIRM:
				if consume.has_focus():
					_confirm()
				else:
					dismiss()
			PanelInput.Kind.STEP:
				if d.line() > 0:
					consume.grab_focus()
				else:
					cancel.grab_focus()
			PanelInput.Kind.BUTTON:
				if d.code == JOY_BUTTON_START:
					dismiss()
			PanelInput.Kind.NONE:
				return false
		return true
	if (
		(d.kind == PanelInput.Kind.KEY and d.code == KEY_D and not event.is_echo())
		or (d.kind == PanelInput.Kind.BUTTON and d.code == JOY_BUTTON_Y)
	):
		ask()
		return true
	return false
