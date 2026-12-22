extends SceneTree
## Repeatable input-only Trials playthrough. No HP floor, forced kills or extra
## cards. Each seed drives all three starts. User args: seed count, phase limit.
## godot --headless --path . -s scripts/balance/trials_playtest.gd -- 3 6
## Add "hybrid" as the third argument to replay just the alternate Fireball route.
## RESULT columns are seed, starter, phase, seconds including hit-stop, HP after
## recovery, damage taken, effective DPS, arrivals, peak enemies, longest empty
## interval in ticks, total kills, Frenzies, death, picks, combat seconds, seconds
## spent fighting the marked target, combat DPS, event, planned and trimmed
## arrivals, peak pursuers, peak committed attackers and the equipped spells.
## "schools" runs five targeted drafts. Argument four is an optional first seed.
## Append "trace" to include per-enemy lifetimes and hand, tab and pick records.
## Append "guard" to buy basic defenses on sight, even before the fifth spell.
## With "schools", append "levels" to take the guaranteed rank at five slots.
## Use one school name in place of "schools" to isolate a route. "quill" takes
## gun upgrades ahead of lightning spells. Trace also samples remaining HP
## and distance to the marked enemy at 5 s intervals and at the bell.
## Append "luck" to take Luck on sight. Append "duel" to close to Scatter
## Blast range in overtime on the last requested phase. Earlier fights keep
## the same input policy so the two approaches can reach the same duel.
## godot --headless --path . -s scripts/balance/trials_playtest.gd -- 4 32 schools 113 trace

const Trials := preload("res://src/app/the_trials/trial_world.gd")
const PATHS := [
	[
		&"damage",
		&"area",
		&"thorn_fence",
		&"armour",
		&"attack_speed",
		&"regen",
		&"frost_nova",
		&"max_hp"
	],
	[
		&"afterburn",
		&"spell_cooldown",
		&"spell_damage",
		&"ball_lightning",
		&"fireball",
		&"meteor",
		&"damage"
	],
	[
		&"storm_chain",
		&"crit_chance",
		&"attack_speed",
		&"crit_damage",
		&"damage",
		&"sky_strike",
		&"max_hp"
	]
]
const HYBRID := [
	&"afterburn",
	&"regen",
	&"max_hp",
	&"crit_chance",
	&"sky_strike",
	&"frost_nova",
	&"attack_speed",
	&"armour",
	&"spell_damage",
	&"damage",
	&"fireball",
	&"spell_cooldown",
	&"venom_orb",
]
const START := [1, 0, 2, 1, 0]
var _school := -1
var _tab := -1
var _failed := false
var _repo: ContentRepository
var _hybrid := false
var _trace := false
var _guard := false
var _quill := false
var _luck := false
var _duel := false
var _levels := false


## Keep observation outside the world. The age of a surviving enemy is
## censored by the bell. Only a kill contributes a completed lifetime.
class Observer:
	var entered := {}
	var killed := {}
	var role := {}
	var close_ticks := 0
	var longest_gap := 0
	var no_enemies := 0
	var empty_until := 0
	var marked_health := []
	var _last_tick := -1
	var _gap := 0
	var _empty := 0

	func visit(w: Trials) -> void:
		if _last_tick == w.combat_ticks:
			return
		_last_tick = w.combat_ticks
		var near := false
		var a := w.actors
		_empty = _empty + 1 if a.size() <= 1 else 0
		if _empty > no_enemies:
			no_enemies = _empty
			empty_until = _last_tick
		if w.star_id >= 0 and (_last_tick % 300 == 0 or _last_tick == w.director.duration):
			var star := a.index_of(w.star_id)
			if star > 0:
				var distance := snappedf(a.pos(star).distance_to(w.player_pos()), 0.1)
				marked_health.append([_last_tick / 60, a.hp[star], a.hp[0], distance])
		for i in range(1, a.size()):
			var id := a.ids[i]
			if not entered.has(id):
				entered[id] = w.combat_ticks
				role[id] = _role(a.kinds[i])
			if a.dead[i] == 0 and w.player_pos().distance_squared_to(a.pos(i)) <= 25.0:
				near = true
		if near:
			close_ticks += 1
			_gap = 0
		else:
			_gap += 1
			longest_gap = maxi(longest_gap, _gap)

	func death(id: int, elapsed: int) -> void:
		if not entered.has(id):
			return
		var group: String = role[id]
		if not killed.has(group):
			killed[group] = []
		killed[group].append(elapsed - int(entered[id]))
		entered.erase(id)

	func report(w: Trials, starter: int, school: int) -> void:
		var levels := PackedInt32Array()
		for spell in w.spell_slots:
			levels.append(1 + int(w.trial_spells.ranks.get(spell, 0)))
		var data := {
			"phase": w.phase_number,
			"seed": w.seed_value,
			"start": starter,
			"school": school,
			"lead": w.director.roster.lead,
			"close": close_ticks,
			"gap": longest_gap,
			"empty": no_enemies,
			"empty_until": empty_until,
			"marked": marked_health,
			"lifetimes": killed,
			"left": entered.size(),
			"levels": levels,
		}
		print("TRACE ", JSON.stringify(data))

	func hand(w: Trials, starter: int, school: int, index: int, tab: int) -> void:
		var book := w.ledger
		var faces := []
		for offer in book.offers:
			faces.append([offer.id, offer.tier])
		var tabs := []
		for offer in book.school_offers:
			tabs.append(offer.id)
		var data := {
			"phase": w.phase_number,
			"seed": w.seed_value,
			"start": starter,
			"school": school,
			"kind": book.phase,
			"faces": faces,
			"tabs": tabs,
			"preview": tab,
			"pick": index,
			"luck": book.luck,
		}
		print("HAND ", JSON.stringify(data))

	func _role(kind: int) -> String:
		if BossAi.is_boss_kind(kind) or EliteAi.is_elite_kind(kind):
			return "champion" if BossAi.is_boss_kind(kind) else "elite"
		match EnemyAi.behaviour_of(kind):
			ActorStore.Kind.SWARMER:
				return "swarm"
			ActorStore.Kind.WARDEN:
				return "warden"
			ActorStore.Kind.NEEDLE, ActorStore.Kind.SNIPER, ActorStore.Kind.ARC_CASTER:
				return "ranged"
			ActorStore.Kind.CHARGER:
				return "pursuer"
			_:
				return "other"


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	_repo = ContentRepository.load_all()
	var args := OS.get_cmdline_user_args()
	var runs := 1 if args.is_empty() else maxi(1, int(args[0]))
	var target := 6 if args.size() < 2 else maxi(1, int(args[1]))
	_trace = args.has("trace")
	_guard = args.has("guard")
	_quill = args.has("quill")
	_luck = args.has("luck")
	_duel = args.has("duel")
	_levels = args.has("levels")
	_hybrid = args.size() >= 3 and args[2] == "hybrid"
	var first := int(args[3]) if args.size() > 3 else 113
	var only := Trials.Ledger.SCHOOLS.find(StringName(args[2])) if args.size() > 2 else -1
	for seed_number in range(first, first + runs):
		if _quill or only >= 0:
			_school = 2 if _quill else only
			_run(seed_number, START[_school], target)
		elif args.size() > 2 and args[2] == "schools":
			for school in START.size():
				_school = school
				_run(seed_number, START[school], target)
		else:
			for starter in [1] if _hybrid else [0, 1, 2]:
				_run(seed_number, starter, target)
	quit(1 if _failed else 0)


func _run(seed_number: int, starter: int, target: int) -> void:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	var w: Trials = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, Trials, seed_number
	)
	w.prepare(_repo)
	var harm := 0
	var dealt := 0
	var start := 0
	var alive := 0
	var gap := 0
	var longest := 0
	var path: Array[StringName] = []
	var printed := 0
	var last_pick := -1
	var slain := -1
	var pursuers := 0
	var committed := 0
	var ticks := 0
	var observer := Observer.new()
	while ticks < 15000 * target:
		ticks += 1
		if w.player_dead() or w.ledger.wave > printed:
			var elapsed := maxf(0.01, (w.tick - start) / 60.0)
			var duel := 0.0
			if w.star_id >= 0:
				var last := slain if slain >= 0 else w.combat_ticks
				duel = (last - Trials.Director.STAR_AT) / float(Trials.SECOND)
			print(
				"RESULT ",
				[
					seed_number,
					starter,
					w.phase_number,
					snappedf(elapsed, 0.1),
					w.actors.hp[0],
					harm,
					roundi(dealt / elapsed),
					w.director.arrivals,
					alive,
					longest,
					w.kills,
					w.court.frenzies,
					w.player_dead(),
					path,
					snappedf(w.combat_ticks / float(Trials.SECOND), 0.1),
					snappedf(duel, 0.1),
					w.phase_dps(),
					w.director.arena.kind,
					w.director.planned_arrivals,
					w.director.trimmed,
					pursuers,
					committed,
					w.ledger.spells,
					_school
				]
			)
			if _trace:
				observer.report(w, starter, _school)
				observer = Observer.new()
			printed = w.ledger.wave
			slain = -1
			pursuers = 0
			committed = 0
			alive = 0
			harm = 0
			dealt = 0
			gap = 0
			longest = 0
			if w.player_dead() or w.ledger.wave >= target:
				return
		if w.at_altars():
			var n := starter if w.ledger.relics.is_empty() else 0
			if _school >= 0 and not w.ledger.relics.is_empty():
				for id: StringName in [&"ruby_heart", &"spark_engine", &"iron_vow", &"choir_bell"]:
					if id in w.altar_ids:
						n = w.altar_ids.find(id)
						break
			var to := w.altars[n] - w.player_pos()
			if w.nearby == n:
				path.append(w.altar_ids[n])
			w.step(
				InputFrame.make(
					Vector2i(to.normalized() * 127.0),
					Kin.angle_of(to),
					0,
					0,
					InputFrame.INTERACT if w.nearby == n else 0
				)
			)
			start = w.tick
			continue
		if w.choosing_card():
			var idx := _choice(w, starter)
			if _trace:
				observer.hand(w, starter, _school, idx, _tab)
			if idx >= 0:
				var offer := w.ledger.school_offers[_tab] if _tab >= 0 else w.ledger.offers[idx]
				path.append(offer.id)
			if not w.choose(idx, _tab):
				_failed = true
				push_error("Unusable choice in phase %d" % w.phase_number)
				return
			start = w.tick
			continue
		if w.phase_number != last_pick:
			last_pick = w.phase_number
			start = w.tick
		if _trace:
			observer.visit(w)
		var amount := w.actors.size() - 1
		alive = maxi(alive, amount)
		gap = gap + 1 if amount == 0 else 0
		longest = maxi(longest, gap)
		if w.star_id >= 0 and w.actors.index_of(w.star_id) < 0 and slain < 0:
			slain = w.combat_ticks
		var chasing := 0
		var attacking := 0
		for i in range(1, w.actors.size()):
			if (
				EnemyAi.behaviour_of(w.actors.kinds[i])
				in [ActorStore.Kind.CHARGER, ActorStore.Kind.WARDEN]
			):
				chasing += 1
			if w.actors.state[i] in [EnemyAi.State.WINDUP, EnemyAi.State.ACTIVE]:
				attacking += 1
		pursuers = maxi(pursuers, chasing)
		committed = maxi(committed, attacking)
		var cursor := w.last_event_seq()
		w.step(play(w, _duel and w.phase_number == target))
		for e in w.events_since(cursor):
			if _trace and e.kind == SimEvent.Kind.KILL:
				observer.death(e.target_id, w.combat_ticks)
			if e.kind != SimEvent.Kind.DAMAGE:
				continue
			if e.target_id == w.actors.ids[0]:
				harm += e.amount
			elif e.owner_id == w.actors.ids[0]:
				dealt += e.amount_applied
		if w.player_pos().distance_to(w.centre) > w.RADIUS + 0.01:
			_failed = true
			push_error("Keeper crossed the rim")
			return
	_failed = true
	push_error("Fight stalled for start %d, seed %d" % [starter, seed_number])


func _choice(w: Trials, starter: int) -> int:
	_tab = -1
	if _luck:
		for i in w.ledger.offers.size():
			if w.ledger.offers[i].id == &"luck" and w.ledger.can_choose(i):
				return i
	if _guard:
		var book := w.ledger
		for stat: StringName in [&"regen", &"max_hp", &"armour"]:
			var goal := 40 if stat == &"max_hp" else 1
			if book.stat(stat) >= goal:
				continue
			for i in book.offers.size():
				if book.offers[i].id == stat and book.can_choose(i):
					return i
	if w.ledger.phase == &"shop":
		return 2 if w.ledger.can_choose(2) else -1
	if _school >= 0:
		return _school_choice(w)
	var priority: Array = HYBRID if _hybrid else PATHS[starter]
	for id: StringName in priority:
		for i in w.ledger.offers.size():
			if w.ledger.offers[i].id == id:
				return i
	return 0


func _school_choice(w: Trials) -> int:
	var book := w.ledger
	if _levels and book.spells.size() == book.SPELL_CAP:
		return book.SPELL_OFFER
	if _quill:
		for id in [
			&"extra_projectile",
			&"attack_speed",
			&"crit_chance",
			&"crit_damage",
			&"damage",
			&"storm_chain"
		]:
			for i in book.offers.size():
				if book.offers[i].id == id:
					return i
	# Stop querying the school selector when the offer becomes a rank.
	if not book.school_offers.is_empty():
		_tab = _school
		return book.SPELL_OFFER
	var priority := [
		&"regen",
		&"armour",
		&"attack_speed",
		&"extra_projectile",
		&"damage",
		&"crit_chance",
		&"crit_damage",
		&"max_hp",
		&"spell_damage",
		&"spell_cooldown"
	]
	for i in book.offers.size():
		if book.offers[i].id in book.MUTATIONS:
			return i
	for id in priority:
		for i in book.offers.size():
			if book.offers[i].id == id:
				return i
	return 0


## A simple moving player. No future event or enemy RNG is consulted.
static func play(w: Trials, duel := false) -> InputFrame:
	var p := w.player_pos()
	var nearest := 100.0
	var enemy := w.centre
	var a := w.actors
	for j in range(1, a.size()):
		var t := a.pos(j)
		if a.dead[j] == 0 and p.distance_to(t) < nearest:
			nearest = p.distance_to(t)
			enemy = t
	var diff := enemy - p
	var radial := p - w.centre
	var move := (
		Vector2(-radial.y, radial.x).normalized()
		+ radial.normalized() * (5.0 - radial.length()) * 0.6
	)
	var melee := w.equipment.melee
	var engage := duel and w.director.overtime
	if melee or nearest > (3.0 if engage else 8.3):
		move = diff.normalized()
	elif nearest < (2.1 if engage else 3.0):
		move -= diff.normalized()
	var pressed := InputFrame.SKILL if nearest < 3.2 and w.kit.skill_cd == 0 else 0
	var urgent := false
	for j in range(1, a.size()):
		if (
			a.state[j] == EnemyAi.State.WINDUP
			and a.windup[j] - a.state_t[j] <= 5
			and p.distance_to(a.pos(j)) < 5.0
		):
			urgent = true
	for j in w.projectiles.size():
		var b := w.projectiles
		if b.team[j] != ActorStore.TEAM_ENEMY:
			continue
		var v := Vector2(b.vel_x[j], b.vel_y[j])
		var d := Vector2(b.pos_x[j], b.pos_y[j]) - p
		if d.length() < 1.25 and d.dot(v) < 0:
			urgent = true
	if w.seal.active:
		var s := w.seal
		if s.pattern == s.SWEEP:
			var front := (p - w.centre).dot(s.axis) - s.position_m()
			var dist := (p - w.centre).dot(s.across) - s.gap
			if front > -1 and absf(dist) > 1.3:
				move = s.across * -signf(dist)
			if front > 0 and front <= 1.7 and absf(dist) > s.HALF_GAP:
				urgent = true
				move = -s.axis
		elif not s.safe(p) and s.threatening(p):
			urgent = urgent or s.impact_tick() - s.age < 8
			for i in 12:
				var candidate := Kin.dir(i * 341)
				var point := p + candidate * 2.8
				if s.safe(point) and (point - w.centre).length() < w.RADIUS - 1.0:
					move = candidate
					break
	if w.dash_cooldown_left == 0:
		if urgent:
			pressed = InputFrame.DASH
		elif (
			not w.spell_ball_pos.is_empty()
			and w.spell_ball_pos[0].distance_to(p) < 2.7
			and nearest > 4.0
			and &"fork" in w.ledger.mutations
			and not w.seal.active
		):
			pressed = InputFrame.DASH
			move = (w.spell_ball_pos[0] - p).normalized()
	var attack := InputFrame.PRIMARY if melee else InputFrame.SHOOT
	return InputFrame.make(
		Vector2i(move.normalized() * 127.0),
		Kin.angle_of(diff),
		roundi(diff.length() * 100),
		attack,
		pressed
	)
