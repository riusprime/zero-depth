class_name TierRiseFlash
extends RefCounted
## The red rim every enemy shows for a moment when the floor's danger tier rises, so the top bar's pulse and the
## world agree. It only keeps the timing: ActorViews wears it through its per-actor glow channel (the one a burning
## or frozen enemy uses), and the hero never takes it. Reduced motion keeps it, dimmer (no full-screen flash rule).

const SECONDS := 0.4
const COLOR := Color("#E0566C")
const ENERGY := 1.1
const ENERGY_REDUCED := 0.6

var _last := -1
var _left := 0.0


## Reads the floor's tier; true when it just rose (not on the first reading, which only sets the baseline).
func note(tier: int) -> bool:
	var rose := _last >= 0 and tier > _last
	_last = tier
	if rose:
		_left = SECONDS
	return rose


## Moves the clock; true on the frame the rim ends.
func advance(delta: float) -> bool:
	if _left <= 0.0:
		return false
	_left -= delta
	return _left <= 0.0


func active() -> bool:
	return _left > 0.0


## The glow [colour, energy] enemies wear now (empty when none).
func tint(reduced: bool) -> Array:
	if _left <= 0.0:
		return []
	return [COLOR, ENERGY_REDUCED if reduced else ENERGY]
