extends GutTest
## A "New: <enemy>" line announces only an enemy the profile has not met: the first run announces the floor's new
## kinds, and a second run in the same launch (the pause menu's Restart run) stays silent about the enemies the
## first one met. Driven through main.tscn with Input.parse_input_event only (TEST_MATRIX T-E2E).

const WATCH_FRAMES := 1500


## Pause -> Down (Build) -> Down (Restart run) -> Enter.
func _restart(e: E2e) -> void:
	await e.tap(KEY_ESCAPE)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.frames(3)
	await e.landed()


## Plays `WATCH_FRAMES` frames reading only: the name keys of the "New:" lines shown, and the name keys of every
## enemy kind seen on the floor that the Codex has unlocked by then.
func _watch(e: E2e) -> Dictionary:
	var announced := {}
	var met := {}
	var main := e.main
	for k in WATCH_FRAMES:
		await e.frames(1)
		var entry: PackedStringArray = main._hud.phase_hud.current_entry()
		if entry.size() == 2 and entry[0] == "HUD_NEW_ENEMY":
			announced[entry[1]] = true
		var r := main.driver.reader
		for i in range(1, r.actor_count()):
			var kind := r.actor_kind(i)
			var id := main.codex_catalog().enemy_of_kind(kind)
			if id != &"" and main.codex.is_unlocked(&"enemies", id):
				met[String(r.enemy_name_key(kind))] = true
	return {"announced": announced, "met": met}


func test_a_second_run_does_not_announce_an_enemy_the_first_met() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var first := await _watch(e)
	assert_gt(first["announced"].size(), 0, "the first run announces a new enemy")
	var shared := []
	for key: String in first["announced"]:
		if first["met"].has(key):
			shared.append(key)
	assert_gt(shared.size(), 0, "and met one of them (Codex-unlocked)")
	await _restart(e)
	assert_not_null(main.run, "the second run started")
	var second := await _watch(e)
	gut.p(
		(
			"first announced %s, met %s; second announced %s"
			% [
				str(first["announced"].keys()),
				str(first["met"].keys()),
				str(second["announced"].keys())
			]
		)
	)
	for key: String in second["announced"]:
		assert_false(first["met"].has(key), "%s was met in the first run: no line" % key)
