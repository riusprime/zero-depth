class_name AbilitySquares
extends Control
## The four ability squares, bottom right (v0.9.5 HU; owner: "the abilities with cooldown to the right, blink, dash,
## attack and L2 shot ... a bigger square that help you visualize the cooldown better", Risk of Rain's row; HM design
## A). In order: Attack, Skill, Dash, Blink (the Blade's guard takes the Blink place). A square the build does not
## have is hidden and the rest close up toward the right edge. A dark cover falls over a cooling square with the
## seconds left; a ready square has a lit border and flashes white for 0.15 s the tick it becomes ready. The binding
## glyph (the live binding of the last device used) sits in a pill at the bottom-left corner; Blink's charges at the
## top right. Reads WorldReader only (EI-07).
## UI style Astral: each square holds a round medallion instead of a box (the
## round-2 mock's): an ink disc in a silver ring with a dotted inner ring, four small stars round it while ready;
## cooling, a dark wedge over the part still cooling, a moon-blue arc outside with a diamond at its head, the seconds
## in Cinzel; the binding in a 1 px key cap under it. Same squares, same places, same reads.

const SIDE := 76.0
const GAP := 6.0
## Distance from the right and the bottom edge (px). The HP plate shares the bottom line (owner, 2026-10-26).
const MARGIN_RIGHT := 24.0
const MARGIN_BOTTOM := 20.0
const FLASH_SECONDS := 0.15
const FLASH_ALPHA := 0.45
## Under this many seconds the digits show one decimal.
const DECIMAL_BELOW := 10.0
## The PlayStation names of the pad glyphs.
const PS_NAMES := {
	"RT": "R2", "LT": "L2", "RB": "R1", "LB": "L1", "B": "○", "X": "□", "A": "×", "Y": "△"
}
## The medallion's radius inside a square (its cooldown arc runs 6 px outside it).
const A_RADIUS := 29.0
## A square's symbol -> the card icon that draws it (AstralCardArt.icon: icon_<id>).
const ICON_OF := {
	&"lunge_cleave": &"lunge_step",
	&"dash": &"kinetic_dash",
	&"skill": &"gun_backfire",
	&"scatter_blast": &"gun_backfire",
}

## True while the last device used was a gamepad (tests set it).
var pad_active := false
## This row's bottom edge above the screen's (CornerStack sets it).
var bottom_lift := MARGIN_BOTTOM
var _slots: Array[Dictionary] = []
var _hint := &""
var _flash := {}
var _was_cooling := {}
## Action -> [the inputs glyph_text read it from (the pad flag, the language, the pad's name, the action's bound
## events), its text]. A rebind replaces an action's events with new ones (InputRemap, InputDefaults, InputRebind),
## so the same events, language and pad give the same text: glyph_text runs again only when one of them changed.
var _glyphs := {}

var _plates: Array[SlotInk] = []
var _sweeps: Array[SlotInk] = []
var _faces: Array[SlotInk] = []


## Godot keeps each item's draw commands. A moving cooldown can update independently
## while the other slots and the plate underneath keep their original commands.
class SlotInk:
	extends Control
	enum Layer { PLATE, SWEEP, FACE }
	var row: AbilitySquares
	var slot: int
	var layer: Layer

	func _init(owner_row: AbilitySquares, index: int, part: Layer) -> void:
		row = owner_row
		slot = index
		layer = part
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if slot >= row._slots.size():
			return
		var r := row._rect_of(slot)
		var data := row._slots[slot]
		var c := (r.get_center() - Vector2(0, 5)).round()
		match layer:
			Layer.PLATE:
				AstralHudParts.medallion_base(self, c, A_RADIUS, not data.cooling)
			Layer.SWEEP:
				if data.cooling:
					AstralHudParts.medallion_sweep(self, c, A_RADIUS, float(data.share))
			Layer.FACE:
				row._medallion(self, r, data)


func _init() -> void:
	resized.connect(_redraw_row)
	name = "AbilitySquares"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pad_active = not Input.get_connected_joypads().is_empty()
	visible = false


func _input(event: InputEvent) -> void:
	var was := pad_active
	pad_active = pad_after(event, pad_active)
	if pad_active != was:
		_redraw_row()


## Whether the pad is the device in use after `event` (a key or mouse event: no; a pad button or a pushed stick: yes).
static func pad_after(event: InputEvent, was: bool) -> bool:
	if event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventKey:
		return false
	if (
		event is InputEventJoypadButton
		or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3)
	):
		return true
	return was


func _process(delta: float) -> void:
	if _flash.is_empty():
		return
	for id: StringName in _flash.keys():
		_flash[id] = maxf(0.0, float(_flash[id]) - delta)
		if float(_flash[id]) <= 0.0:
			_flash.erase(id)
		for k in _slots.size():
			if _slots[k].id == id:
				_faces[k].queue_redraw()
				break


## Redraws only when a square's look changed (a ready row with no flash draws nothing a tick).
func sync(reader: WorldReader, practice: Dictionary = {}) -> void:
	var prior_hint := _hint
	_hint = &""
	var was := _slots  # The last sync's row, kept whole: this one is built in a new array (no copy)
	_slots = []
	var hero := reader.hero_status() if practice.is_empty() else practice
	if not hero.is_empty():
		_character_slots(hero)
	else:
		var blade := reader.weapon_id() == &"combo_sword"
		var lz := reader.laser_cooldown()  # The Laser's 3 s between lances fills the attack square (empty: no Laser)
		var laser := not blade and not lz.is_empty()
		_slots.append(
			_slot(
				&"attack",
				&"combo_sword" if blade else (&"gun_laser" if laser else &"pulse_gun"),
				&"primary" if blade else &"shoot",
				lz[0] if laser else 0,
				lz[1] if laser else 1
			)
		)
		var sk := reader.skill_state()
		if not sk.is_empty():
			var lunge := int(sk["kind"]) == WorldReader.SKILL_LUNGE_CLEAVE
			_slots.append(
				_slot(
					&"skill",
					&"lunge_cleave" if lunge else &"skill",
					&"skill",
					int(sk["cooldown"]),
					int(sk["cooldown_total"])
				)
			)
	_slots.append(
		_slot(&"dash", &"dash", &"dash", reader.dash_cooldown(), reader.dash_cooldown_total())
	)
	if reader.has_blink():
		var charges := 0
		var left := reader.blink_cooldown()
		for a in reader.abilities():
			if int(a["kind"]) == WorldReader.ABILITY_BLINK:
				charges = int(a["charges"])
				if a["ready"]:
					left = 0
		_slots.append(
			_slot(&"blink", &"blink", &"utility", left, reader.blink_cooldown_total(), charges)
		)
	elif reader.has_bubble():
		var b := reader.bubble()
		_slots.append(
			_slot(&"blink", &"aegis", &"utility", int(b["cooldown"]), int(b["cooldown_total"]))
		)
	for s in _slots:
		var id: StringName = s["id"]
		var cooling: bool = s["cooling"]
		if _was_cooling.get(id, false) and not cooling and not ViewPrefs.reduced_motion:
			_flash[id] = FLASH_SECONDS
		_was_cooling[id] = cooling
	visible = true
	if prior_hint != _hint or _slots.size() != was.size():
		queue_redraw()
	_update_ink(was)


func _update_ink(was: Array[Dictionary]) -> void:
	while _plates.size() < _slots.size():
		var k := _plates.size()
		_plates.append(SlotInk.new(self, k, SlotInk.Layer.PLATE))
		_sweeps.append(SlotInk.new(self, k, SlotInk.Layer.SWEEP))
		_faces.append(SlotInk.new(self, k, SlotInk.Layer.FACE))
		add_child(_plates[k])
		add_child(_sweeps[k])
		add_child(_faces[k])
	var layout := _slots.size() != was.size()
	for i in _plates.size():
		if layout:
			_plates[i].visible = i < _slots.size()
			_sweeps[i].visible = i < _slots.size()
			_faces[i].visible = i < _slots.size()
		if i >= _slots.size() or (not layout and _slots[i] == was[i]):
			continue
		var transition: bool = layout or _slots[i].cooling != was[i].cooling
		if transition:
			_plates[i].queue_redraw()
		if transition or _slots[i].share != was[i].share:
			_sweeps[i].queue_redraw()
		if transition or not _same_face(_slots[i], was[i]):
			_faces[i].queue_redraw()


## The original wedge and arcs still advance every tick. Only redraw text,
## art and the binding when their actual readout changes. Compare all extra
## character fields too, including a moving attack window or a spent charge.
static func _same_face(now: Dictionary, old: Dictionary) -> bool:
	if not now.cooling or seconds_text(now.seconds) != seconds_text(old.seconds):
		return false
	var visual := now.duplicate()
	visual.seconds = old.seconds
	visual.share = old.share
	return visual == old


func _redraw_row() -> void:
	queue_redraw()
	for i in _plates.size():
		_plates[i].queue_redraw()
		_sweeps[i].queue_redraw()
		_faces[i].queue_redraw()


func _character_slots(hero: Dictionary) -> void:
	var spirit: bool = hero.id == &"summoner"
	var attack := _slot(
		&"attack",
		hero.icon,
		&"primary",
		hero.action if spirit or hero.stock == 0 else 0,
		hero.action_total,
		hero.troop if spirit else 0
	)
	if not spirit:
		attack["pips"] = hero.stock
		attack["capacity"] = 2
		attack["cell"] = hero.cells
		if hero.stock == 1:
			attack["window"] = 1.0 - float(hero.action) / hero.action_total
	_slots.append(attack)
	var icon := &"decoy" if spirit else &"engineer_barrier"
	if hero.recast:
		icon = &"spirit_swap" if spirit else &"onrush"
	var skill := _slot(&"skill", icon, &"skill", 0 if hero.recast else hero.ready, hero.cd)
	if hero.recast:
		skill["window"] = float(hero.remaining) / hero.window
	if hero.saved > 0:
		skill["pips"] = hero.saved
		skill["capacity"] = 3
	skill["shard"] = hero.shard
	_slots.append(skill)
	if spirit:
		var recall := _slot(&"interact", &"recall", &"interact", hero.recall, hero.recall_total)
		recall["pips"] = hero.charge
		recall["capacity"] = 6
		_slots.append(recall)
	else:
		var available: bool = hero.tool_window > 0.0
		var art := &"engineer_tether" if hero.crane else &"engineer_bomb"
		if available:
			art = &"fissure" if hero.crane else &"chain_blast"
		var tool := _slot(
			&"interact", art, &"interact", 0 if available else hero.tool_cd, hero.tool_total
		)
		if available:
			tool["window"] = hero.tool_window
			_hint = &"HERO_CRANE_DROP" if hero.crane else &"HERO_BOMB_FIRE"
		elif hero.feedback in ["HERO_RIG_HIT", "HERO_RIG_WEAR", "HERO_RIG_LOST"]:
			_hint = StringName(hero.feedback)
		elif hero.cell_hint:
			_hint = &"HERO_CELL_FOUND"
		elif hero.installed:
			_hint = &"HERO_CELL_ON"
		elif hero.miss:
			_hint = &"HERO_CRANE_AIM"
		elif hero.guide:
			_hint = &"HERO_CRANE_GUIDE" if hero.crane else &"HERO_BOMB_GUIDE"
		_slots.append(tool)


func _slot(
	id: StringName, icon: StringName, action: StringName, left: int, total: int, charges := 0
) -> Dictionary:
	var share := clampf(float(left) / float(maxi(1, total)), 0.0, 1.0)
	return {
		"id": id,
		"icon": icon,
		"action": action,
		"share": share,
		"seconds": float(left) / SimTick.TICKS_PER_SECOND,
		"cooling": left > 0,
		"charges": charges,
		"glyph": _glyph(action, pad_active),
	}


func _glyph(action: StringName, pad: bool) -> String:
	var from := [
		pad,
		TranslationServer.get_locale(),
		Input.get_joy_name(0) if pad else "",
		InputMap.action_get_events(action) if InputMap.has_action(action) else [],
	]
	var kept: Array = _glyphs.get(action, [])
	if not kept.is_empty() and kept[0] == from:
		return kept[1]
	var text := glyph_text(action, pad)
	_glyphs[action] = [from, text]
	return text


## The binding name for `action` on the keyboard or the pad. A PlayStation pad's names are R2 / L2 / R1 / L1.
static func glyph_text(action: StringName, pad: bool) -> String:
	var t := InputLabels.short_text(KitHud.key_spec_for(action, pad))
	if pad and is_playstation(Input.get_joy_name(0)) and PS_NAMES.has(t):
		return PS_NAMES[t]
	return t


static func is_playstation(joy_name: String) -> bool:
	var n := joy_name.to_lower()
	for w in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if n.contains(w):
			return true
	return false


## The seconds as the square prints them: one decimal under 10 s, whole seconds above.
static func seconds_text(secs: float) -> String:
	return "%.1f" % secs if secs < DECIMAL_BELOW else str(ceili(secs))


## The row's height (CornerStack).
func row_height() -> float:
	return SIDE + (36.0 if _hint != &"" else 0.0) if visible and not _slots.is_empty() else 0.0


func set_bottom_lift(v: float) -> void:
	if not is_equal_approx(v, bottom_lift):
		bottom_lift = v
		_redraw_row()


func _rect_of(k: int) -> Rect2:
	var total := _slots.size() * SIDE + maxi(0, _slots.size() - 1) * GAP
	var x0 := size.x - MARGIN_RIGHT - total
	return Rect2(Vector2(x0 + k * (SIDE + GAP), size.y - bottom_lift - SIDE), Vector2(SIDE, SIDE))


func _draw() -> void:
	if _hint != &"":
		var y := _rect_of(0).position.y - 7
		var w := minf(480.0, size.x - 2 * MARGIN_RIGHT)
		var right := size.x - MARGIN_RIGHT
		var color := (
			Color("#89E9FF") if _hint in [&"HERO_CELL_FOUND", &"HERO_CELL_ON"] else Color("#FFDDA6")
		)
		draw_rect(Rect2(right - w, y - 28, w, 28), Color("#101525EE"))
		draw_line(Vector2(right - w, y - 28), Vector2(right, y - 28), Color(color, 0.55), 1.0)
		AstralHudParts.serif_text(
			self,
			tr(_hint),
			Vector2(right - w, y - 8),
			16,
			color,
			HORIZONTAL_ALIGNMENT_CENTER,
			w,
			0,
			600
		)


## The changing part of the slot, in front of its retained plate.
func _medallion(ink: CanvasItem, r: Rect2, s: Dictionary) -> void:
	var cooling: bool = s["cooling"]
	var c := (r.get_center() - Vector2(0, 5)).round()
	var rad := A_RADIUS
	var half := roundf(rad * 0.72)
	var tint := Color.WHITE if not cooling else Color(1, 1, 1, 0.35)
	ink.draw_texture_rect(
		AstralCardArt.icon(card_icon(s["icon"])),
		Rect2(c - Vector2.ONE * half, Vector2.ONE * half * 2.0),
		false,
		tint
	)
	if cooling:
		AstralHudParts.serif_text(
			ink,
			seconds_text(float(s["seconds"])),
			Vector2(r.position.x, c.y + 8.0),
			22,
			HudStyle.A_TEXT,
			HORIZONTAL_ALIGNMENT_CENTER,
			r.size.x,
			0,
			700
		)
	if s.get("shard", false):
		ink.draw_arc(c, rad + 1.5, 0, TAU, 48, Color("#88DCFF"), 2.5, true)
	if s.has("window"):
		ink.draw_arc(
			c, rad + 4, -PI * 0.5, -PI * 0.5 + TAU * s.window, 48, Color("#FFCE78"), 3.0, true
		)
	if s.has("capacity"):
		var full: bool = s.pips == s.capacity
		for i in s.capacity:
			var angle: float = -PI * 0.5 + (float(i) - (s.capacity - 1) * 0.5) * 0.35
			var dot := c + Vector2.from_angle(angle) * (rad + 3)
			var col := Color("#FFD77D") if full else Color("#77F5DA")
			ink.draw_circle(dot, 4.7, HudStyle.A_INK)
			ink.draw_circle(dot, 3.2, col if i < s.pips else Color("#5A617A"))
	if s.get("cell", false):
		var spot := c + Vector2(rad * 0.74, -rad * 0.74)
		ink.draw_circle(spot, 8.0, HudStyle.A_INK)
		AstralChrome.star4(ink, spot, 7.0, Color("#59E8FF"))
	var f := float(_flash.get(s["id"], 0.0))
	if f > 0.0:
		var a := f / FLASH_SECONDS
		ink.draw_circle(c, rad, Color(HudStyle.A_LINE_HI, FLASH_ALPHA * a))
		ink.draw_arc(c, rad + 1.0, 0.0, TAU, 72, Color(HudStyle.A_LINE_HI, a), 2.0, true)
	AstralHudParts.keycap(ink, s["glyph"], Vector2(c.x, r.end.y - 1.0))
	if int(s["charges"]) > 1:
		var cc := c + Vector2(rad * 0.74, -rad * 0.74)
		ink.draw_circle(cc, 10.0, Color(HudStyle.A_INK, 0.92))
		ink.draw_arc(cc, 10.0, 0.0, TAU, 32, HudStyle.A_METAL, 1.0, true)
		AstralHudParts.serif_text(
			ink,
			str(s["charges"]),
			cc + Vector2(-10, 5),
			14,
			HudStyle.A_TEXT,
			HORIZONTAL_ALIGNMENT_CENTER,
			20,
			0,
			700
		)


## The clockwise wedge (the Vent plate's cooldown) on any canvas item.
static func draw_sweep(item: CanvasItem, r: Rect2, share: float) -> void:
	var c := r.get_center()
	var rad := r.size.length() * 0.5
	var pts := PackedVector2Array([c])
	var steps := maxi(2, int(ceil(share * 24.0)))
	for k in steps + 1:
		var a := -PI * 0.5 + TAU * share * k / steps
		var p := c + Vector2(cos(a), sin(a)) * rad
		pts.append(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))
	item.draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.62))


# --- Reads (tests) ------------------------------------------------------------------------------------------
## The shown squares' ids, in order.
func shown() -> Array[StringName]:
	var out: Array[StringName] = []
	for s in _slots:
		out.append(s["id"])
	return out


func slot_of(id: StringName) -> Dictionary:
	for s in _slots:
		if s["id"] == id:
			return s
	return {}


## The cooldown cover's height in px for `id` (0 when ready).
func cover_height(id: StringName) -> float:
	var s := slot_of(id)
	return 0.0 if s.is_empty() or not s["cooling"] else (SIDE - 4.0) * float(s["share"])


func flashing(id: StringName) -> bool:
	return float(_flash.get(id, 0.0)) > 0.0


## The global rect of square `id` (card flights land there); an empty rect when it is not shown.
func rect_of(id: StringName) -> Rect2:
	for k in _slots.size():
		if _slots[k]["id"] == id:
			var r := _rect_of(k)
			return Rect2(r.position + global_position, r.size)
	return Rect2()


## Where the squares draw (global px): their rects (the arcs, stars and key caps reach a few px past them; HudStill
## adds its margin).
func drawn_rect() -> Rect2:
	var out := Rect2()
	for k in _slots.size():
		var r := _rect_of(k)
		out = r if k == 0 else out.merge(r)
	if _hint != &"" and not _slots.is_empty():
		var w := minf(480.0, size.x - 2 * MARGIN_RIGHT)
		var top := _rect_of(0).position.y - 35.0
		out = out.merge(Rect2(size.x - MARGIN_RIGHT - w, top, w, 28.0))
	return Rect2(out.position + global_position, out.size)


## Blink's charge count is printed in the corner circle only above one.
func charges_shown(id: StringName) -> bool:
	return int(slot_of(id).get("charges", 0)) > 1


## The card icon (the set the item row and the cards use) of a square's symbol. A symbol the set has no icon for
## (the Gun's Scatter Blast) falls back to icon_unknown until the owner draws one.
static func card_icon(id: StringName) -> StringName:
	return ICON_OF.get(id, id)
