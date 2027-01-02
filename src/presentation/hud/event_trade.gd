extends HBoxContainer
## One two-sided offer. Only a curse room bears the Crown's crest and garnet seal.
const Pact := preload("pact_seal.gd")
const WIDTH := 860.0
const HEIGHT := 290.0
const SIDE := 404.0
const INK := Color("0d0e1cef")
const COST := Color("ff9e9c")
const SCARLET := Color("ff535b")
const GOLD := Color("ffdc91")
const ICE := Color("9ce8fa")
const TEXT := Color("f5efff")

var pact := false
var _lines: Dictionary[StringName, Label] = {}


func _init(lines: Dictionary, dark: bool) -> void:
	pact = dark
	name = "CrownPact" if pact else "Trade"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 20)
	if pact:
		_gain(_side(), lines)
		_price(_side(), lines)
	else:
		_price(_side(), lines)
		_gain(_side(), lines)


func _gain(side: Control, lines: Dictionary) -> void:
	_line(side, &"RewardHead", tr("UI_PACT_GAIN"), GOLD if pact else ICE, 20 if pact else 16, true)
	_icon(side, lines.reward_icon)
	if not String(lines.reward_title).is_empty():
		_line(side, &"RewardTitle", lines.reward_title, GOLD if pact else lines.color, 22)
	var single := String(lines.reward_title).is_empty()
	_line(side, &"Reward", lines.reward, TEXT, 25 if single else 18)


func _price(side: Control, lines: Dictionary) -> void:
	var curse := not String(lines.curse).is_empty()
	var title: String = tr("UI_PACT_CURSE") if curse else lines.cost_head
	var heading := &"CursedHead" if curse else &"CostHead"
	_line(side, heading, title, SCARLET if pact else COST, 20 if pact else 16, true)
	_icon(side, lines.cost_icon)
	if curse:
		_line(side, &"Curse", lines.curse, SCARLET, 23)
	_line(side, &"Cost", lines.cost, Color("ff969b") if pact else TEXT, 19 if curse else 22)
	if not String(lines.block).is_empty():
		_line(side, &"Block", lines.block, COST, 16)


func _side() -> VBoxContainer:
	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.custom_minimum_size = Vector2(SIDE, HEIGHT - 48.0)
	side.alignment = BoxContainer.ALIGNMENT_BEGIN
	side.add_theme_constant_override("separation", 6)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_top", 32 if pact else 28)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)
	margin.add_child(side)
	return side


func _icon(parent: Control, id: StringName) -> void:
	var image := TextureRect.new()
	image.texture = AstralCardArt.icon(id)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(100, 100)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)


func _line(
	parent: Control, key: StringName, copy: String, tint: Color, px: int, cap := false
) -> void:
	var l := HudStyle.label(px, px >= 20)
	l.name = key
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = copy
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", tint)
	l.add_theme_color_override("font_outline_color", Color(INK, 0.6))
	if cap:
		l.uppercase = true
		l.add_theme_font_override("font", AstralUi.serif(600, px))
	l.autowrap_mode = TextServer.AUTOWRAP_OFF if cap else TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(SIDE - (94 if pact else 20), 0)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	_lines[key] = l


func copy_for(key: StringName) -> String:
	return _lines[key].text if _lines.has(key) else ""


func _draw() -> void:
	if pact:
		Pact.paint(self)
		return
	frame(self, true)
	var accent := ICE
	var center := size * 0.5
	var h := size.y
	for direction in [-1, 1]:
		draw_line(
			center + Vector2(0, direction * 34),
			center + Vector2(0, direction * (h * 0.5 - 17)),
			Color(accent, 0.35),
			1.0,
			true
		)
		_diamond(self, center + Vector2(0, direction * (h * 0.5 - 17)), 3.2, accent)
	draw_set_transform(center)
	draw_arc(Vector2.ZERO, 23, 0.0, TAU, 48, Color(accent, 0.48), 1.1, true)
	draw_line(Vector2(-12, 0), Vector2(11, 0), accent, 1.7, true)
	draw_polyline(
		PackedVector2Array([Vector2(3, -7), Vector2(11, 0), Vector2(3, 7)]), accent, 1.7, true
	)


static func frame(panel: Control, trade: bool) -> void:
	var accent := ICE
	var w := panel.size.x
	var h := panel.size.y
	var center := panel.size * 0.5
	var edge := PackedVector2Array(
		[
			Vector2(18, 0),
			Vector2(w - 18, 0),
			Vector2(w, 18),
			Vector2(w, h - 18),
			Vector2(w - 18, h),
			Vector2(18, h),
			Vector2(0, h - 18),
			Vector2(0, 18),
			Vector2(18, 0)
		]
	)
	panel.draw_colored_polygon(edge, INK)
	panel.draw_polyline(edge, Color(accent, 0.71), 1.5, true)
	for direction in [-1, 1]:
		var side := center + Vector2(direction * w * 0.246, -14)
		var tint := COST if trade and direction < 0 else accent
		if trade:
			for i in 12:
				panel.draw_circle(side, 119 - i * 7, Color(tint, 0.009))
		for sign_y in [-1, 1]:
			var corner := center + Vector2(direction * (w * 0.5 - 8), sign_y * (h * 0.5 - 8))
			var across := Vector2(-direction, 0)
			var along := Vector2(0, -sign_y)
			panel.draw_polyline(
				PackedVector2Array(
					[
						corner + 82 * across,
						corner + 13 * across,
						corner + 13 * along,
						corner + 51 * along
					]
				),
				Color(accent, 0.5),
				1.0,
				true
			)
			_diamond(panel, corner + (across + along) * 11, 3.2, tint)


static func _diamond(panel: Control, p: Vector2, half: float, tint: Color) -> void:
	panel.draw_colored_polygon(
		PackedVector2Array(
			[
				p + Vector2.UP * half,
				p + Vector2.RIGHT * half * 0.65,
				p + Vector2.DOWN * half,
				p + Vector2.LEFT * half * 0.65
			]
		),
		tint
	)
