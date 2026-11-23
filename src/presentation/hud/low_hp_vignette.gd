class_name LowHpVignette
extends Control
## The low-HP screen-edge warning (PLAN v0.3.0 L24): while `active`, a subtle red glow hugs the screen's edges and
## pulses with the HP bar (steady in calm mode, HudStyle.reduced_motion). Drawn as four gradient strips (no
## shader); it never takes mouse input.
## The strips are drawn once, at
## full alpha, and the pulse is the node's self_modulate alpha (the same colours: the strips' alpha times the
## modulate is the old edge alpha), so the glow is no longer redrawn every frame; it redraws only when its size
## changes. It does no work while it is off.
## Every hit to the hero also flashes the same red edge (hit): a short bright flash that fades over FLASH_S, its
## strength the hit's share of max HP (even a small hit is clearly seen), over the low-HP pulse when both show. It is
## one fade, not a strobe, so it stays under reduced motion.

## The glow reaches this share of the shorter screen side inwards (starting value).
const DEPTH := 0.16
## Edge alpha at the pulse's low and high (starting values).
const ALPHA_LOW := 0.12
const ALPHA_HIGH := 0.38
## A hit's flash: how long it fades (s), its edge alpha for the smallest and for a big hit, and the share of max HP
## that counts as big.
const FLASH_S := 0.25
const FLASH_MIN := 0.45
const FLASH_MAX := 0.85
const FLASH_BIG_SHARE := 0.25

var active := false:
	set(v):
		if v != active:
			active = v
			_refresh()
var _t := 0.0
## The hit flash's time left (s) and its peak alpha.
var _flash := 0.0
var _flash_peak := 0.0
## The last event seen (watch_hits).
var _seq := 0


func _init() -> void:
	name = "LowHpVignette"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	set_process(active)  # the engine turns _process on at ready; off until the warning shows


func edge_alpha() -> float:
	return lerpf(ALPHA_LOW, ALPHA_HIGH, HudStyle.pulse(_t))


## Flashes the edge for each hit to the hero since the last call (the HUD calls it every sync).
func watch_hits(reader: WorldReader) -> void:
	var hero := reader.actor_id(0)
	for e in reader.events_since(_seq):
		_seq = e.seq
		if is_hero_hit(e, hero):
			hit(hit_strength(e.amount, reader.player_max_hp()))


## A hit to the hero: the red edge flashes at `strength` (0..1, hit_strength) and fades over FLASH_S.
func hit(strength: float) -> void:
	var peak := lerpf(FLASH_MIN, FLASH_MAX, clampf(strength, 0.0, 1.0))
	_flash_peak = maxf(peak, _flash_peak if _flash > 0.0 else 0.0)
	_flash = FLASH_S
	_refresh()


## A DAMAGE event that is a hit to the hero (not a damage-over-time tick).
static func is_hero_hit(e: SimEvent, hero_id: int) -> bool:
	return (
		e.kind == SimEvent.Kind.DAMAGE
		and e.target_id == hero_id
		and e.amount > 0
		and (e.tags & SimEvent.TAG_DOT) == 0
	)


## A hit's flash strength from its damage as a share of max HP (FLASH_BIG_SHARE or more: full).
static func hit_strength(damage: int, max_hp: int) -> float:
	return clampf(float(damage) / float(maxi(1, max_hp)) / FLASH_BIG_SHARE, 0.0, 1.0)


## The edge alpha now: the hit flash's fade over the low-HP pulse, whichever is stronger.
func shown_alpha() -> float:
	var a := edge_alpha() if active else 0.0
	if _flash > 0.0:
		a = maxf(a, _flash_peak * _flash / FLASH_S)
	return a


func flashing() -> bool:
	return _flash > 0.0


func _refresh() -> void:
	var on := active or _flash > 0.0
	visible = on
	set_process(on)
	if on:
		self_modulate.a = shown_alpha()


func _process(delta: float) -> void:
	if active:
		_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		if _flash <= 0.0:
			_refresh()
			return
	self_modulate.a = shown_alpha()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var d := minf(w, h) * DEPTH
	var edge := Color(HudStyle.warn(), 1.0)  # W3-O17: the style's warning; times self_modulate's alpha: edge_alpha()
	var clear := Color(HudStyle.warn(), 0.0)
	var o := [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]
	var i := [Vector2(d, d), Vector2(w - d, d), Vector2(w - d, h - d), Vector2(d, h - d)]
	for k in 4:
		var n := (k + 1) % 4
		draw_polygon(
			PackedVector2Array([o[k], o[n], i[n], i[k]]),
			PackedColorArray([edge, edge, clear, clear])
		)
