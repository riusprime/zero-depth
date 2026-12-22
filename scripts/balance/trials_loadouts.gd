extends SceneTree
## Exercise five-spell builds on each opening kit. The mixed sample covers
## every pair of additional spells, and each school gets a focused run.
## This deliberately equips both mutations, extra projectiles and a Frenzy.
## A follow-up target checks any spells still waiting after the timed sample.
## Use trials_playtest.gd for actual progression and survival rates.
## godot --headless --path . -s scripts/balance/trials_loadouts.gd
## Append -- pairs for the original 828 three-spell combinations.
## Append -- checks for the controlled encounters alone.

const Trials := preload("res://src/app/the_trials/trial_world.gd")
const Ledger := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const Player := preload("res://scripts/balance/trials_playtest.gd")
const TICKS := 18 * SimTick.TICKS_PER_SECOND
## The first three phases each get one rotation of mixed sets. School runs
## use late packs so a marked target can live long enough to spread a wound.
const PHASES := [11, 17, 24, 29]
const BUILDS_PER_KIT := 93
## Together these sets span every distance from 1 to 12 around a ring of
## 24 spells. Rotating each set over the ring includes every unordered pair.
const QUARTETS := [[0, 1, 2, 5], [0, 3, 9, 17], [0, 4, 11, 16]]
var _repo: ContentRepository
var _combinations := 0
var _peak_zones := 0
var _peak_balls := 0
var _peak_effects := 0
var _early_ends := 0
var _all_cast := 0
var _retried := {}
var _longest_retry := 0
var _casts := {}
var _observed: Array[StringName] = []
var _run_triggers: Array[StringName] = []
var _triggers := {}
var _fixtures := {}
var _failed := false


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	_repo = ContentRepository.load_all()
	_checks()
	print("Triggered in controlled encounters ", _fixtures.keys())
	if OS.get_cmdline_user_args().has("checks"):
		quit(1 if _failed else 0)
		return
	var pairs := OS.get_cmdline_user_args().has("pairs")
	for n in Ledger.STARTERS.size():
		_observed.clear()
		_run_triggers.clear()
		var starter: StringName = Ledger.STARTER_MUTATIONS[Ledger.STARTERS[n]]
		var rest: Array[StringName] = Ledger.SPELLS.duplicate()
		rest.erase(Ledger.MUTATIONS[starter])
		var builds := _builds(rest, pairs)
		_verify_pairs(rest, builds)
		for i in builds.size():
			var phase: int = PHASES[0] if pairs else PHASES[i / rest.size()]
			_exercise(n, builds[i], phase)
		print(
			Ledger.STARTERS[n],
			" checked through combination ",
			_combinations,
			", spells ",
			_observed.size()
		)
		for id in Ledger.SPELLS:
			if not _observed.has(id):
				push_error("No cast of %s with %s" % [id, Ledger.STARTERS[n]])
				_failed = true
		for id: StringName in Ledger.MUTATIONS:
			if not _run_triggers.has(id):
				push_error("No activation of %s with %s" % [id, Ledger.STARTERS[n]])
				_failed = true
		var cross_weapon: Array[StringName] = [
			&"solar_flare", &"early_bloom", &"bellows", &"splashback"
		]
		var seen := 0
		for id in cross_weapon:
			seen += int(_run_triggers.has(id))
		print("Distinct mutations ", _run_triggers.size(), ", cross-weapon triggers ", seen, "/4")
	var expected := Ledger.STARTERS.size() * (276 if pairs else BUILDS_PER_KIT)
	if _combinations != expected:
		push_error("Expected %d combinations, saw %d" % [expected, _combinations])
		_failed = true
	print(
		"Loadouts ", _combinations, ", early defeats ", _early_ends, ", all slots cast ", _all_cast
	)
	print(
		"Peak zones ",
		_peak_zones,
		", peak balls ",
		_peak_balls,
		", sampled live effects ",
		_peak_effects
	)
	print("Ready spells retried ", _retried, ", longest delay in ticks ", _longest_retry)
	print("Loadouts casting each spell ", _casts)
	print("Loadouts triggering each mutation ", _triggers)
	quit(1 if _failed else 0)


func _builds(rest: Array[StringName], pairs: bool) -> Array[Array]:
	var out: Array[Array] = []
	if pairs:
		for i in rest.size():
			for j in range(i + 1, rest.size()):
				out.append([rest[i], rest[j]])
		return out
	for offsets: Array in QUARTETS:
		for start in rest.size():
			var choices: Array[StringName] = []
			for step: int in offsets:
				choices.append(rest[(start + step) % rest.size()])
			out.append(choices)
	# All five of the starter's school, then every possible set of four
	# from each other school. Keep the starter as the first spell.
	for school: Array in Ledger.SCHOOL_SPELLS:
		var options := school.filter(func(id: StringName) -> bool: return id in rest)
		if options.size() == 4:
			out.append(options)
		else:
			for skip in options.size():
				var choices := options.duplicate()
				choices.remove_at(skip)
				out.append(choices)
	return out


func _verify_pairs(rest: Array[StringName], builds: Array[Array]) -> void:
	for i in rest.size():
		for j in range(i + 1, rest.size()):
			var covered := false
			for choices in builds:
				if rest[i] in choices and rest[j] in choices:
					covered = true
					break
			if not covered:
				push_error("Missing pair %s, %s" % [rest[i], rest[j]])
				_failed = true


func _exercise(n: int, additions: Array, phase: int) -> void:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	var w: Trials = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, Trials, 113 + _combinations
	)
	w.prepare(_repo)
	_combinations += 1
	if OS.get_cmdline_user_args().has("verbose"):
		print(
			"Checking ", _combinations, " at phase ", phase, " ", [Ledger.STARTERS[n]] + additions
		)
	w.ledger.wave = phase - 1
	w.actors.set_pos(0, w.altars[n])
	w.step(InputFrame.new())
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	var book := w.ledger
	book.spells.append_array(additions)
	for id: StringName in Ledger.MUTATIONS:
		if Ledger.MUTATIONS[id] in book.spells and id not in book.mutations:
			book.mutations.append(id)
	book.relics.append_array([&"first_light", &"spark_engine"])
	book.upgrades = {
		&"spell_damage": 2,
		&"attack_speed": 2,
		&"spell_cooldown": 3,
		&"max_hp": 6,
		&"crit_chance": 5,
		&"crit_damage": 2
	}
	if not book.projectile_targets().is_empty():
		book.extra_shots = PackedInt32Array([55, 85])
	w._apply_build()
	var count := 1 + additions.size()
	if w.spell_slots.size() != count or w.trial_spells.mastered.size() != count:
		push_error("Incomplete spell loadout %s" % [book.spells])
		_failed = true
		return
	for slot in count:
		if w.spell_slots[slot] != w.equipment.SPELL_IDS[book.spells[slot]]:
			push_error("Spell order changed for %s" % [book.spells])
			_failed = true
			return
	w.court.cheer(w, 7)
	for i in TICKS:
		w.step(Player.play(w))
		for actor in w.actors.size():
			var position := w.actors.pos(actor)
			if not position.is_finite() or position.distance_to(w.centre) > w.RADIUS + 1.0:
				push_error(
					(
						"Invalid position at %s"
						% [[_combinations, book.spells, w.tick, actor, position]]
					)
				)
				_failed = true
				return
		_peak_zones = maxi(_peak_zones, w.spell_zone_kind.size())
		_peak_balls = maxi(_peak_balls, w.spell_ball_pos.size())
		if i % 12 == 0:
			var effects: Array = w.trial_spells.read(w)["effects"]
			_peak_effects = maxi(_peak_effects, effects.size())
			var seen := {}
			for effect: Array in effects:
				if not _valid(effect) or seen.has(effect[5]):
					push_error(
						"Invalid effect at %s" % [[_combinations, book.spells, w.tick, effect]]
					)
					_failed = true
					return
				seen[effect[5]] = true
		if w.player_dead():
			_early_ends += 1
			break
	_all_cast += int(not w.spell_cast_tick.has(-1))
	for slot in w.spell_slots.size():
		if w.spell_cast_tick[slot] >= 0:
			var id := book.spells[slot]
			if id not in _observed:
				_observed.append(id)
			_casts[id] = int(_casts.get(id, 0)) + 1
	for id in w.trial_spells.last_trigger:
		if id not in _run_triggers:
			_run_triggers.append(id)
		_triggers[id] = int(_triggers.get(id, 0)) + 1
	if w.spell_cast_tick.has(-1) and not w.player_dead():
		_retry_ready(w)
	w.trial_spells.clear_phase(w)
	if (
		not w.spell_zone_kind.is_empty()
		or not w.spell_ball_pos.is_empty()
		or not w.spell_fx_tick.is_empty()
		or not w.trial_spells.read(w)["effects"].is_empty()
		or not w.trial_spells._group.is_empty()
	):
		push_error("Spell survived cleanup for %s" % [book.spells])
		_failed = true


## This probe is separate from the sample above. Keep the actual cooldowns,
## order and queued echoes. Step only spells with a durable target in reach.
func _retry_ready(w: Trials) -> void:
	var start := w.tick
	var toward := w.centre - w.player_pos()
	var direction := toward.normalized() if toward.length() > 0.1 else Vector2.RIGHT
	w.add_dummy(w.player_pos() + direction * 1.4, 0.35, 100000)
	var pending := []
	for i in w.spell_slots.size():
		if w.spell_cast_tick[i] == -1:
			pending.append(i)
			if w.spell_cd[i] > 0:
				push_error("A spell never cast but went on cooldown in build %d" % _combinations)
				_failed = true
	var interval := maxi(TrialSpells.CAST_GAP, TrialSpells.ECHO_DELAY * 2 + 12)
	for i in w.spell_slots.size() * interval:
		_tick_spells(w, 1)
		if not w.spell_cast_tick.has(-1):
			break
	for slot: int in pending:
		var id := w.ledger.spells[slot]
		var at := w.spell_cast_tick[slot]
		if at <= start:
			push_error("Build %d never cast %s with a nearby target" % [_combinations, id])
			_failed = true
		else:
			_retried[id] = int(_retried.get(id, 0)) + 1
			_longest_retry = maxi(_longest_retry, at - start)


func _valid(effect: Array) -> bool:
	return (
		effect.size() == 6
		and effect[1].is_finite()
		and effect[2].is_finite()
		and is_finite(effect[3])
		and effect[3] > 0.0
		and effect[4] >= 0.0
		and effect[4] <= 1.0
	)


## These are separate from the scripted fights. Real tables, targets and
## damage flow exercise conditions that steering alone cannot guarantee.
func _fixture(id: StringName, targets: Array, starter := 0) -> Trials:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	var w: Trials = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, Trials, 113
	)
	w.prepare(_repo)
	w.actors.set_pos(0, w.centre)
	w.ledger.choose(starter)
	w.ledger.spells = [id]
	w.ledger.mutations.clear()
	for key: StringName in Ledger.MUTATIONS:
		if Ledger.MUTATIONS[key] == id:
			w.ledger.mutations.append(key)
	for pos: Vector2 in targets:
		w.add_dummy(w.centre + pos, 0.35, 100000)
	w._apply_build()
	w.spell_cd[0] = 0
	Spells.advance(w)
	return w


func _expect(w: Trials, mutations: Array) -> void:
	for key: StringName in mutations:
		if not w.trial_spells.last_trigger.has(key):
			push_error("Missing mutation %s in controlled encounter" % key)
			_failed = true
		else:
			_fixtures[key] = true
	w.trial_spells.clear_phase(w)


func _tick_spells(w: Trials, ticks: int) -> void:
	for i in ticks:
		w.tick += 1
		Spells.advance(w)


## Send a real tagged hit through Damage and the loadout's event reader.
func _strike(w: Trials, tags: int) -> void:
	var cursor := w.last_event_seq()
	var root := w.take_root()
	if tags & SimEvent.TAG_MELEE:
		w.swing_root = root
		w.combo_step = w.player.combo.size() - 1
	var hero := w.actors.ids[0]
	Damage.hit(w, 1, 2, hero, hero, root, tags, w.player_pos(), w.actors.pos(1))
	w.equipment.advance(w, w.ledger, cursor, w.tick)


func _checks() -> void:
	var w := _fixture(&"glacier_gate", [Vector2(5, 0)])
	var charger := w.add_enemy(ActorStore.Kind.CHARGER, w.centre + Vector2(2.2, 0))
	var j := w.actors.index_of(charger)
	w.actors.invuln[j] = 0
	w.actors.state[j] = EnemyAi.State.ACTIVE
	w.actors.lock_a[j] = 2048
	_tick_spells(w, 1)
	w.dash_ticks_left = 4
	w.actors.set_pos(0, w.centre + Vector2(2.2, 0))
	_tick_spells(w, 1)
	_expect(w, [&"avalanche", &"icefall"])
	w = _fixture(&"hemorrhage", [Vector2(2, 0), Vector2(3.5, 0)])
	_tick_spells(w, 145)
	_strike(w, SimEvent.TAG_PROJECTILE | SimEvent.TAG_CRIT)
	_tick_spells(w, 55)
	_expect(w, [&"contagion", &"rupture"])
	w = _fixture(&"leech", [Vector2(2, 0), Vector2(3, 0), Vector2(4, 0), Vector2(5, 0)])
	w.actors.set_pos(1, w.centre + Vector2(8, 0))
	_tick_spells(w, 60)
	_expect(w, [&"blood_trail", &"crimson_ward"])
	w = _fixture(&"blight_bloom", [Vector2(2, 0)])
	_strike(w, SimEvent.TAG_MELEE)
	_tick_spells(w, 1)
	_expect(w, [&"early_bloom", &"seedbed"])
	w = _fixture(&"burning_ground", [Vector2(2, 0)])
	_strike(w, SimEvent.TAG_MELEE)
	w.dash_ticks_left = 3
	_tick_spells(w, 1)
	_expect(w, [&"solar_flare", &"firewalk"])
	w = _fixture(&"red_thread", [Vector2(2, 0)])
	_tick_spells(w, 1)
	w.dash_ticks_left = 3
	w.actors.set_pos(0, w.centre + Vector2(2.6, 0))
	_tick_spells(w, 1)
	_expect(w, [&"close_knit", &"sever"])
	w = _fixture(&"thunderstep", [Vector2(2, 0), Vector2(3, 2)])
	w.dash_ticks_left = 3
	w.actors.set_pos(0, w.centre + Vector2(3, 0))
	_tick_spells(w, 1)
	w.dash_ticks_left = 0
	_tick_spells(w, 30)
	w.actors.set_pos(0, w.centre + Vector2(2, 2))
	_tick_spells(w, 1)
	w.actors.set_pos(0, w.centre + Vector2(2, 0))
	_tick_spells(w, 1)
	_expect(w, [&"aftershock", &"forked_path"])
	# The same draft can appear on either weapon. Check that a gun can trigger
	# the close-quarters mutations, and that a blade can consume an acid coat.
	w = _fixture(&"burning_ground", [Vector2(2, 0)], 1)
	_strike(w, SimEvent.TAG_PROJECTILE | SimEvent.TAG_SKILL)
	_expect(w, [&"solar_flare"])
	w = _fixture(&"blight_bloom", [Vector2(2, 0)], 2)
	_strike(w, SimEvent.TAG_PROJECTILE | SimEvent.TAG_SKILL)
	_tick_spells(w, 1)
	_expect(w, [&"early_bloom", &"seedbed"])
	w = _fixture(&"cinder_wheel", [Vector2(2, 0)], 1)
	_strike(w, SimEvent.TAG_PROJECTILE)
	_expect(w, [&"bellows"])
	w = _fixture(&"acid_fan", [Vector2(2, 0), Vector2(4, 0)])
	_tick_spells(w, 9)
	_strike(w, SimEvent.TAG_MELEE)
	_expect(w, [&"splashback"])
