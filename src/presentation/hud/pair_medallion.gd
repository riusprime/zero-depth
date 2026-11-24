class_name PairMedallion
extends Control
## An element pair's mark: the two elements' whole card icons (AstralCardArt) side by side, overlapping a little, in one
## round medallion whose ring is split in the two elements' colours (the first element on the left, the second on the
## right), with a small bright tick where the ring's colours meet. The HUD's pair badges and the ticker line of a pair
## that turned on draw it at the control's size; a pick card that would make a pair draws it in its corner gem's place
## (RoleMark). It draws; it decides nothing (EI-07).

const INK := Color("#0B0E18")
const TICK := Color(1, 1, 1, 0.85)

## The pair's two element card ids (ember_core, frost_core...), the left one first.
var id_a := &""
var id_b := &""
## What the last redraw used (tests read it): {"icons": [Texture2D, Texture2D], "colors": [Color, Color]}.
var drawn := {}


func _init(p_a: StringName = &"", p_b: StringName = &"") -> void:
	name = "PairMedallion"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_pair(p_a, p_b)


func set_pair(a: StringName, b: StringName) -> void:
	id_a = a
	id_b = b
	queue_redraw()


func _draw() -> void:
	drawn = draw_ring(self, size * 0.5, minf(size.x, size.y) * 0.4, id_a, id_b)


## An element card's colour on the medallion: its role colour (the element's core colour).
static func color_of(id: StringName) -> Color:
	return CardRoles.color(CardRoles.ELEMENT, id)


## Draws the medallion on `ci` centred on `p`, its coloured ring of radius `r`, element `ia` on the left and `ib` on the
## right; returns the icons and colours it used.
static func draw_ring(
	ci: CanvasItem, p: Vector2, r: float, ia: StringName, ib: StringName
) -> Dictionary:
	var a := color_of(ia)
	var b := color_of(ib)
	var w := maxf(1.5, r * 0.13)  # the coloured ring's width
	ci.draw_circle(p, r + w * 2.2, Color(a.lerp(b, 0.5), 0.18))
	ci.draw_circle(p, r + w * 1.1, Color(INK, 0.96))
	var inner := r - w * 0.5
	var ta := AstralCardArt.icon(ia)
	var tb := AstralCardArt.icon(ib)
	var side := inner * 1.6
	var off := inner * 0.42
	_icon_in(
		ci, p, inner, Rect2(p + Vector2(-off - side * 0.5, -side * 0.5), Vector2(side, side)), ta
	)
	_icon_in(
		ci, p, inner, Rect2(p + Vector2(off - side * 0.5, -side * 0.5), Vector2(side, side)), tb
	)
	ci.draw_arc(p, r, PI * 0.5, PI * 1.5, 32, a, w, true)
	ci.draw_arc(p, r, -PI * 0.5, PI * 0.5, 32, b, w, true)
	for y: float in [-r, r]:  # where the ring's two colours meet
		ci.draw_line(
			p + Vector2(0, y - w * 0.6),
			p + Vector2(0, y + w * 0.6),
			TICK,
			maxf(1.0, r * 0.05),
			true
		)
	return {"icons": [ta, tb], "colors": [a, b]}


## A texture drawn in `rect`, cut to the disc of radius `rad` round `p`.
static func _icon_in(ci: CanvasItem, p: Vector2, rad: float, rect: Rect2, tex: Texture2D) -> void:
	if tex == null:
		return
	var pts := PackedVector2Array()
	var n := 40
	for i in n:
		var t := TAU * float(i) / n
		pts.append(p + Vector2(cos(t), sin(t)) * rad)
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append((q - rect.position) / rect.size)
	ci.draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, tex)
