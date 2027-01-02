class_name ArchiveTile
extends Button
## A collectible set into a seal. The archive uses the floor pickup's colour,
## faceted six-sided cut, white core and halo. Unfound tiles hide the colour and inscription.

const SIZE := Vector2(112, 112)

## The collectible (CollectibleDefinition) and whether the profile has found it.
var def: CollectibleDefinition
var found := false


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	flat = true
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())  # The tile draws its own focus
	text = ""
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func show_entry(p_def: CollectibleDefinition, p_found: bool) -> void:
	def = p_def
	found = p_found
	name = "Tile_%s" % def.id
	queue_redraw()


func _draw() -> void:
	draw_style_box(
		AstralChrome.FrameBox.new(1.0 if has_focus() else 0.0, 1.0 if found else 0.6),
		Rect2(Vector2.ZERO, SIZE)
	)
	draw_seal(self, SIZE * 0.5, 43.0)


## Use the same geometry in the enlarged inspection and the shelves. Each shelf uses
## a different set of engraved stops around the socket.
func draw_seal(canvas: Control, c: Vector2, radius: float) -> void:
	var gem := def.color if found else Color("#657085")
	var metal := Color("#ebd1a0").lerp(gem, 0.18) if found else Color("#56657c")
	var unit := radius / 43.0
	canvas.draw_circle(c, radius, Color("#10192a"), true, -1.0, true)
	if found:
		for i in range(12, 0, -1):
			canvas.draw_circle(c, radius * i / 12.0, Color(gem, 0.065))
	for ring: float in [1.0, 0.93, 0.77]:
		canvas.draw_arc(c, radius * ring, 0, TAU, 96, Color(metal, 0.75), unit, true)
	var count := 4
	if found:
		count = 4 + CollectibleDefinition.SHELVES.find(def.shelf)
	for i in count:
		var angle := -PI * 0.5 + TAU * i / count
		var ray := Vector2.from_angle(angle)
		var d := ray.orthogonal()
		var p := c + ray * radius * 0.86
		var notch := PackedVector2Array(
			[p + ray * 5 * unit, p + d * 3 * unit, p - ray * 5 * unit, p - d * 3 * unit]
		)
		canvas.draw_colored_polygon(notch, metal)
		for j in range(1, 6):
			var tick := Vector2.from_angle(angle + TAU * j / (6.0 * count))
			var a := c + tick * radius * 0.8
			var b := c + tick * radius * (0.9 if j == 3 else 0.845)
			canvas.draw_line(a, b, Color(metal, 0.76), unit, true)
	if found:
		_draw_gem(canvas, c, radius * 1.16, gem)
	else:
		var font := HudStyle.font(true)
		canvas.draw_string(
			font,
			c + Vector2(-radius, 12 * unit),
			"?",
			HORIZONTAL_ALIGNMENT_CENTER,
			radius * 2,
			roundi(34 * unit),
			AstralCardArt.DIM
		)


func _draw_gem(canvas: Control, c: Vector2, h: float, gem: Color) -> void:
	var top := c + Vector2.UP * h * 0.51
	var bottom := c + Vector2.DOWN * h * 0.49
	var lit := gem.lerp(Color.WHITE, 0.86)
	var base := gem.darkened(0.58)
	var rim := PackedVector2Array()
	# Project the visible half of CollectibleLooks' hexagonal waist into the face of the seal.
	for i in range((CollectibleLooks.SIDES >> 1) + 1):
		var angle := PI - TAU * i / CollectibleLooks.SIDES
		rim.append(c + Vector2(cos(angle) * 0.42, 0.04 + sin(angle) * 0.1) * h)
	for i in range(rim.size() - 1):
		var a := rim[i]
		var b := rim[i + 1]
		var shine := [lit, gem.lightened(0.22), gem.darkened(0.21)]
		var shade := [gem, gem.darkened(0.22), base]
		canvas.draw_polygon(PackedVector2Array([top, a, b]), PackedColorArray([lit, shine[i], gem]))
		canvas.draw_polygon(
			PackedVector2Array([a, b, bottom]), PackedColorArray([shade[i], base, gem])
		)
	for point in rim:
		canvas.draw_polyline(
			PackedVector2Array([top, point, bottom]), Color(lit, 0.67), h * 0.019, true
		)
	canvas.draw_polyline(rim, lit, h * 0.018, true)
	for i in range(7, 0, -1):
		canvas.draw_circle(c, i * h * 0.027, Color(lit, 0.115))
	var core := PackedVector2Array()
	for i in 8:
		core.append(c + Vector2.from_angle(i * TAU / 8) * h * (0.14 if i % 2 == 0 else 0.048))
	canvas.draw_colored_polygon(core, Color.WHITE)
