extends GutTest
## v0.8.0 BP (owner O27, O38; PLAN step BP): boss damage set by hits to kill the base hero at loop 1 (the data's
## damage: small orbs and shots 4-5 hits, medium strikes 3-4, big attacks 2; the floor and loop factors scale it on
## top), a punish window after every big attack (no follow-up, a 0.6-0.9 s recovery), faster javelins and jumps, and
## one or two slow readable attacks kept per boss. The evidence table: docs/roadmap/v0.8.0/evidence/BOSS_PACE.md.

## The attacks with no hit class of their own: the meltdown's burning ground (a hazard). v0.8.0 N2 (owner O27, D36
## superseded): The Fallen's attacks are classed too (its own hits outside its mimic windows).
## v0.9.5 BH4: the Tidecaller's crossing wave is one too (a hazard the owner set at 15 damage, seven hits: chip damage).
## The Fallen's two remembered carriers name a death recap line only (no damage of their own, no class).
## v0.10.5 O3: and the Prism's Shattered Kneel (she is down: it never hits).
## And the Clockwork Judge's Time Wave (a cast: it slows the weapon and deals no damage).
const UNCLASSED := [
	&"meltdown",
	&"crossing_wave",
	&"fallen_riptide",
	&"fallen_shade",
	&"prism_kneel",
	&"time_wave",
	&"mirror_ward",
	&"whole_ward",
]
## Damage here is per projectile, well tick or beam tick. The last entry is
## the first failed anchor timer. Repeat penalties are verified in the fight.
const HEART_HITS := {
	&"cosmic_pulse": [&"small", 14],
	&"gravitational_wells": [&"small", 17],
	&"oblivion_ray": [&"big", 24],
	&"orbital_barrage": [&"medium", 23],
	&"accretion_disk": [&"small", 13],
	&"consumption": [&"big", 18],
}
## Per boss, the slow readable attacks BP left as they were: [id, telegraph seconds].
const KEPT_SLOW := {
	&"heart_of_the_abyss":
	[
		[&"cosmic_pulse", 1.05],
		[&"gravitational_wells", 1.5],
		[&"oblivion_ray", 1.5],
		[&"orbital_barrage", 1.25],
		[&"accretion_disk", 1.2],
		[&"consumption", 1.0]
	],
	&"gatekeeper": [[&"rock_rings", 0.8], [&"shock_lanes", 2.0]],  # v0.11.0 F5: 2.0 s (was 1.35), it still locks 0.55 s
	&"warlord": [[&"shield_wall", 0.8], [&"spear_lines", 1.6]],
	&"brood_mother": [[&"egg_storm", 1.6], [&"burrow", 1.0]],
	&"hive_lens": [[&"prism_spiral", 0.9], [&"gaze", 0.8]],
	# The Shockwave is 2.0 s since it needs cover: the hero runs to a boulder through its telegraph
	&"siege_engine": [[&"turret_cross", 0.9], [&"mortar_grid", 1.6], [&"shockwave", 2.0]],
	&"foundry": [[&"slag_fountain", 1.0], [&"molten_flood", 1.6]],
	&"colossus": [[&"spike_chase", 0.9], [&"fist_combo", 0.8]],
	&"prism": [[&"cross_ring", 1.0]],
	&"tidecaller": [[&"ring_stream", 0.8], [&"undertow", 1.6]],  # v0.9.0 NB1: built at BP's pace
	&"twin_wardens": [[&"crossfire", 1.2], [&"chain_sweep", 1.6]],  # v0.9.0 NB2: built at BP's pace
	&"clockwork_judge": [[&"gear_spiral", 0.8], [&"verdict", 1.6]],  # v0.9.0 NB3: built at BP's pace
	&"lantern_shade": [[&"wisp_bloom", 0.8], [&"snuff", 1.6]],  # v0.9.0 NB4: built at BP's pace
	# Playable 090 timings in docs/art/COMBAT_090.md. The seed includes 0.75 s to escape.
	&"graftheart": [[&"thorn_lance", 1.05], [&"seed_snare", 4.15]],
	&"tollmaster": [[&"mallet_drop", 1.05], [&"resonance", 3.5]],
	&"silk_leviathan": [[&"cargo_rain", 1.28], [&"mooring", 6.45]],
}
## Per boss, the attacks BP sped up: [id, telegraph seconds before BP, after].
## v0.9.5 BH5 (HC1): the Colossus Leap Slam is 0.55 s now (was 0.7).
const SPED_UP := {
	&"gatekeeper":
	[[&"fist_slam", 1.6, 1.1], [&"fist_slam_2", 1.6, 1.1], [&"fist_slam_3", 1.6, 1.1]],
	# The owner found the charge "too predictable and too slow": 0.6 s, locked its last 0.4 s, and it bursts
	&"warlord": [[&"lunge_dash", 1.4, 0.6, 0.4]],
	&"brood_mother": [[&"leap", 1.6, 1.0], [&"leap_chain", 1.4, 1.0], [&"pounce_chain", 1.2, 0.95]],
	&"hive_lens": [[&"dive", 1.4, 1.0], [&"focus_beam", 1.6, 1.5], [&"focus_beam_3", 1.6, 1.5]],
	&"siege_engine": [[&"rail", 1.5, 1.1], [&"rail_3", 1.5, 1.1]],
	&"foundry":
	[[&"vent_blast", 0.8, 0.6], [&"bomb_launch", 1.0, 0.7], [&"bomb_launch_3", 1.0, 0.7]],
	&"colossus":
	[[&"leap_slam", 0.9, 0.55], [&"leap_slam_2", 0.9, 0.55], [&"boulder_throw", 1.0, 0.75]],
}


func _bodies(repo: ContentRepository) -> Array[BossDefinition]:
	var out: Array[BossDefinition] = []
	for d: BossDefinition in repo.all_of(&"bosses"):
		out.append(d)
	for id: StringName in [&"colossus", &"prism", &"nemesis"]:
		out.append(repo.get_def(&"final_bosses", id))
	return out


func _hp(repo: ContentRepository) -> int:
	return (repo.get_def(&"player", &"runner") as PlayerDefinition).hp


func test_every_boss_hit_kills_the_base_hero_in_its_class_hits() -> void:
	var repo := ContentRepository.load_all()
	var hp := _hp(repo)
	assert_eq(hp, 100, "the base hero (data/player/runner.tres)")
	var seen := 0
	for def in _bodies(repo):
		for atk in def.attacks:
			var where := "%s %s" % [def.id, atk.id]
			if UNCLASSED.has(atk.id):
				assert_eq(atk.hit_class, &"", where + ": no class of its own")
				continue
			assert_true(BossSchemas.HIT_CLASSES.has(atk.hit_class), where + ": classed")
			if def.id == &"heart_of_the_abyss":
				assert_eq([atk.hit_class, atk.damage], HEART_HITS.get(atk.id, []), where)
				seen += 1
				continue
			var band: Array = BossSchemas.HIT_CLASSES.get(atk.hit_class, [0, 0])
			var n := BossSchemas.hits_to_kill(hp, atk.damage)
			assert_between(
				n, int(band[0]), int(band[1]), "%s: %d hits (%s)" % [where, n, atk.hit_class]
			)
			if atk.orb_damage > 0:
				var orbs := BossSchemas.hits_to_kill(hp, atk.orb_damage)
				assert_between(orbs, 4, 5, where + ": its orbs are small hits")
			seen += 1
	assert_eq(
		seen,
		# NB1: Tidecaller 7; NB2: Twin Wardens 5; NB3: Judge 6; NB4: Shade 8; BH2: +1; O3: facet_lances; v0.11.0 O5: +6
		146,  # 144 plus Gatekeeper's unshielded rings and one-time Stone Spikes.
		"every classed attack of the fourteen floor bosses and the three Hollow Crown bodies"
	)


func test_gatekeeper_second_phase_keeps_existing_hit_strengths() -> void:
	var boss: BossDefinition = ContentRepository.load_all().get_def(&"bosses", &"gatekeeper")
	for ids in [
		[&"rock_rings_open", &"rock_rings_4"], [&"shock_lanes_brace", &"shock_lanes_follow"]
	]:
		var variant := boss.attack(ids[0])
		var original := boss.attack(ids[1])
		assert_eq(variant.hit_class, original.hit_class)
		assert_eq(variant.damage, original.damage)
		assert_eq(variant.cause_key, original.cause_key)


func test_loop_scaling_still_applies_on_top() -> void:
	var repo := ContentRepository.load_all()
	var run := RunState.start(7, ContentCompiler.compile_run(repo.get_def(&"run", RunSaver.RUN_ID)))
	run.floor_index = 2
	var base := ContentCompiler.compile_bosses(repo)
	var one := ContentCompiler.compile_bosses(repo)
	run.scale_bosses(one)
	run.loop = 2
	var two := ContentCompiler.compile_bosses(repo)
	run.scale_bosses(two)
	for b in base.size():
		for k in base[b].attacks.size():
			var a0 := base[b].attacks[k]
			var a1 := one[b].attacks[k]
			var a2 := two[b].attacks[k]
			if a0.move == BossAttackTable.Move.ABYSS_CONSUMPTION:
				assert_eq(
					[a1.damage, a2.damage], [18, 18], "the first missed timer stays recoverable"
				)
				continue
			# v0.9.0 FV: +10 % a floor (was +20 %), the loop's ×1.2 on top
			assert_eq(a1.damage, a0.damage * 1100 / 1000, "%s floor 2: ×1.1" % a0.id)
			assert_eq(a2.damage, a0.damage * 1320 / 1000, "%s loop 2: ×1.2 more (O11)" % a0.id)
			assert_eq(a2.orb_damage, a0.orb_damage * 1320 / 1000, "%s: its orbs too" % a0.id)


func test_a_big_attack_is_followed_by_its_punish_window() -> void:
	var repo := ContentRepository.load_all()
	var bigs := 0
	for def in _bodies(repo):
		var t := ContentCompiler.compile_boss(def, repo)
		for k in def.attacks.size():
			var atk := def.attacks[k]
			if atk.hit_class != &"big":
				continue
			bigs += 1
			var where := "%s %s" % [def.id, atk.id]
			assert_eq(String(atk.follow_up), "", where + ": no follow-up skips the window")
			if def.id == &"heart_of_the_abyss":
				var rupture := atk.id == &"consumption"
				assert_false(atk.opens_weak_point, "the director handles vulnerability")
				assert_eq(t.attacks[k].recover_ticks, 300 if rupture else 150, where)
				if rupture:
					assert_eq(AbyssState.WEAK_PM, 1500)
				else:
					assert_eq(atk.id, &"oblivion_ray")
				continue
			assert_true(atk.opens_weak_point, where + ": its window opens the weak point")
			var rec := t.attacks[k].recover_ticks
			assert_between(rec, BossSchemas.PUNISH_MIN_TICKS, BossSchemas.PUNISH_MAX_TICKS, where)
	assert_eq(
		bigs,
		24,  # Includes the Heart's beam recovery and rupture.
		(
			"N2: the Colossus's leap_slam_3, The Fallen's three card casts; NB1: the Shell Slam;"
			+ " NB2: the Shield Bash; NB3: the Gavel Slam; NB4: the Lantern Sweep;"
			+ " v0.11.0 O5: the Wardens' Charge and Ground Slam; the Brood Mother's Leap Chain and"
			+ " two Burrows are medium (no beat hit over 40 % of the hero's HP)"
		)
	)


func test_the_javelins_come_and_go_faster() -> void:
	var repo := ContentRepository.load_all()
	var def: BossDefinition = repo.get_def(&"bosses", &"warlord")
	var t := ContentCompiler.compile_boss(def, repo)
	for id: StringName in [&"javelin_fan", &"javelin_fan_fast"]:
		var atk := t.attacks[t.attack_index(id)]
		assert_eq(
			atk.windup_ticks,
			36,
			"%s winds up 0.6 s (BH2, B2: every hard-spell telegraph >= 0.55 s)" % id
		)
		assert_eq(atk.recall_ticks, 30, "%s: stuck 0.5 s before they fly back (was 1.0)" % id)
	var fan: BulletPatternDefinition = repo.get_def(&"bullet_patterns", &"warlord_javelin_fan")
	var fast: BulletPatternDefinition = repo.get_def(
		&"bullet_patterns", &"warlord_javelin_fan_fast"
	)
	assert_almost_eq(fan.speed_mps, 6.5, 0.001, "out and back at 6.5 m/s (was 4.5)")
	assert_almost_eq(fast.speed_mps, 7.0, 0.001, "phase 3: 7.0 m/s (was 5.0), the slow-shot cap")
	assert_almost_eq(
		fan.wave_gap_seconds, 0.3, 0.001, "BH2 (B2): the second fan 0.3 s after the first"
	)
	assert_almost_eq(fast.wave_gap_seconds, 0.3, 0.001)
	assert_eq([fan.waves, fast.waves], [2, 2], "BH2: a leading fan, then one aimed at you")


func test_each_boss_is_faster_in_places_and_keeps_slow_readable_attacks() -> void:
	var repo := ContentRepository.load_all()
	for def in _bodies(repo):
		if def.id == &"nemesis":
			continue
		assert_true(KEPT_SLOW.has(def.id), String(def.id))
		for pair: Array in KEPT_SLOW.get(def.id, []):
			var atk := def.attack(pair[0])
			assert_almost_eq(atk.telegraph_seconds, float(pair[1]), 0.001, "%s kept" % pair[0])
		for row: Array in SPED_UP.get(def.id, []):
			var atk := def.attack(row[0])
			assert_lt(float(row[2]), float(row[1]), String(row[0]))
			assert_almost_eq(atk.telegraph_seconds, float(row[2]), 0.001, "%s sped up" % row[0])
			if atk.lock_seconds > 0.0:  # owner N15 "Track, then lock 0.8 s" (the Colossus's 0.5): the lock stays
				var lock := 0.5 if def.id == &"colossus" else 0.8
				assert_almost_eq(
					atk.lock_seconds,
					float(row[3]) if row.size() > 3 else lock,  # A row's own lock when it has one
					0.001,
					"%s keeps its dodge window" % row[0]
				)


func test_bad_hit_classes_and_windows_are_errors() -> void:
	var d := (load("res://data/bosses/warlord.tres") as BossDefinition).duplicate(true)
	assert_eq(d.validate(), [])
	d.attack(&"shield_bash").hit_class = &"huge"
	assert_has(_codes(d), &"range", "an unknown class")
	d.attack(&"shield_bash").hit_class = &"medium"
	d.attack(&"lunge_dash").follow_up = &"shield_bash"
	assert_has(_codes(d), &"punish", "a big attack can't chain past its window")
	d.attack(&"lunge_dash").follow_up = &""
	d.attack(&"lunge_dash").recovery_seconds = 0.5
	assert_has(_codes(d), &"punish", "a window of 0.3 s is too short")
	d.attack(&"lunge_dash").recovery_seconds = 1.3
	d.attack(&"lunge_dash").orb_damage = 22
	assert_has(_codes(d), &"range", "orb_damage needs a pattern")
	d.attack(&"lunge_dash").orb_damage = 0
	assert_eq(d.validate(), [])


func _codes(d: BossDefinition) -> Array:
	return d.validate().map(func(v: ValidationIssue) -> StringName: return v.code)
