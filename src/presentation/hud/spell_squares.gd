class_name SpellSquares
extends Control
## The spell slots,
## four small squares right-aligned just above the ability squares (AbilitySquares). Each held slot shows its
## spell's painted card image with an elemental rim. A dark cooldown wedge sweeps clockwise
## over the part still cooling, and the tick it casts the square flashes white for FLASH_SECONDS. An empty slot is a dim
## outline. Hidden until the run holds a spell. Reads WorldReader.spells() only (EI-07).

const SIDE := 40.0
const GAP := 6.0
const PLATE := Color("#1A1D24", 0.88)
const EMPTY := Color("#C8CCD4", 0.18)
const COVER := Color(0, 0, 0, 0.62)
const FLASH_SECONDS := 0.25
const FLASH_ALPHA := 0.6

## This row's bottom edge above the screen's (CornerStack sets it).
var bottom_lift := 0.0
## Per-view illustrations can match a painted reward card in this game mode.
var artwork: Dictionary[StringName, Texture2D] = {}
var _slots: Array = []
var _max := 4
## Per slot: the last cast tick seen, and the flash left (s).
var _cast_seen: Array[int] = []
var _flash: Array[float] = []
var _synced_tick := -1
var _plates: Dictionary[Color, StyleBoxFlat] = {}
var _empty: StyleBoxFlat
var _front := Control.new()


func _init() -> void:
	name = "SpellSquares"
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_paint_front)
	add_child(_front)
	resized.connect(_front.queue_redraw)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	visible = false


func _process(delta: float) -> void:
	var any := false
	for k in _flash.size():
		if _flash[k] > 0.0:
			_flash[k] = maxf(0.0, _flash[k] - delta)
			any = true
	if any:
		_front.queue_redraw()


## Redraws only when a slot's look changed (a held, ready row draws nothing a tick).
func sync(reader: WorldReader) -> void:
	var sp := reader.spells()
	# Multiple physics ticks can pass between HUD draws. Include every new
	# cast since the last draw, even when the first cast follows a card pick.
	# Opening the HUD on an existing save must not replay old flashes.
	var tick := int(sp["tick"])
	var since := _synced_tick if _synced_tick >= 0 and _synced_tick <= tick else tick - 2
	_synced_tick = tick
	var old := _slots
	var old_max := _max
	_slots = sp["slots"]
	_max = maxi(int(sp["max"]), _slots.size())
	if _cast_seen.size() != _max:
		_cast_seen.resize(_max)
		_flash.resize(_max)
		for k in _max:
			_cast_seen[k] = -1
			_flash[k] = 0.0
	for k in _slots.size():
		var cast := int((_slots[k] as Dictionary)["cast_tick"])
		if cast >= 0 and cast != _cast_seen[k]:
			if cast >= since:
				_flash[k] = 0.0 if ViewPrefs.reduced_motion else FLASH_SECONDS
			_cast_seen[k] = cast
	visible = not _slots.is_empty()
	if old == _slots and _max == old_max:
		return
	_front.queue_redraw()
	if old_max != _max or _icons_changed(old):
		queue_redraw()


func _icons_changed(old: Array) -> bool:
	if old.size() != _slots.size():
		return true
	for k in _slots.size():
		var before: Dictionary = old[k]
		var after: Dictionary = _slots[k]
		if before.id != after.id or before.element != after.element:
			return true
		if (before.cooldown > 0) != (after.cooldown > 0):
			return true
	return false


## The squares shown (tests): the slot count.
func slot_count() -> int:
	return _max if visible else 0


## Slot k's spell id (&"": empty).
func spell_id(k: int) -> StringName:
	return (_slots[k] as Dictionary)["id"] if k < _slots.size() else &""


## Slot k's sweep: the share of its cooldown still to run (0 ready, 1 just cast).
func sweep(k: int) -> float:
	if k >= _slots.size():
		return 0.0
	var s: Dictionary = _slots[k]
	return clampf(float(s["cooldown"]) / float(maxi(1, int(s["cooldown_total"]))), 0.0, 1.0)


## Slot k flashes now (its cast).
func flashing(k: int) -> bool:
	return k < _flash.size() and _flash[k] > 0.0


## The row's height (CornerStack).
func row_height() -> float:
	return SIDE if visible else 0.0


func set_bottom_lift(v: float) -> void:
	if not is_equal_approx(v, bottom_lift):
		bottom_lift = v
		queue_redraw()
		_front.queue_redraw()


func rect_of(k: int) -> Rect2:
	var total := _max * SIDE + maxi(0, _max - 1) * GAP
	var x0 := size.x - AbilitySquares.MARGIN_RIGHT - total
	var y := size.y - bottom_lift - SIDE
	return Rect2(Vector2(x0 + k * (SIDE + GAP), y), Vector2(SIDE, SIDE))


## The control fills the window for anchoring. Only these pixels need a cached texture.
func drawn_rect() -> Rect2:
	if _max <= 0:
		return Rect2()
	var row := rect_of(0).merge(rect_of(_max - 1))
	return Rect2(global_position + row.position, row.size)


func _plate(tint: Color, empty := false) -> StyleBoxFlat:
	if empty and _empty != null:
		return _empty
	if not empty and _plates.has(tint):
		return _plates[tint]
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PLATE, 0.4) if empty else PLATE
	box.border_color = tint
	box.set_border_width_all(1 if empty else 2)
	box.set_corner_radius_all(3)
	if empty:
		_empty = box
	else:
		_plates[tint] = box
	return box


func _draw() -> void:
	for k in _max:
		var r := rect_of(k)
		if k >= _slots.size():
			draw_style_box(_plate(EMPTY, true), r)
			continue
		var s: Dictionary = _slots[k]
		var c := SpellLooks.color(int(s["element"]))
		var share := sweep(k)
		draw_style_box(_plate(c if share <= 0.0 else Color(c, 0.45)), r)
		var texture := slot_art(s["id"])
		if texture != null:
			draw_texture_rect(texture, r.grow(-2.0), false)
		else:
			SpellLooks.draw_icon(self, s["id"], r.grow(-r.size.x * 0.2), c)


func slot_art(id: StringName) -> Texture2D:
	# Character trials can supply a purpose-built atlas. Campaign spells use
	# the very same cached resource as the altar, shop and final build.
	if artwork.get(id) != null:
		return artwork[id]
	return AstralCardArt.icon(id) if AstralCardArt.has_icon(id) else null


## Draw the changing sweep above the icon, and the level above both. A cooldown
## step leaves the painted spell and the rounded frame in the base item's buffer.
func _paint_front() -> void:
	for k in _slots.size():
		var s: Dictionary = _slots[k]
		var r := rect_of(k)
		var share := sweep(k)
		if share > 0.0:
			for p in wedge(r.grow(-2.0), share):
				_front.draw_colored_polygon(p, COVER)
		if flashing(k):
			_front.draw_rect(r, Color(1, 1, 1, FLASH_ALPHA * _flash[k] / FLASH_SECONDS))
		if int(s["level"]) > 1:
			_front.draw_string(
				ThemeDB.fallback_font,
				r.position + Vector2(r.size.x - 11.0, r.size.y - 3.0),
				str(int(s["level"])),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				12,
				Color.WHITE
			)


## The outer edge of the old fan always lies beyond the square. Walk the clockwise
## perimeter from the moving ray to twelve o'clock, keeping only the corners in between.
static func wedge(r: Rect2, share: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if share <= 0.0 or not r.has_area():
		return out
	var tright := Vector2(r.end.x, r.position.y)
	var bleft := Vector2(r.position.x, r.end.y)
	if share >= 1.0:
		out.append(PackedVector2Array([r.position, tright, r.end, bleft]))
		return out
	var o := r.get_center()
	var half := r.size * 0.5
	var start := TAU * (1.0 - share)
	var d := Vector2(sin(start), -cos(start))
	var edge := o + d / maxf(absf(d.x) / half.x, absf(d.y) / half.y)
	var corner := atan2(half.x, half.y)
	var fan := PackedVector2Array([o, edge])
	if start < corner and not edge.is_equal_approx(tright):
		fan.append(tright)
	if start < PI - corner and not edge.is_equal_approx(r.end):
		fan.append(r.end)
	if start < PI + corner and not edge.is_equal_approx(bleft):
		fan.append(bleft)
	if start < TAU - corner and not edge.is_equal_approx(r.position):
		fan.append(r.position)
	fan.append(Vector2(o.x, r.position.y))
	out.append(fan)
	return out
