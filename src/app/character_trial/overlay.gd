extends CanvasLayer
## Local A/B test. Count simulation ticks, including recovery between waves.
## Keep best times for both arena variants until the playtest closes.

const Hunt := preload("hunt.gd")
const Parts := preload("workshop.gd")
const Trial := preload("world.gd")
const NAMES := ["Summoner", "Workshop"]
const ROLES := ["SUMMONER", "ENGINEER"]
const COLORS := [Color("#61E2FF"), Color("#FFB35F"), Color("#68F5CD")]
const PALE := Color("#DEEBFF")
const MUTED := Color("#A6B8D7")
const INK := Color("#091121F0")
const CONTROLS := [
	"E recalls both spirits. Six hits call the guardian.\nQ lures enemies. Press Q again to swap with the decoy.",
	"E rolls a bomb. Tap to blast. Dash near machines to repair.\nQ blocks shots. Press Q again to ram enemies.",
]
const PAD := [
	"X recalls both spirits. Six hits call the guardian.\nLT lures enemies. Press LT again to swap with the decoy.",
	"X rolls a bomb. Tap to blast. Dash near machines to repair.\nLT blocks shots. Press LT again to ram enemies.",
]
var reader: WorldReader
var model_label := ""
var _top: Label
var _right: Label
var _skills := AbilitySquares.new()

var _tip: Label
var _menu: Panel
var _heading: Label
var _description: Label
var _choice: Label
var _keys: Label
var _record: Label
var _prompt: Label
var _health: ColorRect
var _heat: ColorRect
var _shroud: ColorRect
var _mode := 0
var _row: Panel
var _names: Array[Label] = []
var _cover: ColorRect
var _progress: Label


func _panel(parent: Node, anchor: Vector2, offset: Vector2, size: Vector2) -> Panel:
	var rect := Panel.new()
	parent.add_child(rect)
	rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rect.anchor_left = anchor.x
	rect.anchor_top = anchor.y
	rect.anchor_right = anchor.x
	rect.anchor_bottom = anchor.y
	rect.position = offset + get_viewport().get_visible_rect().size * anchor
	rect.size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.set_corner_radius_all(10)
	style.border_color = Color("#405574")
	style.set_border_width_all(1)
	rect.add_theme_stylebox_override("panel", style)
	return rect


func _label(parent: Control, x: float, y: float, sz: int, col: Color, width := 0) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(x, y)
	label.add_theme_font_size_override("font_size", sz)
	label.add_theme_color_override("font_color", col)
	if width > 0:
		label.size.x = width
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _bar(parent: Control, y: float, col: Color) -> ColorRect:
	var strip := ColorRect.new()
	strip.color = Color("#253855")
	strip.position = Vector2(22, y)
	strip.size = Vector2(320, 8)
	parent.add_child(strip)
	var fill := ColorRect.new()
	strip.add_child(fill)
	fill.color = col
	fill.size = strip.size
	return fill


func _ready() -> void:
	layer = 30
	_row = _panel(self, Vector2(0.5, 0), Vector2(-385, 30), Vector2(770, 78))
	for i in 3:
		_names.append(_label(_row, 12 + i * 249, 10, 19, PALE, 249))
	var hint := _label(_row, 0, 43, 16, MUTED, 770)
	hint.name = "Hint"
	var left := _panel(self, Vector2.ZERO, Vector2(34, 30), Vector2(365, 104))
	_top = _label(left, 22, 10, 21, PALE)
	_health = _bar(left, 54, Color("#5CE4AE"))
	_heat = _bar(left, 75, Color("#FF9647"))
	var info := _panel(self, Vector2(1, 0), Vector2(-485, 30), Vector2(451, 95))
	_right = _label(info, 0, 13, 22, PALE, 451)
	_tip = _label(info, 0, 51, 17, MUTED, 451)
	add_child(_skills)
	_skills.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shroud = ColorRect.new()
	_shroud.color = Color("#05091D72")
	add_child(_shroud)
	_shroud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu = _panel(self, Vector2(0.5, 0.5), Vector2(-474, -248), Vector2(948, 496))
	_choice = _label(_menu, 0, 35, 20, MUTED, 948)
	_heading = _label(_menu, 0, 79, 48, PALE, 948)
	_description = _label(_menu, 0, 172, 23, PALE, 948)
	_record = _label(_menu, 0, 281, 18, MUTED, 948)
	_keys = _label(_menu, 0, 344, 20, PALE, 948)
	_prompt = _label(_menu, 0, 418, 23, PALE, 948)


func loading(kit: int) -> void:
	if _cover == null:
		_cover = ColorRect.new()
		_cover.color = Color("#0A1020")
		add_child(_cover)
		_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_progress = _label(_cover, 0, 0, 26, PALE, 500)
		_progress.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_progress.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cover.show()
	_mode = kit
	_progress.modulate = COLORS[_mode]


func _process(_delta: float) -> void:
	if _cover != null and _cover.visible:
		var count := int(Time.get_ticks_msec() / 320) % 4
		_progress.text = "Loading   /   " + NAMES[_mode] + ".".repeat(count)


func _loadout(w: Trial, pad: bool) -> void:
	_row.visible = true
	if not _row.visible:
		return
	var spirit := w.mode == Trial.Kit.CRESCENT
	var build := w.machine.upgrades
	var row := w.hunt.parts if spirit else build.parts
	var data: GDScript = Hunt if spirit else Parts
	for i in 3:
		var name_label := _names[i]
		if i < row.size():
			var id := row[i]
			var active := not spirit and w.tick - build.last_trigger[id] < 15
			var count := "" if spirit else "  %d" % build.triggers[id]
			name_label.text = "%s  %s%s" % ["+" if active else str(i + 1), data.NAMES[id], count]
			name_label.modulate = Color.WHITE if active else Color(data.COLORS[id])
		else:
			name_label.text = "—"
			name_label.modulate = MUTED
	var hint := "LB   Forms" if pad else "Tab   Forms"
	if w.gauntlet:
		hint = "Six-wave draft"
	var form := model_label
	if form.is_empty():
		form = data.FORMS[w.hunt.form if spirit else w.machine.form]
	else:
		hint = "LB   Next" if pad else "Tab   Next"
	var label := _row.get_node("Hint") as Label
	var status := hint
	if w.next_wave > 0:
		status = "Next wave in %.1f s" % ((w.next_wave - w.tick) / 60.0)
	if Heat.stalled(w):
		status = "Overheated"
	label.text = "%s     /     %s" % [form, status]


func sync(w: Trial, paused: bool, best: Dictionary, pad: bool) -> void:
	_cover.hide()
	_loadout(w, pad)
	_mode = w.mode
	var tint: Color = COLORS[_mode]
	var hp := w.actors.hp[0]
	var heat := Heat.points(w)
	_health.size.x = 320.0 * maxi(0, hp) / w.actors.max_hp[0]
	_heat.size.x = 3.2 * heat
	_top.text = "%s     %d HP     %d°" % [NAMES[_mode], hp, heat]
	_top.modulate = tint
	var stage := "Gatekeeper" if w.solo else "Wave %d / %d" % [maxi(w.wave, 1), w.wave_count()]
	if w.solo and w.boss_alive():
		var boss := w.actors.index_of(w.boss_id)
		var percent := ceili(100.0 * w.actors.hp[boss] / w.actors.max_hp[boss])
		stage = "Shielded" if w.actors.invuln[boss] > 0 else "Boss %d%%" % percent
	_right.text = "%s      %05.1f s      %d DMG" % [stage, w.tick / 60.0, w.hits]
	_tip.text = (
		"Start    Pause    /    Y    Retry"
		if pad
		else "Esc    Pause     /     R    Retry     /     B    Change room"
	)
	_skills.pad_active = pad
	_skills.sync(reader, w.status())
	_menu.visible = paused
	_shroud.visible = paused
	if not paused:
		return
	var finished := w.complete or w.player_dead()
	var result := "Cleared" if w.complete else "Down"
	_heading.text = "%s    %.1f s" % [result, w.tick / 60.0] if finished else NAMES[_mode]
	_choice.text = (
		"CHARACTER TRIALS      /      %s      /      %s"
		% [ROLES[_mode], "DRAFT" if w.gauntlet else ("BOSS" if w.solo else "BREACH")]
	)
	_description.text = PAD[_mode] if pad else CONTROLS[_mode]
	var times := PackedStringArray()
	for i in 2:
		var key := w.record_key(i)
		var record := "%.1fs" % (best[key] / 60.0) if best.has(key) else "—"
		times.append("%s   %s" % [NAMES[i], record])
	_record.text = "BEST    /    " + "       ".join(times)
	if not times.is_empty():
		var record := times[w.mode]
		var line := "Six-wave draft" if w.gauntlet else ("LB   Forms" if pad else "Tab   Forms")
		if not model_label.is_empty():
			line = model_label
		_record.text = "%s       /       Best with these parts    %s" % [line, record]
	_keys.text = (
		"D-pad    Change kit       •       Back    Change room       •       Y    Retry"
		if pad
		else "1    Summoner       2    Workshop       B    Change room"
	)
	if not model_label.is_empty():
		_keys.text = (
			"D-pad    Models       •       Back    Change room       •       Y    Retry"
			if pad
			else "1–9, 0   Models     Tab   All 15       B    Change room"
		)
	var verb := "Retry" if finished else ("Resume" if w.tick > 0 else "Start")
	_prompt.text = ("A    /    " if pad else "Enter    /    ") + verb
	_prompt.modulate = tint
	_heading.modulate = tint
