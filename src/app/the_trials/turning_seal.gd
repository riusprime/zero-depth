extends RefCounted
## A fixed warning locks every mark to the ground. Only the sweep travels.
## The clock stops with hit-stop. One contact per body per seal, even across both lane pulses.

const SWEEP := 0
const STARFALL := 1
const ORBIT := 2
const LANES := 3
const COUNT := 4
const WARNING := 100
const TRAVEL := 209
const RECOVERY := 26
const BURST := 9
const SWITCH_WARNING := 82
const SECOND_STRIKE := WARNING + BURST + SWITCH_WARNING
const HALF_GAP := 2.25
const HALF_BAND := 0.30
const STAR_RADIUS := 2.25
const STAR_SPACING := 6.50
const HALF_ORBIT := 1.18
const LANE_PITCH := 6.40
const HALF_LANE := LANE_PITCH * 0.25
const PLAYER_DAMAGE := 14
const EFFECT := &"trial_seal"

var active := false
var age := 0
var updated_at := -1
var pattern := SWEEP
var enemy_scale := 1.0
var origin := Vector2.ZERO
var rings := Vector2.ZERO
var axis := Vector2.ZERO
var across := Vector2.ZERO
var gap := 0.0
var radius := 0.0
var centre := Vector2.ZERO
var hit := {}
var root := -1
var elite_hit := false
var dodged := false


func start(w: World, r: float, angle: int, offset: float, kind := SWEEP) -> void:
	active = true
	age = 0
	updated_at = -1
	pattern = posmod(kind, COUNT)
	radius = r
	centre = w.floor_layout.start_pos
	origin = w.player_pos() - centre
	axis = Kin.dir(angle)
	across = Vector2(-axis.y, axis.x)
	# Always within a short walk of the player at the start of the warning.
	var limit := radius - 5.5
	gap = clampf(origin.dot(across) + offset, -limit, limit)
	# Leave room at the centre, rim and between the two orbits.
	var first := clampf(Kin.length(origin), 2.8, radius - 2.8)
	var other := first + (5.8 if first < radius * 0.5 else -5.8)
	rings = Vector2(first, clampf(other, 2.8, radius - 2.8))
	root = w.take_id()
	hit.clear()
	elite_hit = false
	dodged = false


func travel_fraction() -> float:
	return clampf(float(age - WARNING) / TRAVEL, 0.0, 1.0)


func position_m() -> float:
	return (travel_fraction() * 2.0 - 1.0) * radius


func impact_tick() -> int:
	return SECOND_STRIKE if pattern == LANES and age >= WARNING + BURST else WARNING


func end_tick() -> int:
	if pattern == SWEEP:
		return WARNING + TRAVEL + RECOVERY
	return (SECOND_STRIKE if pattern == LANES else WARNING) + BURST + RECOVERY


func warning_fraction() -> float:
	var impact := impact_tick()
	var duration := SWITCH_WARNING if impact == SECOND_STRIKE else WARNING
	return clampf(1.0 - float(impact - age) / duration, 0.0, 1.0)


func striking() -> bool:
	if not active:
		return false
	if pattern == SWEEP:
		return age >= WARNING and age <= WARNING + TRAVEL
	var elapsed := age - impact_tick()
	return elapsed >= 0 and elapsed < BURST


func lane_offset() -> float:
	return origin.dot(across) + (LANE_PITCH * 0.5 if impact_tick() == SECOND_STRIKE else 0.0)


## Negative and zero are painted danger. Static bursts check a body's feet,
## so stepping over the painted edge clears it regardless of character size.
func _distance(local: Vector2) -> float:
	if pattern == STARFALL:
		# Fold the cross to one octant. Only two possible nearest marks remain.
		var delta := local - origin
		var x := absf(delta.dot(axis))
		var y := absf(delta.dot(across))
		var major := maxf(x, y)
		var nearest := minf(major, absf(major - STAR_SPACING))
		return Kin.length(Vector2(nearest, minf(x, y))) - STAR_RADIUS
	if pattern == ORBIT:
		var r := Kin.length(local)
		return minf(absf(r - rings.x), absf(r - rings.y)) - HALF_ORBIT
	var lane := local.dot(across) - lane_offset()
	return absf(lane - LANE_PITCH * floorf(lane / LANE_PITCH + 0.5)) - HALF_LANE


func safe(p: Vector2) -> bool:
	if pattern != SWEEP:
		return _distance(p - centre) > 0.0
	return absf((p - centre).dot(across) - gap) <= HALF_GAP


## Reserve an attack slot while a player near a strike needs to reposition.
func threatening(p: Vector2) -> bool:
	if not active:
		return false
	if pattern == SWEEP:
		var ahead := (p - centre).dot(axis) - position_m()
		return age <= WARNING + TRAVEL and ahead >= -1.0 and ahead <= 5.0
	var remaining := impact_tick() - age
	return remaining <= 55 and remaining > -BURST and _distance(p - centre) <= 1.0


func advance(w: World) -> void:
	elite_hit = false
	dodged = false
	if not active:
		return
	updated_at = w.tick
	age += 1
	if age >= end_tick():
		active = false
	if not striking():
		return
	var a := w.actors
	var front := position_m()
	for i in a.size():
		var p := a.pos(i)
		if a.dead[i] != 0 or hit.has(a.ids[i]) or safe(p):
			continue
		if pattern == SWEEP and absf((p - centre).dot(axis) - front) > HALF_BAND + a.radius[i]:
			continue
		hit[a.ids[i]] = true
		var amount := PLAYER_DAMAGE
		var elite := false
		if i == 0:
			dodged = w.dash_iframes_active()
		else:
			elite = EliteAi.is_elite_kind(a.kinds[i])
			amount = clampi(roundi((155 if elite else 64) * enemy_scale), 1, 1000000000)
		var dealt := Damage.hit(w, i, amount, root, 0, root, SimEvent.TAG_AREA, p, p, EFFECT)
		elite_hit = elite_hit or (elite and dealt > 0)
