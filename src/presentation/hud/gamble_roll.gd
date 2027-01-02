class_name GambleRoll
extends Control
## The Fortune shrine's reward, rolled above the shrine (v0.11.0 F13, owner: the big centre notification goes). The
## sim decided the use at activation (Gamble); this replays it as frame-time dressing and decides nothing. A symbol
## appears over the shrine and cycles through the stats like a reel, slowing, then stops on the real result (a short
## pop and a hold). A win then flies, shrinking, into that stat's row of the corner panel (GambleStatsPanel), which
## shows the new value only on arrival. A fail stops on a cracked symbol that shakes and fades over the shrine.
## Several uses at once each have their own symbol. Reduced motion: no cycling, no flight: the result shows, holds and
## fades, and the panel updates at once. The tree's pause stops it with everything else; no Timer.

enum Phase { SPIN, HOLD, FLY, FAIL, FADE }

const SPIN_S := 0.9
const HOLD_S := 0.52
const FLY_S := 0.45
const FAIL_S := 0.6
const REDUCED_HOLD_S := 1.0
const REDUCED_FADE_S := 0.35
## Symbols the reel shows before it stops (the last steps are the slowest).
const STEPS := 14
const POP_S := 0.14
const SIZE := 56.0
const REF_H := 720.0
## Height over the shrine's foot the symbol floats at (m).
const ABOVE_M := 4.3

## Set by the HUD: the corner panel the symbols fly into.
var panel: GambleStatsPanel
## Where the shrine's symbol floats (sim position), set from the reader each sync.
var shrine := Vector2.ZERO
## Symbols that reached the panel, ever (tests).
var arrived := 0
## Where the last symbol arrived (it is freed on arrival; tests).
var last_center := Vector2.ZERO
var _rolls: Array[Roll] = []


func _init() -> void:
	name = "GambleRoll"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## A use landed: `stat` is the stat index won (-1 for a failed use), `ids` every stat's id in order.
func start(reader: WorldReader, stat: int) -> void:
	var r := Roll.new()
	r.won = stat >= 0
	r.stat = stat
	for s in reader.gamble_stat_count():
		r.reel.append(reader.gamble_stat_id(s))
	r.id = reader.gamble_stat_id(stat) if r.won else &""
	if r.reel.is_empty():
		return
	r.start = (
		posmod(stat - STEPS, r.reel.size())
		if r.won
		else posmod(reader.gamble_tick(), r.reel.size())
	)
	if r.won:
		r.words = GambleIcons.prize(self, reader, stat, 1, true)
	else:
		r.words = tr("UI_GAMBLE_MISS")
		r.dice = mini(reader.charm_copies(), reader.banked_dice())
		if r.dice == 1:
			r.words = tr("UI_CHARM_DIE")
		elif r.dice > 1:
			r.words = tr("UI_CHARM_DICE") % r.dice
	shrine = reader.gamble_pos()
	r.view = GambleIconView.new(&"", SIZE, true)
	r.view.size = Vector2(SIZE, SIZE)
	r.view.pivot_offset = Vector2(SIZE, SIZE) * 0.5
	add_child(r.view)
	if ViewPrefs.reduced_motion:
		r.phase = Phase.HOLD
		_show(r)
	else:
		r.view.set_stat(r.reel[r.start])
	if r.won and panel != null and not ViewPrefs.reduced_motion:  # reduced: the panel updates at once
		panel.hold(stat)
		r.held = true
	r.lane = _free_lane()
	r.pos = _anchor(r)
	_place(r)
	_rolls.append(r)
	set_process(true)


## Drops everything (no shrine on this floor).
func clear() -> void:
	for r in _rolls:
		_release(r, false)
		r.view.queue_free()
	_rolls.clear()
	set_process(false)


## A win's symbol is still on its way to the panel.
func holding() -> bool:
	for r in _rolls:
		if r.held:
			return true
	return false


func count() -> int:
	return _rolls.size()


## Roll k's phase, symbol, screen centre and whether it is a win (tests).
func phase_of(k: int) -> int:
	return _rolls[k].phase


func shown_id(k: int) -> StringName:
	return _rolls[k].view.stat_id


func is_broken(k: int) -> bool:
	return _rolls[k].view.broken


func center_of(k: int) -> Vector2:
	return _rolls[k].view.global_position + Vector2(SIZE, SIZE) * 0.5


func center_of_last() -> Vector2:
	return last_center


func view_of(k: int) -> GambleIconView:
	return _rolls[k].view


func _process(delta: float) -> void:
	for r in _rolls.duplicate():
		_step(r, delta)
	if _rolls.is_empty():
		set_process(false)


func _step(r: Roll, delta: float) -> void:
	# A long frame on first use must not skip the moving reel altogether.
	r.t += minf(delta, SPIN_S / STEPS) if r.phase == Phase.SPIN else delta
	match r.phase:
		Phase.SPIN:
			var u := minf(1.0, r.t / SPIN_S)
			var eased := 1.0 - pow(1.0 - u, 2.2)  # fast, then slowing toward the stop
			var cursor := eased * STEPS
			var step := mini(STEPS - 1, int(cursor))
			var at := (r.start + step) % r.reel.size()
			r.view.reel(r.reel[at], r.reel[(at + 1) % r.reel.size()], cursor - step)
			r.pos = _anchor(r)
			if r.t >= SPIN_S:
				r.t = 0.0
				r.phase = Phase.HOLD
				_show(r)
		Phase.HOLD:
			r.pos = _anchor(r)
			var hold := REDUCED_HOLD_S if ViewPrefs.reduced_motion else HOLD_S
			r.view.settle(1.0 - smoothstep(hold * 0.7, hold, r.t))
			if r.t >= hold:
				r.t = 0.0
				if ViewPrefs.reduced_motion:
					r.phase = Phase.FADE
				elif r.won:
					r.phase = Phase.FLY
					r.from = r.pos
				else:
					r.phase = Phase.FAIL
		Phase.FLY:
			var u := minf(1.0, r.t / FLY_S)
			var e := u * u * (3.0 - 2.0 * u)
			var target := _target(r)
			r.pos = r.from.lerp(target, e) + Vector2(0.0, -48.0 * _k() * sin(PI * e))
			r.view.scale = Vector2.ONE * _k() * lerpf(1.0, 0.45, e)
			if u >= 1.0:
				_arrive(r)
				return
		Phase.FAIL:
			r.pos = _anchor(r)
			var u := minf(1.0, r.t / FAIL_S)
			r.view.modulate.a = 1.0 - u * u
			if r.t >= FAIL_S:
				_finish(r)
				return
		Phase.FADE:
			r.pos = _anchor(r)
			r.view.modulate.a = 1.0 - minf(1.0, r.t / REDUCED_FADE_S)
			if r.t >= REDUCED_FADE_S:
				_finish(r)
				return
	_place(r)


## The symbol stops on the result: a pop (a failed use: the cracked symbol).
func _show(r: Roll) -> void:
	if r.won:
		r.view.set_stat(r.id)
	else:
		r.view.set_broken(true)
	r.view.land(r.words, r.dice)


func _place(r: Roll) -> void:
	var k := _k()
	var sc := r.view.scale.x
	if r.phase == Phase.SPIN:
		sc = k
	elif r.phase == Phase.HOLD and not ViewPrefs.reduced_motion:
		var pop := minf(1.0, r.t / POP_S)
		sc = k * (1.0 + 0.17 * sin(PI * pop))
	elif r.phase != Phase.FLY:
		sc = k
	r.view.scale = Vector2.ONE * sc
	var shake := 0.0
	if r.phase == Phase.FAIL:
		shake = sin(r.t * 42.0) * 3.5 * k * pow(1.0 - r.t / FAIL_S, 2.0)
	r.view.position = r.pos - Vector2(SIZE, SIZE) * 0.5 + Vector2(shake, 0.0)


func _arrive(r: Roll) -> void:
	last_center = r.view.position + Vector2(SIZE, SIZE) * 0.5
	arrived += 1
	_release(r, true)
	_finish(r)


func _release(r: Roll, glow: bool) -> void:
	if r.held and panel != null:
		r.held = false
		panel.release(r.stat, glow)


func _finish(r: Roll) -> void:
	_rolls.erase(r)
	r.view.queue_free()


func _k() -> float:
	var vp := get_viewport()
	return (vp.get_visible_rect().size.y / REF_H) if vp != null else 1.0


## The point over the shrine on the screen (follows the camera).
## Reserve one position per roll until it leaves the shrine. Never restack a
## stationary result when another use is paid or an earlier flight ends.
func _free_lane() -> int:
	var busy := {}
	for active in _rolls:
		if active.phase != Phase.FLY:
			busy[active.lane] = true
	var lane := 0
	while busy.has(lane):
		lane += 1
	return lane


func _anchor(r: Roll) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2.ZERO
	var bounds := vp.get_visible_rect().size
	var cam := vp.get_camera_3d()
	var pos := bounds * Vector2(0.5, 0.3)
	if cam != null:
		pos = cam.unproject_position(SimPlane.to_3d(shrine) + Vector3(0.0, ABOVE_M, 0.0))
	var k := _k()
	var column: int = [0, -1, 1][r.lane % 3]
	var row := r.lane / 3
	var above := 78.0 * k
	var offset := 200.0 * k
	var pad := minf(0.47 * bounds.x, 106.0 * k + offset)
	pos.x = clampf(pos.x, pad, bounds.x - pad) + column * offset
	pos.y = clampf(pos.y, above, bounds.y - above)
	if row > 0:
		pos.y += (-1 if pos.y > bounds.y * 0.5 else 1) * row * 116.0 * k
	if not ViewPrefs.reduced_motion:
		# Rise under the spinning symbol, then carry the result gently through
		# the reading pause. The lift ends before the flight or failed shake.
		if r.phase == Phase.SPIN:
			pos.y += 12.0 * k * (1.0 - smoothstep(0.0, SPIN_S, r.t))
		elif r.phase == Phase.HOLD:
			pos.y -= 5.0 * k * sin(PI * minf(1.0, r.t / HOLD_S))
	return pos


func _target(r: Roll) -> Vector2:
	if panel == null:
		return r.pos
	return panel.landing_point(r.stat)


class Roll:
	extends RefCounted
	var stat := -1
	var id := &""
	var won := true
	var phase: int = Phase.SPIN
	var t := 0.0
	var reel: Array[StringName] = []
	var start := 0
	var from := Vector2.ZERO
	var pos := Vector2.ZERO
	var held := false
	var view: GambleIconView
	var words := ""
	var dice := 0
	var lane := 0
