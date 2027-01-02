class_name AchievementIcon
extends Control
## Painted subjects sit in the same engraved settings as the Archive. A secret
## has no texture until unlocked, even if a visible badge is reused by a toast.

const BRASS := Color("#ebcc8d")
const SLATE := Color("#74849e")

var glyph := &"star"
var unlocked := false
var hidden_locked := false
var portrait: Texture2D
var drawn := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func show_glyph(
	g: StringName, p_unlocked: bool, p_hidden: bool = false, entry: Dictionary = {}
) -> void:
	glyph = g
	unlocked = p_unlocked
	hidden_locked = p_hidden
	portrait = null if hidden_locked else AchievementGlyphs.art(g, entry, unlocked)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var radius := minf(c.x, c.y) - 1.0
	if radius <= 0.0:
		return
	var edge := BRASS if unlocked else SLATE
	var well := Color("#31293b") if unlocked else Color("#121a2a")
	var unit := radius / 27.0
	draw_circle(c, radius, well, true, -1.0, true)
	drawn = 1
	if hidden_locked:
		var fs := roundi(radius * 1.1)
		draw_string(
			HudStyle.font(true),
			Vector2(0, c.y + fs * 0.35),
			"?",
			HORIZONTAL_ALIGNMENT_CENTER,
			size.x,
			fs,
			AstralCardArt.DIM
		)
	elif portrait:
		var side := 2.0 * radius * (0.95 if unlocked else 0.86)
		var dest := Rect2(c - Vector2.ONE * side * 0.5, Vector2.ONE * side)
		var tint := Color.WHITE if unlocked else Color(0.61, 0.63, 0.72, 0.87)
		if portrait.resource_path.begins_with(CodexIcon.PORTRAITS):
			# Crop a landscape or boss portrait to the round socket.
			var pts := PackedVector2Array()
			var uv := PackedVector2Array()
			var extent := portrait.get_size()
			var fit := Vector2.ONE * minf(extent.x, extent.y) / extent
			for i in 48:
				var ray := Vector2.from_angle(TAU * i / 48)
				pts.append(c + ray * radius * 0.9)
				uv.append(Vector2.ONE * 0.5 + ray * 0.5 * fit)
			draw_colored_polygon(pts, tint, uv, portrait)
		else:
			draw_texture_rect(portrait, dest, false, tint)
	draw_arc(c, radius * 0.91, 0, TAU, 56, Color(edge, 0.42), unit, true)
	for i in 4:
		var a := i * PI * 0.5
		draw_arc(c, radius, a + 0.13, a + PI * 0.5 - 0.13, 16, edge, 1.2 * unit, true)
		var ray := Vector2.from_angle(a)
		var offset := ray.orthogonal() * 1.8 * unit
		var m := c + ray * radius * 0.94
		var tip := ray * 2.9 * unit
		draw_colored_polygon(PackedVector2Array([m + tip, m + offset, m - tip]), edge)
		draw_colored_polygon(
			PackedVector2Array([m + tip, m - offset, m - tip]), edge.lightened(0.36)
		)
