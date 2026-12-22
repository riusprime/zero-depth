extends Control
## Only the free pick and Crown shop pause combat here. Relics stay on the
## physical altars. Selections are requests for the arena owner to apply.

signal requested(index: int)
signal revealed(tier: int)

const TrialRewards := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const RewardText := preload("res://src/app/the_trials/rewards/trial_reward_text.gd")
const ShopRow := preload("res://src/app/the_trials/rewards/trial_shop_row.gd")
const SPELL_OFFER := TrialRewards.SPELL_OFFER
const EMBLEMS := [&"fireball", &"frost_nova", &"sky_strike", &"venom_orb", &"hemorrhage"]
const STAGE := Vector2(1620, 1000)
const SKIP := -1
const DIRECTIONS := {
	&"move_left": Vector2i.LEFT,
	&"move_right": Vector2i.RIGHT,
	&"move_up": Vector2i.UP,
	&"move_down": Vector2i.DOWN,
}

var school := -1
var _schools := HBoxContainer.new()
var _tabs: Array[Button] = []
var _preview := Label.new()
var _deal := CardDeal.new()
var _reveal_index := -1
var _dim := 0.62
var _world: World
var _run: TrialRewards
var _focus := 0
var _sent := false
var _held_axes := {}
var _stage := CenterContainer.new()
var _title := AstralChrome.Heading.new(36)
var _balance := Label.new()
var _description := Label.new()
var _slots: Array[PickSlot] = []
var _captions: Array[Label] = []
var _hand := HBoxContainer.new()
var _counter := VBoxContainer.new()
var _rows: Array[ShopRow] = []
var _skip := Button.new()
var _detail := Label.new()
var _hint := AstralChrome.Hint.new(140, 19)


func _init() -> void:
	name = "TrialRewardScreen"
	hide()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	AstralUi.apply(self)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size = STAGE
	add_child(_stage)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 10)
	_stage.add_child(stack)
	_line(stack, _balance, 21, AstralCardArt.ACCENT)
	stack.add_child(_title)
	stack.add_child(AstralChrome.Rule.new(460.0))
	_line(stack, _description, 24, AstralCardArt.TEXT)
	_cards(stack)
	_shop(stack)
	_hand.hide()
	_counter.hide()
	_skip.hide()
	_skip.name = "LeaveShop"
	_skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_skip.focus_mode = Control.FOCUS_NONE
	AstralUi.plate_button(_skip, 370.0, 18)
	_skip.gui_input.connect(_point.bind(SKIP))
	_skip.pressed.connect(_take.bind(SKIP))
	stack.add_child(_skip)
	_line(stack, _preview, 20, AstralCardArt.TEXT)
	_preview.custom_minimum_size = Vector2(0, 54)
	_preview.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line(stack, _detail, 20, AstralCardArt.METAL)
	_detail.custom_minimum_size.y = 26
	_hint.label.add_theme_color_override("font_color", AstralCardArt.METAL)
	stack.add_child(_hint)
	resized.connect(_fit)
	_stage.resized.connect(_fit)


func _line(parent: Control, label: Label, px: int, color: Color) -> void:
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AstralUi.body(label, px, color)
	parent.add_child(label)


func _cards(parent: Control) -> void:
	_hand.name = "Cards"
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand.add_theme_constant_override("separation", 32)
	parent.add_child(_hand)
	for i in 4:
		var slot := PickSlot.new(i)
		slot.clicked.connect(_take)
		slot.gui_input.connect(_point.bind(i))
		slot.set_key_visible(false)
		slot.add_theme_constant_override("separation", 28)
		_slots.append(slot)
		_hand.add_child(slot)
		var bar := HBoxContainer.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.alignment = BoxContainer.ALIGNMENT_CENTER
		bar.add_theme_constant_override("separation", 14)
		bar.custom_minimum_size.y = 48
		slot.add_child(bar)
		var caption := Label.new()
		_line(bar, caption, 21, AstralCardArt.METAL)
		_captions.append(caption)
		if i == SPELL_OFFER:
			_build_tabs(bar)


func _build_tabs(parent: Control) -> void:
	_schools.name = "Schools"
	_schools.mouse_filter = Control.MOUSE_FILTER_STOP
	_schools.add_theme_constant_override("separation", 4)
	parent.add_child(_schools)
	for i in TrialRewards.SCHOOLS.size():
		var tab := Button.new()
		tab.name = String(TrialRewards.SCHOOLS[i]).capitalize()
		tab.focus_mode = Control.FOCUS_NONE
		tab.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tab.icon = RewardText.icon(EMBLEMS[i])
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.custom_minimum_size = Vector2(48, 48)
		tab.add_theme_constant_override("icon_max_width", 42)
		tab.pressed.connect(_school.bind(i))
		_schools.add_child(tab)
		_tabs.append(tab)


func _shop(parent: Control) -> void:
	_counter.name = "Shop"
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter.add_theme_constant_override("separation", 18)
	parent.add_child(_counter)
	for i in TrialRewards.PRICES.size():
		var row := ShopRow.new(i)
		row.clicked.connect(_take)
		row.gui_input.connect(_point.bind(i))
		_counter.add_child(row)
		_rows.append(row)


func _fit() -> void:
	var ratio := size / _stage.size
	_stage.scale = Vector2.ONE * minf(1.0, minf(ratio.x, ratio.y))
	_stage.position = ((size - _stage.size * _stage.scale) * 0.5).round()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(AstralChrome.INK, _dim))
	if not _hand.visible:
		return
	var local := get_global_transform().affine_inverse()
	for i in _deal.count:
		var fx := _slots[i].card.fx
		if fx.rays > 0.001:
			var xf := local * fx.get_global_transform()
			fx.draw_rays(self, xf.origin, xf.get_scale().y)


func present(run: TrialRewards, recovered := 0, world: World = null) -> void:
	_world = world
	school = -1
	_run = run
	if not run.pending() or run.phase not in [&"draft", &"shop"]:
		hide()
		return
	_sent = false
	_focus = 0
	_hand.visible = run.phase == &"draft"
	_counter.visible = not _hand.visible
	_skip.visible = _counter.visible
	_skip.text = tr("TR_PICK_SAVE")
	_held_axes.clear()
	for pad in Input.get_connected_joypads():
		for axis in JOY_AXIS_MAX:
			if absf(Input.get_joy_axis(pad, axis as JoyAxis)) > 0.35:
				_held_axes[axis] = true
	_detail.visible = _hand.visible
	_preview.visible = _hand.visible
	if _hand.visible:
		_draft(recovered)
		_start_deal()
	else:
		_dim = 0.78
		_title.set_text(tr("TR_PICK_SHOP"))
		_balance.text = tr("TR_PICK_BALANCE") % [run.wave, run.crowns, run.luck]
		_hint.label.text = tr("TR_PICK_SHOP_HINT")
		for i in _rows.size():
			_rows[i].present(run, run.offers[i])
	_select(SKIP if _skip.visible else 0)
	_stage.size = STAGE
	show()
	_fit()
	queue_redraw()


func _draft(recovered: int) -> void:
	var w := _run.wave
	var champion := w % TrialRewards.CYCLE == 0
	_title.set_text(tr("TR_PICK_CHAMPION" if champion else "TR_PICK_DRAFT"))
	if _run.curse_lifted:
		_title.set_text(tr("TR_ARENA_CURSE_PAID"))
	_balance.text = tr("TR_PICK_BANK") % [w, TrialRewards.PAYOUT, _run.crowns, _run.luck]
	if recovered > 0:
		_balance.text += "    ·    " + tr("TR_RECOVERY") % recovered
	_description.text = tr("TR_PICK_EXTRA" if _run.offers.size() == 4 else "TR_PICK_FREE")
	if champion:
		_description.text += " " + tr("TR_PICK_CONTINUE") % (w + 1)
	var wait := posmod(-w, TrialRewards.SHOP_INTERVAL)
	var next := tr("TR_PICK_SHOP_NEXT") if wait == 0 else tr("TR_PICK_SHOP_WAVE") % (w + wait)
	var slots := tr("TR_PICK_SLOTS") % [_run.spells.size(), TrialRewards.SPELL_CAP]
	if _run.spells.size() == TrialRewards.SPELL_CAP - 1:
		slots += "     ·     " + tr("TR_PICK_FINAL_SLOT")
	_detail.custom_minimum_size.y = 26
	_detail.text = "%s     ·     %s" % [slots, next]
	_schools.visible = _run.school_offers.size() == _tabs.size()
	_hint.label.text = tr("TR_PICK_SCHOOL_HINT" if _schools.visible else "TR_PICK_HINT")
	for i in _slots.size():
		var slot := _slots[i]
		slot.visible = i < _run.offers.size()
		if slot.visible:
			_render(i)
	if _schools.visible:
		_style_tabs()


func _card(index: int) -> TrialRewards.Offer:
	if index == SPELL_OFFER and school >= 0:
		return _run.school_offers[school]
	return _run.offers[index]


func _render(index: int) -> void:
	var offer := _card(index)
	var slot := _slots[index]
	var face := RewardText.face(_run, offer, _world)
	if offer.id in TrialRewards.MUTATIONS:
		var mastery := String(face.level_text)
		face["form_line"] = tr("TR_PICK_MUT_TIP") if mastery.is_empty() else mastery
		face["form_color"] = ShopRow.VIOLET
		face["level_text"] = ""
	if offer.id in TrialRewards.PROJECTILES and not _run.extra_shots.is_empty():
		var shots := tr("TR_PICK_EXTRA_SHOTS") % _run.extra_shots.size()
		face["form_line"] = shots
		face["form_color"] = AstralCardArt.ACCENT
	slot.show_card(face)
	if offer.id in TrialRewards.SPELLS or offer.id in TrialRewards.MUTATIONS:
		slot.card.medallion.icon.texture = RewardText.icon(offer.id)
	if offer.id in TrialRewards.MUTATIONS:
		slot.card.frame_variant = AstralCardArt.CONSTELLATION
		slot.card.fx.back.variant = slot.card.frame_variant
	_captions[index].text = str(index + 1)


func _school(tab: int) -> void:
	if _sent or not _hand.visible or not _schools.visible:
		return
	_skip_deal()
	school = posmod(tab, _tabs.size())
	_render(SPELL_OFFER)
	_style_tabs()
	_select(SPELL_OFFER)


func _style_tabs() -> void:
	var selected := _run.default_school if school < 0 else school
	for i in _tabs.size():
		var tab := _tabs[i]
		var id := _run.school_offers[i].id
		tab.tooltip_text = "%s   ·   %s" % [RewardText.school_name(id), RewardText.title(id)]
		tab.modulate = Color.WHITE if selected == i else AstralCardArt.METAL
		for state: String in ["normal", "hover", "pressed"]:
			var lit := 0.0 if state == "normal" else 1.0
			var box := AstralUi.TabBox.new(selected == i, lit)
			box.content_margin_left = 2
			box.content_margin_right = 2
			box.content_margin_top = 2
			box.content_margin_bottom = 6
			tab.add_theme_stylebox_override(state, box)


func _start_deal() -> void:
	var tiers := []
	_reveal_index = -1
	for i in _run.offers.size():
		var tier := _slots[i].tier
		tiers.append(tier)
		# Spell frames use tier 3. Only rank the four attribute rarities.
		if tier != 3 and (_reveal_index < 0 or tier > _slots[_reveal_index].tier):
			_reveal_index = i
	_deal.start(tiers, HudStyle.reduced_motion)
	_apply_deal()


func _skip_deal() -> void:
	if _hand.visible and not _deal.done():
		_deal.skip()
		_apply_deal()


func _apply_deal() -> void:
	_dim = 0.62 + 0.25 * _deal.dark()
	for i in _deal.count:
		var slot := _slots[i]
		var fx := slot.card.fx
		var arrive := _deal.arrive(i)
		var fan := _deal.fan(i)
		var drop := fan.y * slot.card.scale_factor
		var offset := drop + CardDeal.FROM_BELOW * (1.0 - arrive)
		var turn := fan.x * arrive + 0.3 * (1.0 - arrive) * signf(fan.x + 0.01)
		fx.set_pose(Vector2(0, offset), turn, _deal.width(i), _deal.punch(i))
		fx.set_side(_deal.face_up(i), _deal.back_glow(i))
		fx.set_light(_deal.flash(i), _deal.rays(i))
		_captions[i].get_parent().modulate.a = 1.0 if _deal.face_up(i) else 0.0
	_preview.modulate.a = 1.0 if _deal.face_up(_focus) else 0.0
	if _reveal_index >= 0 and _deal.face_up(_reveal_index):
		var tier := _slots[_reveal_index].tier
		_reveal_index = -1
		revealed.emit(tier)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _hand.visible or _sent:
		return
	if _deal.time < _deal.length() + 2.0:
		_deal.advance(minf(delta, 0.1))
		_apply_deal()
	elif not HudStyle.reduced_motion:
		queue_redraw()
	for i in _deal.count:
		var slot := _slots[i]
		var tilt := Vector2.ZERO
		if slot.focused and _deal.done() and not HudStyle.reduced_motion:
			var r := slot.card.get_global_rect()
			var point := get_global_mouse_position()
			tilt = PickPanel.FOCUS_TILT
			if r.has_point(point) and r.size.x > 0.0:
				tilt = (point - r.get_center()) / (r.size * 0.5)
		slot.card.fx.set_hover(tilt, 1.0 if slot.focused else 0.0)


func _point(event: InputEvent, index: int) -> void:
	# A stationary cursor over a newly opened shop must not move focus off Save.
	if event is InputEventMouseMotion and event.relative.length_squared() > 0.0 and index != _focus:
		_select(index)


func _select(index: int) -> void:
	if not _run or not _run.can_choose(index):
		return
	_focus = index
	if _hand.visible:
		var caption := RewardText.detail(_run, _card(index), _world)
		var font := HudStyle.font(false)
		var px := 20
		for line in caption.split("\n"):
			px = mini(px, TextFit.fit_width(font, line, 1430, range(20, 15, -1)))
		_preview.add_theme_font_size_override("font_size", px)
		_preview.text = caption
		_preview.modulate.a = 1.0 if _deal.face_up(index) else 0.0
		for i in _run.offers.size():
			_slots[i].set_focused(i == index)
			var color := AstralCardArt.LINE_HI if i == index else AstralCardArt.DIM
			_captions[i].add_theme_color_override("font_color", color)
		return
	for i in _rows.size():
		_rows[i].set_focused(i == index)
	var active := index == SKIP
	_shop_detail(index)
	var next := _run.wave + TrialRewards.SHOP_INTERVAL
	var bank := _run.crowns if active else _run.crowns - _run.offers[index].price
	var future := bank + TrialRewards.PAYOUT * TrialRewards.SHOP_INTERVAL
	_description.text = (
		tr("TR_PICK_PREVIEW") % [future, next]
		if active
		else tr("TR_PICK_SPEND") % [bank, future, next]
	)
	_skip.add_theme_stylebox_override("normal", AstralUi.PlateBox.new(1.0 if active else 0.0))
	_skip.add_theme_color_override(
		"font_color", AstralCardArt.TEXT if active else AstralCardArt.DIM
	)


func _shop_detail(index: int) -> void:
	# Leave the row in place while the cursor moves. A single Crown purchase
	# should be as easy to inspect as the free pick.
	var offer := _run.offers[0]
	var caption := RewardText.detail(_run, offer, _world)
	_detail.visible = not caption.is_empty()
	_detail.custom_minimum_size.y = 54 if "\n" in caption else 26
	_detail.text = caption if index == 0 else ""


func _take(index: int) -> void:
	if _sent or not _run.can_choose(index):
		return
	_skip_deal()
	_sent = true
	if index != SPELL_OFFER:
		school = -1
	requested.emit(index)


func _step(direction: int) -> void:
	var low := SKIP if _skip.visible else 0
	var i := _focus
	for _k in _run.offers.size() + 1:
		i = wrapi(i + direction, low, _run.offers.size())
		if _run.can_choose(i):
			_select(i)
			return


func _move(step: Vector2i) -> void:
	if _hand.visible and _schools.visible and step.y != 0:
		_school((_run.default_school if school < 0 else school) + step.y)
	else:
		_step(step.x + step.y)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _sent or not _run:
		return
	if event is InputEventJoypadMotion:
		_stick(event)
		return
	if event is InputEventKey and event.physical_keycode == KEY_NONE:
		event = event.duplicate()
		event.physical_keycode = event.keycode
	var action := PanelInput.decode(event, _run.offers.size(), PanelInput.Echo.ARROWS)
	var side_click: bool = (
		event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT
	)
	if side_click or action.kind in [PanelInput.Kind.KEY, PanelInput.Kind.BUTTON]:
		_bound_action(event, action)
	if action.kind in [PanelInput.Kind.NONE, PanelInput.Kind.KEY, PanelInput.Kind.BUTTON]:
		return
	if action.kind == PanelInput.Kind.CANCEL and not _skip.visible:
		return
	get_viewport().set_input_as_handled()
	_skip_deal()
	match action.kind:
		PanelInput.Kind.STEP:
			_move(action.step)
		PanelInput.Kind.DIGIT:
			_select(action.digit)
		PanelInput.Kind.CONFIRM:
			_take(_focus)
		PanelInput.Kind.CANCEL:
			_take(SKIP)


func _bound_action(event: InputEvent, action: PanelInput) -> void:
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact"):
		action.kind = PanelInput.Kind.CONFIRM
		return
	for move: StringName in DIRECTIONS:
		if InputMap.has_action(move) and event.is_action_pressed(move):
			action.kind = PanelInput.Kind.STEP
			action.step = DIRECTIONS[move]
			return


func _stick(event: InputEventJoypadMotion) -> void:
	if absf(event.axis_value) < 0.35:
		_held_axes.erase(event.axis)
	if event.axis in _held_axes or absf(event.axis_value) < InputRebind.AXIS_PRESS:
		return
	var step := Vector2i.ZERO
	var confirm := _axis_bound(event, &"interact")
	for move: StringName in DIRECTIONS:
		if _axis_bound(event, move):
			step = DIRECTIONS[move]
			break
	if step == Vector2i.ZERO and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var positive := Vector2i.RIGHT if event.axis == JOY_AXIS_LEFT_X else Vector2i.DOWN
		step = positive if event.axis_value > 0 else -positive
	if not confirm and step == Vector2i.ZERO:
		return
	_held_axes[event.axis] = true
	get_viewport().set_input_as_handled()
	_skip_deal()
	if confirm:
		_take(_focus)
	else:
		_move(step)


func _axis_bound(event: InputEventJoypadMotion, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action, false, true)
