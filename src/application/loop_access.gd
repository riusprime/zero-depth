class_name LoopAccess
extends RefCounted
## Profile progression is separate from the current save. Entering the arena
## (including learning its lore or lighting a pylon) is not a boss attempt.
const KEY := "loop_device"
const BODIES := [&"colossus", &"prism", &"nemesis"]
const EARNED := [
	&"ascend_1", &"ascend_5", &"loop_3", &"loop_5", &"final_boss", &"final_looped", &"final_no_hit"
]


static func earned(profile: ProfileStore) -> bool:
	if profile == null:
		return false
	if bool(profile.section("unlocks").get(KEY, false)):
		return true
	var codex := CodexStore.new(profile)
	if (
		codex.count(&"runs", &"ascended", &"times") > 0
		or codex.count(&"runs", &"loop", &"best") > 1
	):
		return true
	for body: StringName in BODIES:
		for counter: StringName in [&"fights", &"kills", &"deaths"]:
			if codex.count(&"bosses", body, counter) > 0:
				return true
	var achievements := AchievementStore.new(profile)
	if achievements.stat(RunRecords.LOOP_STAT) > 1:
		return true
	for stat: StringName in [
		&"runs:ascended", &"final:won", &"final:won_looped", &"final:won_gun", &"final:no_hit_phase"
	]:
		if achievements.stat(stat) > 0:
			return true
	for id: StringName in EARNED:
		if achievements.is_unlocked(id):
			return true
	var records: Variant = profile.data.get(RunRecords.SECTION)
	if records is Dictionary:
		if RunRecords.best_loop(profile) > 1:
			return true
		for id: Variant in records:
			if RunRecords.best_win_ticks(profile, StringName(str(id))) > 0:
				return true
	var stone := RunicStone.new(profile, null)
	return stone.knows(&"r7") or stone.knows(&"r8")


static func _grant(profile: ProfileStore) -> void:
	var owned := profile.section("unlocks")
	if not bool(owned.get(KEY, false)):
		owned[KEY] = true
		profile.save_file()


## Call on the main thread once the floor, including Continue, is rebuilt.
## A historical loop always keeps its device. Never expose a dormant solid
## recovered from an older save.
static func prepare(profile: ProfileStore, w: World, calm: bool, record := true) -> void:
	if w == null or w.boss_flow == null or profile == null:
		return
	if record and (w.loop > 1 or w.final_fight != null):
		_grant(profile)
	var flow := w.boss_flow
	if not flow.ascension:
		return
	flow.loop_unlocked = (
		w.challenge_id == &""
		and (w.loop > 1 or flow.ascend_choice == Ascension.Choice.LOOP or earned(profile))
	)
	if record and flow.loop_unlocked:
		_grant(profile)
	# Continue can resume under a different motion preference.
	flow.enter_ticks = BossFlow.ENTER_TICKS_CALM if calm else BossFlow.ENTER_TICKS
	if calm and flow.reveal_tick >= 0:
		Ascension.finish(w)
	if flow.reveal_tick >= 0 or not flow.portal_active():
		w.solids.remove(w, Solids.Kind.ASCENSION, 0)
	else:
		Ascension.install_portal(w)
	if not flow.loop_unlocked or flow.reveal_tick >= 0 or not flow.portal_active():
		w.solids.remove(w, Solids.Kind.LOOP_DEVICE, 0)
	else:
		Ascension.install_loop(w)


## This is called after the tick which creates the first body. Loss, quit
## and the subsequent run all see the same earned unlock.
static func observe(profile: ProfileStore, reader: WorldReader) -> void:
	if profile != null and reader.final_fight() and reader.final_arena():
		_grant(profile)
