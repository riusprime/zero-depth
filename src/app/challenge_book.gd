class_name ChallengeBook
extends RefCounted
## A win means the last body of the Hollow Crown fell. Reaching the arena,
## finishing a phase cleanly or owning the Loop device is not sufficient.

const IDS: Array[StringName] = [&"overdrive", &"double_edge", &"last_breath"]
const KEY := "challenges"


static func earned(profile: ProfileStore) -> bool:
	if profile == null:
		return false
	if bool(profile.section("unlocks").get(KEY, false)):
		return true
	var achievements := AchievementStore.new(profile)
	for stat: StringName in [&"final:won", &"final:won_gun", &"final:won_looped"]:
		if achievements.stat(stat) > 0:
			return true
	if achievements.is_unlocked(&"final_boss") or achievements.is_unlocked(&"final_looped"):
		return true
	var records: Variant = profile.data.get(RunRecords.SECTION)
	if records is Dictionary:
		for build: Variant in records:
			if RunRecords.best_win_ticks(profile, StringName(str(build))) > 0:
				return true
	return CodexStore.new(profile).count(&"bosses", &"nemesis", &"kills") > 0


static func completed(profile: ProfileStore, id: StringName) -> bool:
	return profile != null and IDS.has(id) and AchievementStore.new(profile).is_unlocked(id)


static func record_win(profile: ProfileStore, run: RunState, w: World) -> bool:
	if profile == null or run == null or not run.final_fight or w == null:
		return false
	var fight := w.final_fight
	if fight == null or not fight.won or not fight.last_phase() or fight.tables.is_empty():
		return false
	var id := run.challenge_id
	if id != w.challenge_id:
		return false
	var unlocks := profile.section("unlocks")
	if id == &"":
		if not bool(unlocks.get(KEY, false)):
			unlocks[KEY] = true
			profile.save_file()
			return true
		return false
	if not IDS.has(id) or run.loop != 1 or w.loop != 1 or completed(profile, id):
		return false
	preload("challenge_rewards.gd").grant(profile, id)
	profile.save_file()
	return true
