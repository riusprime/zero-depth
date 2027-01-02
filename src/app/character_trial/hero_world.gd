extends World
## Combat used by the campaign and the optional practice scene.
## The base world owns input interactions, movement, AI, rewards and progression.

enum Kit { CRESCENT, WORKSHOP }

const Tactics := preload("tactics.gd")
const Hunt := preload("hunt.gd")
const Machines := preload("engineer.gd")
const K := ActorStore.Kind

const BASE := Hunt.BASE
const PASS := InputFrame.VENT | InputFrame.DASH | InputFrame.UTILITY | InputFrame.INTERACT

var mode := Kit.CRESCENT
var props: Array[Obb] = []
var skill := Tactics.new()
var hunt := Hunt.new()
var machine := Machines.new()
var order := InputFrame.new()
var campaign := false
var card_base := -1
var hero_id := &""
var cached_row := PackedInt32Array()
var power_scale := 1000
var ranks := {}
var payloads := {}
var residue := 0
var repeats := {}
var pending: Array[Dictionary] = []
var touched := {}
var arc_used := {}
var rank_key := PackedInt32Array()
var skill_cd := 0
var action_cd := 0
var cast_tick := -1
var hits := 0
var feedback := ""
var feedback_until := 0
var flashes: Array[Dictionary] = []
var _queued := 0


func step(frame: InputFrame) -> void:
	# Leave choices, interaction, utility, vent and dash with the base game.
	# Hold primary / skill edges over hit stop, never over a modal choice.
	var bits := frame.pressed & (InputFrame.PRIMARY | InputFrame.SKILL | InputFrame.INTERACT)
	if freeze_ticks > 0:
		_queued |= bits
	else:
		order = InputFrame.make(
			frame.move, frame.aim_angle, frame.aim_dist_cm, frame.held, _queued | bits
		)
		_queued = 0
	var before := shards
	var input := InputFrame.make(
		frame.move, frame.aim_angle, frame.aim_dist_cm, frame.held & PASS, frame.pressed & PASS
	)
	input.pick = frame.pick
	super.step(input)
	if shards > before and (soul == null or soul.devour_tick != tick - 1):
		skill.pickup(self, shards - before)
	if campaign:
		refresh_forms()


# Retain copies because slots, locks, ownership and ranks can change in place.
# Only values are kept. Rebuilding the tables or restoring a save clears step_cache.
func _forms_current(memo: Dictionary) -> bool:
	return (
		card_base == memo.base
		and loop == memo.loop_id
		and mod_slots == memo.slots
		and items_owned == memo.owned
		and card_levels == memo.levels
		and boss_fight.fl_tk_code == memo.locks
		and Constellations.count(self, Constellations.TWIN_STAR) == memo.twin
		and CardLevels.overlevel_room(self) == memo.room
	)


func refresh_forms(force := false) -> void:
	if card_base < 0:
		return
	if not force and step_cache.has(&"forms") and _forms_current(step_cache[&"forms"]):
		return
	step_cache[&"forms"] = {
		"slots": mod_slots.duplicate(),
		"owned": items_owned.duplicate(),
		"levels": card_levels.duplicate(),
		"locks": boss_fight.fl_tk_code.duplicate(),
		"twin": Constellations.count(self, Constellations.TWIN_STAR),
		"loop_id": loop,
		"base": card_base,
		"room": CardLevels.overlevel_room(self),
	}
	var current := PackedInt32Array()
	var key := PackedInt32Array([Constellations.count(self, Constellations.TWIN_STAR), loop])
	var levels := 0
	for idx in mod_slots:
		if idx >= card_base and idx < item_tables.size() and not WandLock.off(self, idx):
			current.append(idx - card_base)
			key.append(CardLevels.level(self, idx))
			levels += CardLevels.base_level(self, idx) - 1
	if not force and cached_row == current and rank_key == key:
		return
	var changed := cached_row != current
	cached_row = current
	rank_key = key
	power_scale = CardLevels.weapon_overlevel_permille(self)
	ranks.clear()
	payloads.clear()
	for code in current:
		if code < BASE:
			continue
		var idx := card_base + code
		ranks[code - BASE] = CardLevels.base_level(self, idx)
		if item_tables[idx].tags.has("personal_payload"):
			payloads[code - BASE] = CardLevels.overlevel_now(self, idx)
	# Updating an overlevel must never recall a spirit or discard an aftershock.
	if not changed and not force:
		if mode == Kit.CRESCENT:
			Hunt.Host.bind_pack(
				hunt.host, Hunt.Host.roster(hunt.parts, levels, run_floor_index()), player_pos()
			)
		else:
			machine.mastery = mini(8, machine.upgrades.parts.size() + levels)
		return
	var kind := BASE
	var row := []
	for code in current:
		if code < BASE:
			kind = code
		else:
			row.append(code - BASE)
	if mode == Kit.CRESCENT:
		hunt.configure(kind, row, player_pos(), levels, run_floor_index())
	else:
		machine.configure(row, kind)
		machine.mastery = mini(8, row.size() + levels)


func status() -> Dictionary:
	var spirit := mode == Kit.CRESCENT
	var kind: int = hunt.form if spirit else machine.form
	var base_label := &"HERO_SUMMONER_BASE" if spirit else &"HERO_ENGINEER_BASE"
	var label := base_label
	var icon := hero_id
	if kind != BASE:
		if campaign:
			label = item_tables[card_base + kind].name_key
			icon = item_tables[card_base + kind].id
		else:
			icon = StringName("%s_%02d" % [hero_id, kind])
	return {
		"id": hero_id,
		"form": kind,
		"icon": icon,
		"label": label,
		"ready": skill_cd,
		"cd": Stats.cooldown(self, Tactics.COOLDOWN),
		"active": skill.active(tick),
		"recast": skill.active(tick) and not (skill.swapped if spirit else skill.launched),
		"remaining": maxi(0, skill.until - tick),
		"window": Tactics.LURE if spirit else Tactics.HOLD,
		"action": action_cd,
		"action_total": _action_total(spirit, kind),
		"recall": hunt.recall_cd,
		"recall_total": hunt.recall_total,
		"troop": 2 + hunt.host.size() + hunt.brood.size() + int(hunt.guard_until > tick),
		"charge": hunt.bank(),
		"stock": machine.charges,
		"cells": machine.carrying,
		"installed": tick - machine.install_tick < 160,
		"cell_hint": machine.carrying and tick - machine.pickup_tick < 210,
		"guide": tick < 330 and machine.tool_total == 0,
		"miss": feedback == "crane_miss" and feedback_until > tick,
		"crane": machine.crane,
		"tool_cd": machine.tool_cd,
		"tool_total": machine.tool_total,
		"tool_window": Machines.Tools.window(machine, tick),
		"count": machine.devices.size(),
		"max": machine.upgrades.capacity(),
		"saved": skill.saved / 60,
		"shard": skill.pickup_until > tick and skill.last_saving > 0,
		"feedback": feedback if feedback_until > tick else ""
	}


func _action_total(spirit: bool, kind: int) -> int:
	if not spirit:
		return Machines.REFILL
	var base: int = [5, 52, 1, 12, 43, 48, 1][kind]
	return base if base <= 12 else Stats.period(self, base)


func recall_followers() -> void:
	super.recall_followers()
	_queued = 0
	pending.clear()
	repeats.clear()
	var at := player_pos()
	if mode == Kit.CRESCENT:
		hunt.reset(at)
		hunt.history.clear()
		hunt.trail.clear()
		hunt.outbound.clear()
		hunt.detached.clear()
		hunt.lines.clear()
		hunt.past.clear()
		hunt.embers.clear()
		hunt.flight = 0
		hunt.returning = 0
		hunt.aimed = -1
		hunt.guard_target = -1
		hunt.guard_velocity = Vector2.ZERO
		hunt.pouncing = false
		hunt.closing = false
		hunt.guard_pos = at
		for spirit in hunt.pair:
			spirit.target = -1
			spirit.anchor = at
			spirit.homeward = at
		for s in hunt.host:
			s.pos = at
			s.to = at
		for s in hunt.brood:
			s.pos = at
	else:
		machine.recall(self, at)


func _advance_actions() -> void:
	super._advance_actions()
	skill_cd = maxi(0, skill_cd - 1)
	action_cd = maxi(0, action_cd - 1)
	while not flashes.is_empty() and tick - flashes[0].at > 30:
		flashes.pop_front()
	if player_dead():
		return
	if campaign:
		refresh_forms()
		if boss_flow != null and (boss_flow.arrive_left > 0 or boss_flow.holds_world()):
			return
		if Curses.stunned(self):
			return
	if order.pressed & InputFrame.INTERACT:
		if input_buffer[BUTTON_BITS.find(InputFrame.INTERACT)] == 0:
			order.pressed &= ~InputFrame.INTERACT
		else:
			consume_buffered(InputFrame.INTERACT)
	skill.update(self, mode == Kit.CRESCENT)
	if mode == Kit.WORKSHOP:
		machine.utility(self)
	_advance_repeats()
	if Heat.stalled(self):
		if mode == Kit.CRESCENT:
			hunt.cool(self)
		return
	if mode == Kit.CRESCENT:
		hunt.advance(self)
	else:
		machine.advance(self)


## Only the planning phase sees the lure. Restore actor 0 for movement,
## pickups, contact, locked attacks and projectile damage.
func _run_ai() -> void:
	if mode != Kit.CRESCENT or not skill.active(tick):
		super._run_ai()
		return
	var origin := player_pos()
	if boss_fight.abyss != null:
		step_cache[&"abyss_walker"] = origin  # Aim at the lure, test escape from the real body.
	actors.set_pos(0, skill.at)
	if tick % NavField.PERIOD == 0:
		flood_nav()
	super._run_ai()
	actors.set_pos(0, origin)
	if boss_fight.abyss != null:
		step_cache.erase(&"abyss_walker")


func _move_and_collide() -> void:
	super._move_and_collide()
	skill.push(self)


func _projectile_hits() -> void:
	skill.intercept(self)
	if mode == Kit.WORKSHOP and projectiles.size() > 0:
		machine.crossfire(self)
	super._projectile_hits()


func clip_path(origin: Vector2, goal: Vector2, r: float) -> Vector2:
	var hit := wall_entry(origin, goal, r)
	var fraction := 1.0 if hit < 0.0 else maxf(0.0, hit - 0.001)
	return origin.lerp(goal, fraction)


func attacking() -> bool:
	return attack_pressed() or (order.held & InputFrame.PRIMARY) != 0


func destination(reach: float, angle := -1) -> Vector2:
	var origin := player_pos()
	var distance := clampf(aim_dist_cm * 0.01, 0.65, reach)
	var direction := Kin.dir(aim_angle if angle < 0 else angle)
	# Retract the preview and the actual placement together at the nearest wall.
	var end := origin + distance * direction
	var hit := wall_entry(origin, end, 0.23)
	if hit >= 0.0:
		distance = minf(distance, origin.distance_to(end) * hit)
	return origin + direction * distance


func attack_pressed() -> bool:
	return (order.pressed & InputFrame.PRIMARY) != 0


func say(message: String, duration := 85) -> void:
	feedback = message
	feedback_until = tick + duration


func flash(at: Vector2, radius: float, style: StringName, end := Vector2.ZERO) -> void:
	flashes.append({"at": tick, "pos": at, "r": radius, "style": style, "end": end})


func rank(part: int) -> int:
	return ranks.get(part, 1)


## One original command cycle. Actor IDs, hit count and animation ticks
## never advance Meteor or roll another Echo Cast.
func begin_attack(base: int) -> int:
	var root := take_root()
	if campaign:
		if powers != null:
			PowerCombat.primary(self, aim_angle, false)
		Starfall.on_root_attack(self, maxi(1, (base * power_scale + 500) / 1000))
		var count := Starbound.echo_repeats(self, root)
		if count > 0:
			repeats[root] = [count, tick + 240]
	return root


## Record actual paths rather than replaying player input. A repeat cannot
## summon another body, place a device, reroll or charge a second command.
func trace(root: int, a: Vector2, b: Vector2, r: float, power: int, lane := 0) -> void:
	if not repeats.has(root):
		return
	var record: Array = repeats[root]
	record[1] = tick + 240
	for k in int(record[0]):
		var due := tick + Starbound.ECHO_DELAY_TICKS + k * ModifierRuntime.REPEAT_GAP_TICKS
		pending.append(
			{
				"due": due,
				"a": a,
				"b": b,
				"r": r,
				"power": power,
				"root": root,
				"key": Vector3i(root, k, lane)
			}
		)


func _advance_repeats() -> void:
	for book: Dictionary in [repeats, touched, arc_used]:
		if book.is_empty():
			continue
		for k in book.keys():
			var entry: Variant = book[k]
			if (entry[1] if entry is Array else entry) < tick:
				book.erase(k)
	if pending.is_empty():
		return
	var keep: Array[Dictionary] = []
	for e in pending:
		if e.due > tick:
			keep.append(e)
			continue
		var a: Vector2 = e.a
		var b: Vector2 = e.b
		var r: float = e.r
		if a == b:
			flash(a, r, &"echo")
		else:
			flash(a, 0.11, &"arc", b)
		for i in enemies_near((a + b) * 0.5, a.distance_to(b) * 0.5 + r + 1.5):
			var p := actors.pos(i)
			var near := a if a == b else Geometry2D.get_closest_point_to_segment(p, a, b)
			var id := Vector4i(e.key.x, e.key.y, e.key.z, actors.ids[i])
			if touched.has(id) or p.distance_to(near) > r + actors.radius[i] or not sees(near, p):
				continue
			if strike(i, e.power, a, e.root, -1, true):
				touched[id] = tick + 120
	pending = keep


func strike(
	i: int, amount: int, origin: Vector2, root: int, part := -1, secondary := false
) -> bool:
	# Form-area damage gets Overclock's multiplier. Heat is awarded once per
	# attack by the caller, independent of how many bodies are in the area.
	if actors.dead[i] or actors.invuln[i] > 0:
		return false
	var hero := actors.ids[0]
	var tags := SimEvent.TAG_AREA | SimEvent.TAG_PROJECTILE
	if campaign:
		var factor: int = payloads.get(part, 1000)
		var scaled := amount * power_scale * factor + residue
		amount = maxi(1, scaled / 1000000)
		residue = scaled % 1000000
	var arc := campaign and not secondary and Starbound.stacks(self, Starbound.ARC_JUMP) > 0
	# A long sweep may outlive the shared sixteen-root cache.
	if arc and arc_used.has(root) and not starbound_jump_roots.has(root):
		starbound_jump_roots.append(root)
		if starbound_jump_roots.size() > Starbound.JUMP_ROOTS_MAX:
			starbound_jump_roots.remove_at(0)
	var dealt := (
		Attacks.weapon_contact(self, i, origin, amount, root, tags, secondary)
		if campaign
		else Damage.hit(self, i, amount, hero, hero, root, tags, origin, actors.pos(i))
	)
	if arc and dealt > 0:
		arc_used[root] = tick + 240
	if campaign and dealt > 0 and not Modifiers.bolt(self).elements.is_empty():
		flash(actors.pos(i), 0.55, &"elements")
	hits += dealt
	return dealt > 0


func burst(
	at: Vector2, r: float, power: int, style: StringName, stagger := false, part := -1, attack := 0
) -> bool:
	var root := attack if attack > 0 else take_root()
	var landed := false
	flash(at, r, style)
	for i in enemies_near(at, r):
		if sees(at, actors.pos(i)) and strike(i, power, at, root, part, attack == 0):
			landed = true
			if stagger and not BossAi.is_boss_kind(actors.kinds[i]):
				actors.frozen_t[i] = maxi(actors.frozen_t[i], 18)
	return landed


func warm(points: int) -> void:
	Heat.add(self, points * HeatTable.MILLI)


## Cover the extra combat state in determinism comparisons. No per-frame
## serialization on the live path. WorldSnapshot already knows the state types.
func state_hash() -> String:
	var h := StateHasher.new()
	h.add_string(super.state_hash())
	for obj: Object in [hunt, machine, skill]:
		h.add_string(str(WorldSnapshot._encode_object(obj, {}, "character", PackedStringArray())))
	h.add_ints(PackedInt32Array([mode, skill_cd, action_cd, _queued, power_scale]))
	h.add_string(str([ranks, payloads, residue, repeats, pending, touched, arc_used, rank_key]))
	return h.finish_hex()
