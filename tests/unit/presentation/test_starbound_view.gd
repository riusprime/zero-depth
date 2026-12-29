extends GutTest
## v0.10.5 W3-P10b (owner W7, "don't get crazy with visuals for explosions"): what the Starbound cards draw. V1:
## Detonation's burst is the hook blast tinted moon-blue (#8FB8E8), no particles, no flash; V2: at most 8 drawn a
## frame; V3: Arc Jump a thin moon-blue line, at most 16 a frame; Rising Edge, Echo Cast and Fervour only a count on
## the HUD's buff row. The pick: a Starbound card wears the owner's gold frame and back (no focused twin; the game's
## own focus look), its kind line and its stacks as the level badge.

var _repo: ContentRepository
var _density := "high"


func before_all() -> void:
	_repo = ContentRepository.load_all()


func before_each() -> void:
	_density = ViewPrefs.effects_density
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ViewPrefs.effects_density = _density


func _world() -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, _repo.get_def(&"build", &"blade"))
	t.crit_chance_permille = 0
	var w := World.new(7, t)
	w.dummy_speed = 0.0
	w.dummy_fire_period = 100000
	w.set_item_tables(ContentCompiler.compile_items(_repo))
	w.reward_table = ContentCompiler.compile_rewards(_repo.get_def(&"rewards", &"floor"))
	w.ability_tables = ContentCompiler.compile_abilities(_repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	w.starbound_tables = ContentCompiler.compile_starbound(_repo)
	w.loop = 2
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	return w


func _take(w: World, k: int, n: int = 1) -> void:
	for i in n:
		Offers.apply(w, Offers.starbound_code(k))


func _hit(w: World, id: int, amount: int) -> void:
	var pid := w.actors.ids[0]
	var i := w.actors.index_of(id)
	Damage.hit(
		w, i, amount, pid, pid, w.take_root(), SimEvent.TAG_MELEE, Vector2.ZERO, w.actors.pos(i)
	)


func test_the_burst_and_the_line_are_moon_blue_and_plain() -> void:
	for form in [AttackFormLooks.BURST, AttackFormLooks.BEAM]:
		var look := AttackFormView.sb_look(form)
		assert_eq(look["core"], AstralCardArt.STARBOUND_BLUE, "moon-blue")
		assert_eq(look["edge"], AstralCardArt.STARBOUND_BLUE)
		assert_eq((look["particles"] as Array).size(), 0, "no lingering particles")
		assert_false(bool(look["crit"]), "no flash")


func test_at_most_eight_bursts_and_sixteen_lines_drawn_a_frame() -> void:
	var w := _world()
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	var reader := WorldReader.new(w)
	var first := w.add_dummy(Vector2(2, 0), 0.3, 100)
	for k in 30:
		w.add_dummy(Vector2(2, 0), 0.3, 100)
	_take(w, Starbound.DETONATION, 5)
	_hit(w, first, 100)
	assert_eq(
		w.starbound_fx_kind.count(Starbound.FX_BURST), Starbound.BURSTS_PER_TICK, "the sim's 24"
	)
	view.sync(reader)
	assert_between(view.sb_bursts_drawn, 1, AttackFormView.SB_BURSTS_MAX, "V2: at most 8 drawn")
	var drawn := view.sb_bursts_drawn
	view.sync(reader)
	assert_eq(view.sb_bursts_drawn, drawn, "each burst once")
	var w2 := _world()
	var view2: AttackFormView = add_child_autofree(AttackFormView.new())
	var root := w2.add_dummy(Vector2(1, 0), 0.3, 1000000)
	for k in 24:
		w2.add_dummy(Vector2(1.5 + k * 1.5, 0), 0.3, 1000000)
	_take(w2, Starbound.ARC_JUMP, 30)
	_hit(w2, root, 100000)
	assert_eq(w2.starbound_fx_kind.count(Starbound.FX_JUMP), 24, "a chain of 24 jumps")
	view2.sync(WorldReader.new(w2))
	assert_eq(view2.sb_jumps_drawn, AttackFormView.SB_JUMPS_MAX, "V3: 16 lines drawn")


func test_the_buff_row_counts_rising_edge_echo_cast_and_fervour() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var row: StarboundHud = add_child_autofree(StarboundHud.new())
	row.sync(reader)
	for k in StarboundHud.SHOWN:
		assert_eq(row.count_text(k), "", "nothing held: empty")
	_take(w, Starbound.ECHO_CAST, 3)
	_take(w, Starbound.FERVOUR)
	row.sync(reader)
	assert_eq(row.count_text(WorldReader.STARBOUND_ECHO_CAST), "3", "Echo Cast: its stacks")
	assert_eq(row.count_text(WorldReader.STARBOUND_FERVOUR), "", "no kill yet")
	_hit(w, w.add_dummy(Vector2(2, 0), 0.3, 10), 100)
	_hit(w, w.add_dummy(Vector2(2, 0), 0.3, 10), 100)
	row.sync(reader)
	assert_eq(row.count_text(WorldReader.STARBOUND_FERVOUR), "2", "Fervour: the kills counted")


func test_a_starbound_card_wears_the_gold_frame_and_its_stacks() -> void:
	var w := _world()
	_take(w, Starbound.RISING_EDGE, 2)
	var reader := WorldReader.new(w)
	var code := Offers.starbound_code(Starbound.RISING_EDGE)
	var face := PickPanel.card_face(self, reader, code)
	assert_eq(int(face["type"]), WorldReader.CARD_STARBOUND)
	assert_eq(face["id"], &"starbound_rising_edge")
	# W3-P10j: no level badge on the gold frame; the held stacks ride the kind line
	assert_eq(face["tier_text"], "%s ×2" % tr("STARBOUND_KIND"), "the kind line, two stacks held")
	assert_eq(face["level_text"], "", "no badge to overlap the title")
	var first := PickPanel.card_face(self, reader, Offers.starbound_code(Starbound.ECHO_CAST))
	assert_eq(first["tier_text"], tr("STARBOUND_KIND"), "a first stack: the plain kind line")
	var s := PickSlot.new(0)
	add_child_autofree(s)
	s.show_card(face)
	assert_eq(s.card.frame_variant, AstralCardArt.STARBOUND)
	var gold := "res://assets/ui/card_frames/frame_starbound.png"
	assert_eq(s.card.frame_texture().resource_path, gold, "the owner's gold frame")
	assert_eq(
		s.card.fx.back.art_texture().resource_path,
		"res://assets/ui/card_backs/back_starbound.png",
		"and its back"
	)
	s.set_focused(true)
	assert_eq(
		s.card.frame_texture().resource_path, gold, "no focused twin: the game's own focus look"
	)
	assert_true(s.card.focused)
	assert_eq(AstralCardArt.variant_of(&"wildfire"), AstralCardArt.variant_of(&"wildfire"))
	assert_between(
		AstralCardArt.variant_of(&"wildfire"), 1, AstralCardArt.FRAMES, "the others keep theirs"
	)


func test_both_languages_show_the_effective_chain_after_a_starbound_pick() -> void:
	var locale := TranslationServer.get_locale()
	var w := _world()
	var reader := WorldReader.new(w)
	w.constellations.append(Constellations.SUPERNOVA)
	_take(w, Starbound.RISING_EDGE)
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		var rise := PickPanel.card_face(self, reader, Offers.starbound_code(Starbound.RISING_EDGE))
		var kill := PickPanel.card_face(self, reader, Offers.starbound_code(Starbound.FERVOUR))
		var space := " " if language == "es" else ""
		assert_string_contains(rise.sentence, "+12%s%%" % space)
		assert_string_contains(kill.sentence, "+4%s%%" % space)
		assert_string_contains(rise.sentence, "3 s")
		assert_string_contains(kill.sentence, "3 s")
		var rise_cap := CardGain.final_text(self, rise.gain)
		assert_string_contains(rise_cap, "+90%s%% → +180%s%%" % [space, space])
		assert_string_contains(rise_cap, "Máx." if language == "es" else "Cap")
		assert_string_contains(CardGain.final_text(self, kill.gain), "+120%s%%" % space)
		var jump := PickPanel.card_face(self, reader, Offers.starbound_code(Starbound.ARC_JUMP))
		assert_eq(
			CardGain.final_text(self, jump.gain),
			("Saltos" if language == "es" else "Jumps") + " 0 → 2"
		)
	TranslationServer.set_locale(locale)


func test_fervour_separates_rate_from_the_damage_above_the_loop_allowance() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var row: StarboundHud = add_child_autofree(StarboundHud.new())
	var id := WorldReader.STARBOUND_FERVOUR
	_take(w, Starbound.FERVOUR, 2)
	Stats.grow(w, Stats.Stat.ATTACK_SPEED)
	w.stat_values[Stats.Stat.ATTACK_SPEED] = AttackRate.allowance(w)
	_hit(w, w.add_dummy(Vector2(2, 0), 0.3, 10), 100)
	var locale := TranslationServer.get_locale()
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		w.stat_values[Stats.Stat.ATTACK_SPEED] = AttackRate.allowance(w)
		row.sync(r)
		assert_eq(r.fervour_gain(r.starbound().haste_bonus), Vector2i(0, 20))
		assert_string_contains(row.timer_text(id), tr("UI_FERVOUR_POWER") % "2")
		assert_false(row.timer_text(id).contains(tr("UI_FERVOUR_RATE") % "4"))
		w.stat_values[Stats.Stat.ATTACK_SPEED] -= 20
		var gain := r.fervour_gain(r.starbound().haste_bonus)
		assert_gt(gain.x, 0)
		assert_eq(gain.y, 10)
		row.sync(r)
		assert_string_contains(
			row.timer_text(id), tr("UI_FERVOUR_RATE") % CardGain.local_percent(gain.x)
		)
		assert_string_contains(row.timer_text(id), tr("UI_FERVOUR_POWER") % "1")
	TranslationServer.set_locale(locale)


func test_timer_shows_the_actual_bonus_and_never_displays_zero_while_refreshable() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var row: StarboundHud = add_child_autofree(StarboundHud.new())
	_take(w, Starbound.FERVOUR, 2)
	_take(w, Starbound.RISING_EDGE)
	_hit(w, w.add_dummy(Vector2(2, 0), 0.3, 10), 100)
	var d := w.add_dummy(Vector2(2, 0), 0.3, 1000)
	Starbound.on_player_hit(w, w.actors.index_of(d), 10, SimEvent.TAG_CRIT, &"", 100, 1)
	Starbound.advance(w)
	row.sync(reader)
	assert_string_contains(row.timer_text(WorldReader.STARBOUND_FERVOUR), "+4%")
	assert_string_contains(row.timer_text(WorldReader.STARBOUND_RISING_EDGE), "+3%")
	var spanish := TranslationServer.get_locale().begins_with("es")
	assert_string_contains(
		row.timer_text(WorldReader.STARBOUND_FERVOUR), "3,0 s" if spanish else "3.0 s"
	)
	for tick in 179:
		Starbound.advance(w)
	row.sync(reader)
	assert_string_contains(
		row.timer_text(WorldReader.STARBOUND_RISING_EDGE), "0,1 s" if spanish else "0.1 s"
	)
	Starbound.advance(w)
	row.sync(reader)
	assert_eq(row.timer_text(WorldReader.STARBOUND_RISING_EDGE), "")
	assert_eq(row.timer_text(WorldReader.STARBOUND_FERVOUR), "")
