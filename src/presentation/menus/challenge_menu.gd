extends MenuPanel
## The trophy alcove's contracts. Rows use AstralButton's shared mouse,
## keyboard and gamepad focus. Merely inspecting a row never swaps saves.

signal start_pressed(id: StringName)
signal resume_pressed(id: StringName)
signal back_pressed

const ART := {
	&"overdrive": &"attack_speed",
	&"double_edge": &"glass_cannon",
	&"last_breath": &"glass_heart",
	&"three_of_a_kind": &"const_prism",
	&"kings_guard": &"bulwark",
	&"close_quarters": &"close_quarters",
	&"borrowed_power": &"cooldowns",
	&"glass_arsenal": &"glass_star",
	&"stillwater": &"equinox",
	&"black_ribbon": &"blood_price",
	&"inheritance": &"city_heart",
	&"reshuffle": &"dusk_mirror",
}
const ACCENTS := {
	&"overdrive": Color("#cca4ff"),
	&"double_edge": Color("#ffc478"),
	&"last_breath": Color("#ff93cc"),
	&"three_of_a_kind": Color("#bdd3ff"),
	&"kings_guard": Color("#ffd386"),
	&"close_quarters": Color("#ffb5a6"),
	&"borrowed_power": Color("#c8b3ff"),
	&"glass_arsenal": Color("#82def5"),
	&"stillwater": Color("#8fefda"),
	&"black_ribbon": Color("#f799b5"),
	&"inheritance": Color("#efcb8a"),
	&"reshuffle": Color("#e6bcff"),
}

var _detail := VBoxContainer.new()
var _crest := TextureRect.new()
var _condition := Label.new()
var _title := Label.new()
var _rule := Label.new()
var _prize := Label.new()
var _state := Label.new()
var _hint := Label.new()
var _saved := &""
var _floor := 0
var _done: Array[StringName] = []
var _rows: Array[Button] = []


func _init(
	ids: Array[StringName],
	unlocked: bool,
	done: Array[StringName],
	saved := &"",
	floor_index := 0,
	notice := ""
) -> void:
	super()
	name = "ChallengeMenu"
	_saved = saved
	_floor = floor_index
	_done = done
	add_backdrop()
	add_title("CHALLENGE_TITLE")
	_build_detail()
	if unlocked:
		if _saved != &"":
			var resume := add_button("CHALLENGE_RESUME", resume_pressed.emit.bind(_saved))
			_row(resume, _saved, true)
			box.add_child(AstralMenu.LeftRule.new(20.0))
		var scroll := ScrollContainer.new()
		scroll.name = "Contracts"
		scroll.custom_minimum_size = Vector2(AstralMenu.LIST_W + 24, AstralMenu.ROW_H * 6)
		scroll.follow_focus = true
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.focus_mode = Control.FOCUS_NONE
		box.add_child(scroll)
		var contracts := VBoxContainer.new()
		contracts.add_theme_constant_override("separation", 0)
		scroll.add_child(contracts)
		for id in ids:
			var key := "CHALLENGE_" + String(id).to_upper()
			var button := add_button(key, start_pressed.emit.bind(id))
			button.reparent(contracts, false)
			button.focus_entered.connect(
				scroll.ensure_control_visible.bind(button), CONNECT_DEFERRED
			)
			_row(button, id, false)
		add_note(tr("CHALLENGE_COUNT") % [done.size(), ids.size()])
		add_hint("CHALLENGE_FOOTER")
		if notice != "":
			add_hint(notice)
	else:
		_crest.texture = AstralCardArt.icon(ART[&"last_breath"])
		_crest.modulate = Color("#98a0bd", 0.62)
		_condition.text = "CHALLENGE_LOCKED"
		_title.text = "CHALLENGE_CROWN"
		_rule.text = "CHALLENGE_UNLOCK"
		_state.text = "CHALLENGE_ARCHIVE"
		_prize.hide()
		_hint.hide()
	var back := add_button("UI_BACK", back_pressed.emit)
	back.name = "Back"
	_rows.append(back)
	for i in _rows.size():
		var b := _rows[i]
		b.focus_neighbor_top = b.get_path_to(_rows[maxi(0, i - 1)])
		b.focus_neighbor_bottom = b.get_path_to(_rows[mini(i + 1, _rows.size() - 1)])


func focus_first() -> void:
	_rows[0].grab_focus()


func _row(button: Button, id: StringName, resume: bool) -> void:
	button.name = "Resume" if resume else String(id)
	button.focus_entered.connect(_preview.bind(id, resume))
	_rows.append(button)
	if _rows.size() == 1:
		_preview(id, resume)


func _build_detail() -> void:
	var panel := PanelContainer.new()
	panel.name = "ChallengeDetail"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -108.0
	panel.offset_right = 812.0
	add_child(panel)
	var inset := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		inset.add_theme_constant_override(
			"margin_" + side, 44 if side in ["top", "bottom"] else 104
		)
	panel.add_child(inset)
	inset.add_child(_detail)
	_detail.add_theme_constant_override("separation", 13)
	_crest.custom_minimum_size = Vector2(188, 188)
	_crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail.add_child(_crest)
	_line(_condition, 17)
	_line(_title, 37)
	AstralUi.title(_title, 37)
	_line(_rule, 23)
	_rule.custom_minimum_size.y = 132
	_detail.add_child(AstralChrome.Rule.new(270.0))
	_line(_state, 17)
	_line(_prize, 21)
	_line(_hint, 17)


func _line(label: Label, px: int) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	AstralMenu.body(label, px, AstralCardArt.TEXT)
	_detail.add_child(label)


func _preview(id: StringName, resume: bool) -> void:
	var key := String(id).to_upper()
	var color: Color = ACCENTS[id]
	_condition.text = tr("CHALLENGE_FLOOR") % _floor if resume else tr("CHALLENGE_SINGLE")
	_condition.add_theme_color_override("font_color", color)
	_title.text = "CHALLENGE_" + key
	_rule.text = "CHALLENGE_RULE_" + key
	_crest.texture = AstralCardArt.icon(ART[id])
	_state.text = "CHALLENGE_EARNED" if _done.has(id) else "CHALLENGE_FIRST"
	_state.add_theme_color_override("font_color", color)
	_prize.text = "CHALLENGE_REWARD_" + key
	_hint.text = "CHALLENGE_START" if _saved == &"" else "CHALLENGE_REPLACE"
	if resume:
		_hint.text = "CHALLENGE_REJOIN"
	_hint.add_theme_color_override(
		"font_color", AstralMenu.HEAT if _saved != &"" and not resume else AstralCardArt.DIM
	)


func _unhandled_input(event: InputEvent) -> void:
	if (
		event.is_action_pressed(&"ui_cancel")
		or (
			event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
		)
	):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
