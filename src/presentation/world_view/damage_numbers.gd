class_name DamageNumbers
extends Node3D
## Damage numbers: every direct hit the player lands on an enemy shows its damage from where it
## landed: a small white number, or for a crit (TAG_CRIT) a bigger yellow one. Read from the event log (DAMAGE events
## the player owns; damage over time stays quiet). Pooled numbers, the oldest reused once POOL are in the air, so a
## crowd never allocates per hit (that is the rule for rapid hits: no merging, the oldest gives way). Nothing here
## changes an outcome.
## v0.8.0 GF2 (owner O21: "a little bit bigger, just a bit, and they should come out like they are thrown from the
## enemy in a curve that goes up and out. And the crit should be a number that spawns bigger, it has a little shake,
## and then it vanishes"): numbers are 15 % bigger; each is thrown up and out to one side of the screen (sides
## alternate, the reach and height spread a little by a cosmetic RNG: presentation only, never the sim's streams,
## EI-05), peaking ARC_PEAK of the way and falling as it fades. A crit spawns big (CRIT_POP), shakes for CRIT_SHAKE_S,
## drifts up a little and vanishes, shrinking, over its last CRIT_VANISH. Colours unchanged (readability). Reduced
## motion: no shake and no arc, a short straight rise. Starting values.

const Hood := preload("heroes/hood_clearance.gd")
const POOL := 40
const LIFE_S := 0.75
const CRIT_LIFE_S := 0.8
## Reduced motion's rise (m); a crit's drift up (m).
const RISE_M := 0.6
const CRIT_RISE_M := 0.35
const SIZE := 37
const CRIT_SIZE := 69
const COLOR := Color(1, 1, 1, 0.92)
const CRIT_COLOR := Color("#FFD23A")
## A hit that struck a Stress Mark's weak side.
const WEAK_COLOR := Color("#FF8A2A")
## Exsanguinate's burst (a DoT, so shown on purpose).
const EXSANGUINATE_COLOR := Color("#9E0F26")
## Matchups: a hit on the enemy's weakness (TAG_WEAK_TO): a bigger red-pink number; a resisted one
## (TAG_RESISTED): a smaller dim grey one. Starting values.
const WEAK_TO_COLOR := Color("#FF4F7A")
const WEAK_TO_SIZE := 48
const RESISTED_COLOR := Color(0.55, 0.57, 0.6)
const RESISTED_SIZE := 29
## A hit on the Lantern Shade in a lit lantern's pool (TAG_SHADE_LIT): lantern gold at WEAK_TO_SIZE; one
## in the dark (TAG_SHADE_DARK) takes RESISTED's dim grey.
const SHADE_LIT_COLOR := Color("#FFC15A")
## A double crit (TAG_DOUBLE_CRIT): the crit number 25 % bigger, ice-white,
## with a thin ink edge instead of the thick dark one. Nothing else new in the world.
const DOUBLE_CRIT_SIZE := 86
const DOUBLE_CRIT_COLOR := Color("#CFE4FF")
const DOUBLE_CRIT_EDGE := Color("#0E131C")
const DOUBLE_CRIT_EDGE_SIZE := 4
const EDGE_SIZE := 10
const EDGE_COLOR := Color(0, 0, 0, 0.85)
## The throw: how far out to the side (m, along the screen), how high its peak (m) and where in its life it peaks;
## the cosmetic spread on both (0.2: 80-120 %).
const THROW_OUT_M := 0.9
const THROW_UP_M := 0.75
const ARC_PEAK := 0.45
const SPREAD := 0.2
## A crit: its pop at spawn (scale over 1), the shake's time and amplitude (m), the vanish's share of its life.
const CRIT_POP := 0.6
const CRIT_SHAKE_S := 0.22
const CRIT_SHAKE_M := 0.05
const CRIT_VANISH := 0.3

const DamageDigits := preload("res://src/presentation/world_view/damage_digits.gd")
const STYLES := {
	SIZE: EDGE_SIZE,
	CRIT_SIZE: EDGE_SIZE,
	WEAK_TO_SIZE: EDGE_SIZE,
	RESISTED_SIZE: EDGE_SIZE,
	DOUBLE_CRIT_SIZE: DOUBLE_CRIT_EDGE_SIZE
}
var labels: Hood
var _batch: DamageDigits
var _labels: Array = []  # DamageDigits.Number, or Label3D on the fallback path
## Per label: seconds left, start position, crit, the throw (sideways in metres along the screen, peak height).
var _left := PackedFloat32Array()
var _from: Array[Vector3] = []
var _crit: Array[bool] = []
var _throw: Array[Vector2] = []
var _next := 0
var _last_seq := 0
## The enemies whose weak side broke this tick (id -> tick), so their hit's number shows orange.
var _weak := {}
var _side := 1.0
## An unbound number demo has no player to protect.
var _head := Vector3.INF
## The cosmetic stream (presentation only, EI-05): the throw's spread and the crit's shake.
var _rng := RandomNumberGenerator.new()
## The screen's right on the floor plane (the iso camera's yaw is fixed: IsoRig.YAW_DEG).
var _right := Vector3(cos(deg_to_rad(IsoRig.YAW_DEG)), 0.0, -sin(deg_to_rad(IsoRig.YAW_DEG)))


func _init() -> void:
	name = "DamageNumbers"
	_rng.seed = 21


func _ready() -> void:
	set_process(showing() > 0)


## WorldViewRoot prepares the atlas under the load cover. Unsupported fonts
## and standalone views keep their ordinary labels.
func prepare() -> void:
	if _batch != null or not _labels.is_empty():
		return
	var batch := DamageDigits.new()
	if batch.setup(self, STYLES, POOL):
		_batch = batch


func _first_visible(events: Array[SimEvent], player_id: int) -> int:
	var count := 0
	for i in range(events.size() - 1, -1, -1):
		var e := events[i]
		if _shows_number(e, player_id):
			count += 1
			if count == POOL:
				return e.seq
	return 0


static func _shows_number(e: SimEvent, player_id: int) -> bool:
	return (
		e.kind == SimEvent.Kind.DAMAGE
		and e.amount > 0
		and e.owner_id == player_id
		and e.target_id != player_id
		and ((e.tags & SimEvent.TAG_DOT) == 0 or e.effect_id == SimEvent.EFFECT_EXSANGUINATE)
	)


func _next_slot() -> int:
	if _labels.size() < POOL:
		_labels.append(null)
		_left.append(0.0)
		_from.append(Vector3.ZERO)
		_crit.append(false)
		_throw.append(Vector2.ZERO)
		_next = _labels.size() - 1
	else:
		_next = (_next + 1) % POOL
	return _next


func _next_throw() -> Vector2:
	_side = -_side
	return Vector2(
		_side * THROW_OUT_M * _rng.randf_range(1.0 - SPREAD, 1.0 + SPREAD),
		THROW_UP_M * _rng.randf_range(1.0 - SPREAD, 1.0 + SPREAD)
	)


func sync(reader: WorldReader) -> void:
	var player_id := reader.actor_id(0)
	_head = SimPlane.to_3d(reader.player_pos(), PlayerAvatar.NECK_Y + 0.07)
	# The last POOL displays overwrite every earlier slot before this frame draws.
	# Keep the sides, RNG advances and weak-side consumption in event order.
	var events := reader.events_since(_last_seq)
	var first := 0
	if events.size() > POOL and (_batch != null or _labels.size() == POOL):
		first = _first_visible(events, player_id)
	for e in events:
		_last_seq = e.seq
		if e.kind == SimEvent.Kind.STRESS_BREAK:
			_weak[e.target_id] = e.tick
			continue
		if not _shows_number(e, player_id):
			continue
		var burst := e.effect_id == SimEvent.EFFECT_EXSANGUINATE
		if e.seq < first:
			_next_slot()
			_next_throw()
			if not burst:
				_weak.erase(e.target_id)
			continue
		if burst:
			show_number(e.pos, e.amount, false, EXSANGUINATE_COLOR)
			continue
		var weak := int(_weak.get(e.target_id, -1)) == e.tick
		var crit := (e.tags & SimEvent.TAG_CRIT) != 0
		if e.tags & SimEvent.TAG_DOUBLE_CRIT:  # Ice-white, bigger, a thin ink edge
			show_number(e.pos, e.amount, true, DOUBLE_CRIT_COLOR, DOUBLE_CRIT_SIZE, true)
			_weak.erase(e.target_id)
			continue
		var look := matchup_look(e.tags, crit)
		show_number(e.pos, e.amount, crit, WEAK_COLOR if weak else look[0], look[1])
		_weak.erase(e.target_id)


## [tint, font size] for a hit's matchup tags (WEAK_TO bigger red-pink, RESISTED smaller dim grey; a
## crit keeps its size and colour; none: no tint, the plain size). Presentation only, read from the event's flag.
static func matchup_look(tags: int, crit: bool) -> Array:
	if crit:
		return [Color(0, 0, 0, 0), 0]
	if tags & SimEvent.TAG_WEAK_TO:
		return [WEAK_TO_COLOR, WEAK_TO_SIZE]
	if tags & SimEvent.TAG_RESISTED:
		return [RESISTED_COLOR, RESISTED_SIZE]
	if tags & SimEvent.TAG_SHADE_LIT:  # The Lantern Shade struck in a lit pool (150 %)
		return [SHADE_LIT_COLOR, WEAK_TO_SIZE]
	if tags & SimEvent.TAG_SHADE_DARK:  # Struck in the dark (40 %)
		return [RESISTED_COLOR, RESISTED_SIZE]
	return [Color(0, 0, 0, 0), 0]


## Throws `amount` from `at` (crit: bigger, yellow, a shake and a vanish). `size` > 0: that font size instead.
## `double`, a double crit's thin ink edge (DOUBLE_CRIT_EDGE).
func show_number(
	at: Vector2, amount: int, crit: bool, tint := Color(0, 0, 0, 0), size := 0, double := false
) -> void:
	set_process(true)
	var k := _next_slot()
	var px := size if size > 0 else (CRIT_SIZE if crit else SIZE)
	var edge := DOUBLE_CRIT_EDGE_SIZE if double else EDGE_SIZE
	var l: Variant = _labels[k]
	if _batch != null and amount >= 0 and STYLES.get(px) == edge:
		if l == null:
			l = DamageDigits.Number.new()
			_labels[k] = l
	elif not l is Label3D:
		# Retain a pooled label for custom sizes or signed text in this slot.
		l = Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.005
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(l)
		_labels[k] = l
	l.text = str(amount)
	l.outline_size = edge  # Per number (pooled)
	l.outline_modulate = DOUBLE_CRIT_EDGE if double else EDGE_COLOR
	l.font_size = px
	l.modulate = tint if tint.a > 0.0 else (CRIT_COLOR if crit else COLOR)
	_from[k] = SimPlane.to_3d(at, 1.3 if crit else 1.1)
	if _head.is_finite() and is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_from[k] = clear_head(_from[k], _head, cam.global_basis, px, len(l.text), crit)
	_crit[k] = crit
	_left[k] = CRIT_LIFE_S if crit else LIFE_S
	_throw[k] = _next_throw()
	l.position = _from[k]
	l.scale = Vector3.ONE * (1.0 + CRIT_POP if crit else 1.0)
	l.visible = true
	if l is DamageDigits.Number:
		_batch.layout(l)


## Keep the eyes and hat readable in close combat. Work in the billboard's
## plane, so a hit behind the hero can overlap just as one at their feet can.
## Lift the launch once. The existing throw then stays put as the hero moves.
static func clear_head(
	start: Vector3, head: Vector3, axes: Basis, px: int, digits: int, crit: bool
) -> Vector3:
	var d := start - head
	var y := axes.y.dot(d)
	if y > 0.80 or y < -0.75:
		return start
	var height := px * DamageDigits.METRES * (1.0 + CRIT_POP if crit else 1.0)
	var half_width := height * 0.30 * digits
	var x := absf(axes.x.dot(d)) - half_width
	var cover := (1.0 - smoothstep(0.30, 0.57, x)) * smoothstep(-0.75, -0.24, y)
	return start + axes.y * (maxf(0.0, 0.44 + 0.48 * height - y) * cover)


## A hit can start clear of the face, then cross it as the hero walks.
## Fade only at the overlap, keeping the throw independent of the hero.
## Subtract the ink extent before measuring against the edge of the hood.
static func face_visibility(d: Vector3, axes: Basis, height: float, digits: int) -> float:
	var y := absf(axes.y.dot(d)) - 0.32 * height
	if y >= 0.46:
		return 1.0
	var x := maxf(0.0, absf(axes.x.dot(d)) - 0.30 * height * digits)
	y = maxf(0.0, y)
	return lerpf(0.10, 1.0, smoothstep(0.22 * 0.22, 0.46 * 0.46, x * x + y * y))


# --- Reads (tests) ------------------------------------------------------------------------------------------
func showing() -> int:
	var n := 0
	for k in _labels.size():
		n += 1 if _labels[k].visible else 0
	return n


## The visible labels' texts and whether each is a crit, in pool order.
func shown() -> Array:
	var out := []
	for k in _labels.size():
		if _labels[k].visible:
			out.append([_labels[k].text, _crit[k], _labels[k].font_size])
	return out


func _process(delta: float) -> void:
	var frame_start := PerfMarks.start()
	var active := false
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var axes := cam.global_basis if cam != null else Basis.IDENTITY
	var protect := cam != null and _head.is_finite()
	if _batch != null:
		_batch.axes = axes
	for k in _labels.size():
		var l: Variant = _labels[k]
		if not l.visible:
			continue
		_left[k] -= delta
		if _left[k] <= 0.0:
			l.visible = false
			continue
		active = true
		var life := CRIT_LIFE_S if _crit[k] else LIFE_S
		var t := 1.0 - _left[k] / life
		var o := offset(t, _crit[k], _throw[k], ViewPrefs.reduced_motion)
		var shake := Vector3.ZERO
		if _crit[k] and not ViewPrefs.reduced_motion and t * life < CRIT_SHAKE_S:
			var fall := 1.0 - t * life / CRIT_SHAKE_S
			shake = (
				(_right * _rng.randf_range(-1.0, 1.0) + Vector3(0, _rng.randf_range(-1.0, 1.0), 0))
				* CRIT_SHAKE_M
				* fall
			)
		l.position = _from[k] + _right * o.x + Vector3(0, o.y, 0) + shake
		if _crit[k]:
			l.scale = Vector3.ONE * size_at(t, true)
		l.modulate.a = alpha_at(t, _crit[k]) * (1.0 if _crit[k] else 0.92)
		if protect:
			l.modulate.a *= face_visibility(
				l.position - _head, axes, l.font_size * DamageDigits.METRES * l.scale.x, len(l.text)
			)
		if labels != null and labels.strength > 0.0:
			var height: float = l.font_size * DamageDigits.METRES * l.scale.x
			var half := Vector2(.31 * height * len(l.text), .37 * height)
			l.modulate.a *= labels.number_opacity(l.position, half)
		if l is DamageDigits.Number:
			_batch.put(l)
		else:
			var edge := DOUBLE_CRIT_EDGE if l.outline_size == DOUBLE_CRIT_EDGE_SIZE else EDGE_COLOR
			l.outline_modulate.a = edge.a * l.modulate.a
	if _batch != null:
		_batch.finish()
	if not active:
		set_process(false)
	PerfMarks.add(&"process.numbers", frame_start)


## Where a number is at t (0..1) through its life, from where it spawned: x along the screen's right, y up (m).
## A plain number flies the throw (x out, y up to `arc.y` at ARC_PEAK and back down past where it started); a
## crit drifts straight up; with reduced motion both rise straight a little.
static func offset(t: float, crit: bool, arc: Vector2, calm: bool) -> Vector2:
	var u := clampf(t, 0.0, 1.0)
	if calm:
		return Vector2(0, RISE_M * (1.0 - (1.0 - u) * (1.0 - u)))
	if crit:
		return Vector2(0, CRIT_RISE_M * (1.0 - (1.0 - u) * (1.0 - u)))
	# A parabola through 0 at the start with its top (throw.y) at ARC_PEAK.
	var a := u / ARC_PEAK
	return Vector2(arc.x * u, arc.y * (2.0 * a - a * a))


## A number's scale at t: a crit spawns CRIT_POP bigger and settles fast, then shrinks away over its vanish.
static func size_at(t: float, crit: bool) -> float:
	if not crit:
		return 1.0
	var pop := 1.0 + CRIT_POP * maxf(0.0, 1.0 - t * 5.0)
	var gone := clampf((t - (1.0 - CRIT_VANISH)) / CRIT_VANISH, 0.0, 1.0)
	return pop * (1.0 - 0.7 * gone * gone)


## A number's opacity at t: a plain one fades as it falls (from its peak on), a crit over its vanish.
static func alpha_at(t: float, crit: bool) -> float:
	if crit:
		return clampf((1.0 - t) / CRIT_VANISH, 0.0, 1.0)
	return clampf((1.0 - t) / (1.0 - ARC_PEAK), 0.0, 1.0)


## A label's offset from where it spawned now (tests): [the label, its start].
func label_at(k: int) -> Array:
	return [_labels[k], _from[k]]
