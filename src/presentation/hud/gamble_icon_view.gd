class_name GambleIconView
extends Control
## Painted cards for the shrine reel and for the matching permanent stat row.
## The two reel faces exchange at the edge, with the old one sinking into shadow.

var stat_id := &""
var tile := true
var broken := false
var drawn := 0
var spinning := false
var result := ""
var dice := 0
var _next := &""
var _progress := 0.0
var _landing := 0.0


func _init(p_id: StringName = &"", side := 40.0, p_tile := true) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(side, side)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tile = p_tile
	set_stat(p_id)


func set_stat(id: StringName) -> void:
	stat_id = id
	queue_redraw()


func reel(id: StringName, incoming: StringName, at: float) -> void:
	spinning = true
	_next = incoming
	_progress = at
	set_stat(id)


func land(words: String, earned_dice := 0) -> void:
	dice = earned_dice
	spinning = false
	result = words
	settle(1.0)


func settle(weight: float) -> void:
	_landing = weight
	queue_redraw()


func set_broken(on: bool) -> void:
	broken = on
	queue_redraw()


func _draw() -> void:
	drawn = 0
	var rect := Rect2(Vector2.ZERO, size)
	var tint := Color("#F28796") if broken else GambleIcons.color(stat_id)
	var centre := rect.get_center()
	if tile:
		if not (spinning or broken or _landing > 0):
			HudStyle.draw_astral_tile(self, rect, tint)
			rect = rect.grow(-size.x * 0.09)
		else:
			var r := size.x * 0.56
			draw_circle(centre, r * 1.10, Color(tint, 0.13))
			draw_circle(centre, r, Color("#0D1121", 0.93))
			draw_arc(centre, r, 0, TAU, 56, tint.lerp(Color.WHITE, 0.3), 1.6, true)
	if spinning:
		var t := smoothstep(0.12, 0.97, _progress)
		_face(stat_id, rect, -t)
		_face(_next, rect, 1.0 - t)
		return
	_face(&"fortune_broken" if broken else stat_id, rect, 0)
	if broken and dice > 0:
		_die(centre)
	if _landing > 0.0 and result != "":
		var font := AstralMenu.sans(true)
		var font_size := 15
		var text_size := font.get_string_size(result, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		while text_size.x > 165.0 and font_size > 12:
			font_size -= 1
			text_size = font.get_string_size(result, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var at := Vector2(centre.x - text_size.x * 0.5, -12)
		var text_col := Color(tint.lightened(0.48), _landing)
		var glow := Color("#080818", 0.95 * _landing)
		draw_string_outline(font, at, result, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, glow)
		draw_string(font, at, result, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_col)


## A cracked symbol still means no stat. The separate die belongs to the charm.
func _die(centre: Vector2) -> void:
	var p := centre + Vector2(0.45, 0.30) * size.x
	var r := size.x * 0.328
	var bg := Color("#12101E")
	draw_circle(p, r + 1.4, Color("#FFDB91"))
	draw_circle(p, r, bg)
	var side := Vector2.ONE * r * 1.93
	draw_texture_rect(AstralCardArt.icon(&"bad_luck_charm"), Rect2(p - side * 0.5, side), false)
	var font := AstralMenu.sans(true)
	var words := "+%d" % dice
	var at := p + Vector2(r * 0.34, r * 0.94)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, bg)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#FFF4C7"))


func _face(id: StringName, rect: Rect2, t: float) -> void:
	if id == &"" or absf(t) >= 1.0:
		return
	var light := 1.0 - absf(t)
	var h := rect.size.y * (0.32 + 0.68 * light)
	var wh := Vector2(rect.size.x * (0.64 + 0.36 * light), h)
	var p := rect.get_center() + Vector2(0, t * rect.size.y * 0.42)
	var texture := AstralCardArt.icon(id)
	if texture != null:
		draw_texture_rect(texture, Rect2(p - wh * 0.5, wh), false, Color(1, 1, 1, light))
		drawn += 1
