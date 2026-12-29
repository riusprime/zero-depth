class_name StatCardRow
extends HBoxContainer
## The stat cards taken this run, the bottom row of the bottom-right stack (CornerStack): one small tile per stat
## with the card's icon (AstralCardArt.icon) and, when more than one was taken, its stack count (×N). A stat that just
## gained a card brightens for a moment and settles back. Reads only (EI-07); numbers only, no words.

const ICON := 30.0
const GLOW_S := 0.7
const DIM := Color(1, 1, 1, 0.82)
const LIT := Color(1.9, 1.9, 1.9, 1.0)

var _tiles := {}  # stat id -> its tile (a HBoxContainer)
var _counts := {}  # stat id -> cards shown last
var _glow := {}  # stat id -> seconds of glow left
var _order: Array[StringName] = []


func _init() -> void:
	name = "StatCardRow"
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -28
	offset_right = -28


func sync(reader: WorldReader) -> void:
	var taken := reader.stat_cards_taken(false)
	var ids: Array[StringName] = []
	for e in taken:
		ids.append(e["id"])
	if ids != _order:  # a stat appeared or left (a card sold back): lay the tiles out again
		_order = ids
		for c in get_children():
			remove_child(c)
			c.queue_free()
		_tiles.clear()
		for e in taken:
			var tile := _make_tile(e["id"])
			_tiles[e["id"]] = tile
			add_child(tile)
	for e in taken:
		var id: StringName = e["id"]
		var n := int(e["count"])
		var tile: Control = _tiles[id]
		var label := tile.get_child(1) as Label
		label.text = "×%d" % n if n > 1 else ""
		label.visible = n > 1
		if _counts.has(id) and n > int(_counts[id]) and not HudStyle.reduced_motion:
			_glow[id] = GLOW_S
		_counts[id] = n
	visible = not taken.is_empty()


func _make_tile(id: StringName) -> HBoxContainer:
	var tile := HBoxContainer.new()
	tile.name = "Stat_%s" % id
	tile.add_theme_constant_override("separation", 2)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.modulate = DIM
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = AstralCardArt.icon(id)
	icon.custom_minimum_size = Vector2(ICON, ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(icon)
	var count := Label.new()
	count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a number
	count.add_theme_font_size_override("font_size", HudStyle.MIN_LABEL)
	count.add_theme_color_override("font_color", AstralCardArt.TEXT)
	count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	count.add_theme_constant_override("outline_size", 3)
	count.size_flags_vertical = Control.SIZE_SHRINK_END
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(count)
	return tile


func _process(delta: float) -> void:
	for id in _glow.keys():
		var left := maxf(0.0, float(_glow[id]) - delta)
		var tile := _tiles.get(id) as Control
		if tile != null:
			tile.modulate = DIM.lerp(LIT, left / GLOW_S)
		if left <= 0.0:
			_glow.erase(id)
		else:
			_glow[id] = left


## The tile of stat card `id`, or null (tests).
func tile(id: StringName) -> Control:
	return _tiles.get(id) as Control


## The icon texture the tile of `id` shows (tests).
func icon_of(id: StringName) -> Texture2D:
	var t := tile(id)
	return (t.get_child(0) as TextureRect).texture if t != null else null


## The count text of `id`'s tile ("" for a single card), for tests.
func count_text(id: StringName) -> String:
	var t := tile(id)
	return (t.get_child(1) as Label).text if t != null else ""


## True while a tile glows from a card just taken (tests).
func glowing() -> bool:
	return not _glow.is_empty()


## The line "+24 % damage" for a taken stat: its card sentence on the added-up amounts.
static func total_line(ci: Object, e: Dictionary) -> String:
	if e.has("crit"):
		return CardGain.critical(ci, e.crit)
	if e.has("rate"):
		var rate := ci.tr("UI_COMBAT_RATE") % CardGain.multiplier(int(e.rate))
		if int(e.damage) > 0:
			rate += (
				"   ·   " + ci.tr("UI_GAIN_HASTE_DAMAGE") % CardGain.local_percent(int(e.damage))
			)
		return rate
	if e.has("hp_max"):
		return ci.tr("UI_CARD_MAX_HP_VALUE") % int(e["hp_max"])
	var fmt: String = ci.tr(e["desc_key"])
	var args := [CardGain.local_percent(int(e["amount"]))]
	if fmt.count("%s") > 1:
		args.append(CardGain.local_percent(int(e["side"])))
	return fmt % args
