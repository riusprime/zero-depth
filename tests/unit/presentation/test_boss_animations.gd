extends GutTest
## v0.8.0 BA (owner O6: "the animations they do are a shit … we have to work on animations"; Q4: code clips now,
## the owner's replace them): the boss models' keyframed clips. A clip samples its keys with their eases, wraps when
## it loops, and drops its overshoots under reduced motion; an attack's clip time is driven by the sim's attack phase,
## so the strike pose is the pose on the attack's first active tick (and on each later marker's tick), read from a
## real world through WorldReader; every boss has a clip for each move its data uses (data/bosses/*.tres), the
## shielded hold for its shielded ones, and the common ones (idle, walk, flinch, stagger, roar, rise, death), and its
## clips only move bones its model has; each attack changes the silhouette; attacks crossfade; the owner's own
## AnimationPlayer clip replaces the code clip of the same name; the outline and X-ray twin are unchanged and no shader
## changes; reduced motion keeps the poses but no tremble or overshoot. Presentation only: nothing is written back.

const DT := 1.0 / 60.0
## Clips that end on a held pose rather than at rest.
## v0.8.0 BS1: the Warlord's recall holds its pull while the javelins fly back (BossAvatar._recall).
const HELD_ENDS: Array[StringName] = [&"shielded", &"stagger", &"death", &"recall"]

var classes := {
	&"gatekeeper": GatekeeperAvatar,
	&"warlord": WarlordAvatar,
	&"brood_mother": BroodMotherAvatar,
	&"hive_lens": HiveLensAvatar,
	&"siege_engine": SiegeEngineAvatar,
	&"foundry": FoundryAvatar,
}


func after_each() -> void:
	BossModels.dir = BossModels.DIR
	ViewPrefs.reduced_motion = false


func _avatar(cls: Variant) -> BossAvatar:
	var a: BossAvatar = cls.new()
	a.setup()
	add_child_autofree(a)
	a.set_process(false)
	return a


func _drive(a: BossAvatar, s: Dictionary, frames: int, t0: int = 0) -> void:
	for t in frames:
		var d := s.duplicate()
		d["tick"] = t0 + t + 1
		if not d.has("pos"):
			d["pos"] = Vector2.ZERO
		if s.has("count_ticks"):
			d["state_ticks"] = t
		a.apply_state(d)
		a.advance(DT)


func _defs() -> Dictionary:
	var out := {}
	for id: StringName in classes:
		out[id] = load("res://data/bosses/%s.tres" % id)
	return out


func test_a_clip_samples_its_keys_with_their_eases_and_loops_wrap() -> void:
	var c := BossClip.new(&"t")
	c.turn(&"a", Vector3.BACK, [[0, 0], [0.5, 1.0, BossClip.LINEAR], [1, 0, BossClip.IN_OUT]])
	assert_almost_eq(c.value(0, 0.0), 0.0, 1e-5)
	assert_almost_eq(c.value(0, 0.25), 0.5, 1e-5, "linear between keys")
	assert_almost_eq(c.value(0, 0.5), 1.0, 1e-5, "on the key")
	assert_almost_eq(c.value(0, 0.75), 0.5, 1e-5, "smoothstep at its middle")
	assert_almost_eq(c.value(0, 0.6), 1.0 - BossClip.ease_of(BossClip.IN_OUT, 0.2), 1e-5)
	assert_almost_eq(c.value(0, 2.0), 0.0, 1e-5, "a clip that doesn't loop clamps")
	var l := BossClip.new(&"l", true)
	l.param(&"p", [[0, 0], [0.5, 2.0, BossClip.LINEAR], [1, 0, BossClip.LINEAR]])
	assert_almost_eq(l.value(0, 1.25), 1.0, 1e-5, "a loop wraps")
	assert_almost_eq(l.value(0, -0.25), 1.0, 1e-5)
	assert_gt(BossClip.ease_of(BossClip.BACK, 0.8), 1.0, "BACK overshoots")
	assert_lt(
		BossClip.ease_of(BossClip.IN3, 0.5), BossClip.ease_of(BossClip.IN, 0.5), "IN3 is later"
	)


func test_reduced_motion_skips_overshoot_keys_and_back_eases() -> void:
	var c := BossClip.new(&"t")
	c.turn(
		&"a",
		Vector3.BACK,
		[[0, 0], [0.5, 1.0, BossClip.IN3], [0.6, 1.4, BossClip.OUT3, BossClip.SETTLE], [1, 1.0]]
	)
	assert_almost_eq(c.value(0, 0.6), 1.4, 1e-5, "the overshoot plays")
	assert_almost_eq(c.value(0, 0.6, true), 1.0, 1e-5, "reduced motion: no overshoot")
	assert_almost_eq(c.value(0, 0.5, true), 1.0, 1e-5, "the strike pose itself is kept")
	assert_lte(BossClip.ease_of(BossClip.BACK, 0.8, true), 1.0, "BACK settles without overshooting")


func test_every_boss_has_every_clip_its_moves_need() -> void:
	var defs := _defs()
	for id: StringName in classes:
		var def: Resource = defs[id]
		var a := _avatar(classes[id])
		var lib := a.animator.clips
		for name: StringName in BossAnimator.COMMON:
			assert_true(lib.has(name), "%s has its %s clip" % [id, name])
		var moves := 0
		for atk: Resource in def.get("attacks"):
			var move := StringName(atk.get("move"))
			if move == &"remembered":
				continue  # A carrier of The Fallen's remembered mechanics' recap line, never picked: no clip
			moves += 1
			assert_true(lib.has(move), "%s: %s (%s) has its clip" % [id, atk.get("id"), move])
			if atk.get("shielded"):
				var v := StringName(String(move) + BossAnimator.SHIELDED_SUFFIX)
				assert_true(
					lib.has(v) or lib.has(&"shielded"), "%s: %s has a shielded pose" % [id, move]
				)
			# The sim's move number plays that same clip.
			var by_number := BossAnimator.MOVE_CLIPS.values().has(move)
			assert_true(by_number, "%s: %s is a sim move" % [id, move])
		assert_gt(moves, 4, "%s: its attacks were read" % id)


func test_the_clips_only_move_bones_the_model_has_and_attack_clips_end_at_rest() -> void:
	for id: StringName in classes:
		var a := _avatar(classes[id])
		for c: BossClip in a.animator.clips.values():
			for k in c.track_count():
				var target := c.targets[k]
				if target == BossClip.BODY or c.channels[k] == BossClip.PARAM:
					continue
				assert_true(a.poser.has_bone(target), "%s %s: bone %s" % [id, c.name, target])
			if c.loop or HELD_ENDS.has(c.name):
				continue
			for k in c.track_count():
				assert_almost_eq(
					c.value(k, 1.0),
					0.0,
					0.001,
					"%s %s %s ends at rest" % [id, c.name, c.targets[k]]
				)


## The pose's distance from rest: the most any bone turned (radians), plus how far the body moved (metres) and
## its squash, plus the largest parameter.
func _pose_size(a: BossAvatar) -> float:
	var most := 0.0
	for k in a.skeleton.get_bone_count():
		var rest := a.skeleton.get_bone_rest(k)
		var q := a.skeleton.get_bone_pose_rotation(k)
		most = maxf(most, q.angle_to(rest.basis.get_rotation_quaternion()))
		most = maxf(most, a.skeleton.get_bone_pose_position(k).distance_to(rest.origin) * 2.0)
	most = maxf(most, a.pivot.position.length() * 2.0)
	most = maxf(most, a.pivot.rotation.length())
	for v: float in a.animator.params.values():
		most = maxf(most, absf(v) * 0.6)
	return most


func test_each_attack_reads_as_a_big_change_at_its_anticipation_and_its_strike() -> void:
	ViewPrefs.reduced_motion = true  # no tremble: what is measured is the pose
	var defs := _defs()
	for id: StringName in classes:
		var seen := {}
		for atk: Resource in defs[id].get("attacks"):
			var move := StringName(atk.get("move"))
			if seen.has(move):
				continue
			seen[move] = true
			var number: int = BossAnimator.MOVE_CLIPS.find_key(move)
			for st: Array in [[WorldReader.STATE_WINDUP, 0.9], [WorldReader.STATE_ACTIVE, 0.0]]:
				var a := _avatar(classes[id])
				var s := {"state": WorldReader.STATE_WINDUP, "move": number, "windup": 0.9}
				_drive(a, s, 12)
				if st[0] == WorldReader.STATE_ACTIVE:
					_drive(a, {"state": WorldReader.STATE_ACTIVE, "move": number}, 1, 12)
				assert_gt(_pose_size(a), 0.3, "%s %s: a big pose (state %d)" % [id, move, st[0]])


## Steps a real world with boss `id` running attack `attack_id` against a still player, syncing the avatar every tick
## (as ActorViews does), and returns per tick [state, state ticks, the clip time, the clip's strike, its hold].
func _run_attack(id: StringName, attack_id: StringName, ticks: int) -> Array:
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, id, w.player_pos() + Vector2(4, 0))
	var reader := WorldReader.new(w)
	var a := _avatar(classes[id])
	a.sync(reader, i)
	a.advance(DT)
	BossLab.start(w, i, attack_id)
	var out := []
	for t in ticks:
		w.step(InputFrame.new())
		a.sync(reader, i)
		a.advance(DT)
		var c := a.animator.action_clip()
		(
			out
			. append(
				[
					reader.actor_state(i),
					reader.actor_state_ticks(i),
					a.animator.action_time(),
					c.strike if c != null else -1.0,
					c.hold if c != null else -1.0,
					reader.boss_attack_ticks(i),
				]
			)
		)
	return out


func test_the_strike_pose_lands_on_the_first_active_tick_read_from_the_sim() -> void:
	for pick: Array in [
		[&"gatekeeper", &"fist_slam"],
		[&"warlord", &"shield_bash"],
		[&"brood_mother", &"brood"],
		[&"hive_lens", &"lens_flare"],
		[&"siege_engine", &"shockwave"],
		[&"foundry", &"vent_blast"],
	]:
		var rows := _run_attack(pick[0], pick[1], 200)
		var last_windup := -1.0
		var struck := false
		for r: Array in rows:
			if r[0] == WorldReader.STATE_WINDUP:
				last_windup = r[2]
				assert_lt(r[2], r[3], "%s: the windup stays before the strike" % pick[1])
			elif r[0] == WorldReader.STATE_ACTIVE and r[1] == 0 and not struck:
				struck = true
				assert_almost_eq(
					r[2], r[3], 1e-5, "%s: the strike pose on the active tick" % pick[1]
				)
				assert_gt(
					last_windup, r[3] * 0.97, "%s: the anticipation filled the windup" % pick[1]
				)
				var tk: Vector4i = r[5]
				assert_gt(tk.x, 0, "the reader gives the windup ticks")
			elif r[0] == WorldReader.STATE_RECOVER and struck:
				assert_gte(r[2], r[4] - 1e-5, "%s: the recovery follows the hold" % pick[1])
		assert_true(struck, "%s %s struck" % pick)


## v0.8.0 BP (owner O27): the sped-up attacks animate on the sim's faster ticks: the reader gives the new windup and
## the strike pose lands on its first active tick (no view timer of its own).
func test_the_sped_up_attacks_animate_on_the_sims_faster_ticks() -> void:
	for pick: Array in [
		[&"warlord", &"javelin_fan", 36],  # v0.9.5 BH2: 0.6 s
		[&"warlord", &"lunge_dash", 36],  # its faster charge: 0.6 s
		[&"brood_mother", &"leap", 60],
		[&"hive_lens", &"dive", 60],
		[&"siege_engine", &"rail", 66],
		[&"foundry", &"bomb_launch", 42],
		[&"gatekeeper", &"fist_slam", 66],
	]:
		var struck := false
		for r: Array in _run_attack(pick[0], pick[1], 200):
			if r[0] == WorldReader.STATE_ACTIVE and r[1] == 0 and not struck:
				struck = true
				assert_eq((r[5] as Vector4i).x, int(pick[2]), "%s: the sim's new windup" % pick[1])
				assert_almost_eq(r[2], r[3], 1e-5, "%s: the strike pose on its tick" % pick[1])
		assert_true(struck, "%s %s struck" % [pick[0], pick[1]])


func test_each_marker_of_a_marks_attack_strikes_on_its_own_tick() -> void:
	var rows := _run_attack(&"gatekeeper", &"fist_slam_3", 200)
	var strikes := 0
	var gap := 0
	var struck_at := {}
	for r: Array in rows:
		if r[0] == WorldReader.STATE_RECOVER:
			break  # the first attack only
		if r[0] != WorldReader.STATE_ACTIVE:
			continue
		var tk: Vector4i = r[5]
		gap = tk.w
		if gap > 0 and r[1] % gap == 0:
			# A hit on the player holds the sim a few ticks (hitstop): count each marker's tick once.
			if not struck_at.has(r[1]):
				struck_at[r[1]] = true
				strikes += 1
			assert_almost_eq(r[2], r[3], 1e-5, "marker %d: the slam lands on its tick" % strikes)
		elif gap > 0 and r[1] % gap == gap / 2:
			assert_gt(r[2], r[3], "between markers it heaves up again")
	assert_gt(gap, 0, "three markers are a gap apart")
	assert_eq(strikes, 3, "one slam per marker")


func test_a_new_attack_crossfades_from_the_last() -> void:
	var a := _avatar(GatekeeperAvatar)
	_drive(
		a, {"state": WorldReader.STATE_WINDUP, "move": WorldReader.MOVE_MARKS, "windup": 0.9}, 20
	)
	assert_eq(a.animator.action_clip().name, &"marks")
	assert_almost_eq(a.animator.action_weight(), 1.0, 0.001)
	_drive(
		a, {"state": WorldReader.STATE_WINDUP, "move": WorldReader.MOVE_SWEEP, "windup": 0.1}, 2, 20
	)
	assert_eq(a.animator.action_clip().name, &"sweep", "the new attack's clip")
	assert_eq(a.animator.slot_clip[BossAnimator.PREV].name, &"marks", "the last one fading out")
	assert_between(a.animator.slot_w[BossAnimator.PREV], 0.1, 0.9)
	assert_between(a.animator.action_weight(), 0.1, 0.9, "the new one fading in")
	_drive(a, {"state": WorldReader.STATE_MOVE}, 30, 22)
	assert_lt(a.animator.action_weight(), 0.01, "and out when it is over")


func test_shielded_attacks_use_their_variant_or_the_shielded_hold() -> void:
	var g := _avatar(GatekeeperAvatar)
	_drive(
		g,
		{
			"state": WorldReader.STATE_WINDUP,
			"move": WorldReader.MOVE_PATTERN,
			"windup": 0.9,
			"shielded": true
		},
		30
	)
	assert_eq(g.animator.action_clip().name, &"pattern_shielded", "the Rock Rings curl it up")
	assert_eq(g.animator.slot_w[BossAnimator.SHIELD], 0.0, "no hold on top of its own variant")
	var w := _avatar(WarlordAvatar)
	_drive(
		w,
		{
			"state": WorldReader.STATE_WINDUP,
			"move": WorldReader.MOVE_PATTERN,
			"windup": 0.9,
			"shielded": true
		},
		30
	)
	assert_eq(w.animator.action_clip().name, &"pattern")
	assert_gt(
		w.animator.slot_w[BossAnimator.SHIELD], 0.9, "the Shield Wall braces behind its shield"
	)
	# The recovery keeps the attack's clip though the sim's shield is down by then.
	_drive(g, {"state": WorldReader.STATE_RECOVER, "move": WorldReader.MOVE_PATTERN}, 5, 30)
	assert_eq(g.animator.action_clip().name, &"pattern_shielded")
	_check_gatekeeper_brace(false)
	_check_gatekeeper_brace(true)


func _check_gatekeeper_brace(break_pillar: bool) -> void:
	var w := JudgeLab.world(3)
	var i := BossLab.ready_boss(w, &"gatekeeper", Vector2(5, 0))
	var aid := w.actors.ids[i]
	var table := BossAi.table_of(w, i)
	w.actors.set_pos(0, Vector2(-2, 0))
	w.actors.hp[i] = table.phase_threshold[1] * w.actors.max_hp[i] / 1000 - 1
	w.step(InputFrame.new())
	BossLab.through_gate(w, aid)
	# Hold the target still without hit stop. A quake pillar in the lane
	# interrupts the travelling spikes and replaces recovery with a stagger.
	w.actors.invuln[0] = 900
	BossQuake.drop(w, aid)
	if break_pillar:
		BossSignatures.add_pillar(
			w, aid, Vector2(1, 0), table.quake.half_m, BossQuake.UNTIL - w.tick
		)
	var reader := WorldReader.new(w)
	var g := _avatar(GatekeeperAvatar)
	var times := PackedFloat32Array()
	var holds := 0
	var strikes := 0
	var wrong_clips := 0
	var shields := 0
	var timing := reader.boss_attack_ticks(i)
	assert_eq(timing.x, 420)
	assert_gt(timing.y, 1, "the wave travels after the impact")
	assert_gt(timing.z, 0)
	for tick in timing.x + timing.y + timing.z:
		i = w.actors.index_of(aid)
		g.sync(reader, i)
		g.advance(DT)
		if reader.actor_state(i) == WorldReader.STATE_STAGGERED:
			assert_true(break_pillar)
			assert_false(reader.boss_shielded(i))
			continue
		var clip := g.animator.action_clip()
		if clip == null or clip.name != &"row_lanes_shielded":
			wrong_clips += 1
		if g.animator.slot_w[BossAnimator.SHIELD] > 0.0:
			holds += 1
		if reader.boss_shielded(i):
			shields += 1
		if reader.actor_state(i) == WorldReader.STATE_ACTIVE and reader.actor_state_ticks(i) == 0:
			strikes += 1
			assert_eq(tick, 420)
			assert_false(reader.boss_shielded(i))
		times.append(g.animator.action_time())
		w.step(InputFrame.new())
	assert_eq(wrong_clips, 0, "the dedicated clip spans the windup, strike and recovery")
	assert_eq(holds, 0, "the generic crossed arms never overlap the raised fist")
	assert_eq(shields, 420)
	assert_eq(strikes, 1)
	assert_almost_eq(times[387], BossClip.STRIKE * 387.0 / 420.0, 0.002)
	assert_almost_eq(times[420], BossClip.STRIKE, 0.00001)
	if break_pillar:
		assert_eq(BossQuake.stuns_of(w, aid), 1)
		assert_gt(
			g.animator.slot_w[BossAnimator.STAGGER], 0.9, "the broken pillar interrupts the slam"
		)
		assert_eq(g.animator.action_weight(), 0.0, "the brace fades out when staggered")
	else:
		assert_almost_eq(times[timing.x + timing.y], BossClip.HOLD_END, 0.00001)
		assert_gt(times[-1], 0.98, "the clip finishes the recovery")
	for k in range(1, times.size()):
		assert_gte(times[k], times[k - 1], "the clip never loops during the brace")


func test_the_gate_roars_the_intro_rises_with_the_bar_and_a_hit_flinches() -> void:
	for id: StringName in classes:
		var a := _avatar(classes[id])
		_drive(a, {"state": WorldReader.STATE_MOVE}, 5)
		_drive(a, {"state": WorldReader.STATE_GATE, "gate": 0.5}, 20, 5)
		assert_gt(a.animator.slot_w[BossAnimator.ROAR], 0.9, "%s roars at its phase gate" % id)
		assert_almost_eq(a.animator.slot_t[BossAnimator.ROAR], 0.5, 0.001, "with the gate")
		assert_gt(_pose_size(a), 0.3, "%s: a big roar" % id)
		var r := _avatar(classes[id])
		_drive(r, {"state": WorldReader.STATE_SPAWN, "intro": 0.5}, 60)
		assert_between(r.model.position.y, -2.4, -0.8, "%s rises with the boss bar" % id)
		assert_gt(r.animator.slot_w[BossAnimator.RISE], 0.9)
		_drive(r, {"state": WorldReader.STATE_MOVE}, 120, 60)
		assert_almost_eq(r.model.position.y, 0.0, 0.01, "%s up" % id)
		assert_eq(r.animator.slot_w[BossAnimator.RISE], 0.0, "%s: the flourish is over" % id)
		_drive(r, {"state": WorldReader.STATE_MOVE, "hp": 100}, 1, 180)
		_drive(r, {"state": WorldReader.STATE_MOVE, "hp": 90}, 3, 181)
		assert_gt(r.animator.slot_w[BossAnimator.FLINCH], 0.0, "%s flinches" % id)


func test_every_model_collapses_when_it_dies() -> void:
	for id: StringName in classes:
		var a := _avatar(classes[id])
		_drive(a, {"state": WorldReader.STATE_MOVE}, 5)
		var y := a.pivot.global_position.y
		assert_true(a.die(), "%s plays its death" % id)
		for t in int(BossAvatar.DEATH_SECONDS * 0.75 * 60.0) + 2:
			a.advance(DT)
		assert_almost_eq(a.death_amount(), 1.0, 0.01)
		assert_lt(a.pivot.global_position.y, y - 0.5, "%s has sunk away" % id)
	BossModels.dir = "res://tests/no_such_models/"
	assert_false(_avatar(GatekeeperAvatar).die(), "the code bodies still go at once")


func test_the_outline_is_unchanged_and_no_shader_changes() -> void:
	for id: StringName in classes:
		var a := _avatar(classes[id])
		var before := DamageFlashKeys.of(a)
		var m := a.body_materials[0]
		_drive(a, {"state": WorldReader.STATE_MOVE, "walk": true}, 10)
		for number: int in BossAnimator.MOVE_CLIPS:
			_drive(a, {"state": WorldReader.STATE_WINDUP, "move": number, "windup": 0.9}, 3)
			_drive(a, {"state": WorldReader.STATE_ACTIVE, "move": number}, 2)
		_drive(a, {"state": WorldReader.STATE_GATE, "gate": 0.4}, 5)
		_drive(a, {"state": WorldReader.STATE_STAGGERED, "hp": 5}, 5)
		a.die()
		for t in 30:
			a.advance(DT)
		assert_eq(DamageFlashKeys.of(a), before, "%s: no shader changed" % id)
		assert_eq(m.stencil_mode, BaseMaterial3D.STENCIL_MODE_DISABLED, "%s: no stencil" % id)
		assert_eq(
			a.find_children("XrayTwin", "MeshInstance3D", true, false).size(),
			0,
			"%s: no X-ray twin" % id
		)


func test_reduced_motion_keeps_the_poses_without_tremble_or_daze() -> void:
	var poses := {}
	for calm: bool in [false, true]:
		ViewPrefs.reduced_motion = calm
		var a := _avatar(GatekeeperAvatar)
		_drive(
			a,
			{"state": WorldReader.STATE_WINDUP, "move": WorldReader.MOVE_MARKS, "windup": 0.9},
			20
		)
		_drive(a, {"state": WorldReader.STATE_ACTIVE, "move": WorldReader.MOVE_MARKS}, 1, 20)
		var arm := a.skeleton.get_bone_pose_rotation(a.poser.index_of(&"arm_r"))
		poses[calm] = arm
		assert_gt(a.animator.param(&"tremble"), 0.5, "the strike trembles (calm: %s)" % calm)
		var off := a.pivot.position.distance_to(a.animator.body_shift)
		if calm:
			assert_almost_eq(off, 0.0, 1e-5, "reduced motion: no shake")
		_drive(a, {"state": WorldReader.STATE_STAGGERED}, 90, 21)
		if calm:
			assert_almost_eq(
				a.pivot.position.distance_to(a.animator.body_shift), 0.0, 1e-5, "no dazed sway"
			)
	assert_almost_eq(poses[true].angle_to(poses[false]), 0.0, 0.01, "the same strike pose")


func test_the_owners_clip_replaces_the_code_clip_of_the_same_name() -> void:
	var a := _avatar(WarlordAvatar)
	var head := a.poser.index_of(&"Head")
	var want := Quaternion(Vector3.UP, 0.8)
	var anim := Animation.new()
	anim.length = 2.0
	var tr := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(tr, NodePath("Skeleton3D:Head"))
	anim.rotation_track_insert_key(tr, 0.0, want)
	anim.rotation_track_insert_key(tr, 2.0, want)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle", anim)
	var player := AnimationPlayer.new()
	player.add_animation_library(&"", lib)
	add_child_autofree(player)
	assert_eq(a.animator.bind_owner(player, a.skeleton), 1, "the owner's idle is bound")
	assert_true(a.animator.owner_has(&"idle"))
	assert_false(player.active, "we sample it ourselves")
	_drive(a, {"state": WorldReader.STATE_MOVE}, 10)
	assert_almost_eq(
		a.skeleton.get_bone_pose_rotation(head).angle_to(want), 0.0, 0.01, "its pose, not ours"
	)
	# An attack's markers map the sim's phase onto the owner's timeline.
	var atk := Animation.new()
	atk.length = 3.0
	atk.add_marker(&"strike", 1.2)
	atk.add_marker(&"recover", 1.5)
	var c := BossClip.new(&"marks")
	assert_almost_eq(BossAnimator.owner_time(atk, c, c.strike * 0.5), 0.6, 1e-4, "windup half way")
	assert_almost_eq(BossAnimator.owner_time(atk, c, c.strike), 1.2, 1e-4, "the strike marker")
	assert_almost_eq(BossAnimator.owner_time(atk, c, c.hold), 1.5, 1e-4, "the recover marker")
	assert_almost_eq(BossAnimator.owner_time(atk, c, 1.0), 3.0, 1e-4, "the end")


func test_sync_reads_the_attack_timing_and_writes_nothing_back() -> void:
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, &"warlord", Vector2(0, 0))
	var reader := WorldReader.new(w)
	assert_eq(reader.boss_attack_ticks(i), Vector4i.ZERO, "no attack, no timing")
	BossLab.start(w, i, &"spear_lines")
	var atk := BossAi.attack_of(w, i)
	var tk := reader.boss_attack_ticks(i)
	assert_eq(tk.x, atk.windup_ticks)
	assert_eq(tk.y, atk.active_ticks)
	assert_eq(tk.z, atk.recover_ticks)
	assert_eq(tk.w, 0, "one strike")
	var a := _avatar(WarlordAvatar)
	var hash_before := w.state_hash()
	a.sync(reader, i)
	a.advance(DT)
	assert_eq(w.state_hash(), hash_before, "the avatar wrote nothing back")
	assert_eq(a.animator.action_clip().name, &"flood")


# --- v0.11.0 O16 (owner Q11: "right now the animation feels too stiff"; Q30: "all bosses") ------------------------


## Every boss library O16 loosened (the Twin Wardens were loosened by hand in O16a; the Tidecaller's and the Colossus's
## stances and moves are their files' animations, which gather and recoil in their own keys).
func _loose_libraries() -> Dictionary:
	return {
		&"gatekeeper": GatekeeperClips.library(),
		&"warlord": WarlordClips.library(),
		&"brood_mother": BroodMotherClips.library(),
		&"hive_lens": HiveLensClips.library(),
		&"siege_engine": SiegeEngineClips.library(),
		&"foundry": FoundryClips.library(),
		&"lantern_shade": LanternShadeClips.library(),
		&"clockwork_judge": ClockworkJudgeClips.library(),
		&"prism": PrismClips.library(),
		&"nemesis": NemesisClips.library(),
	}


func _is_attack(c: BossClip) -> bool:
	return (
		BossAnimator.MOVE_CLIPS.values().has(c.name)
		or (String(c.name).ends_with(BossAnimator.SHIELDED_SUFFIX) and c.name != &"shielded")
	)


func test_each_boss_gathers_before_its_wind_up_and_recoils_after_its_strike() -> void:
	for id: StringName in _loose_libraries():
		var lib: Dictionary = _loose_libraries()[id]
		var gathers := 0
		var recoils := 0
		for c: BossClip in lib.values():
			if not _is_attack(c):
				continue
			for k in c.track_count():
				if c.channels[k] == BossClip.PARAM:
					continue
				var s := c.first[k]
				var n := c.counts[k]
				for j in n:
					var q := s + j
					if (c.flags[q] & BossClip.SETTLE) == 0 or j == 0 or j == n - 1:
						continue
					var t := c.times[q]
					var v := c.values[q]
					if t < c.strike and j + 1 < n:
						# The gather: the other way from the pose it draws into, and gone with reduced motion.
						var pose := c.values[q + 1]
						if signf(v) == -signf(pose) and absf(v) <= absf(pose) * 0.5:
							gathers += 1
							var calm := c.value(k, t, true)
							assert_true(
								signf(calm) != signf(v) or absf(calm) < 1e-4,
								"%s %s: reduced motion skips the gather" % [id, c.name]
							)
					elif t > c.hold:
						var held := c.value(k, c.hold)
						if signf(v) == -signf(held):
							recoils += 1
							assert_true(
								signf(c.value(k, t, true)) != signf(v),
								"%s %s: reduced motion skips the recoil" % [id, c.name]
							)
				assert_almost_eq(
					c.value(k, 1.0), 0.0, 0.001, "%s %s: still ends at rest" % [id, c.name]
				)
		assert_gt(gathers, 0, "%s gathers before its wind-ups" % id)
		# The Prism floats: its beams hold to the end of the clip and its flick has no recovery room, so no recoil.
		if id != &"prism":
			assert_gt(recoils, 0, "%s recoils after its strikes" % id)


func test_each_boss_sways_when_idle_and_keeps_its_held_pose() -> void:
	for id: StringName in _loose_libraries():
		var idle: BossClip = _loose_libraries()[id][&"idle"]
		var most := 0.0
		for k in idle.track_count():
			if idle.channels[k] == BossClip.PARAM:
				continue
			for t: float in [0.25, 0.5, 0.75]:
				most = maxf(most, absf(idle.value(k, t) - idle.value(k, 0.0)))
		assert_gt(most, 0.04, "%s: a visible idle sway (%.3f)" % [id, most])
	# The Warlord's carried weapon stays carried: a held (constant) idle track keeps its value.
	var w: BossClip = WarlordClips.library()[&"idle"]
	for k in w.track_count():
		var s := w.first[k]
		var flat := true
		for j in w.counts[k]:
			flat = flat and is_equal_approx(w.values[s + j], w.values[s])
		if flat:
			assert_almost_eq(w.value(k, 0.3), w.values[s], 1e-5, "a held pose stays held")


func test_a_hit_makes_each_boss_flinch_and_reduced_motion_shrinks_it() -> void:
	for id: StringName in classes:
		var sizes := {}
		for calm: bool in [false, true]:
			ViewPrefs.reduced_motion = calm
			var a := _avatar(classes[id])
			_drive(a, {"state": WorldReader.STATE_MOVE, "hp": 100}, 1, 0)
			_drive(a, {"state": WorldReader.STATE_MOVE, "hp": 90}, 3, 1)
			var c: BossClip = a.animator.clips[&"flinch"]
			var biggest := 0.0
			for k in c.track_count():
				biggest = maxf(biggest, absf(c.value(k, 0.15)))
			sizes[calm] = a.animator.slot_w[BossAnimator.FLINCH] * biggest
			assert_gt(sizes[calm], 0.03, "%s flinches (calm: %s)" % [id, calm])
		assert_lt(sizes[true], sizes[false], "%s: reduced motion, a smaller flinch" % id)
	ViewPrefs.reduced_motion = false
