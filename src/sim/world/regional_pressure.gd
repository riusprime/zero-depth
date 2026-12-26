class_name RegionalPressure
extends RefCounted
## A preference for the current rise, independent of the guardian draw. NONE is the
## neutral value for old saves and worlds without a regional table. MIXED is a real
## result in the table and keeps all ordinary composition rules without an extra bias.

enum Style { NONE, HUNT, CROSSFIRE, SWARM, SIEGE, UNSTABLE, MIXED }
const PACK_CHANCE := 333
const K := ActorStore.Kind
const R := PackComposition.Role


## One draw from the floor seed and cycle. Soften repeats, keeping each legal outcome possible.
static func draw(w: World) -> int:
	var weights := w.spawner.pressure_weights
	if weights.size() != Style.MIXED:
		return Style.NONE
	var s := w.intensity
	if s.style > Style.NONE and s.style < Style.MIXED:
		weights = weights.duplicate()
		weights[s.style - 1] = maxi(1, weights[s.style - 1] / 3)
	var rng := RngStream.derive(w.seed_value, "ai:pressure:%d" % s.cycle)
	return rng.pick_weighted(weights) + 1


## First legal pack on a fresh floor or an older save. Subsequent cycles draw as Quiet ends.
static func for_pack(w: World) -> int:
	var s := w.intensity
	if s.style == Style.NONE:
		s.style = draw(w)
	if s.style == Style.NONE or s.style == Style.MIXED:
		return Style.NONE
	var rng := RngStream.derive(w.seed_value, "ai:preference:%d" % w.run_ticks)
	return s.style if rng.chance_permille(PACK_CHANCE) else Style.NONE


## Percentage points before saturation. Unavailable kinds never reach this function.
static func bonus(style: int, role: int, kind: int) -> int:
	match style:
		Style.HUNT:
			return 35 if role == R.PURSUIT else 0
		Style.CROSSFIRE:
			return 40 if role == R.PROJECTILE else 0
		Style.SWARM:
			return 50 if kind == K.SWARMER or kind == K.SPLITTER else 0
		Style.SIEGE:
			return 35 if role == R.SUPPORT or role == R.COMMITMENT else 0
		Style.UNSTABLE:
			return 35 if role == R.DENIAL or role == R.DISPLACEMENT else 0
	return 0
