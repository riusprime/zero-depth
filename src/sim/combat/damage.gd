class_name Damage
extends RefCounted
## The damage pipeline (SIM_CONTRACTS §8, without items until v0.2.0): HIT, then target multipliers (per-mille,
## never a flat cut), then HP, then DAMAGE, then at most one KILL. Every event carries its provenance.


## Per-mille multiplier for a hit arriving from `from` (a boss's armour by direction). Returns
## [mult, tags]. The Warden never blocks (owner, 2026-10-07): a hit from its front arc is ARMOURED (front mult), one
## from its rear arc lands on its WEAK_SPOT (rear mult), and the sides (or a hit from its own position) take 1000.
## The Shield Bearer BLOCKS everything from its front arc (multiplier 0); sides and back take 1000.
static func target_mult(w: World, target: int, from: Vector2) -> Array[int]:
	var a := w.actors
	if target != 0 and BossAi.is_boss_kind(a.kinds[target]) and from != a.pos(target):
		# Bosses: armour by direction, as the Warden's.
		var bt := BossAi.table_of(w, target)
		var off := Kin.angle_diff(Kin.angle_of(from - a.pos(target)), a.facing[target])
		var lifted := bt.weak_drops_armour and w.bosses.exposed_t[BossAi.entry_of(w, target)] > 0
		lifted = lifted or BossDuel.shield_down(w, target)  # The Warlord's shield is down in its cage
		if bt.front_half_arc > 0 and off <= bt.front_half_arc and not lifted:  # Shield up
			# A 0 multiplier is a shield that blocks the hit outright (the Warlord's).
			var tag := (
				SimEvent.TAG_BLOCKED if bt.front_mult_permille == 0 else SimEvent.TAG_ARMOURED
			)
			return [bt.front_mult_permille, tag]
		if bt.rear_half_arc > 0 and off >= 2048 - bt.rear_half_arc:
			return [bt.rear_mult_permille, SimEvent.TAG_WEAK_SPOT]
	elif EliteAi.is_elite_kind(a.kinds[target]):
		if ElitePatterns.owns(a.kinds[target]):
			return ElitePatterns.armour(w, target, from)
		# ELITES.md E1, E3: the Breaker stuck and the Conduit overloaded take +50 % (the punish window).
		if EliteAi.vulnerable(w, target):
			return [EliteAi.vulnerable_permille(w, target), SimEvent.TAG_WEAK_SPOT]
	elif EnemyAi.armoured(a.kinds[target]) and from != a.pos(target):
		var def := w.enemy_table(a.kinds[target])
		if def != null:
			var off := Kin.angle_diff(Kin.angle_of(from - a.pos(target)), a.facing[target])
			if def.front_half_arc > 0 and off <= def.front_half_arc:
				# The Shield Bearer's shield (a 0 multiplier) blocks the hit outright.
				var tag := (
					SimEvent.TAG_BLOCKED if def.front_mult_permille == 0 else SimEvent.TAG_ARMOURED
				)
				return [def.front_mult_permille, tag]
			if def.rear_half_arc > 0 and off >= 2048 - def.rear_half_arc:
				return [def.rear_mult_permille, SimEvent.TAG_WEAK_SPOT]
	elif (
		w.loop_shield_half_arc > 0
		and EnemyAi.is_enemy_kind(a.kinds[target])
		and from != a.pos(target)
		and (
			Kin.angle_diff(Kin.angle_of(from - a.pos(target)), a.facing[target])
			<= w.loop_shield_half_arc
		)
	):
		return [w.loop_shield_permille, SimEvent.TAG_ARMOURED]  # SHIELDED's guarded front
	return [1000, 0]


## One simultaneous blast, including one Void aura pulse, meets the same guard
## even when its first target shatters the standard. Snapshot only on a break.
## Other effects, centers and later pulses do not inherit that protection.
static func _remember_guard(w: World, h: SimEvent, from: Vector2) -> void:
	var impacts: Dictionary = w.step_cache.get(&"shattered_guard", {})
	if impacts.get(&"tick", -1) != w.tick:
		impacts = {&"tick": w.tick}
		w.step_cache[&"shattered_guard"] = impacts
	var key := [h.root_id, h.source_id, h.effect_id, from]
	if impacts.has(key):
		return
	var covered := PackedInt32Array()
	for i in range(1, w.actors.size()):
		if ElitePatterns.guarded(w, i):
			covered.append(w.actors.ids[i])
	impacts[key] = covered


static func _same_impact(w: World, h: SimEvent, from: Vector2) -> bool:
	if not h.tags & SimEvent.TAG_AREA or not w.step_cache.has(&"shattered_guard"):
		return false
	var impacts: Dictionary = w.step_cache[&"shattered_guard"]
	if impacts[&"tick"] != w.tick:
		return false
	var key := [h.root_id, h.source_id, h.effect_id, from]
	return impacts.has(key) and impacts[key].has(h.target_id)


## Applies one hit to the actor at index `target`. `from` is where the attack came from (the attacker, or the
## projectile's previous position), `at` where it landed. `effect_id` names the item effect that made the hit
## or &"". `proc_pct`: the proc coefficient the HIT carries (a hook's attack: 50, then 25;
## Attacks). Returns the HP removed.
static func hit(
	w: World,
	target: int,
	amount: int,
	source_id: int,
	owner_id: int,
	root_id: int,
	tags: int,
	from: Vector2,
	at: Vector2,
	effect_id: StringName = &"",
	proc_pct: int = 100,
	sink_id: int = -1
) -> int:
	var a := w.actors
	var mu := Matchups.take(w)  # This hit's matchup (armed by its caller), never a nested one's
	if a.dead[target] == 1:
		return 0
	if w.forgotten != null and ForgottenEncounter.blocked(w, target, owner_id):
		w.last_hit_crit = false
		return 0
	if w.boss_fight.abyss != null and AbyssGuard.blocked(w, target, at):
		w.last_hit_crit = false
		return 0
	var target_id := a.ids[target]
	var from_player := owner_id == a.ids[0]
	var outgoing := from_player and target != 0
	var wand := w.wand_hit if outgoing and effect_id == &"" else {}
	var unit := 1
	if not wand.is_empty():
		unit = WandAllowance.HP
		amount = int(wand.get("contact_units", amount * unit))
		wand.erase("contact_units")
	# An Overkill splash is already scaled; so is a Shatter shard (half of a scaled hit)
	var splash := (
		effect_id == Stats.EFFECT_OVERKILL
		or effect_id == SimEvent.EFFECT_FROST_SHARD
		or effect_id == SimEvent.EFFECT_PAIR_BURST
		or effect_id == SimEvent.EFFECT_STAR
		or effect_id == Starbound.EFFECT_ARC_JUMP
		or effect_id == Starbound.EFFECT_DETONATION
		or effect_id == Relics.EFFECT_RING
		or (w.powers != null and PowerCombat.pre_scaled(effect_id))
	)  # A pair burst is already scaled; v0.10.5 W3-P10b/e: so are a Starbound jump and burst, a star
	# (so is the City's Heart's shock ring: it deals its own number)
	var was_frozen := a.frozen_t[target] > 0 and from_player  # Shatter breaks what was frozen
	var was_hot := a.burn_stacks[target] > 0  # Thermal Shock reads it before this hit's own statuses
	var raw := amount
	if w.stress != null and outgoing:  # A struck weak side, before crit
		amount = StressMarks.on_hit(w, target, amount, tags, from, at, effect_id, unit)
	# The hit before any of this target's multipliers (after the damage stat and the crit, without its
	# weak side): an Arc Jump and a Starfall star are sized from it, so the next target applies only its own.
	var carried := amount
	if outgoing and not splash:  # Damage stats, crit (Stats)
		var stressed := amount
		var out := Stats.outgoing(w, amount, tags, wand)
		amount = out[0]
		tags |= out[1]
		carried = amount
		if stressed != raw:
			# Divide by the mark multiplier before multiplying large fixed values.
			if unit > 1:
				carried = amount * 1000 / maxi(1, stressed * 1000 / maxi(1, raw))
			else:
				carried = amount * raw / maxi(1, stressed)
		amount = RuleCards.outgoing(w, target, amount, tags, root_id, effect_id)  # v0.10.5 O9
	# Items: Executioner is an attacker multiplier, applied before the target's (SIM_CONTRACTS §8 step 2).
	if w.item_mods.execute_bonus_permille > 0:
		var exec := ItemProcs.execute_mult(w, target, owner_id)
		if exec != 1000:
			amount = amount * exec / 1000
			tags |= SimEvent.TAG_EXECUTE
	if w.item_mods.chill_bonus_permille > 0:
		amount = amount * Engines.attacker_mult(w, target, owner_id) / 1000  # Engines: Cold Snap.
	if outgoing:  # Resonance
		amount = amount * ModifierRuntime.resonance_mult(w, target, owner_id) / 1000
	if effect_id == &"" and w.heat != null:  # Overclock applies to the weapon and its own area hits.
		var heat := Heat.attacker_mult(w, target, owner_id, tags, effect_id)
		if heat != 1000:
			if w.challenge_id != &"overdrive":
				amount = amount * heat / 1000
			tags |= SimEvent.TAG_OVERCLOCK
	if not splash and (was_hot or was_frozen):  # Heat sync, Frostbite
		var el := ElementLevelsFsf.attacker_mult(w, target, owner_id)
		if el != 1000:
			amount = amount * el / 1000
	if w.pair_mask != 0:  # Sepsis, +20 % on an enemy deep in poison and bleed
		amount = amount * ElementPairs.attacker_mult(w, target, owner_id) / 1000
	var element := ElementStack.NONE
	if w.pair_table != null and outgoing:  # v0.10.5 W3-P1, P2
		element = ElementStack.of_id(effect_id)
		if element != ElementStack.NONE:
			amount = ElementStack.scale(amount, ElementStack.mult(w, target, element))
	var h := w.emit_event(SimEvent.Kind.HIT, source_id, owner_id, target_id, at)
	h.root_id = root_id
	h.amount = amount if unit == 1 else (amount + unit / 2) / unit
	h.tags = tags
	h.proc_pct = proc_pct
	h.effect_id = effect_id
	h.depth = w.engine_chain.size()  # Engines: the payoff chain this hit runs in.
	if h.depth > 0:
		h.ancestry = w.engine_chain.duplicate()
	if (amount <= 0 and wand.is_empty()) or a.invuln[target] > 0:
		return 0
	if target == 0 and w.dash_iframes_active():
		if owner_id > 0 and not from_player:
			if w.powers != null and (tags & SimEvent.TAG_MELEE) != 0:
				PowerGuard.evaded(w, owner_id)
			CombatPressure.on_evade(w)
		return 0
	var boss := target != 0 and BossAi.is_boss_kind(a.kinds[target])
	# The two wards can also cover other actors on their floor.
	var protected := boss or w.boss_fight.fl_ward == 1 or w.boss_fight.wd_full == 1
	if owner_id != 0 and target != 0 and protected and _blocked(w, target):
		h.tags |= SimEvent.TAG_BLOCKED
		return 0
	if (
		target != 0
		and w.boss_fight.wd_mirror_on == 1
		and BossWard.turns(w, target, from, tags, owner_id)
	):
		h.tags |= SimEvent.TAG_BLOCKED  # The violet Warden's Mirror Ward turns it
		return 0
	if (
		target != 0
		and a.kinds[target] == ActorStore.Kind.GLACIER_TURTLE
		and CanyonShore.shell_takes(w, target, from, h.amount)
	):  # The turtle's shell
		h.tags |= SimEvent.TAG_BLOCKED
		return 0
	if target == 0 and not from_player and Curses.dodges(w, owner_id, at):  # Rooted
		return 0
	if target == 0 and not from_player and ModifierRuntime.absorb(w):  # Aether Shell
		return 0
	if element == ElementStack.STORM:
		ElementStack.on_hit(w, target, element)
	var m := target_mult(w, target, from)
	# Acid Bite strips directional armour. An outright block still holds.
	if (
		w.trial_spells != null
		and from_player
		and m[1] & SimEvent.TAG_ARMOURED
		and w.trial_spells.ports.stripped(target_id, w.tick)
	):
		m = [1000, 0]
	if from_player and boss:
		var c := BossChallenge.hit_mult(w, target)  # BX: ranged armour, the weak point.
		m = [m[0] * c[0] / 1000, m[1] | c[1]]
		c = BossShade.hit_mult(w, target)  # The Lantern Shade's 40 % in the dark, 150 % in a lit pool
		m = [m[0] * c[0] / 1000, m[1] | c[1]]
		var tw := BossTwin.taken_permille(w, target)  # The violet Warden stunned by her broken ward
		if tw != 1000:
			m = [
				m[0] * tw / 1000,
				m[1] | (SimEvent.TAG_WEAK_SPOT if tw > 1000 else SimEvent.TAG_ARMOURED)
			]
		var fp := BossForge.taken_permille(w, target)  # The Foundry's plate, its blown-off hull
		if fp != 1000:
			m = [
				m[0] * fp / 1000,
				m[1] | (SimEvent.TAG_WEAK_SPOT if fp > 1000 else SimEvent.TAG_ARMOURED)
			]
		var lp := BossLens.taken_permille(w, target)  # The Hive Lens fed by its drones
		if lp != 1000:
			m = [m[0] * lp / 1000, m[1] | SimEvent.TAG_ARMOURED]
	h.tags |= m[1]
	var scaled := amount * m[0] / 1000
	if mu[1] != 0 and outgoing:
		h.tags |= mu[1]  # Weak to its form or element, or resists it (Matchups)
		scaled = Matchups.scale(scaled, mu[0])
	if outgoing and (boss or EliteAi.is_elite_kind(a.kinds[target])):
		scaled = Constellations.scale(scaled, Constellations.hunt_permille(w, target))
	var banner := false
	if target != 0 and scaled > 0 and w.elites != null:
		banner = ElitePatterns.planted(a, target)
		if not banner:
			if ElitePatterns.guarded(w, target) or _same_impact(w, h, from):
				scaled = maxi(1, scaled * 600 / 1000)
				h.tags |= SimEvent.TAG_GUARDED
	if not wand.is_empty():
		if m[0] <= 0 or h.tags & SimEvent.TAG_BLOCKED:
			return 0
		scaled = WandAllowance.settle(w, wand, target_id, scaled, "hp:")
		carried = WandAllowance.settle(w, wand, target_id, carried, "carried:")
		# Zero-point pellets still have fractional stack credit, but no
		# damage or kill triggers. A blocked pellet receives neither.
		if scaled <= 0:
			w.wand_credit = WandAllowance.credit(w, wand, target_id)
			Engines.on_hit(w, target, root_id, h.tags, effect_id)
			return 0
	if banner and scaled > 0:
		if h.tags & SimEvent.TAG_AREA and scaled >= a.lock_len[target]:
			_remember_guard(w, h, from)
		scaled -= ElitePatterns.absorb(a, target, scaled)
		h.tags |= SimEvent.TAG_GUARDED
	if target == 0 and scaled > 0:
		# Armour; times the held weapon's damage taken (the Blade's -25 %), one rounding.
		var taken := Stats.armour_permille(w) * PlayerBuild.taken_permille(w) / 1000
		var shield := RuleCards.taken_permille(w)  # Heat Shield, while Hot
		if shield != 1000:
			taken = taken * shield / 1000
		if taken != 1000:
			scaled = maxi(1, (scaled * taken + 500) / 1000)
		if w.affinity != null and not from_player and Affinities.ward_blocks(w):
			h.tags |= SimEvent.TAG_BLOCKED  # A5 Guardian's ward takes the hit
			return 0
		var took := Aegis.absorb(w, scaled) if not from_player else 0
		if w.trial_spells != null and not from_player:
			took += w.trial_spells.ports.absorb(w.tick, scaled - took)
		if took > 0:  # The bubble takes what it can
			h.tags |= SimEvent.TAG_GUARDED
			scaled -= took
			ItemProcs.on_shield_absorb(w)  # Items: Phase Strike.
	var got := 0
	if scaled > 0:
		if outgoing and not w.boss_fight.fl_tk_code.is_empty():
			FallenTheft.on_hit(w, target, from)
		got = _apply(
			w,
			target,
			scaled,
			source_id,
			owner_id,
			root_id,
			h.tags,
			at,
			h.seq,
			1,
			effect_id,
			sink_id
		)
		if h.tags & SimEvent.TAG_CRIT and outgoing and not splash:
			for n in WandAllowance.critical_count(w, wand, "crit:"):
				Starfall.on_crit(w, target, carried, root_id)
				if not wand.is_empty() and not w.starbound.is_empty():
					Starbound.on_player_hit(w, target, carried, h.tags, effect_id, 0, root_id)
	if got > 0 and target == 0 and w.powers != null and (h.tags & SimEvent.TAG_MELEE) != 0:
		PowerGuard.struck(w, owner_id)
	if got > 0 and outgoing:
		if not wand.is_empty():
			w.wand_credit = WandAllowance.credit(w, wand, target_id)
		if (
			not wand.is_empty()
			and proc_pct >= 100
			and (w.powers != null or not w.starbound.is_empty())
		):
			WandAllowance.collect(
				w, target_id, carried, got, h.tags & ~SimEvent.TAG_CRIT, root_id, at
			)
		elif w.powers != null and effect_id == &"" and proc_pct >= 100:
			PowerCombat.on_hit(w, target, carried, got, h.tags, effect_id, proc_pct, at)
		if w.pair_mask != 0 and was_hot and was_frozen and a.dead[target] == 0:
			ElementPairs.thermal_shock(w, target, scaled, h.tags, effect_id)  # X1
		Engines.on_hit(w, target, root_id, h.tags, effect_id)  # Engines: stacks.
		if w.heat != null and (effect_id == &"" or effect_id == Heat.EFFECT_VENT):
			Heat.on_hit(w, target, root_id, h.tags, effect_id)
		if was_frozen:
			ElementLevelsFsf.shatter(w, target, scaled, h.tags, effect_id)  # Frost Lv 3
			if not w.spell_slots.is_empty():
				Spells.on_frozen_hit(w, target, root_id, effect_id)  # Frost Nova Lv 5 shatters it
		if a.dead[target] == 1 and not splash:
			Stats.overkill(w, target, scaled - got, root_id)  # The Overkill card
		if wand.is_empty() and not w.starbound.is_empty():  # Rising Edge counts a crit, Arc Jump jumps
			Starbound.on_player_hit(w, target, carried, h.tags, effect_id, proc_pct, root_id)
	w.last_hit_crit = (h.tags & SimEvent.TAG_CRIT) != 0  # ON_CRIT reads it (after any nested hit)
	return got


## A damage-over-time tick (SIM_CONTRACTS §8): DAMAGE with TAG_DOT and proc_pct 0, never a HIT, so it can't
## trigger on-hit effects. A status tick opens its own root. Ignores guard and armour; skips invulnerable or dead
## targets. Returns the HP removed. `element` names the status's element (burn: ember, poison: venom,
## bleed: bleed; &"" none), which the target may be weak to or resist (Matchups).
static func tick_dot(
	w: World,
	target: int,
	amount: int,
	source_id: int,
	owner_id: int,
	effect_id: StringName,
	element: StringName = &""
) -> int:
	var a := w.actors
	if w.forgotten != null and ForgottenEncounter.blocked(w, target, owner_id):
		return 0
	if a.dead[target] == 1 or a.invuln[target] > 0 or amount <= 0:
		return 0
	if w.boss_fight.abyss != null and AbyssGuard.blocked(w, target, a.pos(target)):
		return 0
	if owner_id != 0 and target != 0 and _blocked(w, target):  # The shield holds
		return 0
	var tags := SimEvent.TAG_DOT
	if owner_id == a.ids[0] and target != 0:
		amount = Stats.dot(w, amount)  # The damage stat (a DoT tick never crits)
		if w.pair_mask != 0:  # Sepsis takes the ticks too
			amount = amount * ElementPairs.attacker_mult(w, target, owner_id) / 1000
		if w.pair_table != null:  # v0.10.5 W3-P1, P2: an element's tick (or Exsanguinate's burst)
			var el := ElementStack.of_id(element if element != &"" else effect_id)
			if el != ElementStack.NONE:
				amount = ElementStack.scale(amount, ElementStack.mult(w, target, el))
		var mu := Matchups.dot_mult(w, target, element)
		if mu[1] != 0:
			amount = Matchups.scale(amount, mu[0])
			tags |= mu[1]
		amount = Constellations.scale(amount, Constellations.hunt_permille(w, target))  # C8
		if BossQuake.stunned(w, target):  # Q9 a: the stunned Gatekeeper takes +50 % ticks too
			amount = amount * BossQuake.taken_permille(w, target) / 1000
		if RegionalBoss.stunned(w, target):
			amount = amount * RegionalBoss.STUN_MULT / 1000
			tags |= SimEvent.TAG_EXPOSED
		amount = amount * BossSiege.taken_permille(w, target) / 1000  # The Siege Engine's armour stripped
		var sh := BossShade.hit_mult(w, target)  # The Lantern Shade's light scales its ticks too
		if sh[1] != 0:
			amount = maxi(1, amount * sh[0] / 1000)
			tags |= sh[1]
		amount = amount * BossTwin.taken_permille(w, target) / 1000  # The stunned violet Warden
		amount = amount * BossForge.taken_permille(w, target) / 1000  # The Foundry's plate
		amount = amount * BossWarlord.taken_permille(w, target) / 1000  # The Warlord's banner
		amount = amount * BossLens.taken_permille(w, target) / 1000  # The Hive Lens fed by its drones
	var root := w.take_root()
	return _apply(
		w, target, amount, source_id, owner_id, root, tags, a.pos(target), -1, 0, effect_id
	)


## A set share of a target's HP that a deed of `owner_id`'s costs it (the Siege Engine's ammo cart the hero broke):
## exactly `amount`, through no multiplier of either side's, and DAMAGE alone, never a HIT, so nothing procs from it.
## The rest is any hit's: a boss's HP stops at its next phase gate, the bar and the numbers read the DAMAGE, and the
## last HP is a KILL. Skips invulnerable or dead targets. Returns the HP removed.
static func share(
	w: World, target: int, amount: int, owner_id: int, at: Vector2, effect_id: StringName
) -> int:
	var a := w.actors
	if w.forgotten != null and ForgottenEncounter.blocked(w, target, owner_id):
		return 0
	if a.dead[target] == 1 or a.invuln[target] > 0 or amount <= 0:
		return 0
	if w.boss_fight.abyss != null and AbyssGuard.blocked(w, target, at):
		return 0
	var root := w.take_root()
	return _apply(
		w, target, amount, owner_id, owner_id, root, SimEvent.TAG_AREA, at, -1, 0, effect_id
	)


## The traversal deadline is a fixed part of max HP, even through a dash.
## It observes the normal lethal-save relic, practice floor, accounting and recap.
static func abyss_timeout(w: World, boss: int, amount: int) -> void:
	if w.player_dead() or amount <= 0:
		return
	_apply(
		w,
		0,
		amount,
		boss,
		boss,
		w.take_root(),
		SimEvent.TAG_AREA,
		w.player_pos(),
		-1,
		0,
		&"abyss_timeout"
	)
	if w.player_dead():
		w.killer_attack = AbyssState.Move.CONSUMPTION


## Removes HP, emits DAMAGE (child of parent_seq at `depth`) and at most one KILL.
static func _apply(
	w: World,
	target: int,
	scaled: int,
	source_id: int,
	owner_id: int,
	root_id: int,
	tags: int,
	at: Vector2,
	parent_seq: int,
	depth: int,
	effect_id: StringName,
	sink_id: int = -1
) -> int:
	var a := w.actors
	var target_id := a.ids[target]
	if w.challenge_id == &"double_edge" and target == 0:
		scaled *= 2  # Double the actual post-armour hit before lethal saves.
	if w.challenge_id != &"" and target != 0 and owner_id == a.ids[0]:
		scaled = ChallengeCombat.damage(w, target, scaled, root_id, tags)
		if scaled <= 0:
			return 0
	# A boss's HP stops at its next phase gate (BossGates).
	var heart := a.kinds[target] == ActorStore.Kind.HEART_OF_THE_ABYSS
	if heart:
		if AbyssGuard.blocked(w, target, at):
			return 0
		scaled = AbyssGuard.scale(w, target, scaled)
	var applied := mini(BossGates.clamp_damage(w, target, scaled, owner_id), a.hp[target])
	if target == 0 and w.player_hp_floor > 0:  # The Training Room's hero can't die
		applied = mini(applied, maxi(0, a.hp[0] - w.player_hp_floor))
	var restore := 0
	var saved := false  # The City's Heart catches the first killing blow of the run
	if target == 0 and applied >= a.hp[0] and not w.relics.is_empty():
		var left := Relics.save(w)
		if left >= 0:
			applied = maxi(0, a.hp[0] - left)
			saved = true
	if (
		target == 0
		and not saved
		and applied >= a.hp[0]
		and w.soul != null
		and w.soul.can_sacrifice(w)
	):
		var left := w.soul.sacrifice(w)
		applied = maxi(0, a.hp[0] - left)
		restore = maxi(0, left - a.hp[0])

	if (
		w.affinity != null
		and target != 0
		and owner_id == a.ids[0]
		and applied > 0
		and depth == 1
		and not (tags & (SimEvent.TAG_DOT | SimEvent.TAG_CHAIN))
	):
		Affinities.opening_hit(w, target, root_id)
	a.hp[target] -= applied
	if restore > 0:
		a.hp[target] += restore
	if heart:
		AbyssGuard.landed(w, target)
	# A single accounting point covers direct hits, damage over time and shared boss pools.
	if applied > 0:
		if target == 0:
			w.damage_taken += applied
			if w.powers != null and w.power_counts.size() > RunPowers.Kind.FLYWHEEL:
				PrizeCombat.hurt(w, applied)
		elif owner_id == a.ids[0]:
			w.damage_dealt += applied
	if not w.bosses.twin_lead.is_empty():
		BossTwin.share_hp(w, target)  # The Twin Wardens' one HP: the twin holds what this body holds
	PlayerRegen.note_combat(w, target, owner_id)  # Builds: combat stops the out-of-combat regen.
	if w.final_fight != null and target != 0 and owner_id == a.ids[0]:
		FinalBoss.note_damage(w, scaled)  # The final fight's damage meter
	var d := w.emit_event(SimEvent.Kind.DAMAGE, source_id, owner_id, target_id, at)
	d.root_id = root_id
	d.parent_seq = parent_seq
	d.depth = depth
	d.amount = scaled
	d.amount_applied = applied
	d.tags = tags
	d.effect_id = effect_id
	d.proc_pct = 0 if tags & SimEvent.TAG_DOT else 100
	if target == 0:
		a.invuln[0] = w.player.hurt_iframe_ticks
		if w.soul != null and w.soul.sacrifice_tick == w.tick:
			a.invuln[0] = maxi(a.invuln[0], BoundSoul.GRACE)
			var shell := w.emit_event(
				SimEvent.Kind.STATUS_APPLY, target_id, target_id, target_id, at
			)
			shell.effect_id = &"soul_fallen"
			if restore > 0:
				var heal := w.emit_event(SimEvent.Kind.HEAL, target_id, target_id, target_id, at)
				heal.effect_id = &"fallen"
				heal.amount = restore
				heal.amount_applied = restore
		w.add_freeze(w.player.hurt_freeze_ticks)
	if a.hp[target] <= 0:
		a.dead[target] = 0 if heart else 1  # The Heart holds its last frame through the victory.
		if ForgottenState.owns(a.kinds[target]):
			return applied  # No kill chains or rewards from the double or its echoes.
		if w.challenge_id == &"kings_guard" and target != 0:
			ChallengeCombat.on_death(w, target)
		if target == 0:
			var k := a.index_of(owner_id)
			w.killer_kind = a.kinds[k] if k >= 0 else -1
			w.killer_tags = tags
		var k := w.emit_event(SimEvent.Kind.KILL, source_id, owner_id, target_id, at)
		k.root_id = root_id
		k.parent_seq = d.seq
		k.depth = depth + 1
		k.effect_id = effect_id
		k.sink_id = sink_id
		if target != 0 and owner_id == a.ids[0]:
			ItemProcs.on_kill(w, k)  # Items: Vampiric Core.
			Engines.on_kill(w, k, target, tags)  # Engines: Wildfire, Blood Harvest.
			Venom.on_kill(w, target, root_id)  # Venom Core's spread
			if not w.spell_zone_kind.is_empty():
				SpellZones.on_kill(w, target)  # A Lv 5 Venom Orb pool leaves a small one
			RuleCards.on_kill(w, target, tags, root_id)  # Adrenaline, Reflex, Scavenger
			if w.pair_mask != 0 and a.frozen_t[target] > 0:
				ElementPairs.on_frozen_end(w, target)  # Brittle
			if not w.starbound.is_empty():
				Starbound.on_kill(w, target, root_id)  # Fervour, Detonation
		BossTwin.fall_together(w, target, k)  # Its twin falls with it (its own KILL)
	if target != 0 and not (tags & SimEvent.TAG_DOT):
		# Direct damage is an input to the native Glassblower windup (INTERRUPTIBLE).
		if (
			a.kinds[target] == ActorStore.Kind.GLASSBLOWER
			and a.state[target] == EnemyAi.State.WINDUP
			and applied > 0
		):
			a.pick[target] = 1
		if not w.bosses.twin_lead.is_empty():
			BossTwin.on_hit(w, target, applied, owner_id)  # A hit on one Warden angers the other
	if target == 0:
		ItemProcs.on_player_hurt(w)  # Items: Thorn Mantle.
		BossForge.on_hero_hurt(w, owner_id, tags, applied)  # The Foundry's shots fill the scald gauge
		if applied > 0 and not (tags & SimEvent.TAG_DOT) and owner_id != a.ids[0]:
			Curses.on_player_hit(w)  # Brittle
		if saved:
			Relics.pulse(w)  # Its shock ring, once the saved blow has landed
	return applied


## A boss's signature shield holds. (the dark round a Lantern Shade no longer blocks; it
## scales the hit instead, BossShade.hit_mult.) A Twin Warden standing back blocks (BossTwin.resting: "not now", the
## other leads), and so does the violet one under her whole ward (BossWard.full), and The Fallen under the ward it
## remembers (FallenWard.blocks).
static func _blocked(w: World, target: int) -> bool:
	if BossDodge.shielded(w, target) or BossTwin.resting(w, target):
		return true
	if w.boss_fight.fl_ward == 1 and FallenWard.blocks(w, target):
		return true
	return w.boss_fight.wd_full == 1 and BossWard.full(w, target)
