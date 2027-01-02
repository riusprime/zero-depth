class_name ChallengeRewards
extends RefCounted

## One snapshot per run. Old saves have no version marker and retain their original loot pool.
const VERSION := &"reward_pool_1"
const PRIZES := {
	&"overdrive": [&"flywheel", &"turbo"],
	&"double_edge": [&"blood_mirror", &"garnet"],
	&"last_breath": [&"last_light", &"vigil"],
}


static func grant(profile: ProfileStore, id: StringName) -> void:
	if not preload("res://src/app/challenge_book.gd").IDS.has(id):
		return
	if PRIZES.has(id):
		Wardrobe.unlock_robe(profile, PRIZES[id][1])
	elif id == &"three_of_a_kind":
		Wardrobe.unlock_robe(profile, &"trinity")
	var store := AchievementStore.new(profile)
	store.raise_stat(StringName("challenge:%s" % id), 1)
	if not store.is_unlocked(id):
		store.unlock(id)


static func locked(profile: ProfileStore) -> Array[StringName]:
	var result: Array[StringName] = [VERSION]
	for id: StringName in PRIZES:
		if profile == null or not AchievementStore.new(profile).is_unlocked(id):
			result.append(PRIZES[id][0])
	# An entirely locked pool has the same representation as a legacy run.
	if result.size() == PRIZES.size() + 1:
		result.clear()
	return result


static func available(locks: Array[StringName]) -> int:
	if not locks.has(VERSION):
		return 0
	var mask := 0
	for prize: Array in PRIZES.values():
		if not locks.has(prize[0]):
			mask |= 1 << RunPowers.IDS.find(prize[0])
	return mask
