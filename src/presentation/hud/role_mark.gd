class_name RoleMark
extends Control
## A card's role, drawn over its face (StoneCard): a cut gem in the role's colour on the top-left corner, and the rarity
## line redrawn with the role's word in that colour and the rest ("· Common") in the rarity's. The card's own rarity
## label stays under it, invisible, as the line's text, size and place; a line too long for one line wraps by words as
## the label does. An element card that would make a pair wears the pair's medallion (PairMedallion: its own element
## left, its partner right) in the gem's place. It draws; it decides nothing (EI-07).

## The gem's centre and half-width from the card's corner (px at scale 1).
const GEM_AT := Vector2(19.0, 19.0)
const GEM_R := 13.0
const OUTLINE := 3
## The pair medallion's ring radius over the gem's, and how far it sits in from the gem's centre (px at scale 1), so the
## larger mark stays on the face.
const PAIR_R := 1.77
const PAIR_IN := Vector2(6.0, 6.0)

var card: StoneCard
## The role's word and colour; a colour with no alpha means no role.
var word := ""
var color := Color(0, 0, 0, 0)
## The pair this card would make: [its own element card id, its partner's], or [] for the plain gem.
var pair_ids: Array[StringName] = []
## What the medallion drew last ({} when the gem drew; PairMedallion.draw_ring), for tests.
var pair_drawn := {}


func _init(p_card: StoneCard) -> void:
	name = "RoleMark"
	card = p_card
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Shows `p_word` in `p_color`, or hides the mark ("" or no alpha).
func show_role(p_word: String, p_color: Color) -> void:
	word = p_word
	color = p_color
	visible = word != "" and color.a > 0.0
	queue_redraw()


## Shows the pair medallion for `ids` ([own, partner]) in the gem's place, or the plain gem ([]).
func show_pair(ids: Array) -> void:
	pair_ids.assign(ids if ids.size() == 2 else [])
	queue_redraw()


func _draw() -> void:
	pair_drawn = {}
	if not visible:
		return
	var k := card.scale_factor
	if pair_ids.size() == 2:
		pair_drawn = PairMedallion.draw_ring(
			self, (GEM_AT + PAIR_IN) * k, GEM_R * PAIR_R * k, pair_ids[0], pair_ids[1]
		)
	else:
		_draw_gem(GEM_AT * k, GEM_R * k)
	_draw_line()


## A cut gem with a dark rim, a lit upper half and a bright facet, over a soft glow.
func _draw_gem(p: Vector2, r: float) -> void:
	draw_circle(p, r * 1.6, Color(color, 0.20))
	var dia := PackedVector2Array(
		[p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]
	)
	draw_colored_polygon(_grow(dia, 2.5), Color("#0B0E18", 0.95))
	draw_colored_polygon(dia, color.darkened(0.25))
	draw_colored_polygon(
		PackedVector2Array(
			[p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, -r * 0.1), p + Vector2(-r, 0)]
		),
		color
	)
	draw_colored_polygon(
		PackedVector2Array(
			[
				p + Vector2(-r * 0.15, -r * 0.7),
				p + Vector2(r * 0.35, -r * 0.3),
				p + Vector2(-r * 0.1, -r * 0.25)
			]
		),
		color.lightened(0.6)
	)
	var ring := dia.duplicate()
	ring.append(dia[0])
	draw_polyline(ring, color.lightened(0.3), 1.0, true)


## The rarity line: its words laid out as the label would (centred, wrapped by words), each in the role's colour while
## inside the role's word and in the rarity's after it.
func _draw_line() -> void:
	var text := card.tier_text()
	var at := text.find(word)
	if at < 0:
		return
	var font := card.tier_font()
	var fs := card.tier_fit_size
	var rect := card.tier_rect()
	var rarity := card.tier_color()
	var outline := Color(0.02, 0.03, 0.08, 0.7) if card.astral else Color(0, 0, 0, 0.6)
	var space := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var lines: Array = [[]]  # each line: [[word, width, colour], ...]
	var width := 0.0
	var pos := 0
	for w in text.split(" "):
		var ww := font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var inside := pos >= at and pos < at + word.length()
		var piece := [w, ww, color if inside else rarity]
		pos += w.length() + 1
		if width > 0.0 and width + space + ww > rect.size.x:
			lines.append([])
			width = 0.0
		if width > 0.0:
			width += space
		(lines[-1] as Array).append(piece)
		width += ww
	var y := rect.position.y + font.get_ascent(fs)
	for line: Array in lines:
		var total := space * (line.size() - 1)
		for p: Array in line:
			total += float(p[1])
		var x := rect.position.x + (rect.size.x - total) * 0.5
		for p: Array in line:
			var at_p := Vector2(x, y)
			draw_string_outline(
				font, at_p, p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OUTLINE, outline
			)
			draw_string(font, at_p, p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, p[2])
			x += float(p[1]) + space
		y += font.get_height(fs)


static func _grow(poly: PackedVector2Array, by: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for v in poly:
		c += v
	c /= poly.size()
	var out := PackedVector2Array()
	for v in poly:
		out.append(v + (v - c).normalized() * by)
	return out
