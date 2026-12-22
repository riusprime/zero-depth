extends World
## An endless, unsaved Keeper run. The ledger counts completed phases, while
## phase_number is the current fight. The sub-waves only belong to the director.

const Ledger := preload("rewards/trial_rewards.gd")
const Seal := preload("turning_seal.gd")
const Crowd := preload("acclaim.gd")
const Director := preload("phase_director.gd")
const Loadout := preload("trial_loadout.gd")
const K := ActorStore.Kind
const RADIUS := 15.0
const SPELL_IDS := Loadout.SPELL_IDS
const CHAMPIONS := Director.CHAMPIONS
const ELITES := Director.ELITES
const RECOVERY := 20
const ELITE_RECOVERY := 25
const CHAMPION_RECOVERY := 40
const ATTACK_LIMIT := 2
const DELAY_TICKS := 12
const ALTAR_REACH := 2.15
const ALTAR_STEP := 5.85
const UP := Vector2(-0.70710678, 0.70710678)
const RIGHT := Vector2(0.70710678, 0.70710678)
const SECOND := SimTick.TICKS_PER_SECOND

var ledger: Ledger
var court := Crowd.new()
var seal := Seal.new()
var equipment := Loadout.new()
var director: Director
var centre: Vector2
var phase_number := 0
var combat_ticks := 0
var next_seal := -1
var recovered := 0
var phase_kills := 0
var phase_damage := 0
var altars := PackedVector2Array()
var altar_ids: Array[StringName] = []
var nearby := -1
var altar_tick := -1
var star_id: int:
	get:
		return director.star_id
var _hazards: RngStream
var _patterns := PackedInt32Array()
var _took_damage := false


func prepare(repo: ContentRepository) -> void:
	ledger = Ledger.new(seed_value)
	_hazards = RngStream.derive(seed_value, "trial_hazards")
	centre = floor_layout.start_pos
	director = Director.new(seed_value, centre, RADIUS)
	heat = null
	reward_table.shard_permille = 0
	elite_rules = EliteCompiler.compile_rules(repo.get_def(&"elite_rules", &"rules"))
	elite_rules.core_drop_permille = 0
	spell_tables = SpellCompiler.compile(repo, item_tables)
	spell_rules = SpellCompiler.compile_rules(repo)
	# Campaign champions normally meet a Keeper with a whole floor of upgrades.
	# These local tables spare a five-pick Keeper the 50 HP opening hit.
	for boss in boss_tables:
		if boss.kind in CHAMPIONS:
			for move in boss.attacks:
				move.damage = roundi(move.damage * 0.62)
				move.orb_damage = roundi(move.orb_damage * 0.62)
	trial_spells = TrialSpells.new(RADIUS)
	trial_spells.install_tables(self)
	equipment.setup(self, repo)
	# Tangent walls keep the nav field, bouncing shots and dash collision on the same rim.
	var ring: Array[Obb] = []
	for n in 64:
		var angle := n * 64
		var half := Vector2(0.7, RADIUS * 0.055)
		ring.append(Obb.make(centre + Kin.dir(angle) * (RADIUS + half.x), half, angle))
	set_walls(ring)
	flood_nav()
	_open_altars()


func at_altars() -> bool:
	return not altars.is_empty()


func choosing_card() -> bool:
	return ledger.pending() and not at_altars()


func _open_altars() -> void:
	actors.set_pos(0, centre)
	vel = Vector2.ZERO
	for n in ledger.offers.size():
		var across := (n - (ledger.offers.size() - 1) * 0.5) * ALTAR_STEP
		altars.append(centre + UP * 4.2 + RIGHT * across)
		altar_ids.append(ledger.offers[n].id)
	nearby = -1


## Safe exploration uses the same locomotion, camera and walls as combat.
## There are no attacks, passive heals or elapsed phase time at the altars.
func _approach(frame: InputFrame) -> void:
	move_intent = frame.move
	aim_angle = frame.aim_angle
	actors.facing[0] = aim_angle
	PlayerBuild.note_facing(self)
	_move_and_collide()
	if tick < trial_spells.frenzied_until:
		trial_spells.frenzied_until += 1
	tick += 1
	nearby = -1
	for n in altars.size():
		if player_pos().distance_squared_to(altars[n]) <= ALTAR_REACH * ALTAR_REACH:
			nearby = n
			break
	if nearby >= 0 and frame.pressed & InputFrame.INTERACT:
		choose(nearby)


func choose(index: int, school := -1) -> bool:
	if at_altars() and (index < 0 or index != nearby):
		return false
	if not ledger.choose(index, school):
		return false
	if at_altars():
		altar_tick = tick
		altars.clear()
		altar_ids.clear()
		nearby = -1
	if not ledger.pending():
		_begin_phase()
	elif ledger.phase == &"bonus_relic":
		# The pause menu is available at the altars. Show the card we just took.
		_apply_build()
		trial_spells.clear_phase(self)
		_open_altars()
	return true


func cycle() -> int:
	return 1 + maxi(0, phase_number - 1) / Ledger.CYCLE


func round_in_cycle() -> int:
	return 1 + maxi(0, phase_number - 1) % Ledger.CYCLE


func _apply_build() -> void:
	equipment.apply(self, ledger)


func _clear_actions() -> void:
	dash_cooldown_left = 0
	dash_ticks_left = 0
	input_buffer.fill(0)
	kit = KitState.new()
	shot_cd = 0
	swing_t = 0
	combo_window = 0
	freeze_ticks = 0
	vel = Vector2.ZERO
	actors.invuln[0] = 0


func _begin_phase() -> void:
	phase_number = ledger.wave + 1
	combat_ticks = 0
	phase_kills = 0
	phase_damage = 0
	_clear_actions()
	_apply_build()
	_took_damage = false
	director.begin(self, phase_number)
	next_seal = 12 * SECOND if phase_number == 1 else 7 * SECOND
	if director.marked():
		next_seal = 16 * SECOND
	seal.enemy_scale = Director.benchmark(phase_number) / 80.0


func step(frame: InputFrame) -> void:
	if player_dead() or choosing_card():
		return
	if at_altars():
		_approach(frame)
		return
	var before := last_event_seq()
	var frozen := freeze_ticks > 0
	if not frozen:
		equipment.defend(self, ledger)
		_space_attacks()
	super.step(equipment.actions(self, frame))
	if frozen:
		return
	combat_ticks += 1
	if player_dead():
		_tally(before)
		return
	if director.arena.active:
		director.arena.advance(self, combat_ticks)
	elif combat_ticks >= director.duration:
		seal.active = false
	elif not seal.active and combat_ticks >= next_seal and combat_ticks + 150 < director.duration:
		_start_seal()
	seal.advance(self)
	if player_dead():
		_tally(before)
		return
	equipment.advance(self, ledger, before, combat_ticks)
	_tally(before)
	court.advance(self, before, seal.elite_hit, seal.dodged or director.arena.dodged)
	if director.complete(self, combat_ticks):
		_finish_phase()
	else:
		director.advance(self, combat_ticks)
	equipment.respond(self, ledger, court.dodge_tick == tick, court.frenzy_tick == tick)


## Every side bolt has its own flight and damage. Share a root within this
## shot so the same enemy can take one bonus hit, even across different ticks.
func _apply_spawns() -> void:
	var first := projectiles.size()
	super._apply_spawns()
	if trial_spells == null or trial_spells.extra_shots.size() < 2:
		return
	var root := -1
	for i in range(first, projectiles.size()):
		if not trial_spells.is_side_bolt(projectiles, i):
			continue
		if root < 0:
			root = projectiles.ids[i]
		projectiles.root_id[i] = root


## Combat DPS is informational only. Count actual HP removed, with no overkill
## and no damage from the floor. None of these totals feed the director.
func _tally(cursor: int) -> void:
	for e in events_since(cursor):
		if e.target_id == actors.ids[0]:
			if e.kind == SimEvent.Kind.DAMAGE and e.amount_applied > 0:
				_took_damage = true
			continue
		if e.owner_id != actors.ids[0]:
			continue
		if e.kind == SimEvent.Kind.KILL:
			phase_kills += 1
		elif e.kind == SimEvent.Kind.DAMAGE:
			phase_damage += e.amount_applied


func phase_dps() -> int:
	return roundi(float(phase_damage * SECOND) / maxi(1, combat_ticks))


## Movement is unrestricted. A formation can chase together but only the
## leading pair can charge or shoot together. A tell already up is never cut.
func _space_attacks() -> void:
	var free := ATTACK_LIMIT + int(phase_number >= 13) + int(phase_number >= 19)
	var charges := 2
	var volleys := 2
	if seal.threatening(player_pos()) or director.arena.threatening(player_pos()):
		free -= 1
	if boss_alive():
		free -= 1
	for i in range(1, actors.size()):
		if BossAi.is_boss_kind(actors.kinds[i]):
			continue
		if actors.state[i] == EnemyAi.State.WINDUP or actors.state[i] == EnemyAi.State.ACTIVE:
			free -= 1
			var role := EnemyAi.behaviour_of(actors.kinds[i])
			charges -= int(role == K.CHARGER)
			volleys -= int(role in [K.NEEDLE, K.SNIPER, K.ARC_CASTER])
	# Rotate priority on each retry so an old shooter cannot monopolize a lane.
	var count := actors.size() - 1
	for n in count:
		var i := 1 + (n + combat_ticks / DELAY_TICKS) % count
		if actors.state[i] != EnemyAi.State.MOVE or actors.frozen_t[i] > 0:
			continue
		var kind := actors.kinds[i]
		if kind == K.GRAVITY_NODE or BossAi.is_boss_kind(kind):
			continue
		var elite := EliteAi.is_elite_kind(kind)
		if actors.cd[i] > 1 and (not elite or actors.fire_cd[i] > 1):
			continue
		var distance := actors.pos(i).distance_to(player_pos())
		if not elite and distance > enemy_table(kind).attack_range_m:
			continue
		var role := EnemyAi.behaviour_of(kind)
		if role == K.NEEDLE and distance < enemy_table(kind).flee_distance_m:
			continue
		if director.arena.kind == &"divide" and not EnemyAi.sees_player(self, actors.pos(i)):
			continue
		var charge := int(role == K.CHARGER)
		var volley := int(role in [K.NEEDLE, K.SNIPER, K.ARC_CASTER])
		if free > 0 and distance < 12.0 and charge <= charges and volley <= volleys:
			free -= 1
			charges -= charge
			volleys -= volley
		else:
			actors.cd[i] = maxi(actors.cd[i], DELAY_TICKS)
			if elite:
				actors.fire_cd[i] = maxi(actors.fire_cd[i], DELAY_TICKS)


## Shuffle a complete set. Never repeat the last hazard across bag boundaries.
func _start_seal() -> void:
	if _patterns.is_empty():
		for pattern in Seal.COUNT:
			_patterns.append(pattern)
	var pick := _hazards.range_int(0, _patterns.size() - 1)
	if _patterns.size() > 1 and _patterns[pick] == seal.pattern:
		pick = (pick + 1) % _patterns.size()
	var pattern := _patterns[pick]
	_patterns.remove_at(pick)
	var angle := 512 + 1024 * _hazards.range_int(0, 3)
	var offset := 3.25 if _hazards.range_int(0, 1) == 1 else -3.25
	seal.start(self, RADIUS, angle, offset, pattern)
	next_seal = combat_ticks + maxi(470, 770 - 26 * phase_number) + _hazards.range_int(-42, 42)


func _finish_phase() -> void:
	seal.active = false
	director.finish(self)
	# Retire survivors without calling kill hooks, counting kills or paying twice.
	_remove_dead()
	BossChallenge.dissolve_floor(self)
	_pending_enemies.clear()
	_pending_projectiles.clear()
	projectiles = ProjectileStore.new()
	mines = MineStore.new()
	variants = VariantState.new()
	bosses = BossStore.new()
	boss_fight = BossFightStore.new()
	boss_id = -1
	elites = null
	_clear_actions()
	trial_spells.clear_phase(self)
	ledger.clear_wave(phase_number, director.arena.is_curse())
	if not _took_damage:
		court.cheer(self, 2)
	var heal := RECOVERY
	if director.marked():
		heal = CHAMPION_RECOVERY if round_in_cycle() == Ledger.CYCLE else ELITE_RECOVERY
	recovered = mini(actors.max_hp[0] - actors.hp[0], heal)
	actors.hp[0] += recovered
