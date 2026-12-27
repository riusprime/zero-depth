extends RefCounted
## Temporary Playground matches for the optional Studio player. This only uses
## memory. Neither the campaign session nor its profile is created here.
const K := ActorStore.Kind
const HOLD := 1 << 20
const ELITES := {
	&"breaker": [K.BREAKER, [&"ground_slam", &"punch"], [2.83, 2.18]],
	&"rift_hunter": [K.RIFT_HUNTER, [&"rift_step"], [5.1]],
	&"conduit": [K.CONDUIT, [&"charged_beam", &"orb_fan"], [6.65, 6.5]]
}
const STAGES := {
	&"breaker": &"ruins",
	&"rift_hunter": &"frozen_shore",
	&"conduit": &"red_canyon",
	&"gatekeeper": &"ruins",
	&"warlord": &"ruins",
	&"brood_mother": &"night_rocks",
	&"hive_lens": &"night_rocks",
	&"foundry": &"red_canyon",
	&"siege_engine": &"red_canyon",
	&"lantern_shade": &"starfall",
	&"tidecaller": &"frozen_shore",
	&"twin_wardens": &"frozen_shore",
	&"clockwork_judge": &"starfall",
	&"tollmaster": &"belfry",
	&"graftheart": &"wispwood",
	&"silk_leviathan": &"hanging_market",
	&"colossus": &"night_rocks",
	&"prism": &"starfall",
	&"nemesis": &"starfall",
	&"enemies": &"ruins",
	&"keeper": &"ruins"
}
const DRILLS := [
	&"perfect_vent",
	&"vent_and_breaker",
	&"vent_and_gatekeeper",
	&"overheat_and_stall",
	&"time_your_vent"
]
const FRONT := Vector2(0.70710678, -0.70710678)
const SIDE := Vector2(0.70710678, 0.70710678)
const FINALS := [&"colossus", &"prism", &"nemesis"]
const OTHER_TWIN := [
	&"orb_volley",
	&"rune_ring",
	&"blink",
	&"warden_bolt",
	&"mirror_ward",
	&"whole_ward",
	&"shadow_swords"
]
const WIDE := [
	&"mortar_grid",
	&"molten_flood",
	&"shadow_swords",
	&"root_fork",
	&"crosswind",
	&"fallen_return",
	&"verdict",
	&"great_javelin",
	&"shockwave",
	&"spike_chase",
	&"bell_peal"
]
const ARC := Vector2(1.0, -.19)
const OPENING := 38
var repo: ContentRepository
var moves := {}
var names := {}
var stages: Array[StringName] = []
var hero := &"cream"
var foe := &"breaker"
var move := &"ground_slam"
var stage := &"ruins"
var w: World
var reader: WorldReader
var biome: BiomeDefinition
var subject := -1
var source := Vector2.ZERO
var target := Vector2.ZERO
var center := Vector2.ZERO
var view_size := 13.0
var strike := -1
var end := 240
var charge := -1
var fired := false
var _types := {}
var _k := 0


func _init() -> void:
	repo = ContentRepository.load_all()
	for id: StringName in STAGES:
		moves[id] = []
		names[id] = String(id).capitalize()
	for id: StringName in ELITES:
		moves[id] = ELITES[id][1].duplicate()
	var tables := ContentCompiler.compile_bosses(repo)
	tables.append_array(
		ContentCompiler.compile_final_bosses(repo, PlaygroundScenario.final_run(repo))
	)
	for t: BossTable in tables:
		if not moves.has(t.id):
			continue
		names[t.id] = tr(t.name_key)
		for attack in t.attacks:
			moves[t.id].append(attack.id)
	var run: RunDefinition = repo.get_def(&"run", Main.RUN_ID)
	for id: StringName in run.biomes:
		if not stages.has(id):
			stages.append(id)
	for t: EnemyTable in ContentCompiler.compile_enemies(repo):
		if t == null or t.kind < K.CHARGER or BossAi.is_boss_kind(t.kind):
			continue
		if EliteAi.is_elite_kind(t.kind):
			for id: StringName in ELITES:
				if ELITES[id][0] == t.kind:
					names[id] = tr(t.name_key)
			continue
		# Wire posts and lens drones are children of other actors.
		if t.kind in [K.WIRE_POST, K.LENS_DRONE]:
			continue
		var key := StringName(ActorStore.Kind.keys()[t.kind].to_lower())
		_types[key] = t.kind
		moves[&"enemies"].append(key)
	names[&"enemies"] = "Regular enemies"
	moves[&"keeper"] = DRILLS.duplicate()
	names[&"keeper"] = "Keeper · Heat and vent"


func choose(id: StringName) -> void:
	foe = id
	move = moves[id][0]
	stage = STAGES[id]


func build() -> void:
	biome = repo.get_def(&"biomes", stage)
	w = PlaygroundScenario.build(repo, &"gun", biome, Vector2i(3, 3), false)
	reader = WorldReader.new(w)
	_k = 0
	charge = -1
	strike = -1
	fired = false
	center = w.floor_layout.rooms[0].get_center()
	var a := w.actors
	a.invuln[0] = HOLD
	a.hp[0] = HOLD
	a.max_hp[0] = HOLD
	if foe == &"keeper":
		_heat_cast()
		return
	a.set_pos(0, center + Vector2(3.9, -1.25))
	if ELITES.has(foe):
		var data: Array = ELITES[foe]
		var slot: int = data[1].find(move)
		var gap: float = data[2][slot]
		source = center - ARC.normalized() * gap * .5
		target = center + ARC.normalized() * gap * .5
		subject = Elites.spawn(w, data[0], source, Elites.Source.DEV)
		var i := a.index_of(subject)
		var rule := EliteAi.table_of(w, i)
		var basic := slot > 0
		a.cd[i] = HOLD if basic else OPENING
		a.fire_cd[i] = OPENING if basic else HOLD
		end = OPENING + (rule.basic_windup_ticks if basic else rule.windup_ticks) + 99
		view_size = 10.1 if foe == &"breaker" else 12.4
	elif foe == &"enemies":
		var gap := 6.5
		if move == &"rock_lurker":
			gap = 1.94  # Just inside the boulder's wake radius.
		elif move == &"gravity_node":
			gap = 4.65
		source = center - ARC.normalized() * gap * .5
		target = center + ARC.normalized() * gap * .5
		subject = w.add_enemy(_types[move], source)
		if move == &"mender":
			var patient := a.index_of(w.add_enemy(K.WARDEN, source + Vector2(1.7, -2.0)))
			a.hp[patient] = maxi(1, a.max_hp[patient] / 3)
		view_size = 12.5
		end = 420
	else:
		_place_boss()
	a.set_pos(0, target)
	a.facing[0] = Kin.angle_of(source - target)
	w.aim_angle = a.facing[0]  # Ready before the avatar's first idle pose.
	a.facing[a.index_of(subject)] = Kin.angle_of(target - source)


func _place_boss() -> void:
	var a := w.actors
	source = center + Vector2(-1.1, 1.1)
	target = center + Vector2(3.9, -1.25)
	var i := -1
	if foe in FINALS:
		if foe == &"nemesis":
			# The Fallen copies the player's wand while rising.
			for card: StringName in [&"gun_twin", &"ember_core", &"halo_shot"]:
				for slot in w.item_tables.size():
					if w.item_tables[slot].id == card:
						Offers.apply(w, slot)
						CardLevels.set_level(w, slot, 2)
						break
		PlaygroundApi.new(w).summon_final_now(FINALS.find(foe))
		i = FinalBoss.body_index(w)
		a.set_pos(i, source)
	else:
		for t in w.boss_tables.size():
			if w.boss_tables[t].id == foe:
				i = a.index_of(w.spawn_boss(t, source))
				break
	var j := BossTwin.partner_of(w, i)
	for body in [i, j]:
		if body >= 0:
			EnemyAi.enter_state(a, body, EnemyAi.State.MOVE)
			a.invuln[body] = 0
			a.cd[body] = HOLD
	if j >= 0:
		a.set_pos(j, center + Vector2(2.4, 1.55))
		if move in OTHER_TWIN:
			w.bosses.twin_phase[BossTwin.pair_of(w, i)] = BossTwin.P_BOTH
			i = j
			source = a.pos(i)
	subject = a.ids[i]
	var table := BossAi.table_of(w, i)
	var atk := table.attacks[table.attack_index(move)]
	end = OPENING + atk.windup_ticks + atk.active_ticks + maxi(85, atk.recover_ticks)
	view_size = 21.0 if move in WIDE else 15.8


## Pressure demonstrations are ordinary Playground worlds. Only this station
## supplies heat on a clock and uses high-health, stationary sparring partners.
## Damage, push, cooling, interruption and stall all go through actual play.
func _heat_cast() -> void:
	var a := w.actors
	target = center
	source = center
	a.set_pos(0, target)
	a.facing[0] = Kin.angle_of(FRONT.rotated(.22))
	w.aim_angle = a.facing[0]
	subject = a.ids[0]
	view_size = 7.7
	end = 298
	if move == &"overheat_and_stall":
		end = 335
		return
	var lineup: Array[int] = []
	var side := 1.65
	match move:
		&"vent_and_gatekeeper":
			source -= FRONT * 2.6
			side = 1.85
			view_size = 10.1
			for j in w.boss_tables.size():
				if w.boss_tables[j].id == &"gatekeeper":
					subject = w.spawn_boss(j, center - FRONT * 2.39)
					lineup.append(subject)
					var i := a.index_of(subject)
					BossAi.table_of(w, i).speed = 0.0
					EnemyAi.enter_state(a, i, EnemyAi.State.MOVE)
					break
		&"vent_and_breaker":
			source -= FRONT * 2.0
			view_size = 8.9
			subject = Elites.spawn(w, K.BREAKER, center - FRONT * 1.98, Elites.Source.DEV)
			lineup.append(subject)
			end = 245
		&"time_your_vent":
			end = 515
			view_size = 9.7
	var left := w.add_enemy(K.CHARGER, center - SIDE * side + FRONT * .11)
	var right := w.add_enemy(K.WARDEN, center + SIDE * side + FRONT * .11)
	if lineup.is_empty():
		subject = left
	lineup.append(left)
	lineup.append(right)
	for id in lineup:
		var i := a.index_of(id)
		if i < 1:
			continue
		if not BossAi.is_boss_kind(a.kinds[i]):
			w.enemy_table(a.kinds[i]).speed = 0.0
		a.invuln[i] = 0
		a.cd[i] = HOLD
		a.fire_cd[i] = HOLD
		a.hp[i] = 1200
		a.max_hp[i] = 1200
		a.facing[i] = Kin.angle_of(center - a.pos(i))


func _heat_step(axis: Vector2, dash: bool, vent: bool) -> void:
	var t := _k
	if move == &"time_your_vent":
		t = (_k + 1) / 2
	var auto := move in [&"perfect_vent", &"vent_and_gatekeeper", &"vent_and_breaker"]
	var quiet := move == &"vent_and_breaker"
	var target_heat := 0.0
	if not fired:
		if t < 79:
			target_heat = lerpf(0.0, 75.0, float(t) / 79.0)
		elif t < 124:
			target_heat = lerpf(75.0, 90.0, float(t - 79) / 45.0)
		elif t < 193:
			target_heat = lerpf(90.0, 96.0, float(t - 124) / 69.0)
		else:
			target_heat = minf(100.0, 96.0 + (t - 193) * .25)
		if quiet:
			target_heat = minf(target_heat, 82.0)
		var extra := roundi(target_heat * HeatTable.MILLI) - w.heat.milli
		if extra > 0:
			Heat.add(w, extra)
		if charge < 0 and w.heat.milli >= w.heat.table.perfect_vent_milli:
			charge = _k
		if auto and t == (128 if quiet else 193):
			vent = true
	var held := InputFrame.DASH if dash else 0
	var press := held | (InputFrame.VENT if vent else 0)
	var delta := Vector2i((axis.limit_length() * 127.0).round())
	w.step(InputFrame.make(delta, Kin.angle_of(FRONT.rotated(.22)), 300, held, press))
	if not fired and (w.heat.vent_tick >= 0 or w.heat.overheat_tick >= 0):
		strike = _k
		fired = true
		# Let the full burst, stall and recovery finish after an early input.
		if vent:
			end = mini(end, _k + 117)


func advance(axis := Vector2.ZERO, dash := false, vent := false) -> void:
	var a := w.actors
	var i := a.index_of(subject)
	_k += 1
	if foe == &"keeper":
		_heat_step(axis, dash, vent)
		return
	# Keep the approach repeatable until the first cue. From there the
	# player can walk or dash and the simulation tracks and locks as usual.
	if i >= 0 and _k <= OPENING and foe != &"enemies":
		a.set_pos(i, source)
		a.set_pos(0, target)
		if _k == OPENING and not ELITES.has(foe):
			BossAi.start_attack(w, i, BossAi.table_of(w, i).attack_index(move))
			w.bosses.chained[BossAi.entry_of(w, i)] = 1
		axis = Vector2.ZERO
		dash = false
	var aim := (a.pos(i) if i > 0 else source) - w.player_pos()
	var delta := Vector2i((axis.limit_length() * 127.0).round())
	var press := InputFrame.DASH if dash else 0
	var held := press
	if foe == &"enemies":
		# The hound ambushes from behind during fire. A near miss beside
		# the Gravity Node lets its projectile deflection be seen.
		if move == &"scrap_hound" and _k >= OPENING and charge < 0:
			aim = -aim
			held |= InputFrame.SHOOT
		elif move == &"gravity_node" and _k >= OPENING and _k <= 195:
			aim = aim.rotated(.51)
			held |= InputFrame.SHOOT
	w.step(InputFrame.make(delta, Kin.angle_of(aim), int(aim.length() * 100), held, press))
	i = a.index_of(subject)
	if i < 0:
		return
	if a.state[i] == EnemyAi.State.WINDUP and charge < 0:
		charge = _k
	if a.state[i] == EnemyAi.State.ACTIVE and strike < 0:
		strike = _k
		fired = true
	if fired and foe != &"enemies":
		a.cd[i] = HOLD
		a.fire_cd[i] = HOLD
