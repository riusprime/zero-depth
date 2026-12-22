class_name TrialSpellPorts
extends RefCounted
## Mutations for the five additional campaign spells. They reuse the campaign
## zones and status engines. Their extra state and all triggers stay in the court.

const SECOND := SimTick.TICKS_PER_SECOND
const FIRE_LIFE := 2 * SECOND
const WARD_LIFE := 3 * SECOND
const WARD_CAP := 10

var _fire: Array[Burn] = []
var _drawing := false
var _broken_until: Dictionary[int, int] = {}
var _leeched: Dictionary[int, Dictionary] = {}
var _last_flare := -1
var _turn_cd := 0
var _moving := Vector2.ZERO
var _last_move := -1
var _ward := 0
var _ward_until := 0


class Burn:
	var a: Vector2
	var b: Vector2
	var source: int
	var until: int
	var next: int
	var dmg: int


func clear() -> void:
	_fire.clear()
	_drawing = false
	_broken_until.clear()
	_leeched.clear()
	_last_flare = -1
	_turn_cd = 0
	_moving = Vector2.ZERO
	_last_move = -1
	_ward = 0
	_ward_until = 0


func hash_into(h: StateHasher) -> void:
	h.add_int(int(_drawing))
	h.add_int(_fire.size())
	for burn in _fire:
		for p: Vector2 in [burn.a, burn.b]:
			h.add_f32(p.x)
			h.add_f32(p.y)
		h.add_int(burn.source)
		h.add_int(burn.until)
		h.add_int(burn.next)
		h.add_int(burn.dmg)
	h.add_int(_broken_until.size())
	for id in _broken_until:
		h.add_int(id)
		h.add_int(_broken_until[id])
	h.add_int(_leeched.size())
	for root in _leeched:
		h.add_int(root)
		h.add_int(_leeched[root].size())
		for id: int in _leeched[root]:
			h.add_int(id)
			h.add_int(_leeched[root][id])
	h.add_int(_last_flare)
	h.add_int(_turn_cd)
	h.add_f32(_moving.x)
	h.add_f32(_moving.y)
	h.add_int(_last_move)
	h.add_int(_ward)
	h.add_int(_ward_until)


func read(w: World, out: Array) -> void:
	for burn in _fire:
		var life := clampf(float(burn.until - w.tick) / FIRE_LIFE, 0.0, 1.0)
		out.append([&"firewalk", burn.a, burn.b, 0.8, life, burn.source * 8])
	if _ward > 0 and w.tick < _ward_until:
		var life := float(_ward_until - w.tick) / WARD_LIFE
		out.append([&"ward", w.player_pos(), w.player_pos(), 0.85, life, -1])


func advance(w: World) -> void:
	if w.tick >= _ward_until:
		_ward = 0
	if not _broken_until.is_empty():
		for id: int in _broken_until.keys():
			if w.tick >= _broken_until[id] or w.actors.index_of(id) < 0:
				_broken_until.erase(id)
	if not _leeched.is_empty():
		for source: int in _leeched.keys():
			if not w.spell_zone_root.has(source):
				_leeched.erase(source)
	if w.trial_spells._cards.has(&"miasma"):
		_turn(w)
	if w.trial_spells._cards.has(&"firewalk"):
		_trail(w)


func keeps(root: int) -> bool:
	for burn in _fire:
		if burn.source == root:
			return true
	return false


## Hemorrhage needs a wound to cash in and Leech needs one to drain. Seed only
## unmarked targets so an invested bleed build can keep and spend its own stacks.
func prime_leech(w: World, t: SpellTable, lv: int) -> void:
	var r := SpellTable.at_f(t.radius_m, lv, 6.0)
	for i in Spells.enemies_within(w, w.player_pos(), r):
		if w.actors.bleed_stacks[i] == 0:
			Engines.add_bleed(w, i, 1, w.take_root())


func started(w: World, k: int, natural: bool) -> void:
	match w.spell_zone_kind[k]:
		SpellZones.HEMO:
			var i := w.actors.index_of(w.spell_zone_aux[k])
			if Spells.target(w, i) and w.actors.bleed_stacks[i] == 0:
				Engines.add_bleed(w, i, 1, w.spell_zone_root[k])
		SpellZones.VINE:
			# Additional vines already benefit from the echo. Only the original
			# turret gains the secondary shots on its pulses.
			w.spell_zone_aux2[k] = int(natural)


func flare(w: World, root: int) -> void:
	var host := w.trial_spells
	if root != _last_flare and host._cards.has(&"solar_flare"):
		_last_flare = root
		for k in w.spell_zone_kind.size():
			if (
				w.spell_zone_kind[k] != SpellZones.FIRE
				or w.spell_zone_spell[k] != Spells.BURNING_GROUND
			):
				continue
			var at := w.spell_zone_pos[k]
			var t := Spells.table(w, Spells.BURNING_GROUND)
			var r := w.spell_zone_r[k] * 1.55
			host.last_trigger[&"solar_flare"] = w.tick
			Spells.fx(w, Spells.FX_BURST, at, at, r, t.spell)
			SpellZones._area(
				w, t, at, r, w.spell_zone_dmg[k] * 5, w.take_root(), w.spell_zone_root[k]
			)


func mark_critical(w: World, id: int) -> void:
	var host := w.trial_spells
	if host._cards.has(&"rupture"):
		for k in w.spell_zone_kind.size():
			if w.spell_zone_kind[k] != SpellZones.HEMO or w.spell_zone_aux[k] != id:
				continue
			if w.spell_zone_aux2[k] == 0 and w.spell_zone_end[k] - w.tick <= SECOND:
				w.spell_zone_aux2[k] = 1
				host.last_trigger[&"rupture"] = w.tick


func _trail(w: World) -> void:
	var host := w.trial_spells
	if not w.is_dashing():
		_drawing = false
	elif not _drawing:
		for k in w.spell_zone_kind.size():
			if (
				w.spell_zone_kind[k] != SpellZones.FIRE
				or w.spell_zone_spell[k] != Spells.BURNING_GROUND
			):
				continue
			var r := w.spell_zone_r[k]
			if not TrialSpells._on_line(w.spell_zone_pos[k], host._last_pos, w.player_pos(), r):
				continue
			_drawing = true
			host.last_trigger[&"firewalk"] = w.tick
			var line := Burn.new()
			line.a = host._last_pos
			line.b = w.player_pos()
			line.source = w.take_root()
			host.inherit_root(w.spell_zone_root[k], line.source)
			line.until = w.tick + FIRE_LIFE
			line.next = w.tick + 9
			line.dmg = w.spell_zone_dmg[k] * 2
			_fire.append(line)
			break
	for j in range(_fire.size() - 1, -1, -1):
		var burn := _fire[j]
		if w.tick >= burn.until:
			_fire.remove_at(j)
			continue
		if _drawing and j == _fire.size() - 1:
			burn.b = w.player_pos()
		if w.tick >= burn.next:
			burn.next = w.tick + 24
			var t := Spells.table(w, Spells.BURNING_GROUND)
			host._line_hit(w, t, burn.source, burn.dmg, burn.a, burn.b, 0.8)


func _turn(w: World) -> void:
	var move := Vector2(w.move_intent).normalized()
	if move.is_zero_approx():
		return
	var turned := _last_move >= 0 and w.tick - _last_move <= 12 and _moving.dot(move) < 0.4
	_moving = move
	_last_move = w.tick
	if not turned or w.tick < _turn_cd:
		return
	for k in w.spell_zone_kind.size():
		if w.spell_zone_kind[k] != SpellZones.CLOUD:
			continue
		var t := Spells.table(w, Spells.TOXIC_CLOUD)
		var spot := SpellZones.add(
			w,
			SpellZones.PUFF,
			t,
			1,
			w.player_pos(),
			w.spell_zone_r[k],
			t.bonus_ticks * 2,
			w.spell_zone_dmg[k]
		)
		if spot >= 0:
			w.trial_spells.last_trigger[&"miasma"] = w.tick
			w.trial_spells.inherit_root(w.spell_zone_root[k], w.spell_zone_root[spot])
		_turn_cd = w.tick + SECOND
		return


func zone_step(w: World, k: int) -> void:
	var host := w.trial_spells
	var at := w.spell_zone_pos[k]
	match w.spell_zone_kind[k]:
		SpellZones.PUFF:
			if not host._cards.has(&"slipstream"):
				return
			var r := w.spell_zone_r[k]
			var inside := at.distance_squared_to(w.player_pos()) <= r * r
			if w.spell_zone_aux[k] == 0 and not inside:
				w.spell_zone_aux[k] = -1
			elif w.spell_zone_aux[k] == -1 and inside:
				w.spell_zone_aux[k] = w.tick + SECOND
				host.last_trigger[&"slipstream"] = w.tick
			if w.spell_zone_aux[k] > w.tick:
				w.spell_zone_pos[k] = at.move_toward(w.player_pos(), 0.09)
		SpellZones.VINE:
			if (
				host._cards.has(&"bloom_shot")
				and w.is_dashing()
				and at.distance_squared_to(w.player_pos()) <= 2.56
			):
				w.spell_zone_aux[k] = 1 + Kin.angle_of(w.dash_dir)


func stripped(id: int, tick: int) -> bool:
	return _broken_until.has(id) and tick < _broken_until[id]


func absorb(tick: int, amount: int) -> int:
	if _ward <= 0 or tick >= _ward_until:
		return 0
	var taken := mini(amount, _ward)
	_ward -= taken
	return taken


func vine(w: World, k: int, t: SpellTable) -> void:
	var host := w.trial_spells
	var from := w.spell_zone_pos[k]
	var shots := 1 + (mini(2, host.extra_shots.size()) if w.spell_zone_aux2[k] == 1 else 0)
	var targets := Spells.nearest_n(w, from, t.reach_m, w.actors.size())
	var skip := PackedInt32Array()
	var dash := w.spell_zone_aux[k]
	var source := w.spell_zone_root[k]
	var dmg := w.spell_zone_dmg[k]
	if dash > 0:
		w.spell_zone_aux[k] = 0
		var end := from + Kin.dir(dash - 1) * t.reach_m
		host.last_trigger[&"bloom_shot"] = w.tick
		Spells.fx(w, Spells.FX_SPIT, from, end, 0.0, t.spell)
		for j in targets:
			var p := w.actors.pos(j)
			if (
				not TrialSpells._on_line(p, from, end, 0.63 + w.actors.radius[j])
				or not w.sees(from, p)
			):
				continue
			_vine_hit(w, t, source, from, j, dmg * 2)
			skip.append(w.actors.ids[j])
	for n in range(int(dash > 0), shots):
		var best := -1
		for i in targets:
			if (
				not Spells.target(w, i)
				or skip.has(w.actors.ids[i])
				or not w.sees(from, w.actors.pos(i))
			):
				continue
			if best < 0 or w.actors.hp[i] > w.actors.hp[best]:
				best = i
			if not host._cards.has(&"acid_bite") or n > 0:
				break
		if best < 0:
			break
		skip.append(w.actors.ids[best])
		var to := w.actors.pos(best)
		Spells.fx(w, Spells.FX_SPIT, from, to, 0.0, t.spell)
		if n == 0:
			_vine_hit(w, t, source, from, best, dmg)
		else:
			var part := maxi(1, roundi(dmg * host.extra_shots[n - 1] / 100.0))
			Spells.hit(w, best, part, w.take_root(), from, t, &"", source)


func _vine_hit(w: World, t: SpellTable, source: int, from: Vector2, i: int, amount: int) -> void:
	if w.trial_spells._cards.has(&"acid_bite"):
		_broken_until[w.actors.ids[i]] = w.tick + 2 * SECOND
		w.trial_spells.last_trigger[&"acid_bite"] = w.tick
	var root := w.take_root()
	Spells.hit(w, i, amount, root, from, t, &"", source)
	Spells.status(w, i, t, root)


## Track recent contacts per cast. Amount earned always advances the cap, even
## at full health, so excess healing can be converted to a ward exactly once.
func drain(w: World, k: int, t: SpellTable) -> void:
	var a := w.actors
	var host := w.trial_spells
	var root := w.take_root()
	var at := w.spell_zone_pos[k]
	var r := w.spell_zone_r[k]
	var source := w.spell_zone_root[k]
	var lines := 0
	if not _leeched.has(source):
		_leeched[source] = {}
	var recent := _leeched[source]
	for i in range(1, a.size()):
		if not Spells.target(w, i) or a.bleed_stacks[i] <= 0:
			continue
		var point := a.pos(i)
		if at.distance_squared_to(point) <= r * r:
			recent[a.ids[i]] = w.tick + SECOND
		elif host._cards.has(&"blood_trail") and int(recent.get(a.ids[i], -1)) >= w.tick:
			host.last_trigger[&"blood_trail"] = w.tick
		else:
			continue
		if lines < SpellZones.DRAIN_FX:
			Spells.fx(w, Spells.FX_DRAIN, point, at, 0.0, t.spell)
			lines += 1
		w.spell_zone_aux[k] += Spells.hit(w, i, w.spell_zone_dmg[k], root, at, t, &"", source)
	var cap := SpellTable.at_i(t.heal_cap, w.spell_zone_level[k], 10)
	var earned := mini(cap, w.spell_zone_aux[k] / maxi(1, t.heal_per_damage))
	var give := earned - w.spell_zone_aux2[k]
	if give <= 0 or w.player_dead():
		return
	w.spell_zone_aux2[k] = earned
	var applied := clampi(give, 0, a.max_hp[0] - a.hp[0])
	if give > applied and host._cards.has(&"crimson_ward"):
		_ward = mini(WARD_CAP, _ward + give - applied)
		_ward_until = w.tick + WARD_LIFE
		host.last_trigger[&"crimson_ward"] = w.tick
	if applied > 0:
		a.hp[0] += applied
		var e := w.emit_event(SimEvent.Kind.HEAL, a.ids[0], a.ids[0], a.ids[0], at)
		e.root_id = root
		e.amount = give
		e.amount_applied = applied
		e.effect_id = t.id


func hemorrhage(w: World, k: int, t: SpellTable) -> void:
	var host := w.trial_spells
	var a := w.actors
	var id := w.spell_zone_aux[k]
	var i := a.index_of(id)
	if not Spells.target(w, i):
		return
	var root := w.spell_zone_root[k]
	var at := a.pos(i)
	var radius := w.spell_zone_r[k]
	var dmg := w.spell_zone_dmg[k]
	var stacks := a.bleed_stacks[i]
	var periods := (a.bleed_t[i] + Engines.bleed_period(w) - 1) / maxi(1, Engines.bleed_period(w))
	Spells.fx(w, Spells.FX_HEMO, at, at, radius, t.spell)
	Spells.hit(w, i, dmg, root, at, t)
	if w.spell_zone_aux2[k] < 0:
		return
	if Spells.target(w, i) and stacks > 0:
		a.bleed_stacks[i] = 0
		a.bleed_t[i] = 0
		a.bleed_cd[i] = 0
		var cash := w.item_mods.bleed_damage * stacks * periods
		if cash > 0:
			Damage.tick_dot(w, i, cash, a.ids[0], a.ids[0], Spells.EFFECT_HEMORRHAGE, &"bleed")
	if host._cards.has(&"contagion") and stacks > 0:
		for j in Spells.enemies_within(w, at, radius):
			if j != i:
				Engines.add_bleed(w, j, maxi(1, (stacks + 1) / 2), root)
				host.last_trigger[&"contagion"] = w.tick
	if w.spell_zone_aux2[k] == 1 and Spells.target(w, i):
		var repeat := SpellZones.add(
			w, SpellZones.HEMO, t, 1, at, radius, 15, dmg, SpellZones.NEVER
		)
		if repeat >= 0:
			w.spell_zone_aux[repeat] = id
			w.spell_zone_aux2[repeat] = -1
			host.inherit_root(root, w.spell_zone_root[repeat])
