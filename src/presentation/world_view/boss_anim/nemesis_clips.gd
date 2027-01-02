class_name NemesisClips
extends RefCounted
## The Nemesis's clips, in the hero's motion vocabulary (the owner's small dark hooded figure, one skinned mesh on a
## full skeleton: hips, spine, chest, neck and the hood, sleeves, legs, chains of cloak bones). Its file carries its
## own idle, run, slash, shot, cast, dash, flinch, rise and death; NemesisAvatar plays those in place of the clips of
## the same moves here (idle, walk, mimic_combo, mimic_shots, card_cast, dash, flinch, rise, death), which keep only
## their parameters and their timing (where the strike lands, where the active part ends). The other clips (the
## shielded hold, the stagger, the roar) are played from here, over the file's idle: they turn the spine, the chest,
## the hood and the two sleeves.
## Each attack clip is named by its move (BossAnimator.MOVE_CLIPS: the data's `move` plays the clip of that name):
## - `mimic_combo`, the slash: the hero's swing: a coil back, the cut across, the follow-through; a combo's later
##   swings cycle its active part once per swing (BossAvatar.clip_time);
## - `mimic_shots`, the shot: the hero's aim and shot, a kick on each volley;
## - `card_cast`, the cast: a card raised overhead ("sigil" glowing up through the windup), thrown down on the strike;
## - dash: the hero's dash: a low lean forward, the cloak trailing ("trail"; NemesisAvatar plays it while the sim
##   says it dashes).
## Model frame: +X the front, +Z its right. A turn about Z pitches a bone's top back (+) or forward (-); a turn about
## X spreads a sleeve out (the left +, the right -). Presentation only.

const SPINE := &"spine"
const CHEST := &"chest"
const HEAD := &"head"
const ARM_L := &"upper_arm_L"
const ARM_R := &"upper_arm_R"
const X := Vector3(1, 0, 0)
const UP := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)
const FWD := Vector3(1, 0, 0)
const B := BossClip.BODY
const IO := BossClip.IN_OUT
const IN3 := BossClip.IN3
const IN := BossClip.IN
const OUT := BossClip.OUT
const OUT3 := BossClip.OUT3
const BACK := BossClip.BACK
const LIN := BossClip.LINEAR
const S := BossClip.SETTLE
## The clips the library holds (tests check each is there).
const NAMES: Array[StringName] = [
	&"idle",
	&"walk",
	&"mimic_combo",
	&"mimic_shots",
	&"card_cast",
	&"shadow_cross",
	&"shadow_return",
	&"crown_recall",
	&"dash",
	&"shielded",
	&"flinch",
	&"stagger",
	&"roar",
	&"rise",
	&"death",
]

static var _lib := {}


static func library() -> Dictionary:
	if _lib.is_empty():
		var idle := BossClip.new(&"idle", true)
		idle.turn(B, Z, [[0, 0.05], [0.5, -0.03, IO], [1, 0.05, IO]])
		idle.shift(B, UP, [[0, 0], [0.25, 0.04, IO], [0.5, 0, IO], [0.75, 0.04, IO], [1, 0, IO]])
		var walk := BossClip.new(&"walk", true)
		walk.shift(B, UP, [[0, 0], [0.25, 0.08, OUT], [0.5, 0, IN], [0.75, 0.08, OUT], [1, 0, IN]])
		walk.turn(B, Z, [[0, -0.22], [1, -0.22]])
		walk.turn(B, UP, [[0, 0.08], [0.5, -0.08, IO], [1, 0.08, IO]])
		_lib[&"mimic_combo"] = _slash()
		_lib[&"mimic_shots"] = _shoot()
		_lib[&"card_cast"] = _cast()
		_lib[&"shadow_cross"] = _severance()
		_lib[&"shadow_return"] = _return_cast()
		_lib[&"crown_recall"] = _broken_crown()
		_lib[&"dash"] = _dash()
		for c: BossClip in [idle, walk] + _reactions():
			_lib[c.name] = c
		BossClip.loosen(_lib, 0.0, 1.25)  # The wind-up, the recoil, the idle sway
	return _lib


static func _slash() -> BossClip:
	var c := BossClip.new(&"mimic_combo")  # the slash
	c.turn(B, UP, [[0, 0], [0.42, 0.75, BACK], [0.5, -0.85, IN3], [0.62, -0.7, OUT, S], [1, 0]])
	c.shift(B, FWD, [[0, 0], [0.42, -0.12], [0.5, 0.35, IN3], [0.62, 0.3], [1, 0]])
	c.turn(B, Z, [[0, 0], [0.42, 0.1], [0.5, -0.2, IN3], [0.62, -0.15], [1, 0]])
	return c


static func _shoot() -> BossClip:
	var c := BossClip.new(&"mimic_shots")  # the shot
	c.turn(B, Z, [[0, 0], [0.42, -0.08, IO], [0.5, 0.12, OUT3], [0.58, -0.04, OUT, S], [1, 0]])
	c.shift(B, FWD, [[0, 0], [0.5, -0.12, OUT3], [0.62, 0.0, IO], [1, 0]])
	return c


static func _cast() -> BossClip:
	var c := BossClip.new(&"card_cast")  # the cast
	c.shift(B, UP, [[0, 0], [0.42, 0.22, BACK], [0.5, -0.05, IN3], [0.62, 0.0], [1, 0]])
	c.stretch(B, [[0, 0], [0.42, 0.12, BACK], [0.5, -0.1, IN3], [0.62, 0.0, OUT, S], [1, 0]])
	c.turn(B, Z, [[0, 0], [0.42, 0.18], [0.5, -0.25, IN3], [0.62, -0.1], [1, 0]])
	c.param(&"sigil", [[0, 0], [0.42, 1.0, IN], [0.5, 1.0], [0.62, 0.0, OUT], [1, 0]])
	return c


static func _severance() -> BossClip:
	var c := BossClip.new(&"shadow_cross")
	c.turn(B, UP, [[0, 0], [0.35, 0.96, BACK], [0.5, -1.02, IN3], [0.65, -0.5, OUT], [1, 0]])
	c.shift(B, FWD, [[0, 0], [0.36, -0.2], [0.5, 0.39, IN3], [1, 0, IO]])
	c.param(&"sigil", [[0, 0], [0.26, 0.75, IN], [0.5, 1.0], [0.64, 0.0, OUT], [1, 0]])
	return c


static func _return_cast() -> BossClip:
	var c := BossClip.new(&"shadow_return")
	c.shift(B, UP, [[0, 0], [0.32, 0.38, BACK], [0.45, 0.36], [0.5, 0.0, IN3], [1, 0]])
	c.turn(B, Z, [[0, 0], [0.32, 0.23, IO], [0.5, -0.3, IN3], [0.7, -0.1, OUT], [1, 0]])
	c.param(&"sigil", [[0, 0], [0.24, 1.0, IN], [0.5, 1.0], [0.75, 0.0, OUT], [1, 0]])
	return c


static func _broken_crown() -> BossClip:
	var c := BossClip.new(&"crown_recall")
	c.turn(B, UP, [[0, 0], [0.33, 0.58, BACK], [0.5, -0.5, IN3], [0.65, 0.18, OUT], [1, 0, IO]])
	c.shift(B, UP, [[0, 0], [0.35, -0.11, IO], [0.5, 0.28, OUT], [0.65, 0.15], [1, 0, IO]])
	c.param(&"sigil", [[0, 0], [0.4, 0.7, IN], [0.5, 1.0], [0.65, 0.55], [1, 0, OUT]])
	return c


static func _dash() -> BossClip:
	var c := BossClip.new(&"dash")
	c.turn(B, Z, [[0, 0], [0.15, -0.55, OUT3], [0.8, -0.5], [1, 0, IO]])
	c.shift(B, UP, [[0, 0], [0.15, -0.15, OUT3], [0.8, -0.12], [1, 0, IO]])
	c.stretch(B, [[0, 0], [0.15, -0.12, OUT3], [0.8, -0.1], [1, 0, IO]])
	c.param(&"trail", [[0, 0], [0.2, 1.0, OUT], [0.72, 1.0], [1, 0]])
	return c


## The shared reactions: shielded, flinch (the hit), stagger, roar, rise, death.
static func _reactions() -> Array[BossClip]:
	# Braced: bowed over its guard, the hood kept up.
	var shielded := BossClip.new(&"shielded")
	shielded.turn(SPINE, Z, [[0, 0], [0.7, -0.2, BACK], [1, -0.16]])
	shielded.turn(HEAD, Z, [[0, 0], [0.7, 0.14, BACK], [1, 0.12]])
	var flinch := BossClip.new(&"flinch")
	flinch.turn(B, Z, [[0, 0], [0.15, 0.18, OUT3], [0.5, -0.03, IO, S], [1, 0]])
	flinch.shift(B, FWD, [[0, 0], [0.15, -0.16, OUT3], [1, 0]])
	# Knocked back and left reeling, the hood hanging a little (the roar plays over it and throws the hood up).
	var stagger := BossClip.new(&"stagger")
	stagger.turn(CHEST, Z, [[0, 0], [0.1, 0.25, OUT3], [0.4, 0.12], [1, 0.12]])
	stagger.turn(HEAD, Z, [[0, 0], [0.1, 0.15, OUT3], [0.4, -0.1], [1, -0.1]])
	stagger.param(&"daze", [[0, 0], [0.3, 0.3], [0.6, 1], [1, 1]])
	# Reared back, the hood thrown up, the sleeves flung wide.
	var roar := BossClip.new(&"roar")
	roar.turn(CHEST, Z, [[0, 0], [0.36, 0.32, BACK], [0.85, 0.28], [1, 0]])
	roar.turn(HEAD, Z, [[0, 0], [0.36, 0.34, BACK], [0.85, 0.3], [1, 0]])
	roar.turn_pair(ARM_L, ARM_R, X, [[0, 0], [0.36, 0.45, BACK], [0.85, 0.4], [1, 0]], true)
	roar.param(&"tremble", [[0, 0], [0.34, 0], [0.38, 1, LIN], [0.8, 0.8], [0.9, 0], [1, 0]])
	var rise := BossClip.new(&"rise")
	rise.shift(B, UP, [[0, -0.5], [0.5, -0.4], [0.7, 0.1, OUT], [0.8, -0.02, OUT, S], [1, 0]])
	rise.stretch(B, [[0, -0.2], [0.5, -0.15], [0.7, 0.08, OUT], [1, 0]])
	var death := BossClip.new(&"death")
	death.shift(B, UP, [[0, 0], [0.15, 0.08], [0.55, -0.4, IN], [0.84, -0.45], [1, -3.0, IN]])
	death.turn(B, Z, [[0, 0], [0.55, -0.5, IN], [1, -0.55]])
	return [shielded, flinch, stagger, roar, rise, death]
