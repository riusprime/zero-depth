extends BossAvatar
## One skinned GLB per guardian. The clip follows the named attack, because multiple
## attacks can share a simulation move and have different anticipation and recovery.

const PROFILES := {
	WorldReader.KIND_GRAFTHEART:
	[&"boss_graftheart", &"calyx", Vector3(0.71, 2.15, 0), Color("ffac51"), 2.3],
	WorldReader.KIND_TOLLMASTER:
	[&"boss_tollmaster", &"spire", Vector3(0.41, 2.67, 0), Color("ffbc57"), 2.85],
	WorldReader.KIND_SILK_LEVIATHAN:
	[&"boss_silk_leviathan", &"mask", Vector3(1.37, 2.11, 0), Color("44e8ed"), 2.55],
}

const COUNTER_CASTS := [&"seed_snare", &"resonance", &"mooring"]

var _profile: Array
var _attack := &""


func _init(kind: int) -> void:
	_profile = PROFILES[kind]


func model_id() -> StringName:
	return _profile[0]


func _weak_bone() -> StringName:
	return _profile[1]


func _weak_point_at() -> Vector3:
	return _profile[2]


func _accent() -> Color:
	return _profile[3]


func _idle_seconds() -> float:
	return _profile[4]


func _walk_speed() -> float:
	return 2.0


func _stride() -> float:
	return 2.7


func sync(reader: WorldReader, i: int) -> void:
	_attack = reader.boss_attack_id(i)
	super.sync(reader, i)


func _action_clip(by_move: StringName) -> StringName:
	if _attack in COUNTER_CASTS:
		return StringName(String(_attack) + BossAnimator.SHIELDED_SUFFIX)
	return _attack if _attack != &"" else by_move


func _owner_plays() -> Dictionary:
	# Later attacks reuse the rig's own five-lane gestures or bell strike.
	# BossAnimator maps the gesture to each attack's windup, strike and recovery.
	var plays := {}
	match model_id():
		&"boss_graftheart":
			plays[&"root_bloom"] = {"anim": &"root_fork"}
		&"boss_tollmaster":
			plays[&"bell_peal"] = {"anim": &"resonance"}
		&"boss_silk_leviathan":
			plays[&"silk_chord"] = {"anim": &"crosswind"}
	# These casts include the shield pose. A second hold would mask the moving limbs.
	for cast in COUNTER_CASTS:
		plays[StringName(String(cast) + BossAnimator.SHIELDED_SUFFIX)] = {"anim": cast}
	return plays


## Layer the thrust on the flower and its branches. The authored clip still
## owns the body and all four planted feet. The core follows the posed calyx.
func _pose_rig(_dt: float) -> void:
	if model_id() != &"boss_graftheart" or _dying or ViewPrefs.reduced_motion:
		return
	var t := float(_state_ticks) + clampf(_since_sync * 60.0, 0.0, 0.999)
	var lean := _graftheart_lean(t)
	if is_zero_approx(lean):
		return
	poser.shift(&"calyx", Vector3(0.19 * lean, -0.07 * lean, 0))
	poser.turn(&"calyx", Vector3.BACK, -0.22 * lean)
	poser.turn(&"crest", Vector3.BACK, 0.12 * lean)
	poser.turn(&"branch_L", Vector3.UP, 0.16 * lean)
	poser.turn(&"branch_R", Vector3.UP, -0.16 * lean)


func _graftheart_lean(t: float) -> float:
	var tk := _attack_ticks
	match _state:
		WorldReader.STATE_WINDUP:
			# Gather, then drive through the last part of the warning.
			var progress := t / maxf(1.0, tk.x)
			return -0.36 * smoothstep(0.0, 0.55, progress) + 1.36 * smoothstep(0.7, 1.0, progress)
		WorldReader.STATE_ACTIVE:
			return 1.0 - 0.5 * smoothstep(0.0, maxf(1.0, tk.y), t)
		WorldReader.STATE_RECOVER:
			return 0.5 * (1.0 - smoothstep(0.0, maxf(1.0, tk.z), t))
		WorldReader.STATE_STAGGERED:
			# A seed catches the thrust. Snap back before sagging over the pin.
			var recoil := 1.0 - 2.15 * smoothstep(0.0, 8.0, t)
			var droop := 0.52 * (1.0 - smoothstep(100.0, 148.0, t))
			return lerpf(recoil, droop, smoothstep(8.0, 32.0, t))
	return 0.0
