class_name CodexIcon
extends Control
## Discovered exhibits use pre-rendered portraits. Hidden exhibits never request their art.
const PORTRAITS := "res://assets/ui/codex/"
const ART := PORTRAITS + "%s/%s.webp"
const SILHOUETTE := Color(0.17, 0.19, 0.24)
# Each path is a series of (column, row) pairs on a seven by seven stone.
# Keep the symbols legible by shape alone, including at the small tile size.
const RUNES := {
	&"depths": ["113351", "143654", "3033"],
	&"heat": ["151323304253553615", "253345"],
	&"wand": ["153342", "3140524331", "1224"],
	&"shards": ["2330433623", "021425", "625445"],
	&"curses": ["113553", "513115", "033363", "3036"],
	&"deep": ["1030516336150310214244242333"],
	&"runes": ["30132536455330", "153351", "113355"],
	&"crown": ["02152330435562", "1555", "2545"],
	&"ascension": ["133053", "163356", "3036"],
	&"rule_swift": ["011305", "213325", "415345"],
	&"rule_lean_mending": ["22304142", "42525444454626", "24141222", "113355"],
	&"rule_elite_hunt": ["031231526354351403", "233343", "3036"],
	&"rule_shielded": ["12305154361412", "22324452", "3235"],
	&"rule_point_blank": ["110315", "516355", "3032", "3436", "2332433423"],
	&"doorstep": ["1512305255", "053565", "3533"],
	&"bell": ["0413223042536404", "253645", "3031"],
	&"roll": ["113051551511", "2242", "2343", "2434"],
	&"knock": ["1016", "213325", "415345", "5363"],
	&"alphabet": ["163056", "1454", "3036"],
	&"voices": ["210325", "416345", "3135", "1314", "5354"],
	&"fragment": ["15314351533615", "032344"],
	&"visitor": ["2130413221", "063356", "3236"],
	&"return": ["210323", "0353543614"],
	&"zero": ["30121436545230", "2332433423"],
}

var portrait: Texture2D

var entry := {}
var locked := true
## Shapes drawn the last time (tests).
var drawn := 0


static func exhibit(page: StringName) -> bool:
	return page in [&"enemies", &"bosses", &"biomes"]


static func art(e: Dictionary) -> Texture2D:
	return load(ART % [e.page, e.id]) as Texture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_entry(p_entry: Dictionary, p_locked: bool) -> void:
	entry = p_entry
	locked = p_locked
	portrait = art(entry) if not locked and exhibit(entry.page) else null
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


## The entry's colour when unlocked (a card's own colour, the hostile reds).
static func color_of(e: Dictionary) -> Color:
	var page: StringName = e.get("page", &"")
	if page == &"lore":  # Not a hostile red (W3-O19: Astral's accent)
		return AstralCardArt.ACCENT
	if page == &"enemies":  # Astral's muted rose
		return AstralCardArt.POOR
	if page == &"bosses":  # The legendary pale gold
		return AstralCardArt.rarity(4)
	if page != &"cards":
		return CodexGlyphs.color(page)
	var id: StringName = e["id"]
	if int(e["type"]) != WorldReader.CARD_MOD:
		return AbilityIcons.color(id)
	var c := ItemLooks.color_of_id(id)
	if c == ItemLooks.FALLBACK:  # a card without its own colour wears its frame's (the wand cards' gems)
		c = CardFrames.tint(CardFrames.frame_of(CardFrames.family(id, int(e["type"]))))
	return c


func _draw() -> void:
	drawn = 0
	if entry.is_empty():
		return
	var r := Rect2(Vector2.ZERO, size)
	var page: StringName = entry["page"]
	var c := SILHOUETTE if locked else color_of(entry)
	match page:
		&"cards":
			# The card's painted icon; W3-P10f: a Starbound card or Constellation always shows one
			# (icon_unknown until its art lands)
			if (
				AstralCardArt.has_icon(entry["id"])
				or entry["section"] in [&"starbound", &"constellations"]
			):
				var s := minf(r.size.x, r.size.y) * 1.25
				var at := Rect2(r.get_center() - Vector2(s, s) * 0.5, Vector2(s, s))
				var tint := Color(SILHOUETTE, 1.0) if locked else Color.WHITE
				draw_texture_rect(AstralCardArt.icon(entry["id"]), at, false, tint)
				drawn = 1
			else:
				drawn = ItemIcons.draw(self, entry["id"], r, c)
		&"enemies", &"bosses", &"biomes":
			if portrait == null:
				return
			var source := portrait.get_size()
			var scale_factor := maxf(size.x / source.x, size.y / source.y)
			var extent := size / scale_factor
			if page != &"biomes":
				draw_rect(r, Color("#181f31"))
				for i in range(10, 0, -1):
					draw_circle(r.get_center(), i * 3.8, Color(c, 0.024))
			draw_texture_rect_region(portrait, r, Rect2((source - extent) * 0.5, extent))
			draw_line(Vector2(0, size.y), size, Color(c, 0.6), 1.0)
			drawn = 1
		&"lore":
			_draw_rune(r, entry.id)
			drawn = 1


func _draw_rune(r: Rect2, id: StringName) -> void:
	var paths: Array = RUNES.get(id, RUNES.runes)
	var c := r.get_center()
	var unit := minf(r.size.x, r.size.y) / 10.0
	var stone := Color("#172437")
	var hue := Color("#77e1ed")
	if entry.get("section") == &"ledger":
		hue = Color("#ffcf82")
	elif id.begins_with("rule_"):
		hue = Color("#ddabff")
	if locked:
		hue = Color("#526078")
		stone = Color("#151b2a")
	var outer := PackedVector2Array()
	for i in 8:
		outer.append(c + Vector2.from_angle(PI * (i + 0.5) / 4.0) * unit * 4.86)
	draw_colored_polygon(outer, stone)
	for i in 8:
		var tint := hue.lerp(Color.WHITE, 0.24) if i in [4, 5, 6] else hue.darkened(0.42)
		draw_line(outer[i], outer[(i + 1) % 8], Color(tint, 0.55), unit * 0.28, true)
	for path: String in paths:
		var pts := PackedVector2Array()
		for i in range(0, path.length(), 2):
			pts.append(c + Vector2(int(path[i]) - 3, int(path[i + 1]) - 3) * unit)
		draw_polyline(pts, Color(hue, 0.13), unit * 1.24, true)
		draw_polyline(pts, hue, unit * 0.57, true)
		if not locked:
			draw_polyline(pts, hue.lightened(0.72), unit * 0.19, true)
