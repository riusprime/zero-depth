class_name AttackRate
extends RefCounted
## v0.8.0 SG (owner O91: "Make attack-speed bonuses additive before a configurable diminishing-return curve. Include
## ordinary speed modifiers in that calculation so they cannot bypass it. Start with diminished gains above +50%"):
## the one attack-speed rule. An attack's raw bonus, per mille, is the attack speed stat's sum (its cards add) plus
## that attack's wand rate bonus (Rapid Fire, Flurry, Heavy ...: AttackSpec.rate_bonus_permille). curve() turns it
## into the effective bonus:
## - up to the knee (SimTuning.attack_speed_knee_permille, +50 %) it counts in full;
## - from the knee to knee2 (+150 %) at slope (50 %); above knee2 at slope2 (25 %);
## - a negative raw bonus counts in full.
## The rate is 1000 + the effective bonus (never under 1), then Heavy Hands' cut (Curses.attack_speed), then what a
## boss took (BossSlow.weapon_rate). A boss's cut comes last and whole for every weapon: a Gun form that counts attack
## speed at a share (form_rate) is cut after its share (shot_rate), and the auto abilities' periods read auto_rate,
## which BossSlow.WEAPON_ONLY spares.
## The Gun's period, the Blade's whole swing and the retired drone's period all read it, and so do the cards' forecast
## (CardForecast), the HUD (WorldReader) and the hidden catch-up (CatchUp.power): one function, EI-07. Integer
## maths only.
## Each later loop admits another 100 percentage points of Haste into the shallow part of the curve.
## Only unused stat speed becomes damage, including temporary Fervour while its timer is running.

## The shipped curve (SimTuning's defaults; data/tuning/sim.tres sets them for the dev panel).
const KNEE := 500
const KNEE2 := 1500
const SLOPE := 500
const SLOPE2 := 250
## A Gun shot's period never falls under this many ticks.
const MIN_SHOT_TICKS := 2
const LOOP_ALLOWANCE := 1000


## The effective bonus for raw bonus `raw`, per mille, under tuning `t` (see the class comment).
static func curve(t: SimTuning, raw: int) -> int:
	var knee := t.attack_speed_knee_permille
	if raw <= knee:
		return raw
	var knee2 := maxi(knee, t.attack_speed_knee2_permille)
	if raw <= knee2:
		return knee + _part(raw - knee, t.attack_speed_slope_permille)
	return (
		knee
		+ _part(knee2 - knee, t.attack_speed_slope_permille)
		+ _part(raw - knee2, t.attack_speed_slope2_permille)
	)


static func _part(span: int, slope: int) -> int:
	return (span * slope + 500) / 1000


## The curve's top, the raw bonus where the rate reaches +100 % (knee2: the
## shipped curve's 500 + 1000 x 50 % = 1000 there). Loop 1's stat cap (2.5, a raw 1500) sits on it.
static func top(t: SimTuning) -> int:
	return maxi(t.attack_speed_knee_permille, t.attack_speed_knee2_permille)


## The total stat value (base plus bonus) that still improves cadence on this loop.
static func allowance(w: World) -> int:
	return 1000 + top(w.tuning) + maxi(0, w.loop - 1) * LOOP_ALLOWANCE


static func rated(w: World, stat_v: int) -> int:
	return mini(stat_v, allowance(w)) if w.loop >= 2 else stat_v


static func overflow_at(w: World, stat_v: int) -> int:
	return maxi(0, stat_v + Starbound.haste_bonus(w) - allowance(w)) if w.loop >= 2 else 0


## Permanent raw speed alone. The catch-up estimate excludes temporary chains.
static func stat_bonus(w: World) -> int:
	return rated(w, Stats.value(w, Stats.Stat.ATTACK_SPEED)) - 1000


## The rate, per mille, of an attack with wand bonus `wand` and the stat at its value now.
static func rate(w: World, wand: int) -> int:
	return rate_at(w, Stats.value(w, Stats.Stat.ATTACK_SPEED), wand)


## rate() with the attack-speed stat at raw value `stat_v` (CardForecast's after-card number).
static func rate_at(w: World, stat_v: int, wand: int) -> int:
	return BossSlow.weapon_rate(w, own_rate_at(w, stat_v, wand))  # A boss's cut multiplies the rate last


## The rate an auto ability's period reads (Stats.period): the stat alone, and a boss's cut only when it is not
## the weapon's alone (BossSlow.WEAPON_ONLY).
static func auto_rate(w: World) -> int:
	var stat_v := Stats.value(w, Stats.Stat.ATTACK_SPEED)
	return own_rate_at(w, stat_v, 0) if BossSlow.WEAPON_ONLY else rate_at(w, stat_v, 0)


## The rate of a Gun shot of `spec` with raw wand bonus `wand`: the hero's own rate, the form's share of it
## (form_rate), then a boss's cut, whole.
static func shot_rate(w: World, spec: AttackSpec, wand: int) -> int:
	return shot_rate_at(w, spec, Stats.value(w, Stats.Stat.ATTACK_SPEED), wand)


static func shot_rate_at(w: World, spec: AttackSpec, stat_v: int, wand: int) -> int:
	if w.challenge_id == &"overdrive" and spec != null and spec.modifier_ids.has("gun_big_shot"):
		wand += maxi(0, _big_shot(w, spec) - 1000)
	var own := own_rate_at(w, stat_v, wand)
	return BossSlow.weapon_rate(w, own if w.challenge_id == &"overdrive" else form_rate(spec, own))


## These forms consume Big Shot themselves, bypassing normal numeric wand ops.
## Shift only the positive multiplier. Keep size, recoil, splits and charge ratios.
static func _big_shot(w: World, spec: AttackSpec) -> int:
	if spec.beam_hold > 0:
		return LaserMods.param(w, "big_damage")
	if spec.blast_mm > 0:
		return BombMods.param(w, "big_damage")
	if spec.void_mm > 0:
		return VoidMods.param(w, "big_damage")
	if spec.lance > 0:
		return LanceMods.param(w, "big_damage")
	if spec.rune_mm > 0:
		return RuneMods.param(w, "big_damage")
	if spec.glaive > 0:
		return GlaiveMods.param(w, "big_damage")
	if spec.wave_mm > 0:
		return WaveMods.param(w, "big_damage")
	if spec.seekers > 0:
		return SeekerMods.param(w, "big_damage")
	return 1000


## rate_at() before a boss's cut: the hero's own rate (the stat, the wand bonus, the curve, Heavy Hands).
static func own_rate_at(w: World, stat_v: int, wand: int) -> int:
	if w.challenge_id == &"overdrive":
		var raw := stat_v + Starbound.haste_bonus(w) + wand + converted(w)
		return Curses.attack_speed(w, maxi(1, raw))
	# Rate and overflow split the same Haste pool before the weapon modifier.
	var r := maxi(
		1, 1000 + curve(w.tuning, rated(w, stat_v + Starbound.haste_bonus(w)) - 1000 + wand)
	)
	if w.challenge_id == &"stillwater":
		r = ChallengeCombat.rate(w, r)
	return Curses.attack_speed(w, r)  # Heavy Hands multiplies the rate


## Move positive damage upgrades into the raw rate. Never read outgoing damage
## here. It contains crits, target modifiers and the previous hit's remainder.
static func converted(w: World, damage_v := -1) -> int:
	var v := Stats.value(w, Stats.Stat.DAMAGE) if damage_v < 0 else damage_v
	var bucket := Stats.bucket_at(w, v, w.move_intent != Vector2i.ZERO)
	var pm := Stats.damage_at(w, bucket)
	var weapon := Abilities.weapon_permille(w) * CardLevels.weapon_overlevel_permille(w) / 1000
	var bonus := maxi(0, pm - 1000) + maxi(0, weapon - 1000) + RuleCards.speed_bonus(w)
	if w.heat != null and Heat.overclocked(w):
		bonus += w.heat.table.overclock_damage_permille
		bonus += Events.overclock_bonus(w) + Curses.overclock_bonus(w)
	return bonus


## Rate `r` of
## an attack whose form counts attack speed at a share (AttackSpec.rate_scale_permille; 0 = whole): its bonus over (or
## under) 1000 times that share, rounded down, at least 1.
static func form_rate(spec: AttackSpec, r: int) -> int:
	if spec == null or spec.rate_scale_permille <= 0 or r == 1000:
		return r
	return maxi(1, 1000 + (r - 1000) * spec.rate_scale_permille / 1000)


## `ticks` at rate `r` per mille: ticks × 1000 / r, rounded half up.
static func scaled(ticks: int, r: int) -> int:
	return (ticks * 1000 + r / 2) / maxi(1, r)


## The weapon attack's wand rate bonus now: the Gun bolt's, else the Blade's first step's (0 without a spec).
static func weapon_bonus(w: World) -> int:
	if PlayerBuild.has_gun(w) and not PlayerBuild.has_blade(w):
		var b := Modifiers.bolt(w)
		return b.rate_bonus_permille if b != null else 0
	if w.player.combo.is_empty():
		return 0
	var s := Modifiers.step(w, 0)
	return s.rate_bonus_permille if s != null else 0


## Forecast the current weapon, including its share, active burst/ramp and boss slow.
static func weapon_rate_at(w: World, stat_v: int) -> int:
	if PlayerBuild.has_gun(w) and not PlayerBuild.has_blade(w):
		var b := Modifiers.bolt(w)
		if b != null:
			var wand := b.rate_bonus_permille + FireRhythm.shot_bonus(w, b)
			return shot_rate_at(w, b, stat_v, wand)
	elif not w.player.combo.is_empty():
		var s := Modifiers.step(w, 0)
		if s != null:
			var wand := s.rate_bonus_permille + FireRhythm.swing_bonus(w, s)
			return maxi(BladeForms.table(w).rate_min, rate_at(w, stat_v, wand))
	return rate_at(w, stat_v, 0)


static func weapon_rate(w: World) -> int:
	return weapon_rate_at(w, Stats.value(w, Stats.Stat.ATTACK_SPEED))
