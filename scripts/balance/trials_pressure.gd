extends SceneTree
## Controlled Trials pressure comparison. Run headless with
## --script res://scripts/balance/trials_pressure.gd [-- 113,117 3,12,17,24,30 sustain]
## Pick "mobile" instead of "sustain" to trade three HP/regen cards for
## movement and dash recovery, keeping every offensive card unchanged.
## An optional fourth argument selects a subset of still,circle,active.
## Each row starts a fresh, full-health fight. Only formation and entrance RNG
## vary by seed. The calendar, combat seed and purchases stay fixed across runs.
## Use trials_playtest.gd for continuous runs with live drafts and attrition.

const Trials := preload("res://src/app/the_trials/trial_world.gd")
const Ledger := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const Formations := preload("res://src/app/the_trials/trial_formations.gd")
const Bot := preload("res://scripts/balance/trials_playtest.gd")
const SECOND := SimTick.TICKS_PER_SECOND
const COMBAT_SEED := 114
const MODES := ["still", "circle", "active"]
const PHASES := [3, 12, 17, 24, 30]
const PRESETS := {
	&"gun":
	[
		&"pilgrims_thread",
		&"ice_lances",
		&"afterburn",
		&"venom_orb",
		&"meteor",
		&"arc_lash",
		&"crosscut",
		&"corrosive_pull",
		&"ice_return",
		&"bait",
		&"second_sky",
		&"long_arc"
	],
	&"blade":
	[
		&"thorn_guard",
		&"frost_nova",
		&"thorn_fence",
		&"crescent_blades",
		&"arc_lash",
		&"cinder_wheel",
		&"still_image",
		&"homing_moon",
		&"ice_bridge",
		&"eclipse",
		&"long_arc",
		&"bellows"
	],
}
# Card numbers are cleared phases. Non-spell cards use actual reward points.
const SPELL_PICKS := [1, 2, 3, 4, 5, 7, 12, 16, 20, 23, 28]
const STAT_PICKS := [
	&"damage",
	&"max_hp",
	&"regen",
	&"attack_speed",
	&"extra_projectile",
	&"spell_damage",
	&"area",
	&"armour",
	&"damage",
	&"spell_cooldown",
	&"crit_chance",
	&"max_hp",
	&"attack_speed",
	&"damage",
	&"crit_damage",
	&"spell_damage",
	&"attack_speed",
	&"regen"
]
const RARITY := {8: 1, 11: 1, 13: 2, 15: 1, 18: 1, 21: 2, 24: 1, 26: 2}
const MOBILE := {9: &"dash_cooldown", 21: &"move_speed", 29: &"dash_cooldown"}
const SHOP := [&"equinox", &"hunters_eye", &"ironheart", &"twin_fangs", &"starfire"]
const ALTARS := [&"ruby_heart", &"dusk_mirror", &"spark_engine", &"storm_dial", &"choir_bell"]
var _repo: ContentRepository
var _defence := "sustain"


func _initialize() -> void:
	call_deferred("_start")


func _numbers(arg: String) -> PackedInt32Array:
	var nums := PackedInt32Array()
	for value in arg.split(","):
		nums.append(value.to_int())
	return nums


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := _numbers(args[0]) if args.size() > 0 else PackedInt32Array([113, 117])
	var phases := _numbers(args[1]) if args.size() > 1 else PackedInt32Array(PHASES)
	var modes := args[3].split(",") if args.size() > 3 else PackedStringArray(MODES)
	for mode in modes:
		if mode not in MODES:
			printerr("Choose controls from ", MODES)
			quit(1)
			return
	if args.size() > 2:
		_defence = args[2]
		if _defence not in ["sustain", "mobile"]:
			printerr("Choose sustain or mobile")
			quit(1)
			return
	for phase in phases:
		if phase not in PHASES:
			printerr("Choose pressure checkpoints from ", PHASES)
			quit(1)
			return
	_repo = ContentRepository.load_all()
	var summary := {}
	for phase in phases:
		for weapon: StringName in PRESETS:
			for formation_seed in seeds:
				for mode in modes:
					var w := _setup(phase, formation_seed, weapon)
					var slots := 2 if phase == 3 else 5
					if w.spell_slots.size() != slots or w.equipment.melee != (weapon == &"blade"):
						printerr(
							"Incorrect preset ", weapon, " at phase ", phase, " ", w.ledger.spells
						)
						quit(1)
						return
					var row := _fight(w, mode)
					row.weapon = weapon
					row.defence = _defence
					row.formation_seed = formation_seed
					print("PRESSURE ", JSON.stringify(row))
					var key := "%s/%s" % [weapon, mode]
					if not summary.has(key):
						summary[key] = {"win": 0, "dead": 0, "timeout": 0}
					summary[key][row.outcome] += 1
	print("PRESSURE_SUMMARY ", JSON.stringify(summary))
	quit()


func _setup(phase: int, formation_seed: int, weapon: StringName) -> Trials:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	var w: Trials = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, Trials, COMBAT_SEED
	)
	w.prepare(_repo)
	w.altars.clear()
	w.altar_ids.clear()
	_preset(w.ledger, PRESETS[weapon], phase)
	# Reproduce the no-repeat constraint without playing earlier combat. Leave
	# the director's event calendar on the common seed for both formations.
	var d := w.director
	d._seed_value = formation_seed
	for i in range(1, phase):
		var next := Formations.new()
		next.plan(formation_seed, i, d.roster.lead, d._calendar.kind_at(i), i % 3 == 0)
		d.roster = next
	w._begin_phase()
	return w


func _preset(book: Ledger, picks: Array, phase: int) -> void:
	book.offers.clear()
	book.phase = &""
	book._grant(Ledger.Offer.new(picks[0]))
	var attribute := 0
	var purchase := 0
	var altar := 0
	# One free card per previous phase, with no lucky bonus rolls. Save
	# Crowns until an affordable shop visit. Use normal grant arithmetic.
	for i in range(1, phase):
		book.wave = i
		book.crowns += Ledger.PAYOUT
		var tag := SPELL_PICKS.find(i)
		if tag >= 0:
			book._grant(Ledger.Offer.new(picks[tag + 1]))
		else:
			var stat: StringName = STAT_PICKS[attribute]
			if _defence == "mobile":
				stat = MOBILE.get(i, stat)
			book._grant(Ledger.Offer.new(stat, RARITY.get(i, 0)))
			attribute += 1
		if (
			i % Ledger.SHOP_INTERVAL == 0
			and book.crowns >= Ledger.PRICES[2]
			and purchase < SHOP.size()
		):
			book._grant(Ledger.Offer.new(SHOP[purchase]))
			book.crowns -= Ledger.PRICES[2]
			purchase += 1
		if i % Ledger.RELIC_INTERVAL == 0 and altar < ALTARS.size():
			book._grant(Ledger.Offer.new(ALTARS[altar]))
			altar += 1


## Passive controls keep aiming and using Scatter Blast at close range. They
## never dash or read incoming attacks. Active play uses the live playtest bot.
func _controls(w: Trials, mode: StringName) -> InputFrame:
	if mode == &"active":
		return Bot.play(w)
	var p := w.player_pos()
	var diff := Vector2(100, 0)
	for i in range(1, w.actors.size()):
		var to := w.actors.pos(i) - p
		if to.length_squared() < diff.length_squared():
			diff = to
	var move := Vector2.ZERO
	if mode == &"circle":
		var d := p - w.centre
		var r := d.normalized() if d.length() > 0.1 else Vector2.RIGHT
		move = (Vector2(-r.y, r.x) + r * (8.0 - d.length()) * 0.7).normalized()
	var attack := InputFrame.PRIMARY if w.equipment.melee else InputFrame.SHOOT
	var pressed := InputFrame.SKILL if diff.length() < 3.2 and w.kit.skill_cd == 0 else 0
	return InputFrame.make(
		Vector2i(move * 127), Kin.angle_of(diff), roundi(diff.length() * 100), attack, pressed
	)


func _fight(w: Trials, mode: StringName) -> Dictionary:
	var d := w.director
	var peak := 0
	var attack_peak := 0
	var harm := 0
	var mark_damage := 0
	var mark_spawn := -1
	var mark_down := -1
	var mark_hp_at_bell := 0
	var at_bell := -1
	var total := 0
	var ticks := 0
	var timeout := d.duration + 90 * SECOND
	var hp := w.actors.hp[0]
	while not w.player_dead() and not w.ledger.pending() and w.combat_ticks < timeout:
		var alive := w.actors.size() - 1
		if d.star_id >= 0:
			if mark_spawn < 0:
				mark_spawn = w.combat_ticks
			var mark := w.actors.index_of(d.star_id)
			if mark >= 0 and w.combat_ticks == d.duration - 1:
				mark_hp_at_bell = w.actors.hp[mark]
		if w.combat_ticks == d.duration - 1:
			at_bell = alive
		if w.combat_ticks < d.duration and w.freeze_ticks == 0:
			total += alive
			ticks += 1
			peak = maxi(alive, peak)
			var threats := 0
			for i in range(1, w.actors.size()):
				if w.actors.state[i] in [EnemyAi.State.ACTIVE, EnemyAi.State.WINDUP]:
					threats += 1
			attack_peak = maxi(attack_peak, threats)
		var cursor := w.last_event_seq()
		w.step(_controls(w, mode))
		if d.star_id >= 0 and mark_down < 0 and w.actors.index_of(d.star_id) < 0:
			mark_down = w.combat_ticks
		for event in w.events_since(cursor):
			if event.kind == SimEvent.Kind.DAMAGE and event.target_id == w.actors.ids[0]:
				harm += event.amount_applied
				if d.star_id >= 0 and event.owner_id == d.star_id:
					mark_damage += event.amount_applied
	var outcome := "win" if w.ledger.pending() else "dead" if w.player_dead() else "timeout"
	return {
		"phase": w.phase_number,
		"mode": mode,
		"spells": w.spell_slots.size(),
		"formation": d.roster.lead,
		"event": d.arena.kind,
		"marked": d.marked(),
		"mark_spawn_tick": mark_spawn,
		"mark_down_tick": mark_down,
		"mark_hp_at_bell": mark_hp_at_bell,
		"mark_damage": mark_damage,
		"seconds": snappedf(float(w.combat_ticks) / SECOND, 0.1),
		"overtime": snappedf(float(maxi(0, w.combat_ticks - d.duration)) / SECOND, 0.1),
		"outcome": outcome,
		"start_hp": hp,
		"end_hp": w.actors.hp[0] - w.recovered,
		"damage_taken": harm,
		"damage_dealt": w.phase_damage,
		"dps": w.phase_dps(),
		"kills": w.phase_kills,
		"arrivals": d.arrivals,
		"planned": d.planned_arrivals,
		"peak": peak,
		"mean": snappedf(float(total) / maxi(1, ticks), 0.1),
		"attack_peak": attack_peak,
		"alive_at_bell": at_bell,
	}
