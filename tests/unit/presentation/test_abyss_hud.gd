extends GutTest

const S := AbyssState.Mode
var _locale := ""
var _calm := false
var _bar: BossBar
var _reader: WorldReader
var _w: World
var _i := -1
var _heart: AbyssState


func before_each() -> void:
	_locale = TranslationServer.get_locale()
	_calm = HudStyle.reduced_motion
	_bar = add_child_autofree(BossBar.new())
	_w = BossLab.world()
	_i = BossLab.ready_boss(_w, &"heart_of_the_abyss", Vector2(6, 0))
	_heart = _w.boss_fight.abyss
	_reader = WorldReader.new(_w)


func after_each() -> void:
	TranslationServer.set_locale(_locale)
	HudStyle.reduced_motion = _calm


func test_one_bar_counts_down_monotonically_through_both_breaks() -> void:
	var last := 1.0
	for hp in [100, 92, 70, 70, 52, 35, 35, 18, 1, 0]:
		var state := S.IDLE
		if hp in [70, 35]:
			AbyssAnchors.begin(_w, _i, _heart)
			state = S.CONSUME
		elif hp == 0:
			state = S.VICTORY
		_heart.phase = 2 if hp <= 35 else (1 if hp <= 70 else 0)
		_heart.shift(state, 300)
		_w.bosses.phase[BossAi.entry_of(_w, _i)] = _heart.phase
		_w.actors.hp[_i] = _w.actors.max_hp[_i] * hp / 100
		_bar.sync(_reader)
		assert_true(_bar.visible)
		assert_eq(_bar.boss_name(), tr("BOSS_HEART_OF_THE_ABYSS"))
		assert_eq(_bar.phase_text(), "")
		assert_false(_bar.get_node("PhaseLine").visible)
		assert_eq(_bar.shield_pips(), 0)
		assert_almost_eq(_bar.hp_fraction(), hp / 100.0, 0.001)
		for k in 6:
			_bar.hp_bar()._process(1.0 / 60)
			assert_lte(_bar.shown_fraction(), last)
			last = _bar.shown_fraction()
	_w.actors.dead[_i] = 1
	_bar.sync(_reader)
	assert_false(_bar.visible)
	assert_false(_bar.heart_active)
	assert_true(_bar.get_node("PhaseLine").visible)


func test_countdown_counts_detachments_not_only_arrivals() -> void:
	for calm in [false, true]:
		HudStyle.reduced_motion = calm
		for phase in 2:
			_heart.phase = phase
			AbyssAnchors.begin(_w, _i, _heart)
			_heart.remaining = 175
			_heart.broken = 8
			_bar.sync(_reader)
			var cue := _bar.heart
			assert_true(cue.visible)
			assert_true(cue.glyph.visible)
			assert_true(cue.urgent)
			assert_eq(cue.tally.text, "1/%d" % (phase + 2))
			assert_eq(_bar.tone(), BossBarTones.ABSORB)
			var paused := cue.timer.text
			for k in 5:
				_bar._process(0.1)
				_bar.sync(_reader)
			assert_eq(cue.timer.text, paused)
			_heart.remaining = 1
			_heart.broken = 10 if phase == 0 else 11
			_heart.consumed = 8
			_bar.sync(_reader)
			assert_false(cue.timer.visible, "the last good dash stops the clock")
			assert_false(cue.glyph.visible)
			assert_eq(cue.instruction.text, tr(&"UI_ABYSS_FALL"))
			assert_eq(cue.tally.text, "2/2" if phase == 0 else "3/3")
			_heart.shift(S.RUPTURE, 300)
			_heart.exposed = 300
			_bar.sync(_reader)
			assert_eq(_bar.tone(), BossBarTones.VULNERABLE)
			assert_eq(cue.instruction.text, tr(&"UI_ABYSS_OPEN"))
			assert_false(cue.tally.visible)
			assert_true(cue.timer.visible)
			_heart.exposed = 0


func test_translated_live_action_and_controller_bindings_fit() -> void:
	_heart.phase = 1
	AbyssAnchors.begin(_w, _i, _heart)
	_heart.remaining = 901
	var cue := _bar.heart
	for locale in ["en", "es"]:
		TranslationServer.set_locale(locale)
		for device in ["", "Xbox Controller", "Wireless Controller"]:
			cue.pad_active = device != ""
			cue.joy_name = device
			_bar.sync(_reader)
			assert_eq(cue.instruction.text, tr(&"UI_ABYSS_BREAK"))
			assert_eq(cue.timer.text, "15.1 s" if locale == "en" else "15,1 s")
			var expected := InteractPrompt.glyph_spec(&"dash", device != "", device)
			assert_eq(cue.glyph.spec, expected)
			assert_lte(cue._used, BossBar.BAR.x)
			assert_gt(_bar.bottom(), _bar.position.y + cue.position.y + cue.size.y)
			assert_lt(cue.glyph.position.x + cue.glyph.size.x, cue.instruction.position.x)
			assert_lt(cue.instruction.position.x + cue.instruction.size.x, cue.tally.position.x)
			assert_lt(cue.tally.position.x + cue.tally.size.x, cue.timer.position.x)
		var h := _reader.abyss()
		h["retry_remaining"] = 60
		cue.sync(h, BossBar.BAR.x)
		assert_eq(cue.instruction.text, tr(&"UI_ABYSS_RETRY"))
		assert_lte(cue._used, BossBar.BAR.x)


func test_victory_skip_uses_the_action_and_first_clear_gets_the_fragment() -> void:
	var prompt := InteractPromptHud.new()
	add_child_autofree(prompt)
	for first in [true, false]:
		_heart.first_clear = first
		_heart.shift(S.VICTORY, 180 if first else 75)
		_bar.sync(_reader)
		assert_false(_bar.can_skip_heart)
		assert_false(_bar.heart.visible)
		_heart.age = _heart.burst_tick()
		_bar.sync(_reader)
		assert_true(_bar.can_skip_heart)
		prompt.sync(_reader, _bar.can_skip_heart)
		assert_eq(prompt.prompt_text(), tr(&"UI_SWAP_SKIP"))
		assert_eq(_bar.heart.visible, first)
		if first:
			assert_eq(_bar.heart.instruction.text, tr(&"UI_ABYSS_GIFT"))


func test_continue_inside_the_heart_keeps_the_objective_clear() -> void:
	var hud := Hud.new()
	add_child_autofree(hud)
	AbyssAnchors.begin(_w, _i, _heart)
	var hints := OnboardingHints.new()
	add_child_autofree(hints)
	var store := HintStore.new(ProfileStore.new(""))
	hints.setup(store)
	hints.begin_floor(4, _reader)
	hud.sync(_reader)
	hud.show_floor(4, "BIOME_VOID", true, 0, 1, 0, &"", false)
	for pad in [false, true, false]:
		FloorHud.set_device(hud, pad)
		hud.sync(_reader)
		var cue := hud.boss_bar.heart
		assert_true(cue.is_visible_in_tree())
		assert_eq(hud.ability_squares.pad_active, pad)
		assert_eq(cue.pad_active, pad)
		assert_eq(cue.glyph.spec, InteractPrompt.glyph_spec(&"dash", pad, cue.joy_name))
		assert_eq(hud.interact._prompt.pad_active, pad)
		assert_false(hud.phase_hud.visible)
		assert_false(hud.floor_card_showing())
		assert_false(hud.overrun_hud.visible)
		assert_false(hints.showing())
		assert_true(store.due(&"codex"))
	hints.set_covered(true)
	hints.set_covered(false)
	assert_true(store.due(&"codex"))
	_w.actors.dead[_i] = 1
	hints.observe(_reader)
	assert_eq(hints.current_id(), &"codex")
	assert_true(hints.showing())
	assert_false(store.due(&"codex"))


func test_defense_reports_intact_and_required_without_showing_an_early_dash() -> void:
	for code in ["en", "es"]:
		TranslationServer.set_locale(code)
		_heart.cycle = 2
		AbyssSiege.begin(_w, _heart)
		_heart.shattered = 1 << AbyssSiege.point(_heart, 3)
		_bar.sync(_reader)
		var cue := _bar.heart
		assert_true(cue.visible)
		assert_false(cue.tally.visible)
		assert_eq(cue.detail.text, tr(&"UI_PILLAR_KEEP") % [3, 3])
		assert_true(cue.compass.visible)
		assert_eq(cue._warning, 1 << AbyssSiege.point(_heart, 0))
		assert_false(cue.glyph.visible)
		assert_true(cue.urgent)
		var side := AbyssSiege.point(_heart, 0)
		assert_eq(cue.instruction.text, tr(BossBar.HeartObjective.TARGET[side]))
		assert_true(cue.timer.visible)
		assert_lte(cue._used, BossBar.BAR.x)
		_heart.trial = AbyssState.Trial.COLLAPSE
		_bar.sync(_reader)
		assert_false(cue.tally.visible)
		assert_false(cue.timer.visible)
		assert_false(cue.compass.visible)
		assert_eq(cue.instruction.text, tr(&"UI_ABYSS_SWALLOWED"))


func test_intro_teaches_defense_before_dashing_and_clears_on_the_game_clock() -> void:
	for code in ["en", "es"]:
		TranslationServer.set_locale(code)
		_heart.cycle = 1
		_heart.clock = 0
		_heart.shift(S.RISE, 90)
		_bar.sync(_reader)
		var cue := _bar.heart
		assert_true(cue.visible)
		assert_eq(cue.instruction.text, tr("UI_ABYSS_BRIEF"))
		assert_eq(cue.detail.text, tr("UI_ABYSS_PLAN"))
		assert_false(cue.detail.text.contains("UI_"))
		assert_true(cue.detail.visible)
		assert_false(cue.glyph.visible)
		assert_lte(cue._used, BossBar.BAR.x)
		_heart.shift(S.IDLE, 54)
		_heart.clock = 240
		_bar.sync(_reader)
		assert_false(cue.detail.visible)
		assert_eq(cue.instruction.text, tr("UI_ABYSS_EVADE"))
		_heart.cycle = 0
		_heart.shift(S.RISE, 90)
		_heart.clock = 0
		_bar.sync(_reader)
		assert_false(cue.visible)


func test_each_target_matches_its_screen_corner_and_switches_without_stale_warning() -> void:
	AbyssSiege.begin(_w, _heart)
	var cue := _bar.heart
	var info := _reader.abyss()
	for code in ["en", "es"]:
		TranslationServer.set_locale(code)
		for index in 4:
			var corner := MinimapView.turn(info.anchors[index] - info.center)
			var expected := "UI_PILLAR_"
			expected += "N" if corner.y < 0 else "S"
			expected += "E" if corner.x > 0 else "W"
			info.defense_side = index
			info.warning_left = 155
			cue.sync(info, BossBar.BAR.x)
			assert_eq(cue._warning, 1 << index)
			assert_true(cue.timer.visible)
			assert_true(cue.detail.visible)
			assert_false(cue.glyph.visible)
			assert_eq(cue.instruction.text, tr(expected))
			assert_ne(cue.instruction.text, expected)
			assert_lte(cue._used, BossBar.BAR.x)
			info.warning_left = 0
			cue.sync(info, BossBar.BAR.x)
			assert_false(cue.timer.visible)
			assert_eq(cue._warning, 1 << index)
	# Finish through the siege director so it retires the wave and hands
	# control to the core mechanic exactly as a successful defense would.
	_heart.cursor = 3
	_heart.age = _heart.length
	AbyssSiege.resolve(_w, _heart)
	_bar.sync(_reader)
	assert_eq(_heart.state, S.CONSUME)
	assert_false(cue.detail.visible)
	assert_false(cue.compass.visible)
	assert_true(cue.glyph.visible)


func test_combined_clock_and_following_lane_fit_in_both_languages() -> void:
	AbyssWaves.begin(_w, _heart)
	for code in ["en", "es"]:
		TranslationServer.set_locale(code)
		for index in 4:
			_heart.lane = index
			_heart.defense_ticks = 60
			_bar.sync(_reader)
			var cue := _bar.heart
			assert_eq(cue.timer.text, "44.0 s" if code == "en" else "44,0 s")
			assert_eq(cue.instruction.text, tr(BossBar.HeartObjective.TARGET[index]))
			assert_true(cue.detail.text.contains(tr("UI_PILLAR_KEEP") % [4, 2]))
			assert_false(cue.detail.text.contains("UI_"))
			assert_lte(cue._used, BossBar.BAR.x)
			assert_false(cue.glyph.visible)


func test_earned_repeat_pick_shows_during_short_victory() -> void:
	_heart.first_clear = false
	_heart.shift(S.VICTORY, 75)
	var info := _reader.abyss()
	info.bonus_pick = true
	for locale in ["en", "es"]:
		TranslationServer.set_locale(locale)
		_bar.heart.sync(info, 600.0)
		assert_true(_bar.heart.visible)
		assert_eq(_bar.heart.instruction.text, tr(&"UI_ABYSS_BONUS"))
		assert_string_contains(_bar.heart.instruction.text, "+1")
		assert_false(_bar.heart.glyph.visible)


func test_hidden_rift_still_shows_its_bearing_and_reserved_count_until_release() -> void:
	AbyssWaves.begin(_w, _heart)
	var cue := _bar.heart
	for code in ["en", "es"]:
		TranslationServer.set_locale(code)
		for i in 4:
			_heart.hunter_bearing = i * 1024
			_heart.hunter_mask = (1 << (i + 1)) - 1
			_heart.defense_ticks = AbyssWaves.TELL - 1
			_bar.sync(_reader)
			var delta := AbyssHunters.mouth(_heart) - _heart.center
			assert_eq(cue._bearing, MinimapView.turn(delta).normalized())
			assert_true(cue.flank.visible)
			assert_eq(cue._hunters, i + 1)
			assert_lte(cue._used, BossBar.BAR.x)
			assert_lt(cue.timer.get_rect().end.x, cue.flank.position.x)
			_heart.defense_ticks += 1
			_bar.sync(_reader)
			assert_false(cue.flank.visible)
			assert_eq(cue._hunters, 0)
	_heart.defense_ticks = AbyssWaves.DURATION
	AbyssAnchors.begin(_w, _i, _heart)
	_heart.hunter_since = _heart.defense_ticks
	_heart.hunter_mask = 3
	for code in ["en", "es"]:
		TranslationServer.set_locale(code)
		for device in ["", "Xbox Controller", "Wireless Controller"]:
			cue.pad_active = device != ""
			cue.joy_name = device
			_bar.sync(_reader)
			assert_eq(cue._hunters, 2)
			assert_true(cue.glyph.visible)
			assert_lte(cue._used, BossBar.BAR.x)
			assert_lt(cue.timer.get_rect().end.x, cue.flank.position.x)


func test_surge_displays_both_bearings_and_reservations_then_clears_the_pair() -> void:
	AbyssWaves.begin(_w, _heart)
	_heart.defense_ticks = 300
	AbyssHunters.warn(_w, _heart)
	var cue := _bar.heart
	for locale in ["en", "es"]:
		TranslationServer.set_locale(locale)
		for side in 4:
			_heart.lane = side
			_bar.sync(_reader)
			assert_eq(cue._hunters, 3)
			assert_eq(cue._second_count, 2)
			assert_eq(cue.flank.size, Vector2(52.0, 32.0))
			assert_lte(cue.flank.get_rect().end.y, BossBar.HeartObjective.TALL)
			assert_lt(cue._bearing.dot(cue._second_bearing), 0.0)
			assert_lte(cue._used, BossBar.BAR.x)
			assert_lt(cue.timer.get_rect().end.x, cue.flank.position.x)
	_heart.defense_ticks += AbyssWaves.TELL
	_bar.sync(_reader)
	assert_false(cue.flank.visible)
	assert_eq(cue._second_count, 0)


func test_long_dash_binding_keeps_all_crystal_and_rift_cues_inside_the_bar() -> void:
	TranslationServer.set_locale("es")
	AbyssWaves.begin(_w, _heart)
	_heart.defense_ticks = AbyssWaves.DURATION
	AbyssAnchors.begin(_w, _i, _heart)
	_heart.hunter_since = _heart.defense_ticks
	_heart.hunter_mask = 3
	var cue := _bar.heart
	cue.pad_active = false
	var normal := cue.glyph.custom_minimum_size
	cue.glyph.custom_minimum_size.x = 156
	_bar.sync(_reader)
	assert_lte(cue._used, BossBar.BAR.x)
	assert_lt(cue.glyph.get_rect().end.x, cue.instruction.position.x)
	assert_lte(cue.instruction.get_rect().end.x, BossBar.BAR.x)
	assert_lt(cue.instruction.get_rect().end.y, cue.timer.position.y)
	assert_lt(cue.tally.get_rect().end.x, cue.timer.position.x)
	assert_lt(cue.timer.get_rect().end.x, cue.flank.position.x)
	assert_gte(cue.size.y, cue.flank.get_rect().end.y)
	cue.glyph.custom_minimum_size = normal
	cue.pad_active = true
	cue.joy_name = "Xbox Controller"
	_bar.sync(_reader)
	assert_eq(cue.size.y, BossBar.HeartObjective.TALL)
	assert_lte(cue._used, BossBar.BAR.x)


func test_last_shell_has_an_action_cue_and_no_false_timer() -> void:
	_heart.defense_ticks = AbyssWaves.DURATION
	_heart.exposed = 540
	_heart.shift(S.RUPTURE, 540)
	for locale in ["en", "es"]:
		TranslationServer.set_locale(locale)
		_heart.cycle = 2
		_bar.sync(_reader)
		assert_true(_bar.heart.timer.visible)
		assert_eq(_bar.heart.instruction.text, tr(&"UI_ABYSS_OPEN"))
		_heart.cycle = 3
		_bar.sync(_reader)
		assert_false(_bar.heart.timer.visible)
		assert_eq(_bar.heart.instruction.text, tr(&"UI_ABYSS_FINISH"))
