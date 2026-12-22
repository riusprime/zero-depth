class_name HeatMeter
extends Control
## The Overclock heat meter (v0.3.0 PLAN L18; v0.3.5 F2, owner: "the overclock heat should be an straight bar, way
## more minimalistic"). A thin straight bar at the bottom centre of the HUD, filling left to right; no frame, no
## segments, colour carries the state:
## - the fill takes the heat colour of the current heat (cool steel, amber Hot, red-orange Overclock, white-hot);
## - two small ticks mark the Hot and Overclock thresholds and a short red cap marks the overheat end, all placed
##   from the sim's heat table (WorldReader.heat_state), never from numbers of their own;
## - crossing a threshold brightens the fill, and the final vent window lights the cap before a stall.
## - overheated, the whole bar pulses red while the stall lasts;
## - a small word over the bar's left end names the zone, and "VENT: DASH" shows over its middle while a dash (or
##   blink) would vent.
## Reads WorldReader.heat_state() only (EI-07); hidden when the world has no heat.
## UI style Astral: no slab: a slim bar (an ink bed in a hairline frame), the fill
## a 3 px line in Astral's warm tones (silver cool, the muted amber Hot, amber leaning rose in Overclock, rose-red
## overheated), the thresholds as 1 px ticks, a small diamond at the overheat end, the zone's word in letter-spaced
## Cinzel over the bar's left end and "VENT READY" over its right end while venting would blast. Same marks and reads.

const SIZE := Vector2(420, 46)
## The bar's inset from the meter's sides (px).
const PAD := 16.0
## The bar's thickness and the ticks' / cap's height (px).
const BAR_H := 5.0
const TICK_H := 11.0
const FLASH_S := 0.45
## Highlight the same interval in which the sim refunds a dash.
var teaching := false:
	set(value):
		if teaching != value:
			teaching = value
			queue_redraw()

var _s := {}
var _blink := false
var _flash := 0.0
var _last_tier_tick := -2
var _last_tier := 0
var _last_overheat := -1
var _t := 0.0
## What the last draw showed (look_key), so a tick or a frame that changes nothing on screen draws nothing.
var _drawn_key := []


func _init() -> void:
	name = "HeatMeter"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = -SIZE.y - 22.0
	offset_bottom = -22.0
	custom_minimum_size = SIZE
	visible = false


func sync(reader: WorldReader) -> void:
	_s = reader.heat_state()
	_blink = reader.has_blink()
	visible = not _s.is_empty()
	if _s.is_empty():
		return
	var tier: int = _s["tier"]
	if _last_tier_tick != -2 and tier > _last_tier:
		if tier == HeatLooks.TIER_HOT or tier == HeatLooks.TIER_OVERCLOCK:
			_flash = FLASH_S
	_last_tier_tick = _s["tier_tick"]
	_last_tier = tier
	if int(_s["overheat_tick"]) != _last_overheat:
		if _last_overheat != -1 or int(_s["overheat_tick"]) >= 0:
			_flash = FLASH_S
		_last_overheat = _s["overheat_tick"]
	_redraw_if_changed()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	_redraw_if_changed()


func _redraw_if_changed() -> void:
	if look_key() != _drawn_key:
		queue_redraw()


## Everything the bar's picture depends on: the fill's pixel and colours, the marks, the words, the flash and the
## pulse (only while it shows: overheated, or near the end).
func look_key() -> Array:
	if _s.is_empty():
		return []
	var h := heat()
	var mx := float(_s["max"])
	var animated := stalled() or warning()
	var fc := astral_color()
	return [
		roundf(x_of(h)),
		fc,
		_flash,
		_pulse() if animated else -1.0,
		warning(),
		teaching,
		_s["tier"],
		_s["hot"],
		_s["overclock"],
		mx,
		h >= float(_s["hot"]),
		h >= float(_s["overclock"]),
		tier_text(),
		vent_text(),
		size,
	]


# --- Reads (tests) ------------------------------------------------------------------------------------------
func stalled() -> bool:
	return not _s.is_empty() and int(_s["tier"]) == HeatLooks.TIER_OVERHEAT


func warning() -> bool:
	return not _s.is_empty() and _s["can_stall"] and not stalled() and heat() >= _s["perfect_from"]


func _pulse() -> float:
	return 0.75 if ViewPrefs.reduced_motion else HudStyle.pulse(_t * 1.5)


func heat() -> float:
	return 0.0 if _s.is_empty() else float(_s["heat"])


## The word over the bar: HEAT, HOT, OVERCLOCK or OVERHEAT.
func tier_text() -> String:
	if _s.is_empty():
		return ""
	match int(_s["tier"]):
		HeatLooks.TIER_HOT:
			return tr("HUD_HEAT_HOT")
		HeatLooks.TIER_OVERCLOCK:
			return tr("HUD_HEAT_OVERCLOCK")
		HeatLooks.TIER_OVERHEAT:
			return tr("HUD_HEAT_OVERHEAT")
	return tr("HUD_HEAT")


## The VENT prompt's text, or "" while venting would not blast.
func vent_text() -> String:
	if _s.is_empty() or not _s["vent_ready"]:
		return ""
	return tr("HUD_HEAT_VENT_BLINK") if _blink else tr("HUD_HEAT_VENT")


## The marks on the bar: [heat, name] for Hot, Overclock and the overheat end.
func marks() -> Array:
	if _s.is_empty():
		return []
	return [
		[_s["hot"], tr("HUD_HEAT_HOT")],
		[_s["overclock"], tr("HUD_HEAT_OVERCLOCK")],
		[_s["max"], tr("HUD_HEAT_OVERHEAT")],
	]


func flashing() -> bool:
	return _flash > 0.0


## The filled share of the bar (0..1).
func fill() -> float:
	return 0.0 if _s.is_empty() else clampf(heat() / float(_s["max"]), 0.0, 1.0)


## The bar's rect in the meter's own pixels.
func bar_rect() -> Rect2:
	return Rect2(PAD, SIZE.y - BAR_H - 10.0, SIZE.x - PAD * 2.0, BAR_H)


## Where `h` heat points land along the bar (x, px), scaled by the sim's max heat.
func x_of(h: float) -> float:
	if _s.is_empty():
		return 0.0
	var r := bar_rect()
	return r.position.x + r.size.x * clampf(h / float(_s["max"]), 0.0, 1.0)


# --- Drawing ------------------------------------------------------------------------------------------------
func _draw() -> void:
	_drawn_key = look_key()
	if _s.is_empty():
		return
	var r := bar_rect()
	var h := heat()
	_draw_astral(r, h, _pulse())


## The colour the fill is drawn in now: the heat's zone in Astral's tones, the warning while overheated.
func astral_color() -> Color:
	if _s.is_empty():
		return HudStyle.A_METAL
	if stalled():
		return HudStyle.A_WARN
	match int(_s["tier"]):
		HeatLooks.TIER_HOT:
			return HudStyle.A_HEAT
		HeatLooks.TIER_OVERCLOCK:
			return HudStyle.A_HEAT.lerp(HudStyle.A_WARN, 0.45)
	return HudStyle.A_METAL.lerp(
		HudStyle.A_HEAT, clampf(heat() / maxf(1.0, float(_s["hot"])), 0.0, 1.0) * 0.5
	)


func _draw_astral(r: Rect2, h: float, pulse: float) -> void:
	var o := Rect2(r.position.round(), r.size.round())
	if warning():
		_draw_warning(o, pulse)
	AstralHudParts.slim_bed(self, o, 0.34)
	if stalled():
		draw_rect(o, Color(HudStyle.A_WARN, 0.2 + 0.25 * pulse))
	var fc := astral_color()
	if warning():
		fc = fc.lerp(HudStyle.A_WARN, 0.55 + 0.45 * pulse)
	if stalled():
		fc = Color(fc, 0.6 + 0.4 * pulse)
	var fx := roundf(x_of(h))
	if fx > o.position.x + 1.0:
		var lit := Rect2(o.position.x + 1, o.position.y + 1, fx - o.position.x - 1, o.size.y - 2)
		draw_rect(lit, fc)
		if _flash > 0.0:
			draw_rect(lit, Color(HudStyle.A_LINE_HI, 0.6 * _flash / FLASH_S))
		AstralChrome.vline(self, fx - 1, o.position.y - 3, o.end.y + 3, fc.lightened(0.4))
	for at: float in [float(_s["hot"]), float(_s["overclock"])]:
		var tx := roundf(x_of(at))
		var reached := h >= at
		AstralChrome.vline(
			self,
			tx,
			o.position.y - 4,
			o.end.y + 4,
			Color(HudStyle.A_HEAT, 0.95) if reached else Color(HudStyle.A_METAL, 0.4)
		)
	var near := warning() or stalled()
	var cap := Color(HudStyle.A_WARN, (0.45 + 0.55 * pulse) if near else 0.75)
	AstralChrome.dia(
		self,
		Vector2(o.end.x + 7.5, o.get_center().y),
		6.5 if warning() else 4.0,
		cap,
		Color(HudStyle.A_INK, 0.9) if not near else cap
	)
	var base := o.position.y - 9.0
	var word_col := HudStyle.A_TEXT
	match int(_s["tier"]):
		HeatLooks.TIER_HOT:
			word_col = HudStyle.A_HEAT
		HeatLooks.TIER_OVERCLOCK:
			word_col = HudStyle.A_HEAT.lerp(HudStyle.A_WARN, 0.45)
		HeatLooks.TIER_OVERHEAT:
			word_col = HudStyle.A_WARN
	AstralHudParts.serif_text(
		self,
		tier_text(),
		Vector2(o.position.x, base),
		13,
		word_col,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		5
	)
	var vent := vent_text()
	if not vent.is_empty():
		AstralHudParts.serif_text(
			self,
			vent,
			Vector2(o.position.x, base),
			12,
			HudStyle.A_HEAT.lerp(HudStyle.A_LINE_HI, 0.35),
			HORIZONTAL_ALIGNMENT_RIGHT,
			o.size.x,
			3
		)


## A raised lip on the last segment and a soft halo. Both remain legible without animation.
func _draw_warning(r: Rect2, pulse: float) -> void:
	var col := HudStyle.A_HEAT if teaching else HudStyle.A_WARN
	var power := (0.75 + 0.25 * pulse) if teaching else (0.35 + 0.5 * pulse)
	for spread in [12, 8, 4]:
		draw_rect(r.grow(spread), Color(col, power * 0.13))
	var x := x_of(_s["perfect_from"])
	var lip := Rect2(x, r.position.y - 4, r.end.x - x, r.size.y + 8)
	draw_rect(lip, Color(HudStyle.A_WARN, 0.6 + 0.35 * pulse), false, 2.0)
	if teaching:
		draw_rect(r.grow(3), Color(HudStyle.A_LINE_HI, power), false, 1.5)
