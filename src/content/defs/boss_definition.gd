class_name BossDefinition
extends ContentDef
## A boss (PLAN v0.3.0 C; CONTENT_SCHEMA §4; BLUEPRINT §F): body numbers, armour by hit direction (like the
## Warden's), a stagger meter (hits fill it; full -> staggered for stagger_seconds, then it resets), phases at HP
## thresholds, its attacks, and its arena (the boss room's size in cells and its interior template, which the
## floor generator reads). Every number is a starting value the owner tunes after playing.

@export var name_key: StringName
## The Codex's line about this boss (a locale key; empty shows no line).
@export var desc_key: StringName
@export var hp := 1000
@export var radius_m := 1.2
@export var move_speed_mps := 1.5
## Degrees per second it turns while pursuing (0 = always faces the player).
@export var turn_rate_dps := 0.0
## Pursuit stops this far from the player (0 = walks into melee).
@export var keep_distance_m := 0.0
## Armour by the direction a hit comes from (0 arcs = none): as the Warden (CONTENT_SCHEMA §3). v0.8.0 BS1 (owner O5,
## S2): front_mult_permille 0 is a shield that blocks every hit from the front arc (the Warlord's; Damage tags it
## BLOCKED, the hit sparks).
@export var front_arc_degrees := 0.0
@export var front_mult_permille := 1000
@export var rear_arc_degrees := 0.0
@export var rear_mult_permille := 1000
## Stagger: meter size in damage points, its decay per second, and how long a full meter staggers.
@export var stagger_size := 200
@export var stagger_decay_per_second := 10.0
@export var stagger_seconds := 2.5
@export var attacks: Array[BossAttackDefinition] = []
@export var phases: Array[BossPhaseDefinition] = []
## The boss room: its size in cells and its interior template (BossSchemas.ARENA_TEMPLATES index), always open: a
## boss room is empty (BossSchemas.ARENA_MECHANIC_PIECES).
@export var arena_cells := Vector2i(2, 2)
@export_enum("open", "scatter", "pillars", "centre", "cross", "lines", "bunkers")
var arena_template := 0
## Boss challenge (v0.3.0 BX, PLAN L17 and L26). Distances are from the boss's edge to the player.
## Ranged armour: the player's hits deal full damage up to ranged_full_m away, falling linearly to
## ranged_far_permille at ranged_far_m and beyond (1000 = no ranged armour).
@export var ranged_full_m := 5.0
@export var ranged_far_m := 12.0
@export var ranged_far_permille := 1000
## Punish: stay farther than punish_distance_m for punish_seconds and it performs punish_attack (empty = none).
@export var punish_distance_m := 9.0
@export var punish_seconds := 4.0
@export var punish_attack: StringName
## Weak point: after an attack whose opens_weak_point is set, it is open for weak_point_seconds; hits from within
## weak_point_range_m deal weak_point_mult_permille and fill the stagger meter at weak_point_stagger_permille.
@export var weak_point_seconds := 2.0
@export var weak_point_range_m := 2.5
@export var weak_point_mult_permille := 1000
@export var weak_point_stagger_permille := 1000
## The Warlord: while the weak point is open the front armour is down (the shield is lifted).
@export var weak_point_drops_armour := false
## Closing arena: from phase arena_close_phase (-1 = not by phase) or after arena_close_after_seconds of fighting
## (0 = not by time), a band creeps in from the room's walls: arena_close_step_m every arena_close_step_seconds
## (0 m = never), each step marked arena_close_warn_seconds first, stopping arena_safe_half_m short of the room's
## centre on each axis. Standing in it hurts arena_hazard_damage every arena_hazard_seconds.
@export var arena_close_phase := -1
@export var arena_close_after_seconds := 0.0
@export var arena_close_step_seconds := 6.0
@export var arena_close_step_m := 0.0
@export var arena_close_warn_seconds := 1.5
@export var arena_safe_half_m := 5.0
@export var arena_hazard_damage := 0
@export var arena_hazard_seconds := 0.5
## Harder AI: every attack's recovery is scaled by recovery_permille, and aimed attacks lead the player by
## lead_seconds of their current velocity.
@export var recovery_permille := 1000
@export var lead_seconds := 0.0
## Aimed windups track the player until their last track_commit_seconds (0 = lock at the start);
## for dash_read_seconds after a dash, aimed attacks go at its landing point (0 = off); beyond gap_close_distance_m
## (from the boss's edge) for gap_close_seconds, it performs gap_close_attack (empty = none).
@export var track_commit_seconds := 0.0
@export var dash_read_seconds := 0.0
@export var gap_close_attack: StringName
@export var gap_close_distance_m := 5.0
@export var gap_close_seconds := 2.0
## True keeps the boss's floor lines (flood / row_flood lanes, their lava) and its shots
## apart in time (BossLava.closes_escape): no line attack while its shots fly, no pattern volley while its lines or lava
## are down. The Foundry's.
@export var lines_clear_shots := false
## BOSSES_4_5.md N1, "every 9 s"; BossTide: > 0 makes the boss perform its phase's signature (the phase's
## first `tide` attack) every signature_every_seconds from one start to the next, the first signature_first_seconds
## after it rises, and never by the weighted pick (0 = none). Every phase then holds a `tide` attack.
@export var signature_every_seconds := 0.0
@export var signature_first_seconds := 3.0
## Where the boss compiles among the floor bosses (BossOrder): 0 for the six before v0.9.0 (by id), 1 and
## on for the bosses added since, after them, so a saved boss index never moves.
@export var save_order := 0
## BOSSES_4_5.md N2; BossTwin: a boss with a twin_kind_id (BossSchemas.TWIN_KINDS) rises as two bodies,
## twin_distance_m apart, sharing one HP and fighting apart (nothing joins them); the twin
## keeps flank_m from the player; a hit on one body speeds the other to anger_speed_permille for anger_seconds.
@export var twin_kind_id: StringName
@export var twin_distance_m := 5.0
@export var flank_m := 4.5
@export var anger_speed_permille := 1400
@export var anger_seconds := 3.0
## The twin's own moveset (the boss's is every other attack), the bolt the body
## standing back casts every twin_bolt_seconds (an attack in no phase).
@export var twin_attack_ids := PackedStringArray()
@export var twin_bolt_attack: StringName
@export var twin_bolt_seconds := 4.0
## The quake pillars this boss raises from a phase on (empty
## = none), and the recap line of a pulse that kills.
@export var quake := {}
@export var quake_cause_key: StringName
## The hazards this boss leaves on its floor (empty: none).
@export var hazard := {}
@export var hazard_cause_key: StringName
## The time mechanics this boss fights with (TimeRules.SPEC; empty: none): the Clockwork Judge's Time Wave, hour
## orbs, stopped gears, slow fields, Rewind and its own return.
@export var time := {}
## The dance this boss fights with (DanceRules.SPEC; empty: none): the Tidecaller's stronger Pull, Riptide, High
## Tide and the Maelstrom.
@export var dance := {}
## The Twin Wardens' own mechanics (WardensRules.SPEC; empty: none): the amber Warden's side dash and sword combo, the
## violet Warden's Mirror Ward and Shadow Swords, the last phase's ward and Through the Rift.
@export var wardens := {}
## The siege this boss fights with (SiegeRules.SPEC; empty: none): the Siege Engine's Target Lock and its boulders,
## the Shockwave that needs cover, and the Doom Shell's ammo cart.
@export var siege := {}
## The forge this boss fights with (ForgeRules.SPEC; empty: none): the Foundry's Forged Plate, its cooling slag,
## Overpressure and the scald gauge.
@export var forge := {}
## The Warlord's own mechanics (WarlordRules.SPEC; empty: none): the War Banner and the Duel's javelin cage.
@export var warlord := {}
## The lattice this boss fights with (LatticeRules.SPEC; empty: none): the Hive Lens fed by its drones, its Focus Beam
## cutting them, the burnt glass and the Lattice of light.
@export var lattice := {}
## The fight's rhythm (BeatRules; empty: none, or its siege's or dance's own): per phase its big beats in order, one
## at a time with calm between, and the attacks it may start meanwhile.
@export var beats := {}


func category() -> StringName:
	return &"bosses"


func validate() -> Array[ValidationIssue]:
	var issues := super.validate()
	var p := resource_path
	if not BossSchemas.KINDS.has(id):
		issues.append(ValidationIssue.new(&"unknown_boss", p, "no boss kind for id %s" % id))
	if String(name_key).is_empty():
		issues.append(ValidationIssue.new(&"missing", p, "name_key is required"))
	if hp <= 0:
		issues.append(ValidationIssue.new(&"not_positive", p, "hp must be > 0"))
	check_positive(issues, "radius_m", radius_m)
	if id == &"heart_of_the_abyss":
		_check_heart(issues)
	else:
		check_positive(issues, "move_speed_mps", move_speed_mps)
	if turn_rate_dps < 0.0 or keep_distance_m < 0.0:
		issues.append(ValidationIssue.new(&"negative", p, "turn rate and keep distance are >= 0"))
	_check_armour(issues)
	if stagger_size <= 0:
		issues.append(ValidationIssue.new(&"not_positive", p, "stagger_size must be > 0"))
	if stagger_decay_per_second < 0.0:
		issues.append(ValidationIssue.new(&"negative", p, "stagger_decay_per_second < 0"))
	if int(round(stagger_seconds * 60.0)) <= 0:
		issues.append(ValidationIssue.new(&"duration", p, "stagger_seconds must be > 0"))
	_check_attacks(issues)
	_check_phases(issues)
	_check_challenge(issues)
	_check_cadence(issues)
	_check_twin(issues)
	HardRules.validate_streams(self, issues)  # The ring stream and the waves
	QuakeRules.validate(self, issues)  # The quake pillars
	HazardRules.validate(self, issues)  # The arena hazards
	TimeRules.validate(self, issues)  # The Clockwork Judge's time mechanics
	DanceRules.validate(self, issues)  # The Tidecaller's dance
	WardensRules.validate(self, issues)  # The Twin Wardens' own mechanics
	SiegeRules.validate(self, issues)  # The Siege Engine's cover and Doom Shell
	ForgeRules.validate(self, issues)  # The Foundry's forge
	WarlordRules.validate(self, issues)  # The Warlord's banner and duel
	LatticeRules.validate(self, issues)  # The Hive Lens's drones, burnt glass and Lattice
	BeatRules.validate(self, issues)  # The fight's rhythm
	# The Heart reserves a fixed 44 m square. Its nominal 4 x 5 footprint
	# spans five rows on the standard 11 x 9 m grid.
	var fixed_heart := id == &"heart_of_the_abyss" and arena_cells == Vector2i(4, 5)
	if (
		not fixed_heart
		and (
			arena_cells.x < 1
			or arena_cells.y < 1
			or arena_cells.x > BossSchemas.ARENA_MAX_CELLS
			or arena_cells.y > BossSchemas.ARENA_MAX_CELLS
		)
	):
		issues.append(
			ValidationIssue.new(
				&"arena", p, "arena_cells must be 1..%d per side" % BossSchemas.ARENA_MAX_CELLS
			)
		)
	if arena_template < 0 or arena_template >= BossSchemas.ARENA_TEMPLATES.size():
		issues.append(
			ValidationIssue.new(&"arena", p, "unknown arena_template %d" % arena_template)
		)
	elif arena_template != BossSchemas.ARENA_TEMPLATE_EMPTY:
		issues.append(
			ValidationIssue.new(
				&"arena", p, "a boss room is empty: arena_template must be open (BossSchemas)"
			)
		)
	return issues


## A cadence needs a `tide` attack in every phase, a first one at least the intro away, and a period
## longer than each phase's tide (its windup, pull and push). or an `echo` (the Clockwork Judge's), the
## period longer than its windup and its replay (as long as its recording). or a Lights Out (the Lantern
## Shade's), the period longer than its windup and its time to the dark.
func _check_cadence(issues: Array[ValidationIssue]) -> void:
	if signature_every_seconds == 0.0:
		return
	var p := resource_path
	if signature_every_seconds < 0.0 or signature_first_seconds < 0.0:
		issues.append(ValidationIssue.new(&"negative", p, "the signature's cadence is >= 0"))
	for a in attacks:
		ShadeRules.check_cadence(a, signature_every_seconds, issues, p)  # The dark lifts in time
	for ph in phases:
		var tide: BossAttackDefinition = null
		for aid in ph.attack_ids:
			var a := attack(StringName(aid))
			if (
				a != null
				and (a.move == &"tide" or a.move == &"echo" or ShadeRules.is_lights_out(a))
			):
				tide = a
				break
		if tide == null:
			issues.append(
				ValidationIssue.new(&"attacks", p, "a cadence needs a tide in every phase")
			)
			continue
		var span := (
			tide.telegraph_seconds
			+ float(tide.shape_params.get("pull_seconds", 0.0))
			+ float(tide.shape_params.get("push_seconds", 0.0))
			+ float(tide.shape_params.get("record_seconds", 0.0))
			+ float(tide.shape_params.get("dark_seconds", 0.0))
		)  # Lights Out to its dark
		if signature_every_seconds <= span:
			issues.append(
				ValidationIssue.new(&"duration", p, "signature_every_seconds must exceed its tide")
			)


## BOSSES_4_5.md N2: a twin's kind is known; it rises a real distance away; its anger speeds a body (1000..2000 per
## mille) for a real time. Crossfire and the Sword Lane (`chain_sweep`) need a twin.
func _check_twin(issues: Array[ValidationIssue]) -> void:
	var p := resource_path
	var twin_moves := attacks.filter(
		func(a: BossAttackDefinition) -> bool:
			return a != null and (a.move == &"crossfire" or a.move == &"chain_sweep")
	)
	if String(twin_kind_id).is_empty():
		if not twin_moves.is_empty():
			issues.append(
				ValidationIssue.new(&"attacks", p, "Crossfire and the Sword Lane need a twin")
			)
		return
	if not BossSchemas.TWIN_KINDS.has(twin_kind_id):
		issues.append(ValidationIssue.new(&"unknown_boss", p, "no twin kind %s" % twin_kind_id))
	if twin_distance_m <= 0.0:
		issues.append(ValidationIssue.new(&"not_positive", p, "twin_distance_m must be > 0"))
	if (
		anger_speed_permille < 1000
		or anger_speed_permille > BossSchemas.TWIN_ANGER_MAX_PERMILLE
		or anger_seconds <= 0.0
		or flank_m <= 0.0
	):
		issues.append(ValidationIssue.new(&"range", p, "anger 1000..2000 per mille, > 0 s"))
	_check_twin_roles(issues)


## The twin's moveset and its bolt name real attacks, and the bolt's clock is real.
func _check_twin_roles(issues: Array[ValidationIssue]) -> void:
	var p := resource_path
	for id in twin_attack_ids:
		if attack(StringName(id)) == null:
			issues.append(ValidationIssue.new(&"unknown_attack", p, "no twin attack %s" % id))
	if twin_bolt_attack == &"" or attack(twin_bolt_attack) == null:
		issues.append(ValidationIssue.new(&"missing", p, "a twin needs its standing-back bolt"))
	if twin_bolt_seconds <= 0.0:
		issues.append(ValidationIssue.new(&"not_positive", p, "the twins' clocks are > 0 s"))


## The attack with this id, or null.
func attack(attack_id: StringName) -> BossAttackDefinition:
	for a in attacks:
		if a != null and a.id == attack_id:
			return a
	return null


func _check_attacks(issues: Array[ValidationIssue]) -> void:
	if attacks.is_empty():
		issues.append(ValidationIssue.new(&"attacks", resource_path, "a boss needs attacks"))
	var seen := {}
	for a in attacks:
		if a == null:
			issues.append(ValidationIssue.new(&"missing", resource_path, "an attack is missing"))
			continue
		if seen.has(a.id):
			issues.append(
				ValidationIssue.new(&"duplicate_id", resource_path, "attack %s twice" % a.id)
			)
		seen[a.id] = true
		a.validate_into(issues, resource_path)


func _check_phases(issues: Array[ValidationIssue]) -> void:
	var p := resource_path
	if phases.is_empty():
		issues.append(ValidationIssue.new(&"phases", p, "a boss needs at least one phase"))
		return
	var last := 1001
	for k in phases.size():
		var ph := phases[k]
		if ph == null:
			issues.append(ValidationIssue.new(&"missing", p, "phase %d is missing" % k))
			continue
		var th := ph.hp_threshold_permille
		if k == 0 and th != 1000:
			issues.append(ValidationIssue.new(&"phases", p, "the first phase starts at 1000"))
		if th < 1 or th >= last:
			issues.append(
				ValidationIssue.new(
					&"phases", p, "phase thresholds must fall strictly, within 1..1000"
				)
			)
		last = th
		if ph.attack_ids.is_empty():
			issues.append(ValidationIssue.new(&"phases", p, "phase %d has no attacks" % k))
		for aid in ph.attack_ids:
			if attack(StringName(aid)) == null:
				issues.append(
					ValidationIssue.new(&"unknown_attack", p, "phase %d: no attack %s" % [k, aid])
				)
		if not String(ph.entry_attack).is_empty() and attack(ph.entry_attack) == null:
			issues.append(
				ValidationIssue.new(
					&"unknown_attack", p, "phase %d: no entry attack %s" % [k, ph.entry_attack]
				)
			)
		if ph.speed_permille < 0 or ph.cooldown_permille < 0:
			issues.append(ValidationIssue.new(&"negative", p, "phase %d: negative per mille" % k))


## The six slots index saved casts and the matching death recap causes.
func _check_heart(issues: Array[ValidationIssue]) -> void:
	var ids := [
		&"cosmic_pulse",
		&"gravitational_wells",
		&"oblivion_ray",
		&"orbital_barrage",
		&"accretion_disk",
		&"consumption"
	]
	var moves := [
		&"abyss_orbs",
		&"abyss_well",
		&"abyss_ray",
		&"abyss_orbs",
		&"abyss_orbs",
		&"abyss_consumption"
	]
	var valid := move_speed_mps == 0.0 and phases.size() == 3 and attacks.size() == ids.size()
	for i in mini(attacks.size(), ids.size()):
		var a := attacks[i]
		if a == null or a.id != ids[i] or a.move != moves[i]:
			valid = false
			continue
		var p := a.shape_params
		for field in p:
			if float(p[field]) <= 0.0:
				valid = false
		if a.move == &"abyss_orbs":
			var count := int(p.get("shot_count", 0))
			valid = valid and (count >= 14 and count <= 18 if i == 0 else count == 3)
		elif a.move == &"abyss_ray":
			valid = valid and a.lock_seconds >= 0.5
		elif a.move == &"abyss_consumption":
			var reach := float(p.get("distance_m", 0.0))
			var hit := float(p.get("inner_radius_m", 0.0))
			valid = valid and reach - hit > radius_m and reach + hit < float(p.get("radius_m", 0.0))
			valid = valid and a.damage < 50 and a.active_seconds > 0.0
	for i in mini(phases.size(), 3):
		var ph := phases[i]
		if ph == null or ph.hp_threshold_permille != [1000, 700, 350][i]:
			valid = false
		elif ph.attack_ids.has("consumption") or (i == 0 and ph.attack_ids.has("accretion_disk")):
			valid = false
	if not valid:
		issues.append(ValidationIssue.new(&"heart", resource_path, "Invalid Heart encounter rules"))


## As the Warden's (CONTENT_SCHEMA §3): arcs 0..360 that don't overlap, a front multiplier that softens without
## blocking (1..1000) and a rear one that doesn't soften (1000..3000).
func _check_armour(issues: Array[ValidationIssue]) -> void:
	var p := resource_path
	for pair in [["front_arc_degrees", front_arc_degrees], ["rear_arc_degrees", rear_arc_degrees]]:
		if pair[1] < 0.0 or pair[1] > 360.0:
			issues.append(ValidationIssue.new(&"armour", p, "%s must be within 0..360" % pair[0]))
	if front_arc_degrees + rear_arc_degrees > 360.0:
		issues.append(ValidationIssue.new(&"armour", p, "the armour arcs overlap"))
	if front_mult_permille < 0 or front_mult_permille > 1000:
		issues.append(ValidationIssue.new(&"armour", p, "front_mult_permille must be 0..1000"))
	if rear_mult_permille < 1000 or rear_mult_permille > 3000:
		issues.append(ValidationIssue.new(&"armour", p, "rear_mult_permille must be 1000..3000"))


## Boss challenge: ranged armour, the punish move, the weak point, the closing arena, the harder AI.
func _check_challenge(issues: Array[ValidationIssue]) -> void:
	var p := resource_path
	if ranged_full_m < 0.0 or ranged_far_m <= ranged_full_m:
		issues.append(
			ValidationIssue.new(&"challenge", p, "needs 0 <= ranged_full_m < ranged_far_m")
		)
	if ranged_far_permille < 1 or ranged_far_permille > 1000:
		issues.append(ValidationIssue.new(&"challenge", p, "ranged_far_permille must be 1..1000"))
	if not String(punish_attack).is_empty():
		if attack(punish_attack) == null:
			issues.append(
				ValidationIssue.new(&"unknown_attack", p, "no punish attack %s" % punish_attack)
			)
		if punish_distance_m <= 0.0 or int(round(punish_seconds * 60.0)) < 1:
			issues.append(
				ValidationIssue.new(&"challenge", p, "punish distance and time must be > 0")
			)
	if weak_point_seconds < 0.0 or weak_point_range_m <= 0.0:
		issues.append(ValidationIssue.new(&"challenge", p, "weak point time >= 0, range > 0"))
	for pair in [
		["weak_point_mult_permille", weak_point_mult_permille],
		["weak_point_stagger_permille", weak_point_stagger_permille]
	]:
		if pair[1] < 1000 or pair[1] > 4000:
			issues.append(ValidationIssue.new(&"challenge", p, "%s must be 1000..4000" % pair[0]))
	if arena_close_phase < -1 or arena_close_phase >= phases.size():
		issues.append(ValidationIssue.new(&"challenge", p, "arena_close_phase is not a phase"))
	if arena_close_after_seconds < 0.0 or arena_close_step_m < 0.0 or arena_safe_half_m <= 0.0:
		issues.append(ValidationIssue.new(&"challenge", p, "arena closing numbers out of range"))
	var step := int(round(arena_close_step_seconds * 60.0))
	var warn := int(round(arena_close_warn_seconds * 60.0))
	if warn < BehaviourSchemas.MIN_TELEGRAPH_TICKS or step <= warn:
		issues.append(
			ValidationIssue.new(
				&"telegraph_short",
				p,
				"the closing band's warning must last the telegraph minimum and fit in its step"
			)
		)
	if arena_hazard_damage < 0 or int(round(arena_hazard_seconds * 60.0)) < 1:
		issues.append(ValidationIssue.new(&"challenge", p, "arena hazard damage >= 0, period > 0"))
	if recovery_permille < 1 or recovery_permille > 2000:
		issues.append(ValidationIssue.new(&"challenge", p, "recovery_permille must be 1..2000"))
	if lead_seconds < 0.0 or lead_seconds > 1.0:
		issues.append(ValidationIssue.new(&"challenge", p, "lead_seconds must be 0..1"))
	if track_commit_seconds < 0.0 or dash_read_seconds < 0.0 or dash_read_seconds > 2.0:
		issues.append(
			ValidationIssue.new(&"challenge", p, "track_commit >= 0 and dash_read 0..2 s")
		)
	if not String(gap_close_attack).is_empty():
		if attack(gap_close_attack) == null:
			issues.append(
				ValidationIssue.new(
					&"unknown_attack", p, "no gap-close attack %s" % gap_close_attack
				)
			)
		if gap_close_distance_m <= 0.0 or int(round(gap_close_seconds * 60.0)) < 1:
			issues.append(
				ValidationIssue.new(&"challenge", p, "gap-close distance and time must be > 0")
			)
	for a in attacks:  # A big attack's punish window, after recovery_permille
		if a == null or a.hit_class != &"big":
			continue
		var rec := int(round(a.recovery_seconds * 60.0)) * recovery_permille / 1000
		if id == &"heart_of_the_abyss":
			# Its sustained ray and crystal delivery end in distinct, longer windows.
			if a.move == &"abyss_ray" and rec == 150:
				continue
			if a.move == &"abyss_consumption" and rec == 300:
				continue
		if rec < BossSchemas.PUNISH_MIN_TICKS or rec > BossSchemas.PUNISH_MAX_TICKS:
			issues.append(
				ValidationIssue.new(
					&"punish", p, "attack %s: a big attack recovers 0.6..0.9 s (its window)" % a.id
				)
			)
	for a in attacks:
		if a == null or String(a.follow_up).is_empty():
			continue
		if attack(a.follow_up) == null or a.follow_up == a.id:
			issues.append(
				ValidationIssue.new(
					&"unknown_attack", p, "attack %s: bad follow-up %s" % [a.id, a.follow_up]
				)
			)
