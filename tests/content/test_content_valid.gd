extends GutTest


func test_all_data_validates() -> void:
	var repo := ContentRepository.load_all()
	assert_gt(repo.paths.size(), 0, "the scanner found data")
	for i in repo.errors():
		fail_test("%s: %s (%s)" % [i.path, i.message, i.code])
	assert_eq(repo.count(&"player"), 1)
	assert_eq(repo.count(&"biomes"), 5)  # v0.7.5 NB1: Frozen Shore; NB2: Starfall
	assert_eq(repo.count(&"credits"), 1)
	assert_eq(repo.count(&"utility"), 2, "bubble and blink")


## A release build skips the first-load check; the next debug load of the same root still makes it.
func test_only_a_debug_build_checks_the_content_at_the_first_load() -> void:
	var root := "res://data/credits"
	ContentRepository._checked_roots.erase(root)
	assert_gt(ContentRepository.load_all(root, false).paths.size(), 0)
	assert_false(ContentRepository._checked_roots.has(root), "a release load skips the check")
	ContentRepository.load_all(root, true)
	assert_true(ContentRepository._checked_roots.has(root), "a debug load checks it")
	ContentRepository._checked_roots.erase(root)


func test_manifest_hash_is_stable_across_loads() -> void:
	var a := ContentRepository.load_all().manifest_hash()
	var b := ContentRepository.load_all().manifest_hash()
	assert_eq(a.length(), 64)
	assert_eq(a, b)


func test_player_compiles_to_ticks() -> void:
	var def: PlayerDefinition = ContentRepository.load_all().get_def(&"player", &"runner")
	var t := ContentCompiler.compile_player(def)
	assert_eq(t.dash_ticks, 9, "0.15 s at 60 Hz")
	assert_eq(
		t.dash_cooldown_ticks,
		600,
		'10 s at 60 Hz (v0.9.5 CB, owner: "dash will have a 10s cooldown")'
	)
	assert_almost_eq(t.move_speed, 0.1, 1e-9, "6 m/s is 0.1 m per tick")


func test_compiled_player_matches_the_kernel_starting_values() -> void:
	# The golden and smoke worlds use PlayerTable.starting_values(); the data must agree with it.
	var def: PlayerDefinition = ContentRepository.load_all().get_def(&"player", &"runner")
	var a := ContentCompiler.compile_player(def)
	var b := PlayerTable.starting_values()
	for prop in a.get_property_list():
		var crit: bool = prop["name"] in ["crit_chance_permille", "crit_mult_permille"]
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and prop["name"] != "combo" and not crit:
			assert_eq(a.get(prop["name"]), b.get(prop["name"]), prop["name"])
	# v0.4.0 BS: the data's crit (5 %, x1.5); the kernel worlds never crit, so their goldens keep their hashes.
	assert_eq([a.crit_chance_permille, a.crit_mult_permille], [50, 1500], "the run's base crit")
	assert_eq(b.crit_chance_permille, 0, "kernel worlds never crit")
	assert_eq(a.combo.size(), b.combo.size(), "combo steps")
	for k in mini(a.combo.size(), b.combo.size()):
		var x := a.combo[k].to_array()
		var y := b.combo[k].to_array()
		for j in x.size():
			if x[j] is float:
				assert_almost_eq(x[j], y[j], 1e-6, "combo[%d] field %d" % [k, j])
			else:
				assert_eq(x[j], y[j], "combo[%d] field %d" % [k, j])


func test_the_combo_compiles_to_the_four_slashes() -> void:
	# v0.3.0 L11: the data's four steps in ticks (the starting-value table in FOUR_SLASHES.md).
	var def: PlayerDefinition = ContentRepository.load_all().get_def(&"player", &"runner")
	var c := ContentCompiler.compile_player(def).combo
	var got := []
	for s in c:
		got.append(
			[s.motion, s.ticks, s.active_tick, s.half_arc, s.damage, s.hitstop_ticks, s.sweep_ticks]
		)
	assert_eq(
		got,
		[
			[SwingStep.Motion.SLASH_RIGHT_TO_LEFT, 13, 2, 683, 10, 3, 5],
			[SwingStep.Motion.SLASH_LEFT_TO_RIGHT, 14, 3, 683, 10, 3, 5],
			[SwingStep.Motion.THRUST, 16, 4, 228, 12, 3, 4],
			[SwingStep.Motion.SPIN, 25, 7, 2048, 24, 5, 9],
		]
	)


func test_the_run_validates_and_catches_bad_values() -> void:
	var repo := ContentRepository.load_all()
	# v0.9.0 FV: five_floors, and the v0.8.0 shape kept for old saves
	assert_eq(repo.count(&"run"), 2, "two run definitions (v0.3.0 B; v0.9.0 FV)")
	assert_eq(repo.get_def(&"run", RunSaver.RUN_ID).validate().size(), 0)
	var def: RunDefinition = (load("res://data/run/three_floors.tres") as RunDefinition).duplicate()
	assert_eq(def.validate().size(), 0)
	def.floors = 0
	def.biomes = []
	def.boss_hp_per_floor = -0.1
	def.enemy_hp_floor_permille = PackedInt32Array([1000, 900])
	def.heal_between_floors = 1.5
	var codes := []
	for i in def.validate():
		codes.append(String(i.code))
	assert_has(codes, "not_positive", "floors must be > 0")
	assert_has(codes, "missing", "biomes can't be empty")
	assert_has(codes, "negative", "scaling can't be negative")
	assert_has(codes, "table_order", "the per-floor HP table never falls (v0.4.0 SC)")
	assert_has(codes, "range", "the heal is a share of max HP")


## v0.7.0 audit A-15: the content schemas (what validation accepts) and the compiler's name-to-enum maps (what it
## can compile) name the same enemy behaviours, boss ids and boss moves, so a schema entry the compiler lacks fails
## here instead of crashing the floor that first compiles it.
func test_the_schemas_and_the_compiler_name_the_same_ids() -> void:
	var pairs := [
		["enemy behaviours", BehaviourSchemas.SCHEMAS.keys(), ContentCompiler.ENEMY_KINDS.keys()],
		["boss ids", Array(BossSchemas.KINDS), ContentCompiler.BOSS_KINDS.keys()],
		["boss moves", BossSchemas.MOVES.keys(), ContentCompiler.BOSS_MOVES.keys()],
	]
	for p: Array in pairs:
		var schema: Array = p[1].map(func(k: Variant) -> String: return String(k))
		var compiler: Array = p[2].map(func(k: Variant) -> String: return String(k))
		schema.sort()
		compiler.sort()
		assert_eq(schema, compiler, p[0])
		assert_gt(schema.size(), 0, p[0])
