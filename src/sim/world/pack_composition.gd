class_name PackComposition
extends RefCounted
## One local reading per eligible campaign pack. The floor still owns the legal rows, cap,
## phase and stats. A role changes a positive weight, never unlocks or orders an enemy.

enum Role { PURSUIT, PROJECTILE, COMMITMENT, DENIAL, SUPPORT, DISPLACEMENT }
const K := ActorStore.Kind
const LOCAL_M := 12.0
const SECTORS := 8
const FULL := (1 << SECTORS) - 1
const WEIGHT_UNIT := 100
const MIN_WEIGHT := 35
const MAX_WEIGHT := 165

var counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
var total := 0
## Zero for an ordinary draw, otherwise the regional style active for this pack.
var preference := 0
var beetle := false
var thrower := false
var occupied := 0
var shooting := 0
var nearest := -1
var retreat := -1
## Positions arriving together. Used only when an authored pairing rolls.
var taken := PackedVector2Array()


## Variants inherit their behaviour's role. Classify regional overrides before their base.
static func role_of(kind: int) -> int:
	match kind:
		K.WIRE_WEAVER, K.STONE_THROWER, K.CINDER_PRIEST, K.FROST_SPITTER, K.ROOTBINDER, K.BELL_KEEPER:
			return Role.DENIAL
		K.STAR_WARPER, K.GRAVITY_NODE, K.CHAIN_WRAITH:
			return Role.DISPLACEMENT
		K.GLACIER_TURTLE, K.MENDER, K.SHIELD_BEARER:
			return Role.SUPPORT
		K.VOID_BLOOM:
			return Role.DENIAL
		K.VOID_KNIGHT, K.VOID_RAY:
			return Role.COMMITMENT
		K.GLASSBLOWER, K.SLING_NEEDLE, K.VOID_SENTRY, K.VOID_WEAVER:
			return Role.PROJECTILE
		K.ROCK_LURKER, K.KILN_BEETLE, K.THORNBACK, K.ECHO_WARDEN:
			return Role.COMMITMENT
	match EnemyAi.behaviour_of(kind):
		K.NEEDLE, K.SNIPER, K.ARC_CASTER:
			return Role.PROJECTILE
		K.WARDEN, K.SPLITTER, K.SPLITLING:
			return Role.COMMITMENT
		K.MINE_LAYER, K.BOMB_DRONE:
			return Role.DENIAL
	return Role.PURSUIT


static func sector(offset: Vector2) -> int:
	return ((Kin.angle_of(offset) + 256) >> 9) & 7


## A doorway has no home room. There, use the local radius alone so both sides count.
func read_area(w: World) -> void:
	var a := w.actors
	var p := w.player_pos()
	var f := w.floor_layout
	var home := f.room_of(p) if f != null else -1
	var closest := INF
	var sides := 0
	for i in range(1, a.size()):
		var kind := a.kinds[i]
		if a.dead[i] != 0 or not EnemyAi.is_enemy_kind(kind) or kind == K.WIRE_POST:
			continue
		var pos := a.pos(i)
		var d := pos - p
		var d2 := d.length_squared()
		if d2 > LOCAL_M * LOCAL_M or (home >= 0 and not f.rooms[home].has_point(pos)):
			continue
		var role := role_of(kind)
		counts[role] += 1
		total += 1
		beetle = beetle or kind == K.KILN_BEETLE
		thrower = thrower or kind == K.STONE_THROWER
		var side := sector(d)
		if d2 < closest:
			nearest = side
			closest = d2
		var bit := 1 << side
		if (occupied & bit) == 0:
			sides += 1
		occupied |= bit
		if role == Role.PROJECTILE:
			shooting |= bit
	if sides >= 4 and occupied != FULL:
		retreat = _widest_gap(occupied)


## Keep the middle of the widest gap when pressure comes from at least four sides.
## Two passes round the circle include a gap crossing zero.
static func _widest_gap(mask: int) -> int:
	var longest := 0
	var run := 0
	var gap := -1
	for k in SECTORS * 2:
		if mask & (1 << (k & 7)):
			run = 0
		else:
			run += 1
			if run > longest:
				longest = run
				gap = (k - run / 2) & 7
	return gap


## Percent of the authored weight. Avoid repeated helpers or overlapping movement control.
## A pressure type with no eligible row never changes which rows can be chosen.
func bias(kind: int) -> int:
	var role := role_of(kind)
	var weight := WEIGHT_UNIT + RegionalPressure.bonus(preference, role, kind)
	if total > 0:
		match role:
			Role.PURSUIT:
				if counts[Role.PROJECTILE] > 0 and counts[role] < 2:
					weight += 25
				if beetle and kind == K.SWARMER:
					weight += 20
			Role.PROJECTILE:
				if counts[Role.PURSUIT] + counts[Role.COMMITMENT] >= 2 and counts[role] < 2:
					weight += 25
				if thrower and EnemyAi.behaviour_of(kind) == K.NEEDLE:
					weight += 20
			Role.COMMITMENT:
				if counts[Role.PROJECTILE] > 0 and counts[role] == 0:
					weight += 20
			Role.SUPPORT:
				if total >= 3 and counts[role] == 0:
					weight += 20
			Role.DENIAL, Role.DISPLACEMENT:
				if counts[Role.PURSUIT] >= 2 and counts[role] == 0:
					weight += 15
	return clampi(weight * saturation(role) / WEIGHT_UNIT, MIN_WEIGHT, MAX_WEIGHT)


## Apply the same soft limit to a partner's chance. The first protection duo can still form.
func saturation(role: int) -> int:
	if role == Role.DENIAL or role == Role.DISPLACEMENT:
		var control := counts[Role.DENIAL] + counts[Role.DISPLACEMENT]
		if control >= 2:
			return 40
		if counts[role] > 0:
			return 65
	if role == Role.SUPPORT and counts[role] > 0:
		return 45 if counts[role] > 1 else 65
	if role == Role.PROJECTILE and counts[role] >= 3:
		return 75
	return WEIGHT_UNIT


## Preserve the original draw exactly when all weights stay at their authored values.
func adjust_weights(t: SpawnTable, open: PackedInt32Array, weights: PackedInt32Array) -> void:
	if total == 0 and preference == 0:
		return
	var scaled := false
	for k in open.size():
		var percent := bias(t.kinds[open[k]])
		if not scaled and percent != WEIGHT_UNIT:
			for earlier in k:
				weights[earlier] *= WEIGHT_UNIT
			scaled = true
		if scaled:
			weights[k] *= percent


## Partners must not stack on the lead or occupy the last open direction.
func partner_fits(w: World, q: Vector2) -> bool:
	if retreat >= 0 and sector(q - w.player_pos()) == retreat:
		return false
	for other in taken:
		if (q - other).length_squared() < 1.21:
			return false
	return true
