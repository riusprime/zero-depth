# gdlint: disable=max-public-methods
class_name StoneCard
extends Control
## A pick card as a carved stone tablet (v0.8.0 MU, owner O14 "we're just throwing away the shard cards"; G2 pick
## "menu style B", docs/roadmap/v0.8.0/evidence/MENU_G2.md; replaces v0.5.5 A4's crystal frames). From the top:
## the card's icon in a round socket with a glowing inlay ring in its element's colour (InlaySocket), the level badge
## top right ("Lv 1", "Lv 2 → 3"), the title in capitals in its family's colour (CardFrames), a glowing inlay groove
## under it, the sentence, and at the foot a carved rarity gem (CardMark) over the rarity words in the rarity's colour.
## An epic or legendary card gets a gold rim inlay; the rarity also shows as the ember glow under the tablet. The
## focused card lifts, its glow grows and its lower bevel lights up (the others are a little dimmer), so the focus
## reads by shape and light, not by colour alone (colour-blind modes; mouse and controller alike).
## Text steps down in size until it fits (TextFit); a sentence too long for the room at the smallest size reflows
## the card (a smaller socket, the title higher), so a long Spanish line never runs into the rarity gem.
## It draws text it is given (already translated); it decides nothing about the game (EI-07).
## v0.8.0 N8 (owner O62, "give it order … the ability's name on top, its icon big in the middle, and below, what gets
## better, with the old value and the new one"): from the top now: the title, the groove, the big socket (its element
## or star glyph badge kept), the gain line (CardGain: the sim's forecast, old → new; it counts up from the old value
## while the card is focused), the sentence, the gem and the rarity's word. The whole tablet is painted in its
## rarity's colour (CardPaint: the stone tinted, a frame line and the glow in it); the face hangs from a pivot
## (CardFx) that the pick panel deals, flips, tilts and burns; a focused card sinks a little instead of lifting.
## An Astral card (`astral`, the pick's and
## the shop's, PickSlot) wears one of the owner's four carved slate frames (AstralCardArt: chosen by the card's id, the
## same every time; a 9-slice whose chamfered corners never stretch) in place of the stone tablet, the painted icon in
## an Astral medallion (AstralMedallion; icon_unknown for a card without one) in place of the inlay socket, the name in
## Cinzel and the sentence in Atkinson in Astral's colours. Focus swaps the frame for its focused twin (the icy rim)
## and lights the medallion (Astral's focus: a brighter contour, four stars round it). The stone tablet's box still
## holds the card's colours (panel_box) and the socket its place and ring colour, only hidden.

## The tablet's size at scale 1 (px at the 1920 x 1080 base); the pick draws it at PickSlot.PICK_SCALE.
const SIZE := Vector2(275, 450)
## Side margin, the title's top, the big socket's size, and the compact layout's (a long sentence).
const MARGIN := 20.0
const TITLE_TOP := 36.0
const SOCKET := 112.0
const SOCKET_COMPACT := 44.0
const TITLE_TOP_COMPACT := 30.0
## The gain line's type size.
const GAIN_SIZE := 18
## The ribbon's height and how far it runs past the card's sides (px at scale 1).
const RIBBON_H := 30.0
const RIBBON_OVERHANG := 10.0
## The foot: the rarity gem's size and centre (px above the bottom), the rarity words' band.
const GEM := 18.0
const GEM_Y := 58.0
const TIER_BOTTOM := 16.0
const TIER_SIZE := 14
## The rarity line never shrinks below this share of its size (it wraps to two lines instead).
const TIER_FLOOR := 0.85
const TITLE_SIZES := [22, 21, 20, 19, 18, 17, 16, 15, 14, 13]
const DESC_SIZES := [17, 16, 15, 14, 13, 12]
## The form line's type sizes.
const FORM_SIZES := [14, 13, 12, 11]
const TITLE_MAX_LINES := 2
const LEVEL_SIZE := 14
## An Astral card's level badge: its right edge this far in from the frame's body, its top, and the
## most of the body's width it may take (card px at scale 1).
const LEVEL_INSET := 6.0
const LEVEL_TOP := 14.0
const LEVEL_SHARE := 0.92
const LEVEL_FLOOR := 0.8
const TEXT := Color("#EDE3D6")
## The ember glow under the tablet by tier (PickSlot.TIERS: common, rare, epic, ability, legendary).
const UNDER := [0.18, 0.42, 0.55, 0.42, 0.8]
const IDLE_DIM := 0.84
const FADE_S := 0.15

## Card px → screen px (the pick draws cards larger than the shop and the Codex).
var scale_factor := 1.0
var socket := InlaySocket.new()
## G2 AS = B: the "Replaces <card>" / "Choose one to replace" ribbon (hidden without one, show_ribbon).
var ribbon := SlotRibbon.new()
var gem := CardMark.new(GEM)
var family := &"economy"
## The family's colour id (CardFrames.frame_of: a cursed offer's violet, an epic or legendary card's gold).
var colour_id := &"amber"
var tier := 0
var focused := false
## Sizes picked by the last layout (tests check the text fits), and whether it needed the compact layout.
var title_size := 0
var tier_fit_size := 0
var desc_size := 0
var compact := false
## The pivot the face hangs from (the deal, flip, tilt, light and burn).
var fx: CardFx
## An Astral card (the owner's frame and icon), its frame (NinePatchRect), which of the four it wears
## (AstralCardArt.variant_of) and its medallion (both null on a stone card, the Codex's).
var astral := false
var frame: NinePatchRect
var frame_variant := 1
var medallion: AstralMedallion
var _root := Control.new()
var _slab := Panel.new()
var _box := StoneBox.new()
var _title := Label.new()
var _desc := Label.new()
var _tier := Label.new()
## The card's level badge top right ("Lv 1", "Lv 2 → 3"); hidden for a card with none.
var _level := Label.new()
var _level_box := StyleBoxFlat.new()
## The role mark over the face (RoleMark): the corner gem and the rarity line with the role word in its colour.
var _role: RoleMark
## The gain line (old → new) and its numbers (WorldReader.card_forecast), the count-up's progress (1: done).
var _gain := Label.new()
var _gain_data := {}
## What a Pattern or Secondary Gun card does on the form held (FormCardText), under the sentence, in the
## form's colour; hidden for any other card.
var _form := Label.new()
var _form_box := Vector2.ZERO
## A trade-off's drawback, displayed alongside the benefit on the animated face.
var _curse := Label.new()
var _curse_box := Vector2.ZERO
var _curse_rule := ColorRect.new()
## The boxes the layout gave the title and the sentence (a Label grows past its box to hold its text, so
## the fit is checked against these).
var _title_box := Vector2.ZERO
var _desc_box := Vector2.ZERO
var _count := 1.0
var _id := &""
var _shown := 1.0
var _showing := false


func _init(p_scale: float = 1.0, p_astral: bool = false) -> void:
	name = "StoneCard"
	scale_factor = p_scale
	astral = p_astral
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE * scale_factor
	_root.name = "Face"
	add_child(_root)
	_slab.name = "Slab"
	_box.cut = 16.0 * p_scale
	_box.chip = 3.5 * p_scale
	_box.cracks = 3
	_slab.add_theme_stylebox_override("panel", _box)
	_root.add_child(_slab)
	_root.add_child(socket)
	_title.name = "Title"
	_title.uppercase = true
	_desc.name = "Desc"
	_tier.name = "Tier"
	for l: Label in [_title, _desc, _tier]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_constant_override("line_spacing", 0)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("outline_size", 3)
		_root.add_child(l)
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_desc.clip_text = true  # It keeps its box (a stale minimum height could push it into the gem)
	_tier.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tier.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_override("font", HudStyle.font(true))
	_tier.add_theme_font_override("font", HudStyle.font(true))
	_desc.add_theme_font_override("font", HudStyle.font(false))
	_desc.add_theme_color_override("font_color", TEXT)
	_level.name = "Level"
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_level.add_theme_font_override("font", HudStyle.font(true))
	_level.add_theme_constant_override("outline_size", 0)
	_level_box.bg_color = Color(0.03, 0.02, 0.015, 0.8)
	_level_box.border_width_bottom = 2
	_level_box.content_margin_left = 8
	_level_box.content_margin_right = 8
	_level_box.content_margin_top = 1
	_level_box.content_margin_bottom = 1
	_level.add_theme_stylebox_override("normal", _level_box)
	_level.visible = false
	_root.add_child(_level)
	_root.add_child(gem)
	_gain.name = "Gain"
	_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gain.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_gain.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_gain.add_theme_font_override("font", HudStyle.font(true))
	_gain.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_gain.add_theme_constant_override("outline_size", 4)
	_gain.visible = false
	_root.add_child(_gain)
	_form.name = "FormLine"
	_form.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_form.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_form.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_form.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_form.add_theme_constant_override("line_spacing", 0)
	_form.add_theme_font_override("font", HudStyle.font(true))
	_form.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_form.add_theme_constant_override("outline_size", 3)
	_form.visible = false
	_root.add_child(_form)
	_curse.name = "Curse"
	_curse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_curse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_curse.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_curse.add_theme_font_override("font", HudStyle.font(false))
	_curse.add_theme_color_override("font_color", CurseLook.COLOR.lerp(Color.WHITE, 0.48))
	_curse.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_curse.add_theme_constant_override("outline_size", 3)
	_curse.add_theme_constant_override("line_spacing", 0)
	_curse.visible = false
	_root.add_child(_curse)
	_curse_rule.name = "TradeDivider"
	_curse_rule.color = Color(CurseLook.COLOR.lerp(Color.WHITE, 0.22), 0.55)
	_curse_rule.visible = false
	_root.add_child(_curse_rule)
	_root.add_child(ribbon)
	_role = RoleMark.new(self)
	_root.add_child(_role)
	if astral:
		_build_astral()
	remove_child(_root)
	fx = CardFx.new(_root)  # The face hangs from the pivot (its shine is the face's last child)
	add_child(fx)
	if astral:  # Face down it wears the owner's carved back
		fx.back.set_astral(true)
	for c in find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout()


## The owner's frame under everything, the medallion in the socket's place, Astral's type.
func _build_astral() -> void:
	frame = NinePatchRect.new()
	medallion = AstralMedallion.new()
	frame.name = "Frame"
	frame.patch_margin_left = AstralCardArt.MARGIN_X
	frame.patch_margin_right = AstralCardArt.MARGIN_X
	frame.patch_margin_top = AstralCardArt.MARGIN_Y
	frame.patch_margin_bottom = AstralCardArt.MARGIN_Y
	frame.texture = AstralCardArt.frame(frame_variant, false)
	_root.add_child(frame)
	_root.move_child(frame, 0)
	_slab.visible = false
	socket.visible = false
	_root.add_child(medallion)
	_root.move_child(medallion, socket.get_index() + 1)
	_title.add_theme_font_override("font", AstralCardArt.serif(650, 2))
	_title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08, 0.7))
	_desc.add_theme_color_override("font_color", AstralCardArt.TEXT)
	_desc.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08, 0.6))
	_tier.add_theme_font_override("font", AstralCardArt.serif(600, 2))
	_level_box.bg_color = Color("#0D1120", 0.84)


## Shows a card: `id`, translated `title` and `sentence`, its `fam` (CardFrames.family), `tier` (PickSlot.TIERS
## index), the tier's colour and its translated line, the level badge's text ("" for none) and the element's colour
## (the icon and its inlay ring; default the family's).
func show_face(
	id: StringName,
	title: String,
	sentence: String,
	fam: StringName,
	p_tier: int,
	tier_color: Color,
	tier_text: String,
	level_text: String = "",
	element: Color = Color(0, 0, 0, 0)
) -> void:
	_id = id
	family = fam
	tier = p_tier
	colour_id = CardFrames.frame_of(fam)
	var c := CardFrames.tint(colour_id)
	if tier == CardFrames.LEGENDARY_TIER:  # A paler, brighter gold
		c = CardFrames.LEGENDARY_TINT
	var elem := element if element.a > 0.0 else c
	_title.text = title
	_title.add_theme_color_override("font_color", c.lerp(Color.WHITE, 0.35))
	_desc.text = sentence
	_tier.text = tier_text
	show_role("", Color(0, 0, 0, 0))  # a role is set after the face (show_role)
	_role.show_pair([])
	_tier.add_theme_color_override("font_color", tier_color.lightened(0.12))
	_level.text = level_text  # v0.7.5 SM
	_level.visible = level_text != ""
	_level.add_theme_color_override("font_color", EmberStone.EMBER.lightened(0.3))
	_level_box.border_color = Color(EmberStone.EMBER, 0.6)
	socket.show_item(id, elem.lerp(Color.WHITE, 0.15), elem if id != &"" else Color(1, 1, 1, 0.12))
	if tier == CardFrames.LEGENDARY_TIER and id != &"":  # The legendary tier's star burst
		socket.element = &"star"
	gem.color = tier_color
	gem.visible = id != &""
	fx.glare_seed = id  # Each card's glare its own
	if astral:  # v0.10.5 W3-O15
		frame_variant = AstralCardArt.variant_of(id)
		fx.back.variant = frame_variant
		medallion.show_card(id)
		_title.add_theme_color_override("font_color", AstralCardArt.TEXT)
		_tier.add_theme_color_override("font_color", AstralCardArt.rarity(tier))
		_level.add_theme_color_override("font_color", AstralCardArt.ACCENT)
		_level_box.border_color = Color(AstralCardArt.LINE, 0.8)
	_box.pattern = hash(id) % 997
	_box.inlay = c
	_box.rim = (
		EmberStone.GOLD if tier == 2 or tier == CardFrames.LEGENDARY_TIER else Color(0, 0, 0, 0)
	)
	_box.fill = CardPaint.face(tier_color)  # The whole card in its rarity's colour
	_box.edge = tier_color
	_box.glow_color = tier_color
	fx.paint(
		tier,
		tier_color,
		tier == CardFrames.LEGENDARY_TIER and id != &"",
		not HudStyle.reduced_motion
	)
	if not _showing:
		_showing = true
		_shown = 0.0
	_layout()
	_apply()


## The card's role: its gem on the top-left corner and its `word` (already in the rarity line) in `c`; "" or a colour
## with no alpha shows none.
func show_role(word: String, c: Color) -> void:
	_role.show_role(word, c)
	_tier.self_modulate.a = 0.0 if _role.visible else 1.0


## The element pair this card would make ([its own element card id, its partner's]) as its corner mark, or [] for the
## role's plain gem.
func show_pair(ids: Array) -> void:
	_role.show_pair(ids)


func set_focused(on: bool) -> void:
	if on and not focused and CardGain.shows(_gain_data):
		_count = 1.0 if HudStyle.reduced_motion else 0.0  # The numbers count up from the old value
	focused = on
	_apply()


## The gain line's numbers (WorldReader.card_forecast: kind, old, new; an empty one hides the line).
## G2 AS = B: the ribbon across the card ("" hides it): it sits above the rarity gem and the sentence
## keeps clear of it, so it never covers the name or the icon.
func show_ribbon(text: String) -> void:
	ribbon.text = text
	ribbon.visible = text != ""
	_layout()


## The form line under the sentence ("" hides it) in the form's colour.
func show_form_line(text: String, c: Color = Color.WHITE) -> void:
	_form.text = text
	_form.visible = text != ""
	_form.add_theme_color_override("font_color", c.lerp(Color.WHITE, 0.2))
	_layout()


## The form line as shown ("" for none).
func form_text() -> String:
	return _form.text if _form.visible else ""


func show_curse_line(text: String) -> void:
	_curse.text = text
	_curse.visible = not text.is_empty()
	_curse_rule.visible = _curse.visible
	_layout()


func curse_text() -> String:
	return _curse.text if _curse.visible else ""


func show_gain(gain: Dictionary) -> void:
	_gain_data = gain
	_count = 1.0
	_gain.visible = CardGain.shows(gain)
	_gain.text = CardGain.final_text(self, gain) if _gain.visible else ""
	_gain.add_theme_color_override(
		"font_color", AstralCardArt.ACCENT if astral else EmberStone.EMBER.lightened(0.35)
	)
	_layout()


## The gain line as shown now ("" for none), and the new number it shows (counting up while focused).
func gain_text() -> String:
	return _gain.text if _gain.visible else ""


func gain_value() -> int:
	return CardGain.value_at(_gain_data, _count)


func title_text() -> String:
	return _title.text


func desc_text() -> String:
	return _desc.text


func tier_text() -> String:
	return _tier.text


## The rarity line's font and colour (the role mark draws the line in two colours with them).
func tier_font() -> Font:
	return _tier.get_theme_font("font")


func tier_color() -> Color:
	return _tier.get_theme_color("font_color")


## The role word shown ("" for none) and its colour.
func role_word() -> String:
	return _role.word if _role.visible else ""


func role_color() -> Color:
	return _role.color if _role.visible else Color(0, 0, 0, 0)


## The level badge's text ("" when the card shows none).
func level_text() -> String:
	return _level.text if _level.visible else ""


## The level badge's rect in this card's pixels (tests: it stays on the card).
func level_rect() -> Rect2:
	return Rect2(_level.position, _level.size)


func icon_id() -> StringName:
	return _id


## The tablet's style box (tests: the card is carved stone, focus and rim).
func panel_box() -> StoneBox:
	return _box


## The ember glow's strength now (the rarity's glow, grown by the focus).
func glow_alpha() -> float:
	return _box.under * 0.55 + _box.focus * 0.9


## How far the focused card moves (px; 0 unfocused): v0.8.0 N8 it sinks a little (and shrinks), so focus still
## reads by shape, not by colour alone.
func lift() -> float:
	return CardFx.SINK_PX * fx.sink * fx.pivot.scale.y


## The sentence's box and the rarity gem's, in this card's pixels (tests: they never overlap).
func desc_rect() -> Rect2:
	return Rect2(_desc.position, _desc.size)


func gem_rect() -> Rect2:
	return Rect2(gem.position, gem.size)


## The text area in this card's pixels (inside the margins).
func content_rect() -> Rect2:
	var s := scale_factor
	return Rect2(Vector2(MARGIN, 0) * s, Vector2(SIZE.x - MARGIN * 2.0, SIZE.y) * s)


## True when the title and the sentence fit their boxes at the sizes picked (tests).
func text_fits() -> bool:
	return (
		_fits(_title, _title_box)
		and _fits(_desc, _desc_box)
		and (not _form.visible or _fits(_form, _form_box))
		and (not _curse.visible or _trade_fits())
	)


func _trade_fits() -> bool:
	var bottom := ribbon.position.y if ribbon.visible else gem.position.y
	var benefit := _form if _form.visible else _desc
	return (
		_fits(_curse, _curse_box)
		and benefit.position.y + benefit.size.y + 4.0 * scale_factor <= _curse.position.y
		and _curse.position.y + _curse.size.y <= bottom
	)


func _fits(l: Label, box: Vector2) -> bool:
	var f := l.get_theme_font("font")
	var t := l.text.to_upper() if l.uppercase else l.text
	return TextFit.text_height(f, t, box.x, l.get_theme_font_size("font_size")) <= box.y + 0.5


func _process(delta: float) -> void:
	if _count < 1.0:  # The count-up
		_count = minf(1.0, _count + delta / CardGain.COUNT_S)
		_gain.text = CardGain.text(self, _gain_data, gain_value())
	if _shown >= 1.0:
		return
	_shown = move_toward(_shown, 1.0, minf(delta, 1.0 / 30.0) / FADE_S)
	modulate.a = _shown


func _apply() -> void:
	modulate.a = _shown
	_box.under = UNDER[clampi(tier, 0, UNDER.size() - 1)]
	_box.focus = 1.0 if focused else 0.0
	_box.dim = 1.0 if focused else IDLE_DIM
	socket.glow = 1.0 if focused else 0.0
	fx.set_hover(fx.tilt, 1.0 if focused else 0.0)  # The focused card sinks a little
	_root.modulate = Color.WHITE if focused else Color(0.9, 0.9, 0.9)
	if astral:  # The focused twin of the card's frame, and the medallion lit
		frame.texture = AstralCardArt.frame(frame_variant, focused)
		fx.back.focused = focused
		medallion.focused = focused
		_root.modulate = Color.WHITE if focused else Color(0.86, 0.86, 0.9)


## The frame shown now (tests: the variant per id, the focused twin).
func frame_texture() -> Texture2D:
	return frame.texture if astral else null


## Places the slab, the title, the socket, the gain line, the sentence and the foot for scale_factor and fits the
## text sizes; a sentence that does not fit at the smallest size takes the compact layout (a smaller socket).
## The width (px, this card's scale) between the carved frame's 9-slice margins: the text stays inside.
func inner_width() -> float:
	var k := SIZE.x / AstralCardArt.BODY_W
	return (SIZE.x - 2.0 * (AstralCardArt.MARGIN_X - AstralCardArt.PAD.x) * k) * scale_factor


## The title's box, in this card's pixels (tests).
func title_box() -> Vector2:
	return _title_box


## The rarity line's box, in this card's pixels (tests).
func tier_rect() -> Rect2:
	return Rect2(_tier.position, _tier.size)


## The rarity line's widest line at the size picked (tests).
func tier_line_width() -> float:
	var f: Font = _tier.get_theme_font("font")
	if _tier.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return f.get_string_size(_tier.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tier_fit_size).x
	var flags := (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	return (
		f
		. get_multiline_string_size(
			_tier.text, HORIZONTAL_ALIGNMENT_LEFT, _tier.size.x, tier_fit_size, -1, flags
		)
		. x
	)


func _layout() -> void:
	compact = false
	_place(SOCKET, TITLE_TOP)
	if not text_fits():
		compact = true
		_place(SOCKET_COMPACT, TITLE_TOP_COMPACT)
		if _curse.visible and not text_fits():
			# The smallest translated cards can have a form, a swap ribbon
			# and a multi-line trade. Move the icon beside the title.
			_place(SOCKET_COMPACT, TITLE_TOP_COMPACT, true)
	_role.queue_redraw()


func _place(socket_px: float, title_top: float, side_icon := false) -> void:
	var s := scale_factor
	var full := SIZE * s
	_slab.position = Vector2.ZERO
	_slab.size = full
	fx.lay_out(full)
	var w := (SIZE.x - MARGIN * 2.0) * s
	var x := MARGIN * s
	if astral:  # The title keeps inside the carved frame's inner width
		w = inner_width()
		x = (full.x - w) * 0.5
	var bold := HudStyle.font(true)
	var serif: Font = _title.get_theme_font("font") if astral else bold
	if astral:  # The owner's frame, its corners scaled with the card (k), its glow round it
		var k := full.x / AstralCardArt.BODY_W
		frame.scale = Vector2(k, k)
		frame.position = -AstralCardArt.PAD * k
		frame.size = full / k + AstralCardArt.PAD * 2.0
		medallion.k = s
	# The foot: the gem over the rarity words.
	var g := GEM * s
	gem.custom_minimum_size = Vector2(g, g)
	gem.size = Vector2(g, g)
	gem.position = Vector2((full.x - g) * 0.5, full.y - GEM_Y * s - g * 0.5)
	var tier_font: Font = _tier.get_theme_font("font")
	var tier_base := roundi(TIER_SIZE * s)
	var tier_size := tier_base
	var tier_floor := maxi(8, ceili(tier_base * TIER_FLOOR))
	var tier_w := inner_width() if astral else w
	var tier_x := (full.x - tier_w) * 0.5
	# The rarity line steps down to a floor, then wraps to two centred lines, inside the frame
	while (
		tier_size > tier_floor
		and (
			tier_font.get_string_size(_tier.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tier_size).x
			> tier_w
		)
	):
		tier_size -= 1
	var tier_lines := 1
	if tier_font.get_string_size(_tier.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tier_size).x > tier_w:
		tier_lines = 2
	_tier.clip_text = false
	_tier.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART if tier_lines > 1 else TextServer.AUTOWRAP_OFF
	)
	_tier.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_tier.add_theme_font_size_override("font_size", tier_size)
	var tier_h := tier_font.get_height(tier_size) * tier_lines
	_tier.position = Vector2(
		tier_x, full.y - (TIER_BOTTOM + (10.0 if astral else 0.0)) * s - tier_h
	)
	_tier.size = Vector2(tier_w, tier_h)
	tier_fit_size = tier_size
	# a two-line rarity block takes the room under the gem: the gem rides up over it (the sentence ends above the gem)
	gem.position.y = minf(gem.position.y, _tier.position.y - 2.0 * s - g)
	# The title on top: one line if it fits at a readable size, else two.
	var y := title_top * s
	var side := socket_px * s
	var inset := side + 6.0 * s if side_icon else 0.0
	var tw := w - inset
	var t := _title.text.to_upper()
	var sizes := _scaled(TITLE_SIZES)
	var one: Array = sizes.slice(0, 5)
	title_size = TextFit.fit_size(serif, t, tw, serif.get_height(one[0]) + 1.0, one, 1)
	if TextFit.text_height(serif, t, tw, title_size) > serif.get_height(title_size) + 1.0:
		title_size = TextFit.fit_size(
			serif, t, tw, serif.get_height(sizes[0]) * 2.0 + 1.0, sizes, TITLE_MAX_LINES
		)
	title_size = mini(title_size, TextFit.word_fit_size(serif, t, tw, title_size))
	var th := maxf(TextFit.text_height(serif, t, tw, title_size), serif.get_height(title_size))
	if side_icon:
		th = maxf(th, side)
		socket.position = Vector2(x, y + (th - side) * 0.5)
	_title.add_theme_font_size_override("font_size", title_size)
	_title.position = Vector2(x + inset, y)
	_title.size = Vector2(tw, th)
	_title_box = Vector2(tw, th)
	y += th + 6.0 * s
	_box.inlay_y = full.y - y
	y += 8.0 * s
	if not side_icon:
		socket.position = Vector2((full.x - side) * 0.5, y)
		y += side + 8.0 * s
	socket.size = Vector2(side, side)
	if astral:
		medallion.position = socket.position
		medallion.size = socket.size
		medallion.fit()
	# What gets better (old → new), when the card has a number.
	if _gain.visible:
		var gs := maxi(11, roundi(GAIN_SIZE * s))
		while gs > 11 and bold.get_string_size(_gain.text, HORIZONTAL_ALIGNMENT_LEFT, -1, gs).x > w:
			gs -= 1
		_gain.add_theme_font_size_override("font_size", gs)
		var gh := bold.get_height(gs)
		_gain.position = Vector2(x, y)
		_gain.size = Vector2(w, gh)
		y += gh + 6.0 * s
	# The sentence: between the gain line and the gem, never into it.
	var bottom := gem.position.y - 10.0 * s
	if ribbon.visible:  # The ribbon's band over the gem; the sentence ends above it
		var rh := RIBBON_H * s
		ribbon.scale_factor = s
		ribbon.size = Vector2(full.x + 2.0 * RIBBON_OVERHANG * s, rh)
		ribbon.position = Vector2(-RIBBON_OVERHANG * s, bottom - rh)
		bottom -= rh + 8.0 * s
	if _curse.visible:
		_place_trade(x, y, w, bottom)
	else:
		_place_sentence(x, y, w, bottom)
	# The level badge top right, above the title.
	_level.add_theme_font_size_override("font_size", maxi(10, roundi(LEVEL_SIZE * s)))
	_level.reset_size()
	var ls := _level.get_combined_minimum_size()
	if astral:  # Inside the frame's body (a long overlevel badge stepped down, as the rarity line)
		_place_astral_level(full, s)
		return
	_level.size = ls
	_level.position = Vector2(full.x - ls.x - 16.0 * s, 9.0 * s)


## Budget both blocks together. The Label wraps to device pixels. Leave a
## guard pixel for fractional card scales and fit the form line in its bold face.
func _place_trade(x: float, y: float, w: float, bottom: float) -> void:
	var width := floorf(w)
	var measure := width - 1.0
	var gap := ceilf(12.0 * scale_factor)
	var form_gap := ceilf(6.0 * scale_factor) if _form.visible else 0.0
	var body_font := _desc.get_theme_font("font")
	var cost_font := _curse.get_theme_font("font")
	var form_font := _form.get_theme_font("font")
	var form_size := 0
	var benefit_h := 0.0
	var cost_h := 0.0
	var form_h := 0.0
	for px: int in _scaled(DESC_SIZES):
		desc_size = px
		form_size = mini(px, maxi(10, roundi(FORM_SIZES[0] * scale_factor)))
		benefit_h = ceilf(TextFit.text_height(body_font, _desc.text, measure, px)) + 2.0
		cost_h = ceilf(TextFit.text_height(cost_font, _curse.text, measure, px)) + 2.0
		if _form.visible:
			form_h = ceilf(TextFit.text_height(form_font, _form.text, measure, form_size)) + 2.0
		if y + benefit_h + form_gap + form_h + gap + cost_h <= bottom:
			break
	var cost_y := floorf(bottom - cost_h)
	var free := cost_y - gap - form_gap - form_h - y
	_desc_box = Vector2(width, maxf(0.0, minf(benefit_h, free)))
	_desc.add_theme_font_size_override("font_size", desc_size)
	_desc.position = Vector2(x, y)
	_desc.size = _desc_box
	if _form.visible:
		_form_box = Vector2(width, form_h)
		_form.add_theme_font_size_override("font_size", form_size)
		_form.position = Vector2(x, y + _desc_box.y + form_gap)
		_form.size = _form_box
	_curse_box = Vector2(width, cost_h)
	_curse.add_theme_font_size_override("font_size", desc_size)
	_curse.position = Vector2(x, cost_y)
	_curse.size = _curse_box
	_curse_rule.position = Vector2(x + width * 0.2, cost_y - gap * 0.5)
	_curse_rule.size = Vector2(width * 0.6, maxf(1.0, scale_factor))


func _place_sentence(x: float, y: float, w: float, bottom: float) -> void:
	var s := scale_factor
	var regular := _desc.get_theme_font("font")
	var dsizes := _scaled(DESC_SIZES)
	if _form.visible:
		var form_font := _form.get_theme_font("font")
		var fsizes := _scaled(FORM_SIZES)
		var fs := TextFit.fit_size(
			form_font, _form.text, w, form_font.get_height(fsizes[0]) * 3.0, fsizes, 3
		)
		var fh := TextFit.text_height(form_font, _form.text, w, fs)
		_form.add_theme_font_size_override("font_size", fs)
		_form.size = Vector2(w, fh)
		_form_box = Vector2(w, fh)
		bottom -= fh + 8.0 * s
	var desc_h := maxf(bottom - y, 0.0)
	desc_size = TextFit.fit_size(regular, _desc.text, w, desc_h, dsizes)
	_desc.add_theme_font_size_override("font_size", desc_size)
	_desc.position = Vector2(x, y)
	_desc.size = Vector2(w, desc_h)
	_desc_box = Vector2(w, desc_h)
	if _form.visible:
		var used := minf(desc_h, TextFit.text_height(regular, _desc.text, w, desc_size))
		_form.position = Vector2(x, y + used + 8.0 * s)


## Lead: the loop-2 overlevel badge "Lv 3 → 4 + overlevel" overhung the card's top-right corner: an
## Astral card's level badge sits inside the frame's body, its right edge clear of the carved corner; a badge wider than
## LEVEL_SHARE of the body steps its size down to LEVEL_FLOOR of its size, then wraps to two right-aligned lines (as
## the rarity line). Measured with the font itself: the Label's own minimum size lags while the card is out of the tree.
func _place_astral_level(full: Vector2, s: float) -> void:
	var iw := inner_width()
	var right := (full.x + iw) * 0.5 - LEVEL_INSET * s
	var room := iw * LEVEL_SHARE
	var f := _level.get_theme_font("font")
	var pad := _level_box.content_margin_left + _level_box.content_margin_right
	var base := maxi(10, roundi(LEVEL_SIZE * s))
	var floor_px := maxi(10, ceili(base * LEVEL_FLOOR))
	var fs := base
	var tw := f.get_string_size(_level.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + pad
	while tw > room and fs > floor_px:
		fs -= 1
		tw = f.get_string_size(_level.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + pad
	_level.add_theme_font_size_override("font_size", fs)
	var lines := 1
	_level.autowrap_mode = TextServer.AUTOWRAP_OFF
	if tw > room:
		_level.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tw = room
		lines = 2
	else:
		_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var h := (
		f.get_height(fs) * lines + _level_box.content_margin_top + _level_box.content_margin_bottom
	)
	_level.custom_minimum_size = Vector2(tw, 0)
	_level.size = Vector2(tw, h)
	_level.position = Vector2(right - tw, LEVEL_TOP * s)


func _scaled(sizes: Array) -> Array:
	var out := []
	for v: int in sizes:
		out.append(maxi(10, roundi(v * scale_factor)))
	return out
