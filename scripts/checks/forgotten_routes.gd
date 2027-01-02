extends SceneTree
## Verify the guide from floor one using the real dais, gateway, carry, boss
## and checkpoint paths. Fast-forward only travel and the unrelated bosses.
## godot --headless -s scripts/checks/forgotten_routes.gd

const Lab := preload("res://tests/support/forgotten_lab.gd")
const Driver := preload("res://tests/support/forgotten_driver.gd")
const CASES := [
	[26, &"gun", 4, &"fallen"],
	[10, &"blade", 3, &"collector"],
	[1, &"summoner", 3, &"forsaken"],
	[2, &"gun", 3, &"devourer"],
	[208, &"engineer", 3, &"cartographer"],
	[15, &"gun", 2, &"cartographer"]
]


func _init() -> void:
	var errors := 0
	for row in CASES:
		var message := _review(row[0], row[1], row[2], row[3])
		if not message.is_empty():
			print("FAIL ", row, " ", message)
			errors += 1
	var counts := {}
	for seed_value in range(1, 50001):
		var id := BoundSoul.roll(seed_value, 3)
		counts[id] = counts.get(id, 0) + 1
	print("BINDINGS floor 3, seeds 1-50000 ", counts)
	print("Routes checked ", CASES.size(), " failed ", errors)
	quit(int(errors > 0 or counts.size() != BoundSoul.IDS.size()))


func _review(seed_value: int, hero: StringName, floor_number: int, expected: StringName) -> String:
	var p := FloorPlan.new_run(RunSaver.RUN_ID, seed_value, hero, false)
	p.repo = SharedContent.repo()
	p.build()
	var dais := ""
	for f in range(1, floor_number):
		if p.err != "" or p.world.forgotten != null or p.world.soul != null:
			return "invalid ordinary floor %d" % f
		var deep := f == floor_number - 1
		var w := p.world
		var layout := w.floor_layout
		w.spawner = null
		w.actors.invuln[0] = 1 << 20
		CombatLab.idle(w, w.boss_flow.arrive_left + 1)
		if deep:
			if w.purple == null:
				return "no dais"
			dais = "%s #%d %s" % [p.biome.id, layout.purple_room, layout.purple_pos]
			w.actors.set_pos(0, layout.purple_pos + Vector2.RIGHT * 1.35)
			var use := InputFrame.new()
			use.pressed = InputFrame.INTERACT
			w.step(use)
			if not PurpleRunes.earned(w):
				return "dais did not light"
		var error := _cross(w, deep)
		if not error.is_empty():
			return error
		p = Lab.next(p)
	if p.err != "" or not p.run.is_void() or p.world.forgotten == null:
		return "missing Void"
	return _duel(p, expected, dais)


func _cross(w: World, deep: bool) -> String:
	var layout := w.floor_layout
	w.actors.set_pos(0, layout.boss_door_inside(2.5))
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 8)
	var i := w.actors.index_of(w.boss_id)
	if i < 1:
		return "missing boss"
	w.actors.invuln[i] = 0
	Lab.lethal(w, i, 0)  # World-owned shortcut, the same as the developer panel.
	CombatLab.idle(w, BossFlow.PORTAL_FORM_TICKS + 8)
	var at := layout.deep_portal_pos if deep else layout.portal_pos
	var angle := layout.deep_portal_angle if deep else layout.portal_angle
	w.actors.set_pos(0, at + Kin.dir(angle) * (FloorLayout.GATE_HALF_DEPTH + 0.6))
	CombatLab.until(w, func(x: World) -> bool: return x.boss_flow.exited(), 180)
	if not w.boss_flow.exited() or w.boss_flow.route_taken != int(deep):
		return "failed portal at %d" % w.floor_index
	return ""


func _duel(p: FloorPlan, expected: StringName, dais: String) -> String:
	var w := p.world
	var z := w.forgotten
	var error := Lab.layout_error(w)
	if error != "":
		return error
	var r := WorldReader.new(w)
	var door: Dictionary = r.forgotten().doors[0]
	var axis: Vector2 = door["in"]
	Driver.equip(w, &"ordinary")
	CombatLab.idle(w, w.boss_flow.arrive_left + 1)
	w.actors.set_pos(0, door.pos - axis * (door.depth * 0.5 + 1.35))
	for k in 100:
		w.step(InputFrame.make(Vector2i(axis * 127), Kin.angle_of(axis), 600, 0, 0))
		if z.sealed():
			break
	if not z.sealed():
		return "no seal"
	CombatLab.idle(w, ForgottenState.INTRO_TICKS)
	var ticks := 0
	while z.phase == ForgottenState.Phase.DUEL and ticks < 5400:
		w.step(Driver.frame(w, ticks))
		ticks += 1
	if z.pending != expected or w.soul != null:
		return "duel ended with %s, hp %d, tick %d" % [z.pending, w.actors.hp[0], ticks]
	var copy := Lab.resume(p)
	if copy.err != "" or copy.world.state_hash() != w.state_hash():
		return "pending load mismatch"
	CombatLab.idle(copy.world, ForgottenState.REVEAL_TICKS)
	CombatLab.idle(w, ForgottenState.REVEAL_TICKS)
	if (
		w.soul == null
		or w.soul.id != expected
		or z.sealed()
		or w.state_hash() != copy.world.state_hash()
	):
		return "Continue did not reproduce binding"
	print(
		(
			"ROUTE %d %s dais %s -> f%d #%d %s slot %d %s ticks %d hp %d/%d pins %s"
			% [
				p.stage_seed,
				z.hero,
				dais,
				w.floor_index,
				z.room,
				door.pos,
				z.winner,
				w.soul.id,
				ticks,
				w.actors.hp[0],
				w.actors.max_hp[0],
				r.secret_spots()
			]
		)
	)
	return ""
