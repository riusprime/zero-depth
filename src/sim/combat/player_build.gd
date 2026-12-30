class_name PlayerBuild
extends RefCounted
## The run's starting build in the sim (v0.3.0 PLAN L15, L16, L29): which weapon answers its button, that weapon's
## damage factor, and the way melee swings go.
## - Blade runs swing (PRIMARY) and never shoot; Gun runs shoot (SHOOT held) and never swing. A press of the
##   missing weapon's button is dropped (it does nothing, now or later).
## - Damage: base x per mille / 1000 with the remainder carried to the next hit of that weapon, so the average is
##   exact (Gun 4 x 850 = 3.4: 3, 3, 4, 3, 4 ...). Full damage (1000) leaves numbers untouched.
## - Melee goes along the character's facing (the last move direction; the aim before the first move); shots go
##   along the aim (L29: "Sword should be used towards where the character is looking, shooting towards the aimed
##   with the other joystick").


static func has_blade(w: World) -> bool:
	return (w.player.weapons & PlayerTable.WEAPON_BLADE) != 0


static func has_gun(w: World) -> bool:
	return (w.player.weapons & PlayerTable.WEAPON_GUN) != 0


## The damage the hero takes, per mille, from the held weapon: a Blade run holds the
## Blade the whole run and takes its build's damage_taken_permille (750); a one-weapon run takes its build's value
## (the Gun's 1000), a kernel world with both weapons 1000.
static func taken_permille(w: World) -> int:
	var t := w.player
	if t.weapons == PlayerTable.WEAPON_BLADE or t.weapons == PlayerTable.WEAPON_GUN:
		return t.damage_taken_permille
	return 1000


## Tick phase 2: moving turns the character (the facing keeps the last move direction when you stop).
static func note_facing(w: World) -> void:
	if w.move_intent != Vector2i.ZERO and not w.player_dead():
		w.build_state.facing_angle = Kin.angle_of(Vector2(w.move_intent.x, w.move_intent.y))


## The angle a swing starting now takes: the facing, or the aim before the first move. The hit (PlayerKit) and the
## blade view (WorldReader.swing_angle, locked at the start) read the same number (EI-07).
static func melee_angle(w: World) -> int:
	return w.build_state.facing_angle if w.build_state.facing_angle >= 0 else w.aim_angle


## A swing's damage under the build (the melee remainder carries over).
static func melee_damage(w: World, base: int) -> int:
	return _exact_share(w, base, melee_permille(w), &"melee_residue")


## The swing's damage factor (per mille; Combo Sword level), read only (WandForecast).
static func melee_permille(w: World) -> int:
	if w.challenge_id == &"overdrive":
		return w.player.melee_damage_permille
	var pm := w.player.melee_damage_permille * Abilities.weapon_permille(w) / 1000
	return pm * CardLevels.weapon_overlevel_permille(w) / 1000  # Overlevels


## A shot's damage per bolt under the build (the bolt remainder carries over, once per shot).
static func bolt_damage(w: World, base: int) -> int:
	return _exact_share(w, base, bolt_permille(w), &"bolt_residue")


## The shot's damage factor (per mille; Pulse Gun level), read only (WandForecast).
static func bolt_permille(w: World) -> int:
	if w.challenge_id == &"overdrive":
		return w.player.bolt_damage_permille
	var pm := w.player.bolt_damage_permille * Abilities.weapon_permille(w) / 1000
	return pm * CardLevels.weapon_overlevel_permille(w) / 1000  # Overlevels


## `base` x `pm` per mille, exact on average: the remainder in build_state field `residue` carries to the next
## call (the Blade's and the Gun's one rule; audit G-17).
static func _exact_share(w: World, base: int, pm: int, residue: StringName) -> int:
	if pm == 1000:
		return base
	var total: int = base * pm + int(w.build_state.get(residue))
	w.build_state.set(residue, total % 1000)
	return total / 1000


## Whether the build and regen state is in the hash: once a build is chosen, the world has a loadout (enemies or
## items), or any of it left its default. Worlds without any of it (the kernel goldens) keep their hash.
static func touched(w: World) -> bool:
	return (
		w.player.weapons != PlayerTable.WEAPONS_ALL
		or not w.enemy_tables.is_empty()
		or not w.item_tables.is_empty()
		or w.regen_bonus_permille != 0
		or w.build_state.touched()
	)


## state_hash: the build and regen state, once touched.
static func hash_into(w: World, h: StateHasher) -> void:
	if w.challenge_id != &"":
		h.add_string(String(w.challenge_id))
	if not touched(w):
		return
	var t := w.player
	var s := w.build_state
	for v in [t.weapons, t.melee_damage_permille, t.bolt_damage_permille, s.facing_angle]:
		h.add_int(v)
	for v in [s.melee_residue, s.bolt_residue, s.combat_tick, s.regen_acc, s.regen_tick]:
		h.add_int(v)
	h.add_int(w.regen_bonus_permille)
	if t.damage_taken_permille != 1000:  # Only a build that changes it hashes it
		h.add_int(t.damage_taken_permille)


## The reads the views need (WorldReader.player_build): has_blade, has_gun, facing (the melee angle now),
## regenerating (PlayerRegen.active), regen_tick (the last tick regen healed, -1 = never).
static func read(w: World) -> Dictionary:
	return {
		"has_blade": has_blade(w),
		"has_gun": has_gun(w),
		"facing": melee_angle(w),
		"regenerating": PlayerRegen.active(w),
		"regen_tick": w.build_state.regen_tick,
	}
