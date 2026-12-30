class_name MetaHooks
extends RefCounted
## Where Main's run meets the profile's Rune Fragments and unlocks (MetaProgress), kept out of main.gd:
## - the first Heart clear grants the Gun form on defeat and announces it at the gift,
##   including a resumed or skipped victory. Entering the Void pays its normal fragments.
## - the run's end (bank): the run's fragments go into the profile, shown on the run summary;
## - v0.10.5 O5a (O5_LOOPS.md D1-D3, R1): the Loop device taken (record_loop): the deepest loop per weapon and the loop
##   robes; the run's end: the fastest true ending per weapon, and the recap's "new record" lines and loop bonus.
## A tweaked run (the dev panel's balance edits) banks and unlocks nothing, as the Codex and the achievements.

const HallRunes := preload("res://src/application/hall_runes.gd")
const UNLOCK_VOID := {
	"id": &"unlock_void",
	"glyph": &"gate",
	"header_key": &"UI_UNLOCK_TOAST",
	"name_key": &"UNLOCK_VOID_NAME",
	"desc_key": &"UNLOCK_VOID_DESC",
}


## Main closes the floor and grants any character attached to that clear.
static func finish_floor(main: Main) -> void:
	var w := main.driver.world
	var cleared := main.run.floor_index
	main.run.finish_floor(w)
	if not _tweaked(main) and main.profile != null:
		for i in mini(cleared, FloorPlan.Roster.IDS.size()):
			var id := FloorPlan.Roster.IDS[i]
			if FloorPlan.Roster.grant(main.profile, id):
				var key := FloorPlan.Roster.title(id)
				main.toast.push(
					{
						"id": id,
						"glyph": &"gate",
						"header_key": &"UI_CHARACTER_TOAST",
						"name_key": key,
						"desc_key": StringName(String(key) + "_DESC")
					}
				)
				main.profile.save_file()


## Before the first checkpoint and each Heart milestone. Keep a resumed collapse's
## original length even when its defeat has already been written to the profile.
static func heart(main: Main, w: World, arriving := false) -> void:
	var z := w.boss_fight.abyss
	if z == null or main.profile == null or main.run == null:
		return
	# Only the campaign's actual Void guardian can grant permanent access.
	if not main.run.is_void() or main.run.final_fight or w.boss_flow == null:
		return
	if z.table != w.boss_flow.boss_index:
		return
	if arriving and z.state < AbyssState.Mode.VICTORY:
		z.first_clear = not MetaProgress.heart_cleared(main.profile)
	if z.state < AbyssState.Mode.VICTORY or (not arriving and z.checkpoint_tick != w.tick - 1):
		return
	if _tweaked(main):
		return
	if main.run.locked_cards.has(&"gun_void"):
		main.run.locked_cards.erase(&"gun_void")
		w.locked_items = MetaProgress.locked_items(main.run.locked_cards, w.item_tables)
	if not MetaProgress.heart_cleared(main.profile):
		MetaProgress.clear_heart(main.profile)
		main.profile.save_file()
	if z.state == AbyssState.Mode.CLEARED or z.age >= z.gift_tick():
		if MetaProgress.take_heart_toast(main.profile):
			main.toast.announce(UNLOCK_VOID.duplicate())
			main.profile.save_file()


## Main's end panel: the run's recap (Main.run_recap) with its fragments banked (bank).
static func recap(main: Main) -> Dictionary:
	return bank(main, main.run_recap())


## Banks the run's fragments (recap["fragments"]) into the profile and adds the balance after it
## (recap["fragments_total"]). Returns the recap.
static func bank(main: Main, recap: Dictionary) -> Dictionary:
	_records(main, recap)
	if not recap.has("fragments"):
		return recap
	if not _tweaked(main):
		MetaProgress.bank(main.profile, int(recap["fragments"]))
		if main.run != null and main.codex != null:
			var id := main.codex.recover_inscription()
			if id != &"":
				recap["inscription"] = main.codex_catalog().entry(&"lore", id)
		main.profile.save_file()
	else:
		recap["fragments"] = 0
	recap["fragments_total"] = MetaProgress.fragments(main.profile)
	return recap


## The Loop device took the run to loop `loop` (Main._record_ascension): the Ascension achievements'
## counters, the weapon's deepest loop, and the loop robes it earned (a toast each). A tweaked run records nothing.
static func record_loop(main: Main, loop: int) -> void:
	if main.achievement_tracker != null:  # The Ascension achievements count each loop taken
		main.achievement_tracker.report(&"runs:ascended")
		main.achievement_tracker.raise(RunRecords.LOOP_STAT, loop)  # loop_3, loop_5
	if _tweaked(main) or main.run == null or main.profile == null:
		return
	RunRecords.note_loop(main.profile, main.run.build_id, loop, main.run.run_seed)
	var earned := RunRecords.unlock_loop_robes(main.profile, loop)
	var repo := ContentRepository.load_all() if not earned.is_empty() else null
	for id in earned:
		var def: RobeDefinition = repo.get_def(&"robe", id)
		(
			main
			. toast
			. push(
				{
					"id": StringName("robe_%s" % id),
					"glyph": &"ascend",
					"header_key": &"UI_ROBE_TOAST",
					"name_key": def.name_key if def != null else &"ROBE_HIDDEN",
					"desc_key": def.unlock_hint_key if def != null else &"",
				}
			)
		)
	main.profile.save_file()


## The recap's records (the fastest true ending noted now; the deepest loop noted when it was reached)
## and the loop's fragment multiplier.
static func _records(main: Main, recap: Dictionary) -> void:
	if main.run == null or main.profile == null or recap.is_empty():
		return
	var run := main.run
	recap["loop_bonus_permille"] = RuneFragments.loop_permille(run.fragment_table, run.loop)
	if _tweaked(main):
		return
	recap["record_loop"] = RunRecords.holds_loop(main.profile, run.build_id, run.loop, run.run_seed)
	if run.challenge_id == &"" and bool(recap.get("true_ending", false)):
		var ticks := run.total_ticks(main.driver.world) if main.driver != null else 0
		recap["record_time"] = RunRecords.note_win(main.profile, run.build_id, ticks, run.run_seed)


## Main's _on_tick: the achievements read the tick (AchievementTracker.observe), then the collectibles (bank_finds),
## then the boss hints (boss_hints, v0.11.0 O2).
static func observe(main: Main) -> void:
	main.achievement_tracker.observe(main.driver.reader)
	if main.driver.reader.final_fight() and not _tweaked(main):
		LoopAccess.observe(main.profile, main.driver.reader)
		if main.driver.reader.final_won():
			preload("challenge_flow.gd").record(main)
	bank_finds(main)
	boss_hints(main)


## The boss hints. Each tick counts the run for every reason the world points at
## (MechanicHints, in the Codex's profile section), and the floor's HUD gets its gate once: a reason's hint shows in
## its first MechanicHints.MEETINGS runs, while Options "Boss hints" is on. Counted in a tweaked run too (a hint is
## about learning the fight, not a record).
static func boss_hints(main: Main) -> void:
	if main.run == null or main._hud == null:
		return
	var hints := MechanicHints.new(main.codex)
	var run_seed := main.run.run_seed
	var view := main._hud.objective_hints
	if not view.gate.is_valid():  # the lambda keeps its MechanicHints (a bound method wouldn't)
		view.gate = func(reason: StringName) -> bool: return hints.shows(reason, run_seed)
	hints.observe(main.driver.reader, run_seed)


## COLLECTIBLES.md; P3 "Added to the Rune Archive" the first time: each collectible the hero took on
## this floor that the profile hasn't found is written to the profile at once (a death never loses it), joins the
## run's collected ones (no later floor arms it), earns its fragment (RuneFragments.add_collectibles) and shows a toast.
## One the profile already holds (a Continue from before its pickup) gives nothing more. A tweaked run records none.
static func bank_finds(main: Main) -> void:
	var taken := main.driver.reader.collectibles_taken()
	if taken.is_empty() or _tweaked(main):
		return
	for s in taken:
		var id := StringName(s)
		if main.run.collected_run.has(id):
			continue
		main.run.collected_run.append(id)
		if not main.run.collected.has(id):
			main.run.collected.append(id)
		if not CollectibleBook.record(main.profile, id, main.run.run_seed):
			continue
		RuneFragments.add_collectibles(main.run)
		var def := main.codex_catalog().collectible(id)
		if def != null:
			HallRunes.record(main.profile, main.codex_catalog().collectibles, id, true)
			main.toast.push(CollectibleBook.toast_of(def))
		# A headless replay can bank a find before any actor views exist.
		var hero: Node3D
		if is_instance_valid(main.view):
			hero = main.view.actors.actor_node(main.driver.reader.actor_id(0))
		archive_reward(main, hero)
		main.profile.save_file()


## Both the Keystone and a run pickup can be last. Check on entry too for
## returning players. Count only real archive entries, never stray profile keys.
static func archive_reward(main: Main, hero: Node3D) -> void:
	var store := main.achievements
	var defs := main.codex_catalog().collectibles
	var found := CollectibleBook.found_flags(main.profile, defs).count(true)
	var stat := &"archive:secrets"
	if found > store.stat(stat):
		store.raise_stat(stat, found)
	if found != defs.size() or defs.is_empty():
		return
	var book := main._achievements_book()
	var reward := book.get_entry(&"city_remembers")
	if reward.is_empty() or not book.met(reward):
		return
	if store.unlock(reward["id"]):
		main.toast.push(reward)
		main.profile.save_file()
	# In a run the portal lifts, hides and shrinks the avatar inside the actor.
	# In the hall the same transforms apply directly to the hero.
	if hero != null and hero.has_meta(&"avatar"):
		hero = hero.get_meta(&"avatar") as Node3D
	if hero != null and not hero.has_node("LittleEcho"):
		var model := hero as PlayerAvatar
		if model == null and main.hub != null:
			model = main.hub.view.avatar
		var echo := LittleEcho.new(model)
		hero.add_child(echo)
		echo.visible = main.codex.echo_enabled()
		main.codex.echo_changed.connect(echo.set_visible)


static func _tweaked(main: Main) -> bool:
	return main.tuning != null and main.tuning.balance_tweaked()
