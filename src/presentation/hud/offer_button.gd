extends PlaqueBox
## A cut garnet seal for the Crown.
## The active edge and flanking marks also show focus without colour.

var accept := false


func _init(is_accept: bool, h: float) -> void:
	super(&"amber", h)
	accept = is_accept
	content_margin_left = 22
	content_margin_right = 22
	content_margin_top = 6
	content_margin_bottom = 6


func _draw(to: RID, rect: Rect2) -> void:
	var lit := focused and interactive
	var edge := Color("e9b46b")
	var fill := Color("572340")
	if not accept:
		edge = Color("eadfff")
		fill = Color("382647")
	var base := Color("20122f")
	var tint := edge if lit else edge.darkened(0.52)
	var r := AstralChrome.px(rect)
	var rs := RenderingServer
	var cy := r.get_center().y
	var left := r.position.x
	var right := r.end.x
	var points := PackedVector2Array(
		[
			Vector2(left, cy),
			r.position + Vector2(24, 0),
			Vector2(right - 24, r.position.y),
			Vector2(right, cy),
			r.end - Vector2(24, 0),
			Vector2(left + 24, r.end.y)
		]
	)
	var face := fill if lit else base
	rs.canvas_item_add_polygon(
		to,
		points,
		PackedColorArray(
			[
				face,
				face.lightened(0.065),
				face.lightened(0.065),
				face,
				face.darkened(0.4),
				face.darkened(0.4)
			]
		)
	)
	_loop(to, points, tint, 1.7 if lit else 1.0)
	if lit:
		for j in points.size():
			points[j] = points[j].lerp(r.get_center(), 0.10)
		_loop(to, points, Color(edge, 0.42), 1.0)
	if lit:
		for x in [r.position.x + 23.0, r.end.x - 23.0]:
			AstralUi.diamond(to, Vector2(x, r.get_center().y), 5, edge, edge)
