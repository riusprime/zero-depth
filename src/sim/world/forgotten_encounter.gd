class_name ForgottenEncounter
extends RefCounted
## Physical seal and fixed-tick story beats. Victory is checked before dead
## actors leave the store. A missing actor always reopens the room for a retry.

const PH := ForgottenState.Phase
const SLOW := 0.55
const DOUBLE_RADIUS := 0.43
const SEPARATION := 2.45


static func inside(w: World, p: Vector2, margin: float) -> bool:
	return w.floor_layout.rooms[w.forgotten.room].grow(-margin).has_point(p)


static func fit(w: World, p: Vector2, margin := 0.72) -> Vector2:
	var rect := w.floor_layout.rooms[w.forgotten.room].grow(-margin)
	return p.clamp(rect.position, rect.end)


static func blocked(w: World, target: int, owner: int) -> bool:
	var z := w.forgotten
	if not z.sealed():
		return false
	if z.cinematic():
		return true
	if target == 0:
		return owner != z.actor_id
	# Keep chained, automatic and piercing hits inside the sealed fight too.
	return not ForgottenState.owns(w.actors.kinds[target])


## Called after movement and before any attack contacts, including on entry.
static func contain(w: World) -> void:
	var z := w.forgotten
	if z.phase == PH.CLEAR or w.player_dead():
		return
	var a := w.actors
	var rect := w.floor_layout.rooms[z.room]
	if z.phase == PH.WAIT:
		for i in range(1, a.size()):
			if a.teams[i] == ActorStore.TEAM_ENEMY and rect.has_point(a.pos(i)):
				_eject(w, i)
		if z.must_leave:
			z.must_leave = rect.has_point(w.player_pos())
		elif (
			inside(w, w.player_pos(), a.radius[0] + 0.08)
			and not w.arenas.sealed()
			and not Lockdowns.holds_spawns(w)
			and w.ev.defend < 0
			and not w.boss_flow.door_sealed()
			and not w.boss_flow.holds_world()
			and w.boss_flow.arrive_left <= 0
		):
			_seal(w, z)
		return
	if z.phase != PH.DUEL:
		return
	for i in a.size():
		if a.teams[i] == ActorStore.TEAM_PLAYER or ForgottenState.owns(a.kinds[i]):
			if not rect.has_point(a.pos(i)):
				a.set_pos(i, z.spawn if i > 0 else fit(w, a.pos(i)))
		elif rect.has_point(a.pos(i)):
			_eject(w, i)


static func _eject(w: World, i: int) -> void:
	var f := w.floor_layout
	var room := w.forgotten.room
	var p := w.actors.pos(i)
	var nearest := 1.0e20
	var q := p
	for d in ArenaRooms.doors_of(f, room):
		var dist := Kin.length(p - f.door_centers[d])
		if dist < nearest:
			nearest = dist
			var out := Kin.dir(f.door_angles[d]) * (1 if f.door_rooms[d].x == room else -1)
			q = f.door_centers[d] + out * (0.5 * f.door_depths[d] + w.actors.radius[i] + 0.12)
	w.actors.set_pos(i, q)


static func _seal(w: World, z: ForgottenState) -> void:
	z.enter(w, PH.INTRO)
	for d in ArenaRooms.doors_of(w.floor_layout, z.room):
		var o := ArenaRooms.barrier(w.floor_layout, d)
		z.barriers.append(o)
		w.add_barrier(o)
	var hero := w.player_pos()
	z.spawn = ForgottenRoom.focus(w.floor_layout, z.room, hero)
	z.aim = Kin.angle_of(hero - z.spawn)
	z.form = AttackSlots.form_id(w) if z.hero == &"gun" else &""
	z.accent = &""
	for code in w.mod_slots:
		var cat := AttackSlots.category(w, code)
		if cat == AttackSlots.ELEMENT or (cat == AttackSlots.PATTERN and z.accent == &""):
			z.accent = w.item_tables[code].id
			if cat == AttackSlots.ELEMENT:
				break
	_quiet(w)
	w.recall_followers()
	z.cue(w, &"forgotten_seal", z.spawn)


static func _quiet(w: World) -> void:
	w.input_buffer.fill(0)
	w.held_buttons = 0
	w.kit.skill_buffer = 0
	w.kit.vent_buffer = 0
	w.kit.skill_t = 0
	w.swing_t = 0
	w.echo_t = 0
	w.dash_ticks_left = 0
	w.vel = Vector2.ZERO
	w.freeze_ticks = 0
	w.mx.hold_t = 0
	# A charged lance or a delayed chain from the corridor must not fire
	# when control returns. Keep all earned modifiers and cooldowns.
	for k in range(w.mx.q_key.size() - 1, -1, -1):
		w.mx.remove_at(k)
	w.wand_queue.clear()
	w.drop_pending_hostile()


## Sweep late shots queued on the entry or victory tick after the spawn pass.
## Outside rooms keep their own projectiles and frozen world state.
static func clear_shots(w: World) -> void:
	var b := w.projectiles
	var gone := PackedInt32Array()
	var room := w.floor_layout.rooms[w.forgotten.room].grow(0.6)
	for i in b.size():
		if b.owner[i] == w.forgotten.actor_id or room.has_point(Vector2(b.pos_x[i], b.pos_y[i])):
			gone.append(i)
	if not gone.is_empty():
		b.remove_sorted(gone)


static func cinematic(w: World, frame: InputFrame) -> void:
	var z := w.forgotten
	var age := w.tick - z.phase_tick
	if w.player_dead():
		_reset(w, z)
		return
	if z.phase == PH.INTRO:
		if age == 24:
			z.cue(w, &"forgotten_breath", z.spawn)
		if age == 72:
			z.cue(w, &"forgotten_rise", z.spawn)
		_walk(w, frame, z, age)
		if age >= ForgottenState.INTRO_TICKS:
			_quiet(w)
			w.recall_followers()
			if ForgottenDuel.spawn(w, z):
				z.enter(w, PH.DUEL)
			else:
				_reset(w, z)
		return
	if age == ForgottenState.IGNITE:
		z.cue(w, &"forgotten_awake", z.fall)
	if age >= ForgottenState.REVEAL_TICKS:
		BoundSoul.bind(w, z.pending)
		if w.soul == null:
			_reset(w, z)
			return
		z.cue(w, &"forgotten_bind", w.player_pos())
		_open(w, z)
		z.enter(w, PH.CLEAR)


static func _walk(w: World, frame: InputFrame, z: ForgottenState, age: int) -> void:
	var v := Vector2(frame.move) / float(SimTick.MOVE_MAX)
	v /= maxf(1.0, Kin.length(v))
	var ease := clampf(mini(age, ForgottenState.INTRO_TICKS - age) / 24.0, 0.0, 1.0)
	var speed := ItemProcs.move_speed(w) * lerpf(1.0, SLOW, ease * ease * (3.0 - 2.0 * ease))
	var p := fit(w, w.player_pos() + v * speed, w.actors.radius[0] + 0.1)
	if Kin.length(p - z.spawn) < SEPARATION:
		p = fit(w, z.spawn + Kin.dir(Kin.angle_of(p - z.spawn)) * SEPARATION)
	w.actors.set_pos(0, p)
	w.actors.facing[0] = frame.aim_angle
	w.move_intent = frame.move
	z.aim = Kin.angle_of(p - z.spawn)


## Only a real lethal hit can award the soul. The player gets the entire tick
## to die (or spend a death save) before the decision is made.
static func resolve_end(w: World) -> void:
	var z := w.forgotten
	if z.phase != PH.DUEL:
		return
	var a := w.actors
	var i := a.index_of(z.actor_id)
	if w.player_dead() or i <= 0 or a.kinds[i] != ActorStore.Kind.FORGOTTEN_SELF:
		_reset(w, z)
		return
	if not a.dead[i] and a.hp[i] > 0:
		return
	if a.hp[i] > 0 or not a.dead[i]:
		_reset(w, z)
		return
	z.fall = a.pos(i)
	z.aim = a.facing[i]
	z.pending = BoundSoul.roll(z.run_seed, w.run_floor_index())
	var rng := RngStream.derive(z.run_seed, "forgotten:slot:%d" % w.run_floor_index())
	z.winner = rng.range_int(0, 2)
	ForgottenDuel.dismiss(w, z)
	_quiet(w)
	z.enter(w, PH.REVEAL)
	z.cue(w, &"forgotten_fall", z.fall)


static func _reset(w: World, z: ForgottenState) -> void:
	ForgottenDuel.dismiss(w, z)
	for i in range(1, w.actors.size()):
		if ForgottenState.owns(w.actors.kinds[i]):
			w.actors.dead[i] = 1
	clear_shots(w)
	_open(w, z)
	z.enter(w, PH.WAIT)
	z.must_leave = true
	z.actor_id = -1
	z.pending = &""
	z.winner = -1


static func _open(w: World, z: ForgottenState) -> void:
	w.remove_barriers(z.barriers)
	z.barriers.clear()
	w.vel = Vector2.ZERO
	w.move_intent = Vector2i.ZERO
