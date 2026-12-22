extends Control
## A shop entry is a horizontal offer. A mutation links two paintings so its
## target is visible even before reading the spell's name. Only the ledger buys.

signal clicked(index: int)

const Ledger := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const Words := preload("res://src/app/the_trials/rewards/trial_reward_text.gd")
const SIZE := Vector2(1490, 170)
const GOLD := Color("#f6d69d")
const VIOLET := Color("#d2afff")
const MOON := Color("#9fcfff")
const PALE := Color("#d0d7f0")
const LOCKED := Color("#ffadba")
const MEDALLION := Vector2(152, 85)

var index: int
var focused := false
var _icon: Texture2D
var _spell: Texture2D
var _accent := PALE
var _available := true
var _legendary := false
var _kind := Label.new()
var _title := Label.new()
var _level := Label.new()
var _description := Label.new()
var _price := Label.new()
var _short := Label.new()


func _init(number: int) -> void:
	index = number
	name = "Stock%d" % (number + 1)
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP
	for label: Label in [_kind, _title, _level, _description, _price, _short]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_constant_override("line_spacing", 0)
		add_child(label)
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.clip_text = true
	_title.uppercase = true
	_kind.uppercase = true


func present(run: Ledger, offer: Ledger.Offer) -> void:
	var face := Words.face(run, offer)
	_icon = Words.icon(offer.id)
	_spell = null
	_legendary = offer.tier == 4
	_available = run.can_choose(index)
	_accent = GOLD if _legendary else (MOON if offer.tier == 1 else PALE)
	var category := String(face.tier_text)
	if offer.id in Ledger.MUTATIONS:
		_spell = Words.icon(Ledger.MUTATIONS[offer.id])
		_accent = VIOLET
	elif offer.id in run.spells:
		category = "%s · %s" % [tr("RARITY_RARE"), category]
	var tag := String(face.level_text)
	var top := 22.0 if not tag.is_empty() else 40.0
	_line(_kind, category, Rect2(256, top, 392, 30), _accent, 19, true)
	_line(_title, face.title, Rect2(256, top + 32, 392, 44), AstralCardArt.TEXT, 31, true)
	_line(_level, tag, Rect2(256, top + 81, 392, 34), _accent, 21)
	_line(_description, face.sentence, Rect2(688, 16, 510, 138), AstralCardArt.TEXT, 24)
	var cost := tr("TR_PICK_PRICE") % offer.price
	var color := GOLD if _available else LOCKED
	_line(_price, cost, Rect2(1225, 65 if _available else 48, 220, 40), color, 26)
	_line(_short, face.replaces_text, Rect2(1220, 92, 230, 29), color, 19)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _available else CURSOR_ARROW
	queue_redraw()


func _line(
	label: Label, caption: String, box: Rect2, color: Color, px: int, serif := false
) -> void:
	var font := AstralCardArt.serif(620, 1) if serif else HudStyle.font(false)
	var text := caption.to_upper() if label.uppercase else caption
	var sizes := range(px, 15, -1)
	var chosen := TextFit.fit_width(font, text, box.size.x, sizes)
	if label == _description:
		chosen = TextFit.fit_size(font, text, box.size.x, box.size.y, sizes)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", chosen)
	label.add_theme_color_override("font_color", color)
	label.position = box.position
	label.size = box.size
	label.text = caption


func set_focused(on: bool) -> void:
	focused = on
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _available:
			clicked.emit(index)


func _draw() -> void:
	if not _icon:
		return
	var plate := AstralChrome.lozenge(AstralChrome.px(Rect2(Vector2.ZERO, SIZE)), 28)
	var base := Color("#090e23", 0.96)
	var veil := base.lerp(_accent, 0.13 if focused else 0.055)
	draw_polygon(plate, PackedColorArray([veil, veil, base, base, base, veil]))
	AstralChrome.poly(self, plate, Color(_accent, 1.0 if focused else 0.40), 2 if focused else 1)
	if focused:
		AstralChrome.poly(self, AstralChrome.contour(plate, 5), Color(_accent, 0.30), 1.5)
		AstralChrome.star4(self, Vector2(-14, 85), 12, _accent)
		AstralChrome.star4(self, Vector2(SIZE.x + 14, 85), 12, _accent)
	var key := Vector2(58, 85)
	AstralChrome.dia(self, key, 22, Color(_accent, 0.65), _accent if focused else base)
	var font := HudStyle.font(true)
	var y := 85 + (font.get_ascent(21) - font.get_descent(21)) * 0.5
	draw_string(
		font,
		Vector2(38, y),
		str(index + 1),
		HORIZONTAL_ALIGNMENT_CENTER,
		40,
		21,
		base if focused else _accent
	)
	for x in [665, 1214]:
		AstralChrome.vline(self, x, 34, 136, Color(_accent, 0.25))
		AstralChrome.dia(self, Vector2(x, 85), 4, _accent, base)
	_art()


func _art() -> void:
	var at := MEDALLION
	var ring := Color(_accent, 0.9 if focused else 0.60)
	draw_circle(at, 52, Color(AstralChrome.INK, 0.85))
	draw_arc(at, 52, 0.0, TAU, 64, ring, 1.5, true)
	if _spell != null:
		AstralChrome.dia(self, at, 75, ring, Color(_accent, 0.05), 1.5)
		AstralChrome.dia(self, at, 68, Color(_accent, 0.25))
	elif _legendary:
		for i in 12:
			var ray := Vector2.RIGHT.rotated(TAU * i / 12)
			draw_line(at + ray * 56, at + ray * (75 if i % 3 == 0 else 65), ring, 1.3, true)
			AstralChrome.star4(self, at + ray * 61, 5, _accent)
	else:
		draw_arc(at, 59, 0.0, TAU, 64, Color(ring, 0.3), 1.0, true)
	draw_texture_rect(_icon, Rect2(at - Vector2(61, 61), Vector2(122, 122)), false)
	if _spell != null:
		var paired := at + Vector2(52, 43)
		draw_circle(paired, 31, AstralChrome.INK)
		draw_arc(paired, 29, 0, TAU, 48, VIOLET, 1.5, true)
		draw_texture_rect(_spell, Rect2(paired - Vector2(32, 32), Vector2(64, 64)), false)
