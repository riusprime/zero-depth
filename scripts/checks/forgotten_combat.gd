extends SceneTree
## On demand. One row per real campaign duel, wall time for the fixed simulation
## only. See the review guide for the separate rendering measurements.
const Lab := preload("res://tests/support/forgotten_lab.gd")
const Driver := preload("res://tests/support/forgotten_driver.gd")
const CAP := 60 * 100


func _init() -> void:
	var failures := 0
	for hero in Lab.HEROES:
		for style: StringName in [&"base", &"ordinary", &"strong", &"extreme"]:
			if style == &"extreme" and hero != &"gun":
				continue
			for floor_number in [2, 4]:
				failures += _fight(hero, style, floor_number)
	print("Checks failed: ", failures)
	quit(int(failures > 0))


func _fight(hero: StringName, style: StringName, floor_number: int) -> int:
	var seed_value := 15 if floor_number == 2 else 26
	var plan := Lab.plan(seed_value, floor_number, hero, 2 if style == &"extreme" else 1)
	if plan.err != "":
		print(plan.err)
		return 1
	var w := plan.world
	var z := w.forgotten
	Driver.equip(w, style)
	Lab.enter(w)
	CombatLab.idle(w, ForgottenState.INTRO_TICKS)
	var i := w.actors.index_of(z.actor_id)
	if i < 1:
		print("FAIL spawn ", hero, style, floor_number)
		return 1
	var hp := w.actors.hp[i]
	var max_shots := 0
	var allies := 0
	var max_echoes := 0
	var max_us := 0
	var us := PackedInt32Array()
	var t := 0
	while t < CAP and z.phase == ForgottenState.Phase.DUEL and not w.player_dead():
		var frame := Driver.frame(w, t)
		var start := Time.get_ticks_usec()
		w.step(frame)
		var took := Time.get_ticks_usec() - start
		us.append(took)
		max_us = maxi(max_us, took)
		allies = maxi(allies, w.player_projectiles())
		max_echoes = maxi(max_echoes, z.echoes.size())
		max_shots = maxi(max_shots, w.projectiles.owner.count(z.actor_id))
		t += 1
	us.sort()
	var result := (
		"won"
		if z.phase == ForgottenState.Phase.REVEAL
		else ("died" if w.player_dead() else "timeout")
	)
	print(
		(
			"FIGHT %s %s f%d seed=%d %s %.2fs damage=%d/%d hp=%d attacks=%d enemy=%d echoes=%d friendly=%d us=%d/%d/%d"
			% [
				hero,
				style,
				floor_number,
				seed_value,
				result,
				t / 60.0,
				w.damage_dealt,
				hp,
				w.damage_taken,
				z.cycle,
				max_shots,
				max_echoes,
				allies,
				us[us.size() / 2],
				us[us.size() * 95 / 100],
				max_us
			]
		)
	)
	if result == "won":
		CombatLab.idle(w, ForgottenState.REVEAL_TICKS)
		if w.soul == null or z.sealed():
			return 1
		_recovery(plan, style)
	return int(result == "timeout" or w.damage_dealt == 0 or max_shots > 6 or max_echoes > 2)


## Controlled comparison at the HP the input driver actually had after
## each victory. No intervening combat, room healing or pickups. Always use
## a new floor so the ordinary HP increase is included before the blessing.
func _recovery(p: FloorPlan, style: StringName) -> void:
	var w := p.world
	var leaving := w.actors.hp[0]
	w.soul = BoundSoul.restore({"id": BoundSoul.FORSAKEN})
	var next := Lab.next(p)
	print(
		(
			"RECOVERY %s %s f%d leave=%d/%d ordinary=%d with=%d/%d restored=%d"
			% [
				p.run.build_id,
				style,
				w.floor_index,
				leaving,
				w.actors.max_hp[0],
				next.run.carry.hp,
				next.world.actors.hp[0],
				next.world.actors.max_hp[0],
				next.world.soul.healed
			]
		)
	)
