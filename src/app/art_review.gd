extends Control
## Optional launch screen for art review only. Open art_review.tscn with F6
## or pass --art-review after --. The main scene has not warmed its materials
## yet. The choice ends when this player exits and never enters a save.
signal selected

const BODY := preload("res://assets/fonts/AtkinsonHyperlegible-Regular.ttf")
const BOLD := preload("res://assets/fonts/AtkinsonHyperlegible-Bold.ttf")
const TITLE := preload("res://assets/fonts/cinzel/Cinzel-Variable.ttf")
const ART := preload("res://assets/ui/menu/backdrop.png")
const WIDTH := 850.0
const GOLD := Color("#f0c687")
const PAPER := Color("#f3f1ec")
const MUTED := Color("#a7aec4")
const INK := Color("#0a0c17")
const ROWS := [
	[ArtLayers.GRADE, "Color and lighting", "Sun, ambient light, contrast and the color grade"],
	[ArtLayers.SURFACES, "Materials", "Stone relief, weathered cover and baked shadows"],
	[ArtLayers.LIGHT, "Atmosphere", "Roof openings, moonlight, canopy and drifting dust"],
	[ArtLayers.ACTORS, "Characters", "Cloth edges, fittings and light on priority enemies"],
	[ArtLayers.EFFECTS, "Combat effects", "Blades, pulse trails, elemental sparks and bursts"],
	[ArtLayers.SCENERY, "Scenery", "New cover, hanging details and wind in the grass"],
	[ArtLayers.WATER, "Frozen Shore", "Turquoise ice, fissures and wave glints"],
]

var _canvas := Control.new()
var _mask := ArtLayers.ALL
var _rows: Array[Button] = []
var _lights: Array[Label] = []
var _marks: Array[ColorRect] = []
var _readout: Label
var _go: Button
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fill := ColorRect.new()
	fill.color = INK
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	_canvas.size = Vector2(1920, 1080)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = ART
	image.size = _canvas.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(image)
	_rect(_canvas, Vector2.ZERO, Vector2(1030, 1080), Color(INK, 0.93))
	_rect(_canvas, Vector2(1029, 0), Vector2(1, 1080), Color(GOLD, 0.21))
	_text(
		_canvas,
		"Z E R O   D E P T H      /      A R T   R E V I E W",
		Vector2(90, 49),
		18,
		GOLD,
		BOLD
	)
	_text(_canvas, "Visual layers", Vector2(87, 87), 60, PAPER, TITLE)
	_text(
		_canvas,
		"Choose the look for this launch. Restart to compare the same room.",
		Vector2(90, 172),
		25,
		MUTED
	)
	var stock := _button(_canvas, "Boost look", Vector2(90, 238), Vector2(202, 55))
	stock.pressed.connect(_preset.bind(0))
	var all := _button(_canvas, "All layers", Vector2(306, 238), Vector2(202, 55))
	all.pressed.connect(_preset.bind(ArtLayers.ALL))
	_readout = _text(_canvas, "", Vector2(611, 248), 24, GOLD, BOLD)
	_readout.size = Vector2(329, 34)
	_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in ROWS.size():
		_row(i)
	_go = _button(_canvas, "Play with this look", Vector2(90, 924), Vector2(WIDTH, 73), true)
	_go.pressed.connect(_play)
	_text(
		_canvas,
		"1–7    Toggle layers          B    Boost          A    All          Enter    Play",
		Vector2(91, 1012),
		21,
		MUTED
	)
	_preset(ArtLayers.active)
	resized.connect(_fit)
	_fit()
	_go.grab_focus()


func _fit() -> void:
	var ratio := minf(size.x / 1920.0, size.y / 1080.0)
	_canvas.scale = Vector2.ONE * ratio
	_canvas.position = (size - _canvas.size * ratio) * 0.5


func _row(i: int) -> void:
	var row := _button(_canvas, "", Vector2(90, 323 + 82 * i), Vector2(WIDTH, 76))
	row.toggle_mode = true
	row.tooltip_text = ROWS[i][1]
	row.toggled.connect(_set_layer.bind(i))
	_rows.append(row)
	_marks.append(_rect(row, Vector2(0, 12), Vector2(3, 52), GOLD))
	_text(row, "0%d" % (i + 1), Vector2(24, 22), 22, MUTED, BOLD)
	_text(row, ROWS[i][1], Vector2(84, 6), 26, PAPER, BOLD)
	_text(row, ROWS[i][2], Vector2(84, 39), 21, MUTED)
	_lights.append(_text(row, "", Vector2(764, 20), 23, GOLD, BOLD))


func _rect(parent: Control, at: Vector2, dimensions: Vector2, tint: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = at
	rect.size = dimensions
	rect.color = tint
	parent.add_child(rect)
	return rect


func _text(
	parent: Control, words: String, at: Vector2, points: int, tint: Color, font: Font = BODY
) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _style(bg: Color, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(4)
	box.border_color = border
	box.set_border_width_all(1)
	return box


func _button(
	parent: Control, words: String, at: Vector2, dimensions: Vector2, primary := false
) -> Button:
	var button := Button.new()
	button.text = words
	button.position = at
	button.size = dimensions
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", BOLD)
	button.add_theme_font_size_override("font_size", 28 if primary else 23)
	for state: String in [
		"font_color", "font_hover_color", "font_pressed_color", "font_focus_color"
	]:
		button.add_theme_color_override(state, INK if primary else PAPER)
	button.add_theme_stylebox_override("normal", _style(GOLD if primary else Color("#121625")))
	button.add_theme_stylebox_override(
		"pressed", _style(GOLD.darkened(0.13) if primary else Color("#191e31"))
	)
	var hover := _style(GOLD.lightened(0.16) if primary else Color("#232b44"), Color(GOLD, 0.35))
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, PAPER))
	parent.add_child(button)
	return button


func _preset(mask: int) -> void:
	_mask = mask
	var count := 0
	for i in _rows.size():
		var on := (_mask & int(ROWS[i][0])) != 0
		_rows[i].set_pressed_no_signal(on)
		_marks[i].visible = on
		_lights[i].text = "ON" if on else "OFF"
		_lights[i].add_theme_color_override("font_color", GOLD if on else MUTED)
		count += int(on)
	_readout.text = "Boost look" if count == 0 else "%d / %d layers" % [count, ROWS.size()]


func _set_layer(on: bool, i: int) -> void:
	var flag := int(ROWS[i][0])
	_preset(_mask | flag if on else _mask & ~flag)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _done:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7:
			_preset(_mask ^ int(ROWS[event.keycode - KEY_1][0]))
		KEY_B:
			_preset(0)
		KEY_A:
			_preset(ArtLayers.ALL)
		KEY_ENTER, KEY_KP_ENTER:
			_play()
		_:
			return
	get_viewport().set_input_as_handled()


func _play() -> void:
	if _done:
		return
	_done = true
	ArtLayers.active = _mask
	print("Art review layers ", _mask)
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file.call_deferred("res://src/app/boot.tscn")
	else:
		selected.emit()
