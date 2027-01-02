class_name PlayerKit
extends RefCounted
## The player's attacks and utility (PLAN v0.1.0 Steps 2, 3, 7b). Melee and shooting have separate buttons
## (owner, 2026-10-07): PRIMARY = a swing, the next step of the combo (four distinct slashes, each its
## own SwingStep), along the character's facing; SHOOT held = a bolt every shot_period_ticks along the aim.
## A run's build enables one of the two (PlayerBuild, L15).
## Blink teleports the way you're moving, through a wall when the far side is within range. Runs in tick phase 4;
## numbers from PlayerTable.
## This is the weapons' driver (the combo's timing, the shot period); the swing and the shot themselves
## launch from the build's compiled specs (Modifiers, Attacks.launch).

const PRIMARY_SLOT := 0
const UTILITY_SLOT := 1
const BLINK_STEP_M := 0.1


## The bubble and Blink each spend a buffered press when they are ready (the bubble: Aegis).
## The utility is the forced loadout's or an owned Blink / Aegis ability (Abilities.utility); the
## ability's blink has its own range, cooldown, charges and a landing shock (Abilities).
static func advance_utility(w: World) -> void:
	Abilities.recharge_blink(w)
	var util := Abilities.utility(w)
	if util == PlayerTable.Utility.BUBBLE:
		Aegis.advance_press(w)
		return
	if util != PlayerTable.Utility.BLINK:
		w.input_buffer[UTILITY_SLOT] = 0
		return
	if (
		w.input_buffer[UTILITY_SLOT] == 0
		or not Abilities.blink_ready(w)
		or w.is_dashing()
		or PlayerSkill.busy(w)
		or Curses.stunned(w)
	):  # Brittle
		return
	w.input_buffer[UTILITY_SLOT] = 0
	w.blink_from = w.player_pos()
	var reach := w.blink_from + move_or_aim(w) * Abilities.blink_range_m(w)
	Breakables.on_dash(w, w.blink_from, reach)
	w.actors.set_pos(0, blink_target(w))
	w.blink_tick = w.tick
	w.actors.invuln[0] = maxi(w.actors.invuln[0], Abilities.blink_iframes(w))
	Abilities.on_blink(w)  # The cooldown or a charge, and the landing shock.
	ItemProcs.on_blink(w)  # Items: Phase Strike.
	Curses.on_ability_use(w)  # Blood Price


## The way a blink (or a dash) goes: the move direction, or the aim when standing still.
static func move_or_aim(w: World) -> Vector2:
	var mv := Vector2(w.move_intent.x, w.move_intent.y)
	return Kin.dir(Kin.angle_of(mv)) if mv != Vector2.ZERO else Kin.dir(w.aim_angle)


## Where a blink lands (owner, 2026-10-07: "a teleport, allowing you to go through walls"; "By thickness
## vs range"). It goes up to blink_range_m along move_or_aim, and it passes through a wall only when a free spot
## beyond the wall lies within that range; otherwise it ends at the last free spot before the wall. A spot is free
## when the player's circle touches no wall (the sealed gate's footprint included) and it lies in the NavField
## region the player walks in, so a blink never ends inside a wall, in the void outside the floor, or in a pocket
## you can't walk to; it may end in another room, but never across the boss room's boundary except through its
## open door (v0.3.0 B, World.blink_may_land). So thin cover is crossed at almost any distance and a thick wall
## only from close up. Samples every BLINK_STEP_M from the far end back: the farthest free one wins (none: stay).
static func blink_target(w: World) -> Vector2:
	var t := w.player
	var from := w.player_pos()
	var dir := move_or_aim(w)
	var home := w.nav.region_near(from)
	var steps := int(round(Abilities.blink_range_m(w) / BLINK_STEP_M))
	for k in range(steps, 0, -1):
		var at := from + dir * (BLINK_STEP_M * k)
		if (
			EnemyAi.clear_of_walls(w, at, t.radius_m)
			and w.nav.region_near(at) == home
			and w.blink_may_land(from, at)
		):
			return at
	return from


static func advance(w: World) -> void:
	Heat.advance(w)  # Overclock heat: the decay and the overheat stall run first.
	var t := w.player
	var can_attack := armed(w)
	ItemEffects.advance_echo(w)
	# Swing in progress: hit on its step's active tick, then end and open the combo window (none after the last
	# step: the combo starts over).
	if w.swing_t > 0:
		var cur := current_step(w)
		if w.swing_t == cur.active_tick:
			_resolve_swing(w)
		w.swing_t += 1
		if w.swing_t > cur.ticks:  # Attack speed scales the whole swing (BladeForms.step)
			w.swing_t = 0
			w.combo_window = t.combo_window_ticks if w.combo_step < t.combo.size() - 1 else 0
	elif w.combo_window > 0:
		w.combo_window -= 1
	# A buffered press starts the next swing as soon as the current one ends.
	if not PlayerBuild.has_blade(w):
		w.input_buffer[PRIMARY_SLOT] = 0  # Builds: a Gun run's melee press does nothing.
	if w.swing_t == 0 and can_attack and w.input_buffer[PRIMARY_SLOT] > 0:
		w.input_buffer[PRIMARY_SLOT] = 0
		w.combo_step = next_step(w)
		w.combo_window = 0
		w.swing_t = 1
		w.swing_angle = PlayerBuild.melee_angle(w)  # Builds: along the facing, not the aim.
		w.swing_root = w.take_root()
		if w.powers != null:
			PowerCombat.primary(w, w.swing_angle, true)
		ItemEffects.on_swing_start(w)
		ItemProcs.on_swing_start(w)  # Items: Momentum.
		FireRhythm.on_swing(w)  # Flurry's burst
		# Every 5th root attack calls a meteor. Read only (melee_permille): melee_damage would
		# use up the swing's carried remainder before the swing hits.
		Starfall.on_root_attack(
			w, Modifiers.step(w, w.combo_step).damage * PlayerBuild.melee_permille(w) / 1000
		)
	# Shooting: while held (and not swinging), a bolt every shot_period_ticks; the first one comes at once.
	# The primary attack is active (every form): heat fills by firing time. a charging Gun
	# (the Lance, Charge) counts its firing time in GunForms.hold, so holding a charge that never fires adds nothing.
	if shooting(w) and can_attack and w.shot_cd <= 1 and KeeperWandCards.active(w):
		can_attack = KeeperPatterns.live_room(w, Modifiers.bolt(w), 1) > 0
	if shooting(w) and can_attack and w.swing_t == 0 and not GunForms.charging(w):
		Heat.fire_tick(w)
	if not w.wand_cycles.is_empty():
		KeeperVolley.advance(w)
	if w.shot_cd > 0:
		w.shot_cd -= 1
	var choir := FurnaceChoir.slot(w) if not w.fusions.is_empty() else -1
	if choir >= 0:
		var charge := FurnaceChoir.advance(w, choir, can_attack)
		if charge > 0:
			_fire_bolt(w, charge)
			w.shot_cd = ItemEffects.next_shot_cd(w)
	elif GunForms.charging(w):  # G13 Charge, hold to grow the shot, release to fire
		GunForms.hold(w, can_attack, func(pm: int) -> void: _fire_bolt(w, pm))
	# A Void with Mine holds one void at a time (VoidMods.held)
	elif shooting(w) and can_attack and w.swing_t == 0 and w.shot_cd == 0 and not VoidMods.held(w):
		_fire_bolt(w)
		w.shot_cd = ItemEffects.next_shot_cd(w)  # The period's fraction carried
	ItemProcs.advance_momentum(w)


## A dash starting in a swing's RECOVERY (its hit already resolved) ends the swing; the combo step is
## kept for the usual combo window (none after the finisher: the next press starts hit 1). Start-up and the active tick
## are not cancellable (a dash starts after the kit has advanced, so the hit tick itself reads as swing_t = active + 1).
## True if a swing was cancelled.
static func cancel_recovery(w: World) -> bool:
	# The dash runs after the kit: the hit tick itself reads as active_tick + 1.
	if w.swing_t <= 0 or w.swing_t <= current_step(w).active_tick + 1:
		return false
	w.swing_t = 0
	w.combo_window = w.player.combo_window_ticks if w.combo_step < w.player.combo.size() - 1 else 0
	return true


## The hero may attack now: not dashing, not in the overheat stall (Heat), not stunned (
## Brittle), no skill committing (Kit, v0.3.5 K). public, the Laser's beam reads it (Laser.firing).
static func armed(w: World) -> bool:
	var ok := not w.is_dashing() and Heat.can_attack(w)
	ok = ok and not Curses.stunned(w)
	return ok and not PlayerSkill.busy(w)


## SHOOT is held, alive, and the build has the gun (a Blade run never shoots, L15).
static func shooting(w: World) -> bool:
	return (
		(w.held_buttons & InputFrame.SHOOT) != 0 and not w.player_dead() and PlayerBuild.has_gun(w)
	)


## The step the current (or last) swing is: w.combo_step.
## As its spec swings it (BladeForms.step: Thrust, Whirl, Heavy, Flurry, Lunge Step).
static func current_step(w: World) -> SwingStep:
	return BladeForms.step(w, w.combo_step)


## The step a press would start now: the next one while a swing runs or the combo window is open, else the first.
static func next_step(w: World) -> int:
	if w.swing_t > 0 or w.combo_window > 0:
		return (w.combo_step + 1) % w.player.combo.size()
	return 0


## The combo's last step (the finisher).
static func is_finisher(w: World, step: int) -> bool:
	return step == w.player.combo.size() - 1


## The lunge for this tick (phase 5): the current step's lunge_m spread over the ticks before its hit, along the
## swing angle. Zero when no swing is running or the step doesn't lunge.
static func lunge_offset(w: World) -> Vector2:
	if w.swing_t <= 0:
		return Vector2.ZERO
	var s := current_step(w)
	if s.lunge_m <= 0.0 or w.swing_t > s.lunge_ticks():
		return Vector2.ZERO
	return Kin.dir(w.swing_angle) * (s.lunge_m / s.lunge_ticks())


static func _resolve_swing(w: World) -> void:
	var spec := Modifiers.step(w, w.combo_step)
	var base := PlayerBuild.melee_damage(w, spec.damage)  # Builds: the Blade's damage factor.
	var dmg := ItemProcs.momentum_damage(w, ItemEffects.swing_damage(w, base))
	dmg = Gamble.melee_damage(w, dmg)  # Gamble shrine.
	dmg = Curses.swing_damage(w, dmg)  # Heavy Hands' 4th hit
	dmg = BladeForms.counter_damage(w, spec, dmg)  # Counter
	var landed := swing_arc(w, w.swing_angle, dmg, w.swing_root, &"")
	if is_finisher(w, w.combo_step):
		BladeWave.throw(w, dmg)  # The spin throws its slash wave the way the swing goes
	if landed:
		w.add_freeze(spec.hitstop_ticks)
	ItemEffects.after_swing(w, base, dmg)
	Abilities.after_swing(w, landed)  # Combo Sword L5's finisher shockwave.
	Engines.after_swing(w, landed)  # Engines: Slipstream.


## Launches combo step `step`'s spec (-1 = the current one) at `angle` for `dmg` from where the player is (melee;
## a spec that burns adds its burn on a landed hit). Used by the swing and by the Twin Arc echo (with its own step).
## Returns true if any hit landed.
static func swing_arc(
	w: World, angle: int, dmg: int, root: int, effect_id: StringName, step: int = -1
) -> bool:
	var s := step if step >= 0 else w.combo_step
	var ctx := AttackContext.make(w.player_pos(), angle, dmg, root, SimEvent.TAG_MELEE, effect_id)
	ctx.step = s
	if effect_id == ItemEffects.EFFECT_TWIN_ARC:  # An echo is a repeat, at the secondary proc
		ctx.repeat = true
		ctx.secondary = true
	return Attacks.launch(w, Modifiers.step(w, s), ctx)


## One shot: the bolt spec launched along the aim (a Splinter fan, Ricochet's bounces: its spec's pattern and
## behaviour).
## `charge` (per mille) sizes a charged shot (G13 Charge: its damage and its bolts' radius).
## the Lance's ball is sized by Lance.size_permille instead, and its release pushes the hero back (Lance.on_release).
static func _fire_bolt(w: World, charge: int = 1000) -> void:
	var spec := Modifiers.bolt(w)
	var dmg := PlayerBuild.bolt_damage(w, Attacks.bolt_base_damage(spec))  # Builds: the Gun's factor.
	dmg = Gamble.shot_damage(w, dmg)  # Gamble shrine.
	dmg = Curses.shot_damage(w, dmg)  # Heavy Hands' every 4th shot
	FireRhythm.on_shot(w)  # Rapid Fire's ramp
	var tags := SimEvent.TAG_PROJECTILE | Heat.bolt_tags(w) | Abilities.bolt_tags(w)  # Hot, Pulse Gun L3
	var ctx := AttackContext.make(w.player_pos(), Curses.shot_angle(w, spec), dmg, 0, tags, &"")
	if charge != 1000:
		ctx.damage = maxi(1, dmg * charge / 1000)
		ctx.base_damage = ctx.damage
		ctx.size_permille = charge
	var lance := Lance.is_lance(spec)
	if lance:  # The Lance's ball grows x 1 to x 2 while its damage grows x 1 to x 11.6
		ctx.size_permille = Lance.size_permille(spec, charge) * LanceMods.wide(w, spec) / 1000  # Big Shot
		ctx.lance_full = LanceMods.is_full(spec, charge)
	if spec.wisps > 0 and not w.fusions.is_empty():
		FurnaceChoir.adjust(w, ctx, spec)
	Starfall.on_root_attack(w, dmg)  # Every 5th root attack calls a meteor
	if w.powers != null:
		PowerCombat.primary(w, ctx.angle, false)
	ctx.keeper = KeeperWandCards.active(w)
	Attacks.launch(w, spec, ctx)
	if w.trial_spells != null:
		# A shallow fan covers a pursuing file. Keep the centre shot at full power
		# and use the standard secondary attack budget for the two side bolts.
		var extras: PackedInt32Array = w.trial_spells.extra_shots
		for i in mini(2, extras.size()):
			var turn := 136 if i == 0 else -136
			var power := maxi(1, ctx.damage * extras[i] / 100)
			var side := AttackContext.make(ctx.origin, ctx.angle + turn, power, 0, tags, &"")
			side.repeat = true
			side.secondary = true
			Attacks.launch(w, spec, side)
	if lance:
		Lance.on_release(w, spec, charge, spec.radius_m * ctx.size_permille / 1000.0)
