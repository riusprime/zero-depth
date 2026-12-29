class_name StatCardsPanel
extends PanelContainer
## The stat cards taken this run, for the pause menu: one row per stat with its card icon (AstralCardArt.icon), its
## name, how many cards of it were taken (×N) and what they add up to ("+24 % damage"). Laid out in two columns so a
## long run stays on the screen. Reads only (EI-07).

const ICON := 32.0
const MARGIN := Vector2(14, 9)

var _reader: WorldReader
var _title := Label.new()
var _combat := Label.new()
var _grid := GridContainer.new()
var _locale := ""
var _shown: Array = []


func _init() -> void:
	name = "StatCards"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudStyle.side_panel_box(MARGIN + Vector2(4, 4)))
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	HudStyle.serif_label(_title, 18, 4, HudStyle.A_TEXT)
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_title)
	_combat.name = "CombatStats"
	_combat.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_combat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudStyle.style_label(_combat, 16)
	_combat.add_theme_color_override("font_color", HudStyle.A_TEXT)
	col.add_child(_combat)
	_grid.columns = 2
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override("h_separation", 28)
	_grid.add_theme_constant_override("v_separation", 5)
	col.add_child(_grid)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _reader != null:
		sync(_reader)  # a language switch from the pause Options words it again


func _draw() -> void:
	HudStyle.draw_side_panel(self, HudStyle.A_ACCENT)


## Anchors the panel to the bottom-left corner, `bottom` px above the edge.
func place_bottom_left(bottom: float) -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 28
	offset_bottom = -bottom


func sync(reader: WorldReader) -> void:
	_reader = reader
	var taken := reader.stat_cards_taken()
	_combat.text = CardGain.combat(self, reader.combat_stats())
	if taken == _shown and TranslationServer.get_locale() == _locale:
		return
	_shown = taken
	_locale = TranslationServer.get_locale()
	_title.text = tr("UI_STAT_CARDS")
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for e in taken:
		_grid.add_child(_row(e))


func _row(e: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Stat_%s" % e["id"]
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = AstralCardArt.icon(e["id"])
	icon.custom_minimum_size = Vector2(ICON, ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("separation", -2)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.text = "%s ×%d" % [tr(e["name_key"]), int(e["count"])]
	HudStyle.style_label(name_label, 17)
	name_label.add_theme_color_override("font_color", HudStyle.A_TEXT)
	var total := Label.new()
	total.name = "Total"
	total.text = StatCardRow.total_line(self, e)
	HudStyle.style_label(total, 16)
	total.add_theme_color_override("font_color", HudStyle.A_DIM)
	for l: Label in [name_label, total]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(l)
	row.add_child(text)
	return row


## Rows shown (one per stat taken), for tests.
func row_count() -> int:
	var n := 0
	for c in _grid.get_children():
		if not c.is_queued_for_deletion():
			n += 1
	return n


## The row of stat card `id` (null: none), for tests.
func row_of(id: StringName) -> Control:
	for c in _grid.get_children():
		if c.name == "Stat_%s" % id and not c.is_queued_for_deletion():
			return c
	return null


## Row `id`'s name line ("Power ×2") and total line ("+24 % damage"), for tests.
func name_text(id: StringName) -> String:
	var r := row_of(id)
	return (r.find_child("Name", true, false) as Label).text if r != null else ""


func total_text(id: StringName) -> String:
	var r := row_of(id)
	return (r.find_child("Total", true, false) as Label).text if r != null else ""


func icon_of(id: StringName) -> Texture2D:
	var r := row_of(id)
	return (r.find_child("Icon", true, false) as TextureRect).texture if r != null else null
