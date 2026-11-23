class_name TeachCues
extends Control
## The wordless lessons for the vent and the dash (owner: "subtle but effective", no text), each only the first few
## times in a profile (HintStore.teach_due; Options "Show hints: Off" hides them too):
## - the first time heat reads Hot in a floor, a soft ring at the vent blast's radius pulses around the hero and a small
##   glint travels from the heat bar to the Vent plate (TeachWorldFx; the glint is drawn here);
## - a dash that lets a hit through (the i-frames saved it) leaves a short ghost trail and a ripple on the hero.
## The key-only hints (OnboardingHints) stay. Reads WorldReader only (EI-07); its clock is the screen's.
## Reduced motion: the ring glows steady and the plate's outline glows instead of a glint travelling.

## The vent cue's length (s); the glint makes ARROW_LAPS trips of ARROW_S each.
const VENT_S := 2.7
const ARROW_S := 1.1
const ARROW_LAPS := 2
const ARROW_ALPHA := 0.8

var store: HintStore
var hud: Hud
var world_fx: TeachWorldFx
var _vent_t := -1.0
var _vent_was_ready := false
var _vent_played := false
var _last_vent_tick := -1
var _last_seq := -1
var _was_dashing := false
var _path := PackedVector2Array()
var _dodged := false


func _init() -> void:
	name = "TeachCues"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func setup(p_store: HintStore, p_hud: Hud, p_fx: TeachWorldFx) -> void:
	store = p_store
	hud = p_hud
	world_fx = p_fx


## Reads one rendered frame's world.
func observe(reader: WorldReader) -> void:
	if store == null or reader.arriving():
		return
	if _last_seq < 0:
		_last_seq = reader.last_event_seq()
	if world_fx != null:
		world_fx.follow(reader.player_pos())
	_observe_vent(reader)
	_observe_dash(reader)


func _observe_vent(reader: WorldReader) -> void:
	var h := reader.heat_state()
	var ready := not h.is_empty() and bool(h["vent_ready"])
	var vented := not h.is_empty() and int(h["vent_tick"]) != _last_vent_tick
	if not h.is_empty():
		_last_vent_tick = int(h["vent_tick"])
	if _vent_t >= 0.0 and (not ready or vented):  # vented or cooled: the lesson is over
		stop_vent()
	if ready and not _vent_was_ready and not _vent_played and store.teach_due(&"vent"):
		start_vent(reader.vent_radius())
	_vent_was_ready = ready


func start_vent(radius: float) -> void:
	_vent_played = true
	store.teach_mark(&"vent")
	_vent_t = 0.0
	if world_fx != null:
		world_fx.start_ring(radius, ViewPrefs.reduced_motion)
	queue_redraw()


func stop_vent() -> void:
	_vent_t = -1.0
	if world_fx != null:
		world_fx.stop_ring()
	queue_redraw()


func _observe_dash(reader: WorldReader) -> void:
	var dashing := reader.is_dashing()
	if dashing and not _was_dashing:
		_path = PackedVector2Array()
		_dodged = false
	if dashing:
		_path.append(reader.player_pos())
	var hero := reader.actor_id(0)
	for e in reader.events_since(_last_seq):
		_last_seq = e.seq
		if (
			e.kind == SimEvent.Kind.HIT
			and e.target_id == hero
			and e.amount > 0
			and (dashing or _was_dashing)
			and not _dodged
			and store.teach_due(&"dash")
		):
			_dodged = true
			store.teach_mark(&"dash")
			if world_fx != null:
				world_fx.ripple(reader.player_pos(), ViewPrefs.reduced_motion)
	if _was_dashing and not dashing and _dodged and not _path.is_empty():
		if world_fx != null:
			world_fx.ghost_trail(_path)
		_dodged = false
		_path = PackedVector2Array()
	_was_dashing = dashing


func _process(delta: float) -> void:
	if _vent_t < 0.0:
		return
	_vent_t += delta
	if _vent_t >= VENT_S:
		stop_vent()
		return
	queue_redraw()


func _draw() -> void:
	if _vent_t < 0.0 or hud == null:
		return
	var plate := hud.kit_hud.plate_rect()
	var m := hud.heat_meter
	var bar := m.bar_rect()
	var from := m.global_position + Vector2(bar.end.x, bar.position.y + bar.size.y * 0.5)
	var g := glint(_vent_t, from, plate.get_center(), ViewPrefs.reduced_motion)
	if g.is_empty():
		return
	var c := Color(HudStyle.A_HEAT, ARROW_ALPHA * float(g["alpha"]))
	if ViewPrefs.reduced_motion:  # a steady outline of the plate
		draw_rect(plate.grow(3.0), c, false, 1.5)
		return
	var dir: Vector2 = g["dir"]
	var at: Vector2 = g["pos"]
	var side := dir.orthogonal()
	for k in 3:  # a short fading tail behind the head
		var back := at - dir * 7.0 * float(k + 1)
		draw_circle(back, 2.2 - 0.5 * k, Color(c, c.a * (0.55 - 0.18 * k)))
	var head := PackedVector2Array(
		[at + dir * 9.0, at - dir * 5.0 + side * 6.0, at - dir * 5.0 - side * 6.0]
	)
	draw_colored_polygon(head, c)


## The glint `t` s into the cue, from `from` to `to`: {"pos", "dir", "alpha"}, or {} when it rests after its trips.
## With reduced motion the cue is one steady fade of the plate's outline ("alpha" only).
static func glint(t: float, from: Vector2, to: Vector2, reduced: bool) -> Dictionary:
	if reduced:
		return {"alpha": sin(PI * clampf(t / VENT_S, 0.0, 1.0))}
	if t >= ARROW_S * ARROW_LAPS:
		return {}
	var u := fmod(t, ARROW_S) / ARROW_S
	return {
		"pos": from.lerp(to, u),
		"dir": (to - from).normalized() if to != from else Vector2.RIGHT,
		"alpha": sin(PI * u),
	}


# --- Reads (tests) ------------------------------------------------------------------------------------------
func vent_cue_live() -> bool:
	return _vent_t >= 0.0
