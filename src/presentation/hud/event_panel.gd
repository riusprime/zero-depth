class_name EventPanel
extends ModalPanel
## An event room's panel (v0.5.0 EV, PLAN R3): while the sim waits on an open pedestal, the event's name and line,
## then one card per choice and a last "Leave it" card, in the pick cards' look (CardStyle.current, FACET). Each
## choice card names its cost (red), its reward (the rolled card's own face for a card reward) and, when it carries
## one, its curse (marked in CurseLook.COLOR) before you take it (BLUEPRINT §H). A choice the sim would refuse is
## dimmed with the reason and can't be sent. It shows what the sim offers and sends the player's choice as input
## (`picked` -> InputLatch.note_pick -> InputFrame.pick: 1..n, or PICK_CANCEL for Leave); it decides nothing.
## Keyboard: 1/2/3 or arrows move the focus, Enter takes it, Esc leaves. Pad: d-pad / stick, A takes, B leaves.
## Each choice is a wide stone plaque (PlaqueBox; crystal until v0.8.0 MU), stacked: the title and the cost
## on the left, the reward and the curse on the right. Its colour is the reward's family (a card's own, the card frames'
## table; Plaques.USE_FAMILY for shards, a chest, overclock, a cleanse and Leave); a choice that carries a curse wears
## the curse colour. The text steps down in size until it fits the plaque's dark panel (en and es).
## The panel in the Astral style: Astral's cool
## ink over the game, the event's name as an Astral heading (a sigil, Cinzel capitals) over a rule, its line and the
## hint in Atkinson's greys, each choice an Astral plaque (PlaqueBox draws Astral now) with its heads in small caps,
## the cost in Astral's muted rose, the reward in its accent (no red or mint); the curse keeps the curse colour.

## Key repeats (PanelInput.Echo): a held key's repeats are not the panel's.
const ECHO := PanelInput.Echo.IGNORE
const Trade := preload("event_trade.gd")
const Beacon := preload("beacon_offer.gd")
const OfferButton := preload("offer_button.gd")
## The plaque's size (px at the 1920 x 1080 base) and its two text columns.
const CARD_W := 1060.0
const CARD_H := 180.0
const LEFT_W := 335.0
const COL_GAP := 14
const LINE_GAP := 2
## Each line's starting size (px); a choice that doesn't fit steps every line down together, to MIN_SIZE.
const SIZES := {
	"Key": 15,
	"Title": 20,
	"CostHead": 14,
	"Cost": 19,
	"Block": 14,
	"RewardHead": 14,
	"RewardTitle": 19,
	"Reward": 18,
	"CursedHead": 13,
	"Curse": 14,
}
const BOLD := ["Title", "RewardTitle", "CursedHead"]
const MIN_SIZE := 10
## Astral's muted rose and accent (were a red and a mint).
const COST := AstralCardArt.POOR
const GAIN := AstralCardArt.ACCENT

var _dim := ColorRect.new()
var _title := HudStyle.label(AstralUi.PANEL_TITLE_SIZE, true)
var _desc := HudStyle.label(16)
var _hint := HudStyle.label(15)
var _row := VBoxContainer.new()
var _trade: Trade
var _beacon: Beacon
var _head := HBoxContainer.new()
var _rule := AstralChrome.Rule.new(360.0)
var _sigil := AstralUi.Sigil.new(11.0)
var _cards: Array[PanelContainer] = []
var _boxes: Array[PlaqueBox] = []
## Per card: how many steps its lines went down to fit (tests).
var _steps := PackedInt32Array()
## Per card: the value sent (1..n or PICK_CANCEL) and whether the sim would take it.
var _values := PackedInt32Array()
var _ok: Array[bool] = []
var _pedestal := -1


func _init() -> void:
	name = "EventPanel"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_dim(_dim, 0.5)
	_dim.color = Color(AstralChrome.INK, 0.62)  # Astral's cool ink
	var col := _centred_column(VBoxContainer.new(), 12)
	style_labels([_title, _desc, _hint])
	AstralUi.title(_title, AstralUi.PANEL_TITLE_SIZE)  # v0.10.5 W3-O19
	AstralUi.body(_desc, 17, AstralCardArt.DIM)
	AstralUi.body(_hint, AstralUi.HINT_SIZE, AstralUi.HINT)
	_head.alignment = BoxContainer.ALIGNMENT_CENTER
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.add_theme_constant_override("separation", 14)
	_head.add_child(_sigil)
	_head.add_child(_title)
	col.add_child(_head)
	col.add_child(_rule)
	col.add_child(_desc)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 10)
	col.add_child(_row)
	col.add_child(_hint)
	visible = false


## Opens, refreshes or closes from the sim's state.
func sync(reader: WorldReader) -> void:
	if _closed(reader.event_open()):
		return
	var k := reader.event_open_index()
	if _open and k == _pedestal:
		return
	_open = true
	_sent = false
	_pedestal = k
	visible = true
	var charge := reader.event_choice_cost(k, 0) == WorldReader.EVENT_COST_DEFEND
	var core := reader.event_choice_cost(k, 0) == WorldReader.EVENT_COST_HP
	var pact := (
		reader.event_choice_curse(k, 0) >= 0 or (k == reader.event_curse_altar() and not core)
	)
	var beacon := charge and reader.event_choice_reward(k, 0) == WorldReader.EVENT_REWARD_POWER
	_head.visible = not beacon
	_sigil.visible = not pact
	_rule.visible = not (pact or beacon)
	_hint.visible = not beacon
	_title.text = tr("UI_PACT_TITLE") if pact else tr(reader.event_name_key(k))
	_desc.text = tr(reader.event_desc_key(k))
	_desc.visible = not (pact or core or beacon)
	_dim.color = (
		Color("#0d041b", 0.77) if pact else Color(AstralChrome.INK, 0.26 if beacon else 0.68)
	)
	_title.add_theme_color_override("font_color", Color("#ffe4ac") if pact else AstralCardArt.TEXT)
	_hint.text = tr("UI_EVENT_HINT")
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_trade = null
	_beacon = null
	_cards.clear()
	_boxes.clear()
	_steps = PackedInt32Array()
	_values = PackedInt32Array()
	_ok.clear()
	if reader.event_choice_count(k) == 1 and (pact or charge or core):
		var lines := choice_lines(self, reader, k, 0)
		_hint.text = tr("UI_TRADE_HINT")
		if beacon:
			_beacon = Beacon.new(lines, reader.event_choice_cost_value(k, 0))
			_row.add_child(_beacon)
		else:
			if pact:
				lines.title = tr("UI_PACT_SEAL")
			elif core:
				lines.title = tr("UI_CORE_DRAW")
			_trade = Trade.new(lines, pact)
			_row.add_child(_trade)
		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_CENTER
		actions.add_theme_constant_override("separation", 34)
		actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(actions)
		_action(actions, lines, 1, reader.event_choice_block(k, 0) == WorldReader.EVENT_BLOCK_OK)
		_action(actions, leave_lines(self), InputFrame.PICK_CANCEL, true)
		_set_focus(0 if _ok[0] else 1)
		return
	for c in reader.event_choice_count(k):
		var ok := reader.event_choice_block(k, c) == WorldReader.EVENT_BLOCK_OK
		_add_card(choice_lines(self, reader, k, c), c + 1, ok)
	_add_card(leave_lines(self), InputFrame.PICK_CANCEL, true)
	_set_focus(0)


## What choice c's card says (translated through `ci`): title, cost, reward title and line, its colour, the curse
## line ("" none) and the refusal ("" when it can be taken).
static func choice_lines(ci: Object, reader: WorldReader, k: int, c: int) -> Dictionary:
	var v := reader.event_choice_cost_value(k, c)
	var cost := ""
	match reader.event_choice_cost(k, c):
		WorldReader.EVENT_COST_HP:
			var hp := reader.player_hp()
			var after := maxi(1, hp - reader.player_max_hp() * v / 100)
			cost = ci.tr("UI_PACT_HEALTH") % [hp, after, v]
		WorldReader.EVENT_COST_MAX_HP:
			cost = ci.tr("UI_EVENT_COST_MAX_HP") % v
		WorldReader.EVENT_COST_SHARDS:
			cost = ci.tr("UI_EVENT_COST_SHARDS") % v
		WorldReader.EVENT_COST_OVERHEAT:
			cost = ci.tr("UI_EVENT_COST_OVERHEAT")
		WorldReader.EVENT_COST_FIGHT:
			cost = ci.tr("UI_EVENT_COST_FIGHT") % v
		WorldReader.EVENT_COST_DEFEND:
			cost = ci.tr("UI_EVENT_COST_DEFEND") % v
		_:
			cost = ci.tr("UI_EVENT_COST_NONE")
	var out := {
		"title": ci.tr(reader.event_choice_label(k, c)),
		"cost_icon":
		(
			&"timeweaver"
			if reader.event_choice_cost(k, c) == WorldReader.EVENT_COST_DEFEND
			else &"glass_heart"
		),
		"reward_icon": &"shot_damage",
		"cost": cost,
		"cost_head":
		(
			ci.tr("UI_PACT_CHARGE")
			if reader.event_choice_cost(k, c) == WorldReader.EVENT_COST_DEFEND
			else ci.tr("UI_PACT_COST")
		),
		"reward_title": "",
		"power_name": "",
		"reward": "",
		"color": GAIN,
		"curse": "",
		"block": "",
		"plaque": Plaques.of_use(&"event_shards"),
	}
	var code := reader.event_choice_card(k, c)
	var rv := reader.event_choice_reward_value(k, c)
	match reader.event_choice_reward(k, c):
		WorldReader.EVENT_REWARD_OVERCLOCK:
			out["reward"] = ci.tr("UI_EVENT_REWARD_OVERCLOCK") % rv
			out["plaque"] = Plaques.of_use(&"event_overclock")
		WorldReader.EVENT_REWARD_SHARDS:
			out["reward"] = ci.tr("UI_EVENT_REWARD_SHARDS") % rv
		WorldReader.EVENT_REWARD_CHEST:
			out["reward"] = ci.tr("UI_EVENT_REWARD_CHEST")
			out["plaque"] = Plaques.of_use(&"event_chest")
		WorldReader.EVENT_REWARD_CLEANSE:
			var held := reader.curses_owned()
			var name := (
				ci.tr(reader.curse_name_key(held[held.size() - 1])) if not held.is_empty() else "—"
			)
			out["reward"] = ci.tr("UI_EVENT_REWARD_CLEANSE") % name
			out["plaque"] = Plaques.of_use(&"event_cleanse")
		_:
			if code >= 0:
				var face := PickPanel.card_face(ci, reader, code)
				out["reward_icon"] = face["id"]
				out["power_name"] = face["title"]
				out["reward_title"] = "%s · %s" % [face["title"], face["tier_text"]]
				out["reward"] = face["sentence"]
				out["color"] = AstralCardArt.rarity(int(face["tier"]))  # Astral's rarity
				out["plaque"] = Plaques.of_card(face["id"], int(face["type"]), int(face["tier"]))
	var curse := reader.event_choice_curse(k, c)
	if curse >= 0:
		var icon := reader.curse_id(curse)
		if icon == &"wound_spiral":
			icon = &"gun_spiral"
		out["cost_icon"] = icon if AstralCardArt.has_icon(icon) else &"blood_price"
		out["cost"] = CurseLook.sentence(ci, reader, curse)
		out["cost_head"] = ci.tr("UI_CURSED")
		out["curse"] = ci.tr(reader.curse_name_key(curse))
		if reader.event_choice_reward(k, c) == WorldReader.EVENT_REWARD_PACT:
			out["reward"] = CurseLook.up_sentence(ci, reader, curse)
			out["title"] = ci.tr("EVENT_UNSTABLE_CORE_DRAW")
		elif reader.curse_is_trade_off(curse):
			out["reward"] += " · " + CurseLook.up_sentence(ci, reader, curse)
		out["plaque"] = Plaques.of_family(&"curse")
	match reader.event_choice_block(k, c):
		WorldReader.EVENT_BLOCK_SHARDS:
			out["block"] = ci.tr("UI_EVENT_BLOCK_SHARDS")
		WorldReader.EVENT_BLOCK_NOTHING:
			out["block"] = ci.tr("UI_EVENT_BLOCK_NOTHING")
		WorldReader.EVENT_BLOCK_BUSY:
			out["block"] = ci.tr("UI_EVENT_BLOCK_BUSY")
	return out


static func leave_lines(ci: Object) -> Dictionary:
	return {
		"title": ci.tr("UI_EVENT_LEAVE"),
		"cost": "",
		"reward_title": "",
		"reward": "",
		"color": AstralCardArt.DIM,
		"curse": "",
		"block": "",
		"plaque": Plaques.of_use(&"event_leave"),
	}


## The event's name at the panel's top (the one place it shows; tests read it).
func title_text() -> String:
	return _beacon.copy_for("Cost") if _beacon != null else _title.text


func card_count() -> int:
	return _cards.size()


## Card k's texts, by line name (title, cost, reward, curse, block), for tests and the shot script.
func card_text(k: int, line_name: String) -> String:
	if _beacon != null and k == 0 and line_name != "Title":
		return _beacon.copy_for(line_name)
	if _trade != null and k == 0 and line_name != "Title":
		return _trade.copy_for(StringName(line_name))
	var l := _cards[k].find_child(line_name, true, false) as Label
	return l.text if l != null and l.visible else ""


func card_box(k: int) -> PlaqueBox:
	return _boxes[k]


## How many size steps card k's lines went down to fit (0: the starting sizes).
func card_steps(k: int) -> int:
	return _steps[k]


## True when card k's two columns fit the plaque's dark panel at the sizes picked (tests).
func card_fits(k: int) -> bool:
	if _beacon != null:
		return _beacon.get_combined_minimum_size().x <= Beacon.WIDTH
	if _trade != null:
		return (
			_trade.get_combined_minimum_size().x <= Trade.WIDTH
			and _trade.get_combined_minimum_size().y <= 400
		)
	var h := Plaques.content_size(CARD_H, CARD_W).y
	var cols := _columns(_cards[k])
	return (
		_column_height(cols[0], LEFT_W) <= h + 0.5
		and _column_height(cols[1], _right_w()) <= h + 0.5
	)


func card_enabled(k: int) -> bool:
	return _ok[k]


func _action(row: HBoxContainer, lines: Dictionary, value: int, ok: bool) -> void:
	var k := _cards.size()
	var card := PanelContainer.new()
	card.name = "EventCard%d" % (k + 1)
	var pact := _trade != null and _trade.pact
	var beacon := _beacon != null
	var span := (Beacon.WIDTH if beacon else Trade.WIDTH) - 34
	var h := 54.0 if beacon else 64.0
	card.custom_minimum_size = Vector2(span * 0.5, h)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var box: PlaqueBox
	if pact:
		box = OfferButton.new(k == 0, h)
	else:
		box = Plaques.box(lines.plaque, h)
	card.add_theme_stylebox_override("panel", box)
	var title := _text("Title", lines.title, AstralCardArt.TEXT if k == 0 else AstralCardArt.METAL)
	if beacon:
		title.add_theme_font_override("font", AstralUi.serif(600, 18))
		title.add_theme_font_size_override("font_size", 18)
	if pact:
		title.add_theme_color_override("font_color", Trade.GOLD if k == 0 else Trade.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(title)
	if not ok:
		card.modulate = Color(1, 1, 1, 0.5)
	card.gui_input.connect(_on_card_input.bind(k))
	card.mouse_entered.connect(_set_focus.bind(k))
	row.add_child(card)
	_cards.append(card)
	_boxes.append(box)
	_values.append(value)
	_ok.append(ok)
	_steps.append(0)


func _add_card(lines: Dictionary, value: int, ok: bool) -> void:
	var k := _cards.size()
	var card := PanelContainer.new()
	card.name = "EventCard%d" % (k + 1)
	var leave := value == InputFrame.PICK_CANCEL
	var height := 72.0 if leave else CARD_H
	card.custom_minimum_size = Vector2(CARD_W, height)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var box := Plaques.box(lines["plaque"], height)
	card.add_theme_stylebox_override("panel", box)
	var cols := HBoxContainer.new()
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_theme_constant_override("separation", COL_GAP)
	card.add_child(cols)
	var left := _column("Left", LEFT_W)
	var right := _column("Right", _right_w())
	cols.add_child(left)
	cols.add_child(right)
	var head := HBoxContainer.new()
	head.name = "Head"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	left.add_child(head)
	head.add_child(_text("Key", str(k + 1), AstralCardArt.DIM))
	var title := _text("Title", lines["title"], AstralCardArt.TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if not String(lines["cost"]).is_empty():
		left.add_child(_text("CostHead", lines["cost_head"], AstralCardArt.DIM))
		left.add_child(_text("Cost", lines["cost"], COST))
	if not String(lines["curse"]).is_empty():
		left.add_child(_text("Curse", lines["curse"], CurseLook.COLOR.lerp(Color.WHITE, 0.4)))
	if not ok:
		left.add_child(_text("Block", lines["block"], AstralCardArt.DIM))
		card.modulate = Color(1, 1, 1, 0.55)
	if value != InputFrame.PICK_CANCEL:
		right.add_child(_text("RewardHead", tr("UI_PACT_GAIN"), AstralCardArt.DIM))
	if not String(lines["reward_title"]).is_empty():
		right.add_child(_text("RewardTitle", lines["reward_title"], lines["color"]))
	right.add_child(_text("Reward", lines["reward"], Color(lines["color"], 0.9)))
	_steps.append(_fit(card))
	card.gui_input.connect(_on_card_input.bind(k))
	card.mouse_entered.connect(_set_focus.bind(k))
	_row.add_child(card)
	_cards.append(card)
	_boxes.append(box)
	_values.append(value)
	_ok.append(ok)


func _column(col_name: String, width: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = col_name
	col.custom_minimum_size = Vector2(width, 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", LINE_GAP)
	return col


static func _right_w() -> float:
	return Plaques.content_size(CARD_H, CARD_W).x - LEFT_W - COL_GAP


func _text(line_name: String, text: String, c: Color) -> Label:
	var l := HudStyle.label(SIZES[line_name], BOLD.has(line_name))
	if line_name in ["CostHead", "RewardHead", "Title"]:  # Heads and the title in Cinzel
		l.uppercase = line_name != "Title"
		l.add_theme_font_override("font", AstralUi.serif(600, SIZES[line_name]))
	l.add_theme_color_override("font_outline_color", Color(AstralChrome.INK, 0.6))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.name = line_name
	l.text = text
	# The key and the "Cursed" mark sit in a row with no width of their own: they never wrap (N17's shots
	# showed "Cursed" one letter a line)
	var one_line := line_name == "Key" or line_name == "CursedHead"
	l.autowrap_mode = TextServer.AUTOWRAP_OFF if one_line else TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("line_spacing", 0)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Steps every line of `card` down together until both columns fit the plaque's dark panel; returns the steps.
func _fit(card: PanelContainer) -> int:
	var h := Plaques.content_size(CARD_H, CARD_W).y
	var cols := _columns(card)
	var step := 0
	while true:
		for l: Label in card.find_children("*", "Label", true, false):
			l.add_theme_font_size_override(
				"font_size", maxi(MIN_SIZE, SIZES[String(l.name)] - step)
			)
		var fit := _column_height(cols[0], LEFT_W) <= h and _column_height(cols[1], _right_w()) <= h
		if fit or step >= 8:
			break
		step += 1
	for col: VBoxContainer in cols:
		var w := col.custom_minimum_size.x
		for l: Label in col.get_children().filter(func(n: Node) -> bool: return n is Label):
			l.custom_minimum_size = Vector2(w, 0)
	var title := card.find_child("Title", true, false) as Label
	var key := card.find_child("Key", true, false) as Label
	title.custom_minimum_size = Vector2(LEFT_W - _width(key) - 8.0, 0)
	return step


func _columns(card: PanelContainer) -> Array:
	return [card.find_child("Left", true, false), card.find_child("Right", true, false)]


## A column's height (px) with its lines wrapped to `w`.
func _column_height(col: VBoxContainer, w: float) -> float:
	var h := 0.0
	var n := 0
	for c in col.get_children():
		var line_h := 0.0
		if c is Label:
			line_h = _label_height(c, w)
		else:  # the head (key + title) or the curse row (mark + head)
			var used := 0.0
			for d in c.get_children():
				if d is Label and String(d.name) != "Title":
					used += _width(d) + 8.0
			for d in c.get_children():
				if d is Label:
					var dw: float = w - used if String(d.name) == "Title" else _width(d)
					line_h = maxf(line_h, _label_height(d, dw))
				elif d is Control:
					line_h = maxf(line_h, (d as Control).custom_minimum_size.y)
		h += line_h
		n += 1
	return h + LINE_GAP * maxi(0, n - 1)


func _label_height(l: Label, w: float) -> float:
	var f := l.get_theme_font("font")
	var s := l.get_theme_font_size("font_size")
	return maxf(f.get_height(s), TextFit.text_height(f, l.text, w, s))


func _width(l: Label) -> float:
	var f := l.get_theme_font("font")
	return (
		f
		. get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size"))
		. x
	)


func _input(event: InputEvent) -> void:
	if not _open or not input_enabled or _sent:
		return
	var d := PanelInput.decode(event, 3, ECHO)
	match d.kind:
		PanelInput.Kind.DIGIT:
			_set_focus(d.digit)
		PanelInput.Kind.CONFIRM:
			_take(_focus)
		PanelInput.Kind.CANCEL:
			_send(InputFrame.PICK_CANCEL)
		PanelInput.Kind.STEP:
			_set_focus(clampi(_focus + d.line(), 0, maxi(0, _cards.size() - 1)))
		_:
			return
	get_viewport().set_input_as_handled()


func _on_card_input(event: InputEvent, k: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _open and input_enabled and not _sent:
			_set_focus(k)
			_take(k)


func _set_focus(k: int) -> void:
	if k < 0 or k >= _cards.size():
		return
	_focus = k
	for j in _cards.size():
		_boxes[j].set_focused(j == k)


## Sends card k's value, unless the sim would refuse it (the card already says why).
func _take(k: int) -> void:
	if k >= 0 and k < _cards.size() and _ok[k]:
		_send(_values[k])
