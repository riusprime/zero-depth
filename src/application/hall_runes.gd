extends RefCounted
## Record the identity of each archive discovery in the order the floor sockets light.
## Existing profiles keep their original first N lit stones and never replay old discoveries.
## A prepared hall can read this ledger, but only a real visit acknowledges a batch.

const SECTION := "hall_runes"


static func _stored(profile: ProfileStore, key: String) -> Array:
	var section: Variant = profile.data.get(SECTION)
	if not section is Dictionary:
		return []
	var value: Variant = section.get(key)
	return value if value is Array else []


static func _known(profile: ProfileStore, all: Array[CollectibleDefinition]) -> Dictionary:
	var ids := {}
	var archived: Variant = profile.data.get(CollectibleBook.SECTION)
	if archived is Dictionary:
		for d in all:
			if archived.has(String(d.id)):
				ids[String(d.id)] = d
	return ids


## Persist an explicit slot order. Profile JSON may sort the keys of the collectible dictionary.
## On an older profile, known IDs occupy the already-lit prefix in archive order.
static func _order(profile: ProfileStore, known: Dictionary, newest := "") -> Array[String]:
	var result: Array[String] = []
	for v: Variant in _stored(profile, "slots"):
		if v is String and known.has(v) and not result.has(v):
			result.append(v)
	for id: String in known:
		if id != newest and not result.has(id):
			result.append(id)
	if known.has(newest) and not result.has(newest):
		result.append(newest)
	return result


## Called in the same transaction as a successful CollectibleBook.record(). Keystone and
## pedestal finds light in the hall itself and therefore never enter the return sequence.
static func record(
	profile: ProfileStore, all: Array[CollectibleDefinition], id: StringName, from_run: bool
) -> bool:
	var key := String(id)
	var known := _known(profile, all)
	if not known.has(key) or _stored(profile, "slots").has(key):
		return false
	var slots := _order(profile, known, key)
	var pending := _stored(profile, "pending").duplicate()
	if from_run and not pending.has(key):
		pending.append(key)
	var ledger := profile.section(SECTION)
	ledger["slots"] = slots
	ledger["pending"] = pending
	return true


## One record per actual, newly discovered ID. Duplicate, stale or unknown entries cannot turn
## on a different stone, even if the player resumes an earlier checkpoint of the same run.
static func pending(
	profile: ProfileStore, all: Array[CollectibleDefinition], capacity: int
) -> Array[Dictionary]:
	var batch: Array[Dictionary] = []
	var queued := _stored(profile, "pending")
	if queued.is_empty():
		return batch
	var known := _known(profile, all)
	var slots := _order(profile, known)
	for i in mini(slots.size(), capacity):
		var id := slots[i]
		if queued.has(id):
			var def: CollectibleDefinition = known[id]
			batch.append({"slot": i, "id": def.id, "name_key": def.name_key, "color": def.color})
	return batch


## Retire exactly the displayed IDs. No currency, awards or run progress are changed.
static func acknowledge(profile: ProfileStore, batch: Array[Dictionary]) -> bool:
	var old := _stored(profile, "pending")
	var remaining := old.duplicate()
	for row in batch:
		var id := String(row.id)
		while remaining.has(id):
			remaining.erase(id)
	if remaining.size() == old.size():
		return false
	var ledger := profile.section(SECTION)
	ledger["pending"] = remaining
	if not profile.path.is_empty() and not profile.save_file():
		# Keep the same unacknowledged progress in memory and on disk for the next visit.
		ledger["pending"] = old
		return false
	return true
