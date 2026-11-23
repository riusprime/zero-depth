class_name PlayerTable
extends RefCounted
## The player's compiled numbers, in sim units (metres, ticks). Built from PlayerDefinition by the
## content compiler (v0.0.1 Step 6); starting_values() is the same data for tests and tools.

## The utility chosen before the run (PD-01).
enum Utility { NONE, BUBBLE, BLINK }

## Weapon bits: a build enables one; WEAPONS_ALL is the pre-build default.
const WEAPON_BLADE := 1
const WEAPON_GUN := 2
const WEAPONS_ALL := 3

var hp := 100
var radius_m := 0.35
## Metres per tick.
var move_speed := 0.0
## Movement eases toward the target velocity: this per-mille of the gap closes each tick, speeding up and
## stopping (owner, 2026-10-07: "a fast smooth curve"). 319 = 90% in 6 ticks (0.10 s); 369 = 90% in 5 ticks.
var accel_permille := 319
var decel_permille := 369
var dash_distance_m := 0.0
var dash_ticks := 1
var dash_cooldown_ticks := 0
## Invulnerable ticks at the start of a dash (the whole dash by default).
var dash_iframe_ticks := 9
## After taking a hit: invulnerable ticks and hit-stop ticks.
var hurt_iframe_ticks := 30
var hurt_freeze_ticks := 4
var utility := Utility.NONE
## The bubble (the forced loadout's; an owned Aegis brings its own, Aegis): the damage it absorbs, how long it lasts
## and its cooldown (ticks), and the pulse it ends in (damage, radius, push in metres).
var bubble_absorb := 30
var bubble_ticks := 90
var bubble_cooldown_ticks := 600
var bubble_pulse_damage := 20
var bubble_pulse_radius_m := 2.5
var bubble_push_m := 1.5
## Blink: range in metres, cooldown and invulnerable ticks.
var blink_range_m := 5.0
var blink_cooldown_ticks := 150
var blink_iframe_ticks := 6
## Melee: a combo of distinct swings, one SwingStep per step in order; a press within
## combo_window_ticks of a swing's end starts the next step, otherwise (and after the last step) the combo
## starts over. Shooting: bolts. Distances in metres, speeds in metres per tick.
var combo: Array[SwingStep] = default_combo()
var combo_window_ticks := 12
## Shooting: a bolt every shot_period_ticks while held, bolt_damage each. bigger, slower to
## fire, harder-hitting, a little slower in flight (was 7 ticks, 4, 18 m/s, 0.16 m, 36 ticks); the range stays 10.8 m.
## The same numbers as data/player/runner.tres.
var shot_period_ticks := 9
var bolt_damage := 5
var bolt_speed := 16.2 / 60.0
var bolt_radius_m := 0.2
var bolt_life_ticks := 40
## The push a direct hit gives a normal enemy, in metres (the same as data/player/runner.tres).
var hit_push_m := 0.15
var finisher_push_m := 0.45
## The finisher's slash wave (BladeWave): range and width in metres, speed in metres a tick, damage per mille.
var finisher_wave_range_m := 6.0
var finisher_wave_width_m := 1.2
var finisher_wave_speed := 0.25
var finisher_wave_permille := 600
var bolt_push_m := 0.03
var bolt_crit_push_m := 0.06
## Builds (v0.3.0 L15, L16; ContentCompiler.apply_build): the weapons this run may use (WEAPON_* bits; both outside
## a run's build, so the kernel and lab worlds keep both), and each weapon's damage in per mille.
var weapons := WEAPONS_ALL
var melee_damage_permille := 1000
## The damage the hero takes while the build's weapon is held, per mille (the build's
## damage_taken_permille; the Blade 750). 1000 in the kernel worlds (starting_values), so their goldens keep.
var damage_taken_permille := 1000
var bolt_damage_permille := 1000
## Out-of-combat regen (v0.3.0 L25; PlayerRegen): after regen_delay_ticks without dealing or taking damage, heal
## regen_permille of max HP per second (World.regen_bonus_permille adds to it).
var regen_delay_ticks := 600
var regen_permille := 10
## The build's second ability (v0.3.5 K; ContentCompiler.apply_build): null outside a build (the kernel and lab
## worlds), so the Skill button does nothing there.
var skill: SkillTable = null
## Crit (v0.4.0 BS, owner F9; Stats): the base chance and multiplier, per mille. 0 outside content (the kernel and
## lab worlds never crit); ContentCompiler.compile_player sets the data's 5 % and x1.5.
var crit_chance_permille := 0
var crit_mult_permille := 1500


## The starting values (docs/design/GAME_BLUEPRINT.md §C): 6 m/s, dash 4 m over 0.15 s; the dash cooldown is 1.4 s
## since v0.3.5 K (owner F12; it was 0.8 s). The kernel goldens keep 0.8 s (KernelScenario.KERNEL_DASH_COOLDOWN_TICKS).
static func starting_values() -> PlayerTable:
	var t := PlayerTable.new()
	t.hp = 100
	t.radius_m = 0.35
	t.move_speed = 6.0 / SimTick.TICKS_PER_SECOND
	t.dash_distance_m = 4.0
	t.dash_ticks = SimTick.seconds_to_ticks(0.15)
	t.dash_cooldown_ticks = SimTick.seconds_to_ticks(10.0)
	t.dash_iframe_ticks = SimTick.seconds_to_ticks(0.15)
	return t


## The v0.3.0 four-slash combo (PLAN L11, starting values): a horizontal slash right to left, a backhand left to
## right, a forward thrust (narrow, longer, a slight step) and a heavy spinning finisher (all around, more damage
## and hit-stop, a longer recovery, a small lunge). The same numbers as data/player/runner.tres. v0.8.0 N1 (owner
## O48): the hit-stop 3,3,4,7 -> 4,4,5,8 ticks. -> 3,3,3,5 ticks.
static func default_combo() -> Array[SwingStep]:
	var out: Array[SwingStep] = [
		SwingStep.make(SwingStep.Motion.SLASH_RIGHT_TO_LEFT, 2, 11, 683, 1.6, 10, 3, 0.0, 5),
		SwingStep.make(SwingStep.Motion.SLASH_LEFT_TO_RIGHT, 3, 11, 683, 1.6, 10, 3, 0.0, 5),
		SwingStep.make(SwingStep.Motion.THRUST, 4, 12, 228, 2.3, 12, 3, 0.35, 4),
		SwingStep.make(SwingStep.Motion.SPIN, 7, 18, 2048, 1.9, 24, 5, 0.6, 9),
	]
	return out


## The combo step `i` (0-based).
func step(i: int) -> SwingStep:
	return combo[i]
