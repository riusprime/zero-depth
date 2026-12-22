extends ColorRect
## A quiet place to inspect the actual build, including what each mutation
## does, without a second panel between phases. The same view ends a run.

signal resume_requested
signal retry_requested
signal leave_requested

const TrialWorld := preload("trial_world.gd")
const TrialHud := preload("trial_hud.gd")
const Words := preload("rewards/trial_reward_text.gd")
const Ledger := preload("rewards/trial_rewards.gd")
const Altars := preload("arena/relic_altars.gd")
const TEXT := Color("#ebf3ff")
const DIM := Color("#b1c2dc")
const GOLD := Color("#ffda94")
const AQUA := Color("#a3ebe6")

var _book: Ledger
var _items: Array[StringName] = []
var _index := 0
var _heading: Label
var _description: Label
var _art: TextureRect
var _counter: Label


func _init() -> void:
	name = "TrialMenu"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.012, 0.016, 0.052, 0.90)
	AstralUi.apply(self)
	hide()


func present(w: TrialWorld, standalone: bool, pad: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_book = w.ledger
	_items.clear()
	_index = 0
	var stage := CenterContainer.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	var stack := _column(stage, 9 if _book.spells.size() >= 4 else 13)
	var end := w.player_dead()
	_line(
		stack,
		tr("TR_TITLE") + "    ·    " + tr("TR_PHASE") % maxi(1, w.phase_number),
		19,
		GOLD,
		true
	)
	_line(stack, tr("TR_DEFEAT" if end else "TR_PAUSE"), 42, TEXT, true)
	var results := [_book.wave, _book.wave / Ledger.CYCLE, w.kills, w.court.frenzies]
	_line(stack, tr("TR_SUMMARY") % results, 23, TEXT)
	_rule(stack)
	if not _book.relics.is_empty():
		var body := _row(stack, 62)
		_powers(_column(body, 8), w)
		_numbers(_column(body, 8), w)
		_rule(stack)
		_inspect(stack)
	else:
		_line(stack, tr("TR_NO_RELIC"), 25, TEXT)
		_line(stack, tr("TR_ARENA_GOAL"), 22, DIM)
	var bank := tr("TR_CROWNS") % _book.crowns
	var luck := tr("TR_LUCK") % _book.luck
	_line(stack, "%s    ·    %s    ·    %s" % [bank, luck, tr("TR_SEED") % w.seed_value], 19, DIM)
	if not end:
		var starter := &"" if _book.relics.is_empty() else _book.relics[0]
		_line(stack, Words.actions(pad, starter), 20, TEXT)
	var buttons := _column(stack, 9)
	if not end:
		_action(buttons, "TR_RESUME", resume_requested.emit)
	_action(buttons, "TR_RETRY", retry_requested.emit)
	_action(buttons, "TR_CLOSE" if standalone else "TR_RETURN", leave_requested.emit)
	show()
	buttons.get_child(0).grab_focus()


func _powers(box: Control, w: TrialWorld) -> void:
	box.custom_minimum_size.x = 584
	_line(box, tr("TR_SLOT_COUNT") % [_book.spells.size(), Ledger.SPELL_CAP], 20, AQUA, true)
	var spells := _column(box, 8)
	spells.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for id in _book.spells:
		var row := _row(spells, 14)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		_icon(row, id, 50)
		var spell := _column(row, 0)
		var name_label := _line(spell, TrialHud.spell_label(w, id), 23, TEXT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_link(name_label, id)
		var powers := _row(spell, 14)
		powers.alignment = BoxContainer.ALIGNMENT_BEGIN
		for mut in _book.mutations:
			if Ledger.MUTATIONS[mut] == id:
				_link(_line(powers, Words.title(mut), 19, TrialHud.HUES[id]), mut)
	_line(box, tr("TR_RELICS"), 20, AQUA, true)
	var relics := GridContainer.new()
	relics.columns = 2
	relics.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	relics.add_theme_constant_override("h_separation", 24)
	relics.add_theme_constant_override("v_separation", 6)
	box.add_child(relics)
	for id in _book.relics:
		var row := _row(relics, 8)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		_icon(row, id, 32)
		_link(_line(row, Words.title(id), 20, Altars.tint(id)), id)


func _numbers(box: Control, w: TrialWorld) -> void:
	box.custom_minimum_size.x = 603
	_line(box, tr("TR_STATS"), 20, AQUA, true)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	var glass := 1.35 if &"glass_star" in _book.relics else 1.0
	var magic := _book.spell_multiplier() * w.trial_spells.thread_multiplier(w.tick)
	_stat(grid, Words.title(&"max_hp"), "%d / %d" % [w.actors.hp[0], w.actors.max_hp[0]])
	_stat(grid, Words.title(&"armour"), "%d%%" % ((1000 - Stats.armour_permille(w)) / 10))
	_stat(
		grid,
		Words.title(&"damage"),
		"+%d%%" % roundi(100 * (glass * _book.weapon_multiplier() - 1))
	)
	_stat(grid, Words.title(&"spell_damage"), "+%d%%" % roundi(100 * (glass * magic - 1)))
	_stat(
		grid,
		Words.title(&"attack_speed"),
		"+%d%%" % ((Stats.value(w, Stats.Stat.ATTACK_SPEED) - 1000) / 10)
	)
	_stat(grid, tr("TR_SHORT_ATTACK"), "%+d%%" % roundi((AttackRate.weapon_rate(w) - 1000) * 0.1))
	_stat(grid, Words.title(&"crit_chance"), "%d%%" % (Stats.crit_chance(w) / 10))
	_stat(grid, Words.title(&"crit_damage"), "%d%%" % (Stats.crit_mult(w) / 10))
	_stat(grid, Words.title(&"area"), "+%d%%" % ((Stats.value(w, Stats.Stat.AREA) - 1000) / 10))
	_stat(grid, Words.title(&"regen"), "+%d / s" % _book.stat(&"regen"))
	_stat(grid, Words.title(&"move_speed"), "+%d%%" % roundi(100 * (_book.speed_multiplier() - 1)))
	_stat(
		grid,
		Words.title(&"dash_cooldown"),
		"−%d%%" % roundi(100 * (1 - _book.dash_cooldown_multiplier()))
	)
	_stat(
		grid,
		Words.title(&"spell_cooldown"),
		"−%d%%" % roundi(100 * (1 - _book.spell_cooldown_multiplier()))
	)
	_stat(grid, Words.title(&"luck"), str(_book.luck))
	_stat(grid, Words.title(&"extra_projectile"), "+%d" % _book.extra_shots.size())
	var tally := [w.phase_kills, w.phase_damage, w.phase_dps()]
	_line(box, tr("TR_PHASE_STATS") % tally, 19, GOLD)


func _stat(grid: Control, key: String, value: String) -> void:
	_line(grid, key, 19, DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var label := _line(grid, "0%" if value in ["−0%", "+0%"] else value, 20, TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size.x = 94


func _link(label: Label, id: StringName) -> void:
	var index := _items.size()
	_items.append(id)
	label.mouse_filter = MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	label.mouse_entered.connect(_select.bind(index))


func _inspect(stack: Control) -> void:
	var nav := _row(stack, 20)
	_art = _icon(nav, _items[0], 74)
	var text := _column(nav, 3)
	_heading = _line(text, "", 21, GOLD, true)
	_description = _line(text, "", 20, TEXT)
	_description.custom_minimum_size = Vector2(850, 60)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var help := _column(nav, 6)
	_line(help, tr("TR_REVIEW"), 18, DIM)
	_counter = _line(help, "", 19, AQUA)
	_select(mini(1, _items.size() - 1))


func _select(index: int) -> void:
	if _items.is_empty() or not is_instance_valid(_heading):
		return
	_index = posmod(index, _items.size())
	var id := _items[_index]
	_heading.text = Words.title(id)
	_description.text = Words.inspect(_book, id)
	_art.texture = Words.icon(id)
	_counter.text = tr("TR_POWER_COUNT") % [_index + 1, _items.size()]


func _input(event: InputEvent) -> void:
	if not visible or _items.is_empty():
		return
	var back := event.is_action_pressed(&"ui_left")
	if not back and not event.is_action_pressed(&"ui_right"):
		return
	_select(_index - 1 if back else _index + 1)
	get_viewport().set_input_as_handled()


func _rule(box: Control) -> void:
	var rule := AstralChrome.Rule.new(580)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(rule)


func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row


func _column(parent: Control, gap: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _icon(parent: Control, id: StringName, px: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = Words.icon(id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * px
	parent.add_child(rect)
	return rect


func _line(parent: Control, caption: String, px: int, hue: Color, header := false) -> Label:
	var label := Label.new()
	label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	if header:
		AstralUi.title(label, px, hue)
	else:
		AstralUi.body(label, px, hue)
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _action(parent: Control, key: String, callback: Callable) -> void:
	var button := Button.new()
	button.name = key
	button.text = tr(key)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	AstralUi.plate_button(button, 380, 19)
	button.pressed.connect(callback)
	parent.add_child(button)
