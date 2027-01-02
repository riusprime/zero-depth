class_name EndPanel
extends MenuPanel
## Shown when the fight ends (PLAN v0.1.0 Step 5): "You died" with what killed you, or "Arena cleared". Restart has
## focus. On a run it is the run recap: "Run complete" or "You died", the floor reached, the run's time,
## kills, shards (only when the run counts them), the items you held and the killing cause.
## Ember stone: the game blurred behind, the title, recap and buttons on a stone slab.
## Its second row goes to the hub (Restart stays one press, focused first).
## In Astral (MenuPanel): the cause in Atkinson, the recap's lines quieter under it, a fading
## hairline before the rows.

signal restart_pressed
signal hub_pressed

const CAUSES := {
	WorldReader.KIND_CHARGER: "CAUSE_CHARGER",
	WorldReader.KIND_WARDEN: "CAUSE_WARDEN",
	WorldReader.KIND_NEEDLE: "CAUSE_NEEDLE",
	WorldReader.KIND_HATCHLING: "CAUSE_HATCHLING",
	WorldReader.KIND_ARC_CASTER: "CAUSE_ARC_CASTER",
	WorldReader.KIND_BOMB_DRONE: "CAUSE_BOMB_DRONE",
	WorldReader.KIND_SWARMER: "CAUSE_SWARMER",
	WorldReader.KIND_SPLITTER: "CAUSE_SPLITTER",
	WorldReader.KIND_SPLITLING: "CAUSE_SPLITTER",
	WorldReader.KIND_SHIELD_BEARER: "CAUSE_SHIELD_BEARER",
	WorldReader.KIND_MINE_LAYER: "CAUSE_MINE_LAYER",
	WorldReader.KIND_SNIPER: "CAUSE_SNIPER",
	WorldReader.KIND_LENS_DRONE: "CAUSE_LENS_DRONE",
	WorldReader.KIND_DUST_MITE: "CAUSE_DUST_MITE",  # The horde critters' touch
	WorldReader.KIND_CAVE_BAT: "CAUSE_CAVE_BAT",
	WorldReader.KIND_EMBER_FLEA: "CAUSE_EMBER_FLEA",
	WorldReader.KIND_ICE_CRAB: "CAUSE_ICE_CRAB",
	WorldReader.KIND_STAR_MOTE: "CAUSE_STAR_MOTE",
	WorldReader.KIND_VOID_MOTE: "CAUSE_VOID_MOTE",
	WorldReader.KIND_VOID_STALKER: "CAUSE_VOID_STALKER",
	WorldReader.KIND_VOID_SENTRY: "CAUSE_VOID_SENTRY",
	WorldReader.KIND_VOID_RAY: "CAUSE_VOID_RAY",
	WorldReader.KIND_VOID_BLOOM: "CAUSE_VOID_BLOOM",
	WorldReader.KIND_VOID_WEAVER: "CAUSE_VOID_WEAVER",
	WorldReader.KIND_VOID_KNIGHT: "CAUSE_VOID_KNIGHT",
	WorldReader.KIND_FAULT_REGENT: "CAUSE_ELITE_FAULT_REGENT_CRUSH",
	WorldReader.KIND_RUBBLE_WARDEN: "CAUSE_RUBBLE_WARDEN",  # The biome variants
	WorldReader.KIND_DIM_NEEDLE: "CAUSE_DIM_NEEDLE",
	WorldReader.KIND_EMBER_CHARGER: "CAUSE_EMBER_CHARGER",
	WorldReader.KIND_FROST_CHARGER: "CAUSE_FROST_CHARGER",
	WorldReader.KIND_SPLIT_SNIPER: "CAUSE_SPLIT_SNIPER",
	WorldReader.KIND_WIRE_WEAVER: "CAUSE_WIRE_WEAVER",  # The Ruins and Night Rocks signatures
	WorldReader.KIND_SCRAP_HOUND: "CAUSE_SCRAP_HOUND",
	WorldReader.KIND_ROCK_LURKER: "CAUSE_ROCK_LURKER",
	WorldReader.KIND_STONE_THROWER: "CAUSE_STONE_THROWER",
	WorldReader.KIND_KILN_BEETLE: "CAUSE_KILN_BEETLE",  # R5-R8
	WorldReader.KIND_CINDER_PRIEST: "CAUSE_CINDER_PRIEST",
	WorldReader.KIND_FROST_SPITTER: "CAUSE_FROST_SPITTER",
	WorldReader.KIND_GLACIER_TURTLE: "CAUSE_GLACIER_TURTLE",
	WorldReader.KIND_STAR_WARPER: "CAUSE_STAR_WARPER",  # The Starfall signatures
	WorldReader.KIND_GRAVITY_NODE: "CAUSE_GRAVITY_NODE",
}

## Recap keys (all optional): "floor" and "floors" (ints), "seconds" (float), "kills" (int), "shards" (int; omitted
## when the run has no shards), "items" (Array of item name keys), "routes" (each floor's route, floor 1
## first, as WorldReader.ROUTE_* ints), "threat" and "threat_peak" (ints; v0.5.0 EV), "loop" and "loops_cleared"
## (ints; the floor line says "Loop N · " past the first loop, and a line counts the loops cleared),
## "true_ending" (bool; the final boss was beaten, its line first), "fragments" and "fragments_total"
## (ints; the Rune Fragments the run banked and the profile's balance after it).
var recap := {}
var details: RunDetails
var _story: Inscription
var _switch: Button


## `cause_key`: a boss's attack line (WorldReader.killer_cause_key), used before the kind's line.
func _init(
	won: bool, killer_kind: int, cause_key: StringName = &"", p_recap: Dictionary = {}
) -> void:
	super()  # In Astral (MenuPanel)
	name = "EndPanel"
	recap = p_recap
	add_backdrop()
	var title := "UI_YOU_DIED"
	if won:
		title = "UI_RUN_COMPLETE" if not recap.is_empty() else "UI_ARENA_CLEARED"
	add_title(title).name = "Title"
	if not won:
		var key: String = (
			String(cause_key)
			if not String(cause_key).is_empty()
			else CAUSES.get(killer_kind, "CAUSE_UNKNOWN")
		)
		var cause := _line("Cause", key, 26)
		cause.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	if not recap.is_empty():
		_add_recap()
	if recap.has("journey"):
		details = RunDetails.new(recap)
		add_child(details)
	if recap.has("inscription"):
		_story = Inscription.new(recap["inscription"])
		add_child(_story)
	var gap := AstralMenu.LeftRule.new(40.0, 0.35)
	gap.name = "RowsRule"
	box.add_child(gap)
	add_button("UI_RESTART", func() -> void: restart_pressed.emit()).name = "Restart"
	add_button("UI_TO_HUB", func() -> void: hub_pressed.emit()).name = "Hub"  # v0.9.0 HB
	if details != null:
		if _story != null:
			_switch = add_button("UI_RECAP_STORY", _switch_page)
			_story.hide()
		ready.connect(_connect_readers, CONNECT_ONE_SHOT)
		resized.connect(_layout_pages)
		slab.resized.connect(_layout_pages)
	add_hint("UI_MENU_HINT")


func _connect_readers() -> void:
	details.link_actions(box.get_node("Restart"), box.get_node("Hub"))
	_layout_pages()


func _switch_page() -> void:
	details.visible = not details.visible
	_story.visible = not details.visible
	_switch.text = "UI_RECAP_STORY" if details.visible else "UI_RECAP_BUILD_TITLE"
	_layout_pages()


func _layout_pages() -> void:
	if not is_inside_tree() or size.x < 1:
		return
	var left_w := maxf(530, slab.size.x)
	var width := left_w + RunDetails.PAGE.x + 98
	var span := minf(1.14, (size.x - 98) / width)
	details.fit_height((size.y - 82) / maxf(span, 0.1))
	var height := maxf(details.size.y, slab.size.y)
	var factor := minf(span, (size.y - 36) / height)
	factor = maxf(0.1, factor)
	slab.pivot_offset = Vector2(0, slab.size.y * 0.5)
	slab.scale = Vector2.ONE * factor
	var left := (size.x - width * factor) * 0.5
	slab.offset_left = left
	details.scale = slab.scale
	details.position = Vector2(
		left + factor * (left_w + 98), (size.y - factor * details.size.y) * 0.5
	)
	if _story != null:
		_story.pivot_offset = _story.size * 0.5
		_story.scale = slab.scale
		_story.position = details.position + (details.size * factor - _story.size) * 0.5


## The recap's text lines, by node name (tests and the shot script read them).
func recap_line(line_name: String) -> String:
	if line_name == "Items" and recap.has("build"):
		return (
			tr("UI_RECAP_BUILD_TITLE") if not recap["build"].is_empty() else tr("UI_RECAP_NO_ITEMS")
		)
	if line_name == "Route" and recap.has("journey"):
		return tr("UI_RECAP_ROUTE_TITLE")
	var l := box.find_child(line_name, false, false) as Label
	return l.text if l != null else ""


func _add_recap() -> void:
	if recap.has("soul"):
		var soul: Dictionary = recap.soul
		var text := tr(SoulStyle.title(soul.id))
		if soul.spent:
			text += "   ·   " + tr("SOUL_SPENT")
		HudStyle.font_color(_line("Soul", text, 20), SoulStyle.color(soul.id))
	if bool(recap.get("true_ending", false)):  # The final boss beaten
		_line("TrueEnding", tr("UI_RECAP_TRUE_ENDING"), 24)
	if recap.has("floor"):
		_line(
			"Floor",
			(
				Hud.loop_prefix(self, int(recap.get("loop", 1)))
				+ tr("UI_RECAP_FLOOR") % [recap["floor"], recap.get("floors", recap["floor"])]
			)
		)
	var looped := clampi(int(recap.get("loop", 1)) - 1, 0, 3)  # The loops that eased the fight
	if looped >= 1 and (not recap.has("journey") or recap.get("final_reached", false)):
		_line("Looped", tr("RUN_SUMMARY_LOOPED") % looped)
	if recap.has("loops_cleared"):  # The Ascension loop
		_line("Loops", tr("UI_RECAP_LOOPS") % recap["loops_cleared"])
	if bool(recap.get("record_loop", false)):  # This run set the weapon's deepest loop
		_line("RecordLoop", tr("UI_RECAP_RECORD_LOOP") % int(recap.get("loop", 1)))
	if bool(recap.get("record_time", false)):  # and its fastest true ending
		_line("RecordTime", tr("UI_RECAP_RECORD_TIME"))
	if not (recap.get("rules", PackedStringArray()) as PackedStringArray).is_empty():  # v0.10.5 O5b
		var names := PackedStringArray()
		for k: String in recap["rules"]:
			names.append(tr(k))
		_line("Rules", tr("UI_RECAP_RULES") % " · ".join(names), 20)
	if recap.has("seconds"):
		var secs := int(recap["seconds"])
		_line("Time", tr("UI_RECAP_TIME") % [secs / 60, secs % 60])
	if recap.has("kills"):
		_line("Kills", tr("UI_RECAP_KILLS") % recap["kills"])
	if recap.has("damage_dealt"):
		_line("Dealt", tr("UI_RECAP_DEALT") % _number(int(recap.damage_dealt)))
		_line("Taken", tr("UI_RECAP_TAKEN") % _number(int(recap.damage_taken)))
		if recap.get("partial_tally", false):
			_line("PartialTally", tr("UI_RECAP_PARTIAL"), 20)
	if recap.has("shards"):
		_line("Shards", tr("UI_RECAP_SHARDS") % recap["shards"])
	if recap.has("fragments"):  # Banked when the run ended
		_line(
			"Fragments",
			(
				tr("UI_RECAP_FRAGMENTS")
				% [recap["fragments"], recap.get("fragments_total", recap["fragments"])]
			)
		)
		var bonus := int(recap.get("loop_bonus_permille", 1000))  # More fragments a loop
		if bonus > 1000:
			_line("LoopBonus", tr("UI_RECAP_LOOP_BONUS") % ("%.1f" % (bonus / 1000.0)), 20)
	if recap.has("routes") and not recap.has("journey"):
		_line("Route", tr("UI_RECAP_ROUTE") % route_text(self, recap["routes"]))
	if recap.has("threat"):  # Threat T now and the run's peak
		_line(
			"Threat",
			tr("UI_RECAP_THREAT") % [recap["threat"], recap.get("threat_peak", recap["threat"])]
		)
	if recap.has("items") and not recap.has("build"):
		var names := PackedStringArray()
		for k in recap["items"]:
			names.append(tr(k))
		var text := (
			tr("UI_RECAP_ITEMS") % ", ".join(names)
			if not names.is_empty()
			else tr("UI_RECAP_NO_ITEMS")
		)
		var l := _line("Items", text, 20)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(560, 0)


## The route per floor, translated through `ci`: "Normal → Deep → Normal".
static func route_text(ci: Object, routes: Variant) -> String:
	var names := PackedStringArray()
	for r: int in routes:
		names.append(ci.tr("ROUTE_DEEP" if r == WorldReader.ROUTE_DEEP else "ROUTE_NORMAL"))
	return " → ".join(names)


func _line(line_name: String, text: String, font_size: int = 24) -> Label:
	var l := Label.new()
	l.name = line_name
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", font_size)
	# The cause (26) bright, the recap (24) in body text, the small lines (20) dim.
	match font_size:
		26:
			AstralMenu.body(l, 24, AstralCardArt.TEXT)
		24:
			AstralMenu.body(l, 21, Color(AstralCardArt.TEXT, 0.91))
		_:
			AstralMenu.body(l, 18, AstralCardArt.DIM)
	if (
		line_name
		in ["Rules", "Cause", "TrueEnding", "RecordLoop", "LoopBonus", "Fragments", "PartialTally"]
	):
		l.custom_minimum_size.x = 530
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l


## A narrow non-breaking space keeps long damage totals legible in both locales.
static func _number(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, "\u202f")
	return s


## A quiet facing page. It takes no focus and adds no steps to Restart.
class Inscription:
	extends VBoxContainer
	const W := 474.0
	var index: int

	func _init(entry: Dictionary) -> void:
		name = "Inscription"
		index = CodexStore.LEDGER.find(entry["id"])
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_CENTER)
		anchor_left = 0.72
		anchor_right = 0.72
		offset_left = -W * 0.5
		offset_right = W * 0.5
		grow_vertical = Control.GROW_DIRECTION_BOTH
		add_theme_constant_override("separation", 14)
		var mark := Control.new()
		mark.custom_minimum_size.y = 84
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.draw.connect(_mark.bind(mark))
		add_child(mark)
		var head := _label("Ledger", tr("UI_MASON_LEDGER"))
		AstralMenu.caps(head, 19, HudStyle.A_HEAT, 600, 0.14)
		var body := _label("Passage", tr(entry["desc_key"]))
		AstralMenu.body(body, 23, HudStyle.A_TEXT)
		body.add_theme_constant_override("line_spacing", 4)
		var found := tr("UI_LEDGER_FOUND") % [index + 1, CodexStore.LEDGER.size()]
		AstralMenu.body(_label("Archive", found), 16, HudStyle.A_ACCENT)

	func _label(id: String, words: String) -> Label:
		var label := Label.new()
		label.name = id
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = W
		label.text = words
		add_child(label)
		return label

	func _mark(mark: Control) -> void:
		var c := mark.size * 0.5
		var ink := Color(HudStyle.A_ACCENT, 0.55)
		AstralChrome.dia(mark, c, 38, ink, Color(HudStyle.A_INK, 0.4))
		AstralHudParts.rune(mark, index, c, 35, HudStyle.A_HEAT, 2.0)
		for side: int in [-1, 1]:
			var d := Vector2.RIGHT * side
			mark.draw_line(c + d * 47, c + d * 136, ink, 1)
			AstralChrome.dia(mark, c + d * 144, 3, ink, ink)
