class_name HeatLooks
extends RefCounted
## Overclock heat's colours, shared by the HUD meter, the hero's visor and blade, and the vent and
## steam effects: cool steel, amber when Hot, red-orange at Overclock, white-hot at the overheat point.
## v0.5.5 LK (owner A2: "the color of the swrod/bullets the current hit color as well, once reached the first
## threshold they turn orangem second one red"): the hero's attacks (the blade and its trail, the bolts, the Lunge
## Cleave and the Scatter Blast) take the meter's tier colours, attack_color(): their own colour below Hot, the
## meter's Hot orange at Hot, its Overclock red at Overclock (and while overheated).

## WorldReader.heat_state()["tier"] values (Heat.TIER_*; a test pins them equal).
const TIER_COOL := 0
const TIER_HOT := 1
const TIER_OVERCLOCK := 2
const TIER_OVERHEAT := 3

const COOL := Color("#4E6A80")
const HOT := Color("#FFA63A")
const OVERCLOCK := Color("#FF4A1A")
const WHITE_HOT := Color("#FFF4DE")
const STEAM := Color("#E6EEF2")
## Heat share where the hero starts to glow white-hot and hiss: the last tenth before the overheat point.
const GLOW_FROM := 0.9


## The heat colour at `heat` points of `mx`, with the Hot and Overclock thresholds `hot` and `oc`.
static func color(heat: float, mx: float, hot: float, oc: float) -> Color:
	if heat <= hot:
		return COOL.lerp(HOT, clampf(heat / maxf(hot, 1.0), 0.0, 1.0) * 0.85)
	if heat <= oc:
		return HOT.lerp(OVERCLOCK, (heat - hot) / maxf(oc - hot, 1.0))
	return OVERCLOCK.lerp(WHITE_HOT, clampf((heat - oc) / maxf(mx - oc, 1.0), 0.0, 1.0))


## How far the hero's visor and blade lean from their own colour toward the heat colour: none until Hot, then up
## to all of it at the overheat point.
static func tint_amount(heat: float, mx: float, hot: float) -> float:
	if heat < hot:
		return 0.0
	return clampf(0.45 + 0.55 * (heat - hot) / maxf(mx - hot, 1.0), 0.0, 1.0)


## The heat tier of a WorldReader.heat_state() (TIER_COOL without heat).
static func tier_of(s: Dictionary) -> int:
	return TIER_COOL if s.is_empty() else int(s["tier"])


## The colour of the hero's attacks at heat tier `tier`: `base` (the attack's own colour) below
## Hot, HOT (the meter's orange) at Hot, OVERCLOCK (the meter's red) at Overclock and while overheated. The meter's
## tick for each threshold is drawn in the same colour, so the bar and the attacks always agree.
static func attack_color(base: Color, tier: int) -> Color:
	match tier:
		TIER_HOT:
			return HOT
		TIER_OVERCLOCK, TIER_OVERHEAT:
			return OVERCLOCK
	return base


## How far into the last tenth of the meter the heat is, 0 to 1: 0 below GLOW_FROM, while overheated (its steam takes
## over) and without heat. Drives the hero's white-hot glow and the hiss.
static func glow_share(s: Dictionary) -> float:
	if s.is_empty() or int(s["tier"]) == TIER_OVERHEAT:
		return 0.0
	var r: float = float(s["heat"]) / maxf(float(s["max"]), 1.0)
	return clampf((r - GLOW_FROM) / (1.0 - GLOW_FROM), 0.0, 1.0)


## The colour and tint amount for a WorldReader.heat_state() ({} gives [COOL, 0.0]).
static func from_state(s: Dictionary) -> Array:
	if s.is_empty():
		return [COOL, 0.0]
	var h: float = s["heat"]
	var mx := float(s["max"])
	var hot := float(s["hot"])
	if int(s["tier"]) == TIER_OVERHEAT:
		return [WHITE_HOT.lerp(STEAM, 0.4), 0.8]
	return [color(h, mx, hot, float(s["overclock"])), tint_amount(h, mx, hot)]
