class_name Aegis
extends RefCounted
## Aegis, the bubble (the utility button): a press raises a shield all round the hero that absorbs up to its
## capacity of enemy damage for a few seconds, without slowing the hero or stopping their attacks. It ends when its
## time runs out or the damage breaks it, and as it ends it releases a pulse that hurts and pushes back every enemy
## near the hero. The numbers come from the owned Aegis ability (absorb per level: level_extra; time:
## duration_ticks; cooldown per level: level_cooldown; the pulse: damage, radius_m; the push: range_m metres), or from
## the player table for the forced loadout's bubble (tests, the bots' worlds). State in AbilityState.bubble_*; runs
## on the one clock and draws no randomness.

const EFFECT_PULSE := &"aegis_pulse"


## The owned Aegis when it drives the bubble (the forced loadout's bubble keeps the player table's numbers).
static func _table(w: World) -> AbilityTable:
	if w.player.utility != PlayerTable.Utility.NONE:
		return null
	return Abilities.owned_of_kind(w, AbilityTable.Kind.AEGIS)


static func _level(w: World) -> int:
	return Abilities.level_of_kind(w, AbilityTable.Kind.AEGIS)


## The damage a fresh bubble absorbs.
static func capacity(w: World) -> int:
	var t := _table(w)
	return t.extra(_level(w)) if t != null else w.player.bubble_absorb


## How long a bubble lasts, in ticks.
static func duration(w: World) -> int:
	var t := _table(w)
	return t.duration_ticks if t != null else w.player.bubble_ticks


## The cooldown from a press to the next, in ticks, under the cooldowns stat.
static func cooldown(w: World) -> int:
	var t := _table(w)
	var base := t.cooldown_at(_level(w)) if t != null else w.player.bubble_cooldown_ticks
	return Stats.cooldown(w, base)


static func pulse_damage(w: World) -> int:
	var t := _table(w)
	return t.damage if t != null else w.player.bubble_pulse_damage


static func pulse_radius(w: World) -> float:
	var t := _table(w)
	return t.radius_m if t != null else w.player.bubble_pulse_radius_m


static func push_m(w: World) -> float:
	var t := _table(w)
	return t.range_m if t != null else w.player.bubble_push_m


## The bubble is up and still holds some of its capacity.
static func up(w: World) -> bool:
	return w.ab.bubble_end >= 0 and w.ab.bubble_hp > 0


## A press may raise a bubble now: none up and the cooldown done.
static func ready(w: World) -> bool:
	return w.ab.bubble_end < 0 and w.ab.bubble_cd == 0


## Tick phase 4 (PlayerKit.advance_utility): the cooldown runs, and a buffered press raises the bubble when it is
## ready (dashing, swinging or a skill don't stop it; a stun does).
static func advance_press(w: World) -> void:
	var s := w.ab
	if s.bubble_cd > 0:
		s.bubble_cd -= 1
	if w.input_buffer[PlayerKit.UTILITY_SLOT] == 0 or w.player_dead():
		return
	if not ready(w) or Curses.stunned(w):  # Brittle
		return
	w.input_buffer[PlayerKit.UTILITY_SLOT] = 0
	s.bubble_max = capacity(w)
	s.bubble_hp = s.bubble_max
	s.bubble_start = w.tick
	s.bubble_end = w.tick + duration(w)
	s.bubble_cd = cooldown(w)
	Curses.on_ability_use(w)  # Blood Price


## Damage.hit, an enemy's hit of `amount` on the hero after armour: the part the bubble absorbs (0 when none is up).
## A bubble emptied by it ends; its pulse comes in the next phase 6.
static func absorb(w: World, amount: int) -> int:
	if amount <= 0 or not up(w):
		return 0
	var s := w.ab
	var took := mini(amount, s.bubble_hp)
	s.bubble_hp -= took
	s.bubble_hit_tick = w.tick
	return took


## Tick phase 6 (Abilities.advance): a bubble whose time ran out, or that was broken, ends in its pulse.
static func advance(w: World) -> void:
	var s := w.ab
	if s.bubble_end < 0 or (w.tick < s.bubble_end and s.bubble_hp > 0):
		return
	s.bubble_end = -1
	s.bubble_hp = 0
	pulse(w)


## The pulse: pulse_damage to every enemy touching the pulse_radius disc round the hero, each one it reaches pushed
## away by push_m (half for an elite, a boss not at all: BladeForms.hit_push).
static func pulse(w: World) -> void:
	var s := w.ab
	var center := w.player_pos()
	var r := pulse_radius(w)
	s.bubble_pulse_tick = w.tick
	s.bubble_pulse_pos = center
	s.bubble_pulse_r = r
	var a := w.actors
	var root := w.take_root()
	var tags := SimEvent.TAG_AREA | SimEvent.TAG_ABILITY
	var push := push_m(w)
	for i in w.enemies_near(center, r):
		if a.dead[i] == 1:
			continue
		Damage.hit(
			w, i, pulse_damage(w), a.ids[0], a.ids[0], root, tags, center, a.pos(i), EFFECT_PULSE
		)
		if a.dead[i] == 0:
			BladeForms.hit_push(w, i, center, push)


## The reads the views and the HUD need (WorldReader.bubble).
static func read(w: World) -> Dictionary:
	var s := w.ab
	return {
		"up": up(w),
		"hp": s.bubble_hp,
		"max": s.bubble_max,
		"start": s.bubble_start,
		"end": s.bubble_end,
		"hit_tick": s.bubble_hit_tick,
		"pulse_tick": s.bubble_pulse_tick,
		"pulse_pos": s.bubble_pulse_pos,
		"pulse_r": s.bubble_pulse_r,
		"cooldown": s.bubble_cd,
		"cooldown_total": cooldown(w),
	}
