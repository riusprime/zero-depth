extends SceneTree
## Replay the Trials ledger without a combat simulation. The same seeds and
## phase count generate the same choices, including shops and extra relics.
## godot --headless --path . -s scripts/balance/trials_drafts.gd -- 128 180

const Ledger := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const DEFAULT_SEEDS := 128
const DEFAULT_PHASES := 180

var _ids := {}
var _tiers := {}
var _candidates := {}
var _locked_runs := 0
var _locked_hands := 0
var _locked_shops := 0
var _rank_picks := 0
var _peak_luck := 0
var _error := ""
var _locked: Array[StringName] = []
var _rotation := {}
var _previous_rank := &""
var _last_epic := 0
var _rare := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if not args.is_empty() else DEFAULT_SEEDS
	var phases := int(args[1]) if args.size() > 1 else DEFAULT_PHASES
	if seeds <= 0 or phases <= 0 or args.size() > 2:
		push_error("Expected positive seed count and phase count.")
		quit(2)
		return
	for seed_id in seeds:
		var run := Ledger.new(seed_id)
		_replay(run, seed_id, phases)
		if not _error.is_empty():
			push_error("Seed %d, phase %d: %s" % [seed_id, run.wave, _error])
			quit(1)
			return
	print("Trials drafts: %d seeds × %d phases = %d hands" % [seeds, phases, seeds * phases])
	print(
		(
			"Free cards %d, spell candidates %d, attribute tiers %s, peak Luck %d"
			% [_ids.size(), _candidates.size(), _tiers, _peak_luck]
		)
	)
	print(
		(
			"Five spells: %d runs, %d hands, %d shops, %d third-card rank picks"
			% [_locked_runs, _locked_hands, _locked_shops, _rank_picks]
		)
	)
	quit(0)


func _replay(run: Ledger, seed_id: int, phases: int) -> void:
	_locked.clear()
	_rotation.clear()
	_previous_rank = &""
	_rare = false
	_last_epic = 0
	var rng := RngStream.derive(seed_id, "trials_draft_audit")
	_check(run.choose(seed_id % Ledger.STARTERS.size()), "Starter choice rejected")
	for phase in range(1, phases + 1):
		# A fixed curse schedule tests the guarantee independently of the arena.
		if not run.clear_wave(phase, phase % 13 == 7):
			_error = "Phase could not be cleared"
			return
		_hand(run)
		if not _error.is_empty():
			return
		_take(run, rng)
		if not _error.is_empty():
			return


func _hand(run: Ledger) -> void:
	if run.offers.size() != (4 if run.roll_won else 3):
		_error = "Wrong hand size"
		return
	_check(run.offers[1].id in Ledger.ATTRIBUTES, "Missing attribute")
	var unique := {}
	for card in run.offers:
		_check(not unique.has(card.id), "Duplicate card %s" % card.id)
		unique[card.id] = true
		_ids[card.id] = true
		if card.id in Ledger.ATTRIBUTES:
			_check(run._fits(card.id, card.amount), "Unusable attribute %s" % card.id)
			_tiers[card.tier] = int(_tiers.get(card.tier, 0)) + 1
			_rare = _rare or card.tier > 0
			if card.tier in [2, 4]:
				_last_epic = run.wave
	_check(run.wave < 3 or _rare, "No Rare attribute by phase 3")
	_check(run.wave < 9 or run.wave - _last_epic < 6, "Epic guarantee missed")
	_check(not run.curse_lifted or _last_epic == run.wave, "Missing curse reward")
	_compatible(run)
	if _locked.is_empty():
		_schools(run)
	else:
		_locked_hands += 1
		var rank := run.offers[Ledger.SPELL_OFFER]
		_check(rank.id in _locked and rank.amount == 1, "Missing equipped spell rank")
		_check(rank.id != _previous_rank and not _rotation.has(rank.id), "Repeated rank")
		_previous_rank = rank.id
		_rotation[rank.id] = true
		if _rotation.size() == Ledger.SPELL_CAP:
			_rotation.clear()


func _schools(run: Ledger) -> void:
	if run.school_offers.size() != Ledger.SCHOOLS.size() or run.default_school < 0:
		_error = "Missing school candidate"
		return
	_check(run.wave > 2 or run.default_school in [1, 3], "Ice or Venom missing at start")
	_check(not _rotation.has(run.default_school), "Repeated school in a shuffle")
	_rotation[run.default_school] = true
	if _rotation.size() == Ledger.SCHOOLS.size():
		_rotation.clear()
	for i in Ledger.SCHOOLS.size():
		var id := run.school_offers[i].id
		_check(id not in run.spells and id in Ledger.SCHOOL_SPELLS[i], "Invalid school offer")
		_candidates[id] = true


func _compatible(run: Ledger) -> void:
	if not _locked.is_empty():
		_check(run.spells == _locked, "Equipped spells changed after the fifth")
		_check(run.school_offers.is_empty() and run.default_school == -1, "Schools still open")
	for card in run.offers:
		if card.id in Ledger.MUTATIONS:
			_check(Ledger.MUTATIONS[card.id] in run.spells, "Mutation has no equipped spell")
			_check(card.id not in run.mutations, "Mutation already equipped")
		if card.id in Ledger.SPELLS and (not _locked.is_empty() or run.phase == &"shop"):
			_check(card.id in run.spells, "Offered a new spell outside discovery")


func _take(run: Ledger, rng: RngStream) -> void:
	var pick := rng.range_int(0, run.offers.size() - 1)
	var school := -1
	var id := run.offers[pick].id
	var rank := run.spell_rank(id)
	var upgrade := id in run.spells
	if pick == Ledger.SPELL_OFFER:
		if _locked.is_empty():
			school = rng.range_int(0, Ledger.SCHOOLS.size() - 1)
		else:
			_rank_picks += 1
	_check(run.choose(pick, school), "Free choice rejected")
	_check(not upgrade or run.spell_rank(id) == rank + 1, "Rank not applied")
	if _locked.is_empty() and run.spells.size() == Ledger.SPELL_CAP:
		_locked = run.spells.duplicate()
		_locked_runs += 1
		_rotation.clear()
	_compatible(run)
	if run.phase == &"shop":
		_locked_shops += int(not _locked.is_empty())
		var index := rng.range_int(-1, 2)
		_check(run.choose(index if run.can_choose(index) else -1), "Shop choice rejected")
	if run.phase == &"bonus_relic":
		_check(run.choose(rng.range_int(0, 2)), "Relic choice rejected")
	_check(not run.pending(), "Unexpected pending reward")
	_check(run.spells.size() <= Ledger.SPELL_CAP, "Spell limit exceeded")
	_check(run.extra_shots.size() <= 2, "Projectile limit exceeded")
	for stat: StringName in Ledger.MAX_RANK:
		var limit := int(Ledger.MAX_RANK[stat]) * int(Ledger.VALUES[stat])
		_check(run.stat(stat) <= limit, "Attribute cap exceeded for %s" % stat)
	_peak_luck = maxi(_peak_luck, run.luck)


func _check(valid: bool, why: String) -> void:
	if not valid and _error.is_empty():
		_error = why
