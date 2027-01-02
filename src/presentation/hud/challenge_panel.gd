extends ConstellationPanel
## Reuse the arrival draft and its input latch. Large inheritances get a
## wrapping "more" tile. Only the final card choice enters the replay.

var _contract := &""
var _swap := false
var _page_start := 0
var _all := PackedInt32Array()


func sync(reader: WorldReader) -> void:
	if not reader.challenge_open() or reader.arriving():
		_contract = &""
		_swap = false
		super(reader)
		return
	_reader = reader
	if _open:
		return
	_contract = reader.challenge_id()
	_swap = reader.challenge_swap()
	_all = reader.challenge_choices()
	_page_start = 0
	_open = true
	_sent = false
	visible = true
	_end_outro()
	_boss = false
	_price_icon.visible = false
	_title.set_text(tr("CHALLENGE_" + String(_contract).to_upper()))
	_show_page()


func _show_page() -> void:
	_codes = _all
	if _all.size() > SLOTS:
		_codes = _all.slice(_page_start, _page_start + SLOTS - 1)
		_codes.append(-1)
	_count = _codes.size()
	for k in SLOTS:
		var s := _slots[k]
		s.visible = k < _count
		if not s.visible:
			continue
		var code := _codes[k]
		if code < 0:
			(
				s
				. show_card(
					{
						"id": &"const_prism",
						"title": tr("CHALLENGE_MORE"),
						"sentence": tr("CHALLENGE_MORE_HINT"),
						"color": AstralCardArt.ACCENT,
						"tier": TIER,
						"tier_text": "%d / %d" % [1 + _page_start / 2, (_all.size() + 1) / 2],
					}
				)
			)
		elif _contract == &"black_ribbon":
			s.show_card(PickPanel.card_face(self, _reader, code))
		else:
			s.show_card(_power_face(code))
	_dealt = false
	_answer = InputFrame.PICK_NONE
	_set_focus(0)
	_start_deal()


func _power_face(code: int) -> Dictionary:
	var info := _reader.challenge_power_info(code)
	var role := "CHALLENGE_KEEP"
	if _swap:
		role = "CHALLENGE_GIVE_UP"
	elif _contract == &"borrowed_power":
		role = "CHALLENGE_LOAN"
	return {
		"id": info.id,
		"title": tr(info.name_key),
		"sentence": tr(info.desc_key),
		"tier": TIER,
		"tier_text": tr(role),
		"color": AstralCardArt.ACCENT,
		"level_text": tr("UI_WAND_LEVEL") % int(info.level),
		"form_line": tr(info.gain_key) % int(info.amount),
		"form_color": AstralCardArt.ACCENT,
	}


func _set_focus(k: int) -> void:
	super(k)
	if _contract == &"" or k < 0 or k >= _count:
		return
	if _swap:
		var incoming := int(_reader.build()["swap_code"])
		_hint.label.text = tr("CHALLENGE_SWAP_HINT") % tr(_reader.card_info(incoming).name_key)
	elif _contract == &"borrowed_power":
		_hint.label.text = tr("CHALLENGE_LOAN_HINT")
	elif _contract == &"black_ribbon":
		_hint.label.text = tr("CHALLENGE_RIBBON_HINT")
	elif _codes[k] < 0:
		_hint.label.text = tr("CHALLENGE_MORE_HINT")
	else:
		var names := PackedStringArray()
		for item in _reader.challenge_draft(_codes[k]):
			names.append("%s ×%d" % [tr(item.name), int(item.level)])
		if names.size() > 4:
			names.insert(4, "\n")
		_hint.label.text = tr("CHALLENGE_HEIR_HINT") % "  ·  ".join(names)


func _input(event: InputEvent) -> void:
	if (
		_open
		and _swap
		and input_enabled
		and not _sent
		and get_viewport().gui_get_focus_owner() == null
	):
		if PanelInput.decode(event, 3, ECHO).kind == PanelInput.Kind.CANCEL:
			_sent = true
			picked.emit(InputFrame.PICK_SWAP_SKIP)
			get_viewport().set_input_as_handled()
			return
	super(event)


func _send(value: int) -> void:
	if _contract == &"":
		super(value)
		return
	if value <= 0 or value > _count:
		return
	if _codes[value - 1] < 0:
		_page_start += SLOTS - 1
		if _page_start >= _all.size():
			_page_start = 0
		_show_page()
		return
	_answer = value
	_sent = true
	picked.emit(InputFrame.PICK_SWAP_BASE + value - 1 if _swap else _page_start + value)
