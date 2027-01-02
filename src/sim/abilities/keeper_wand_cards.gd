class_name KeeperWandCards
extends RefCounted
## Only the equipped Keeper wand can change a paid weapon attack. Read the
## slots rather than inventory so stolen and inactive cards never participate.

const IDS: Array[StringName] = [
	&"gun_accelerator", &"gun_expansion", &"gun_shotgun", &"gun_burst", &"gun_rewind"
]


static func supported(w: World) -> bool:
	return AttackSlots.gun(w) and not w.get("hero_id")


static func _slot(w: World, id: StringName) -> int:
	for code in w.mod_slots:
		if code < 0 or code >= w.item_tables.size():
			continue
		var key := w.item_tables[code].id
		if (key == id if id != &"" else IDS.has(key)) and not WandLock.off(w, code):
			return code if supported(w) and w.items_owned.has(code) else -1
	return -1


static func active(w: World) -> bool:
	return _slot(w, &"") >= 0


static func rank(w: World, id: StringName) -> int:
	var idx := _slot(w, id) if IDS.has(id) else -1
	return CardLevels.base_level(w, idx) if idx >= 0 else 0


static func multiplier(w: World, id: StringName) -> int:
	var idx := _slot(w, id) if IDS.has(id) else -1
	return CardLevels.overlevel_now(w, idx) if idx >= 0 else 1000


## Burst IV adds 17.25%. Keep hundredths of a percent for the UI and combat.
static func bonus_bp(id: StringName, base: int, over: int) -> int:
	if base <= 0:
		return 0
	var extra := maxi(0, over - 1000)
	match id:
		&"gun_burst":
			return mini(2500, 500 * base + 15 * extra / 10)
		&"gun_shotgun", &"gun_rewind":
			return mini(10000, 2000 * (base + 1) + 8 * extra)
	return 0


## Stop on the first step reaching the cap. At III the ramps have 100% of
## travel left to halve, Shotgun/Rewind have 20 points left at 80 per unit
## of gain, and Burst has 10 left at 15. Twin Star is in the step already.
static func extra_cap(w: World, idx: int) -> int:
	var step := CardLevels.overlevel_permille(w, idx, 1) - 1000
	if step <= 0:
		return 0
	var gain := 1000
	match w.item_tables[idx].id:
		&"gun_shotgun", &"gun_rewind":
			gain = 250
		&"gun_burst":
			gain = 667
	return (gain + step - 1) / step
