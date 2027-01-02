class_name ArchivePage
extends HBoxContainer
## v0.9.0 CL (owner: "collectibles are fine"; COLLECTIBLES.md, P4 "Yes, with the shelf name only, no hint"; PLAN W39,
## W43): the Codex's Collectibles page, the Rune Archive's shelves (Stone, Sealed, Crown, Hub), each a row of niches
## (ArchiveTile) with how many are found. Beside them the focused one: found, its name, its shelf and its lore line;
## not found, "?" and the shelf's name, no hint. A completed archive also can summon Little Echo.

var defs: Array[CollectibleDefinition] = []
var found: Array[bool] = []
var tiles: Array[ArchiveTile] = []
## Where "up" goes from the first shelf (the page's tab).
var top_neighbor: Control
var name_label := Label.new()
var shelf_label := Label.new()
var lore_label := Label.new()
var _list := VBoxContainer.new()
var _shown: ArchiveTile
var _seal := Control.new()
var _companion: AstralButton


func _init(p_defs: Array[CollectibleDefinition], p_found: Array[bool]) -> void:
	name = "ArchivePage"
	defs = p_defs
	found = p_found
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 40)
	_list.name = "Shelves"
	_list.add_theme_constant_override("separation", 10)
	_list.custom_minimum_size = Vector2(7 * ArchiveTile.SIZE.x + 6 * 10, 0)
	add_child(_list)
	var panel := PanelContainer.new()
	panel.name = "Detail"
	panel.add_theme_stylebox_override("panel", AstralUi.PanelBox.new(Vector2(24, 32)))  # v0.10.5 W3-O19
	panel.custom_minimum_size = Vector2(520, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(panel)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 10)
	panel.add_child(info)
	_seal.name = "Seal"
	_seal.custom_minimum_size.y = 210
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal.draw.connect(_draw_seal)
	info.add_child(_seal)
	name_label.name = "EntryName"
	AstralUi.title(name_label, 26)  # Cinzel, small caps under it, Atkinson body
	shelf_label.name = "Shelf"
	AstralUi.caps(shelf_label, AstralUi.LABEL_SIZE)
	lore_label.name = "Lore"
	AstralUi.body(lore_label, 20)
	for l: Label in [name_label, shelf_label, lore_label]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(470, 0)
		info.add_child(l)


func offer_echo(store: CodexStore) -> void:
	if defs.is_empty() or found.count(true) != defs.size():
		return
	var info := lore_label.get_parent()
	info.add_child(AstralMenu.LeftRule.new(28))
	var title := Label.new()
	title.text = "ARCHIVE_ECHO"
	AstralMenu.caps(title, 18, HudStyle.A_HEAT)
	info.add_child(title)
	var ending := Label.new()
	ending.text = "ARCHIVE_ECHO_LINE"
	ending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	AstralMenu.body(ending, 19, HudStyle.A_TEXT)
	info.add_child(ending)
	_companion = AstralButton.new(AstralButton.Kind.PLATE, 335)
	_companion.name = "Companion"
	_companion.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_companion.pressed.connect(store.toggle_echo)
	store.echo_changed.connect(_echo_text)
	_echo_text(store.echo_enabled())
	info.add_child(_companion)


func _echo_text(enabled: bool) -> void:
	_companion.text = "ARCHIVE_ECHO_HIDE" if enabled else "ARCHIVE_ECHO_SHOW"


## How many are found ("Found 3 / 16").
func progress_text() -> String:
	return tr("UI_CODEX_FOUND") % [found.count(true), defs.size()]


## Builds the shelves (call again after the finds changed: `p_found`, or the same).
func refresh(p_found: Array[bool] = found) -> void:
	found = p_found
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	tiles.clear()
	var above: Array[ArchiveTile] = []
	for shelf: StringName in CollectibleDefinition.SHELVES:
		var here: Array[ArchiveTile] = []
		var have := 0
		for k in defs.size():
			if defs[k].shelf != shelf:
				continue
			var t := ArchiveTile.new()
			t.show_entry(defs[k], k < found.size() and found[k])
			have += 1 if t.found else 0
			here.append(t)
		if here.is_empty():
			continue
		var head := Label.new()
		head.name = "Head_%s" % shelf
		head.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		head.text = "%s   %d / %d" % [tr(CollectibleBook.SHELF_KEYS[shelf]), have, here.size()]
		AstralUi.caps(head, 15, AstralCardArt.METAL)  # Cinzel small caps
		_list.add_child(head)
		var row := HBoxContainer.new()
		row.name = "Row_%s" % shelf
		row.add_theme_constant_override("separation", 10)
		_list.add_child(row)
		for k in here.size():
			var t := here[k]
			row.add_child(t)
			t.focus_entered.connect(show_tile.bind(t))
			if above.is_empty() and top_neighbor != null:
				t.focus_neighbor_top = t.get_path_to(top_neighbor)
			elif not above.is_empty():
				t.focus_neighbor_top = t.get_path_to(above[mini(k, above.size() - 1)])
			if k == 0:
				t.focus_neighbor_left = t.get_path_to(t)
			if k == here.size() - 1:
				t.focus_neighbor_right = t.get_path_to(t)
			tiles.append(t)
		for k in above.size():
			above[k].focus_neighbor_bottom = above[k].get_path_to(here[mini(k, here.size() - 1)])
		above = here
	if not tiles.is_empty():
		show_tile(tiles[0])
		if _companion != null:
			# Right from any shelf's last find, or down from the Keystone.
			for tile in tiles:
				if tile.focus_neighbor_right == tile.get_path_to(tile):
					tile.focus_neighbor_right = tile.get_path_to(_companion)
			tiles[-1].focus_neighbor_bottom = tiles[-1].get_path_to(_companion)
			_companion.focus_neighbor_left = _companion.get_path_to(tiles[-1])


func focus_first() -> void:
	if not tiles.is_empty():
		tiles[0].grab_focus()


## The tile of collectible `id` (null when there is none).
func tile(id: StringName) -> ArchiveTile:
	for t in tiles:
		if t.def.id == id:
			return t
	return null


## The detail beside the shelves shows `t`'s collectible: found, its name, shelf and lore; else "?" and the shelf.
func show_tile(t: ArchiveTile) -> void:
	_shown = t
	_seal.queue_redraw()
	var shelf := tr(CollectibleBook.SHELF_KEYS.get(t.def.shelf, &"COLLECTIBLE_SHELF_STONE"))
	shelf_label.text = shelf
	if t.found:
		name_label.text = tr(t.def.name_key)
		lore_label.text = tr(t.def.lore_key)
	else:
		name_label.text = "?"
		lore_label.text = ""  # P4: the shelf's name only, no hint


func _draw_seal() -> void:
	if is_instance_valid(_shown):
		_shown.draw_seal(_seal, _seal.size * 0.5, 94.0)


## The collectible the detail shows (null before any).
func shown() -> ArchiveTile:
	return _shown
