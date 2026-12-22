extends GutTest
## The Overclock heat views (v0.3.0 PLAN L18; the meter a straight bar since v0.3.5 F2): the HUD meter (its ticks and
## overheat end placed from the sim's heat table, flashes, the VENT prompt, the overheat pulse), the hero's visor and
## blade shifting toward orange and white, and the vent ring at the sim's radius. Every change is a material parameter,
## never a shader (the damage-flash rule).

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _world(enemies: Array = [Vector2(1.2, 0)]) -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	t.crit_chance_permille = 0  # exact numbers here; crit has its own tests (v0.4.0 BS)
	var w := World.new(5, t)
	w.dummy_speed = 0.0
	Heat.enable(w, ContentCompiler.compile_heat(_repo.get_def(&"heat", &"overclock")))
	for at: Vector2 in enemies:
		w.add_dummy(at, 0.35, 5000)
	return w


func _meter() -> HeatMeter:
	var m := HeatMeter.new()
	add_child_autofree(m)
	m.set_process(false)
	return m


func _set_heat(w: World, heat: int) -> void:
	w.heat.milli = heat * HeatTable.MILLI
	w.heat.idle = 0
	Heat.advance(w)


func test_the_meter_hides_without_heat_and_marks_both_thresholds_and_the_overheat_point() -> void:
	var m := _meter()
	var plain := World.new(5, PlayerTable.starting_values())
	m.sync(WorldReader.new(plain))
	assert_false(m.visible, "no heat, no meter")
	var w := _world()
	m.sync(WorldReader.new(w))
	assert_true(m.visible)
	var marks := m.marks()
	assert_eq(marks.map(func(k: Array) -> int: return k[0]), [40, 75, 100])
	assert_eq(marks[2][1], tr("HUD_HEAT_OVERHEAT"), "the end is the overheat point, named")
	assert_eq(m.tier_text(), tr("HUD_HEAT"))
	assert_eq(m.fill(), 0.0)


func test_the_meter_fills_flashes_at_thresholds_and_prompts_the_vent() -> void:
	var m := _meter()
	var w := _world()
	var r := WorldReader.new(w)
	m.sync(r)
	_set_heat(w, 30)
	m.sync(r)
	assert_almost_eq(m.fill(), 0.3, 1e-6)
	assert_false(m.flashing())
	assert_eq(m.vent_text(), "", "no VENT prompt under Hot")
	_set_heat(w, 41)
	m.sync(r)
	assert_true(m.flashing(), "crossing Hot flashes")
	assert_eq(m.tier_text(), tr("HUD_HEAT_HOT"))
	assert_eq(m.vent_text(), tr("HUD_HEAT_VENT"), "the Vent button would vent now")
	w.dash_cooldown_left = 10
	m.sync(r)
	assert_eq(
		m.vent_text(), tr("HUD_HEAT_VENT"), "the dash recharging no longer matters (v0.3.5 K)"
	)
	w.dash_cooldown_left = 0
	m._process(1.0)
	assert_false(m.flashing())
	_set_heat(w, 80)
	m.sync(r)
	assert_true(m.flashing(), "crossing Overclock flashes")
	assert_eq(m.tier_text(), tr("HUD_HEAT_OVERCLOCK"))


func test_warning_matches_the_perfect_vent_window_only_if_a_stall_is_possible() -> void:
	var m := _meter()
	var w := _world()
	var r := WorldReader.new(w)
	_set_heat(w, 89)
	m.sync(r)
	assert_false(m.warning())
	_set_heat(w, 90)
	m.sync(r)
	assert_true(m.warning())
	w.item_mods.meltdown_damage_permille = 100
	m.sync(r)
	assert_false(m.warning(), "Meltdown replaces the stall")


func test_overheating_turns_the_bar_red() -> void:
	var m := _meter()
	var w := _world()
	var r := WorldReader.new(w)
	m.sync(r)
	assert_ne(m.astral_color(), HudStyle.A_WARN, "cool: the heat colour")
	Heat.add(w, 100 * HeatTable.MILLI)
	m.sync(r)
	assert_true(m.stalled())
	assert_true(m.flashing(), "the overheat flashes")
	assert_eq(m.tier_text(), tr("HUD_HEAT_OVERHEAT"))
	assert_eq(m.vent_text(), "", "no vent while overheated")
	assert_eq(m.astral_color(), HudStyle.A_WARN, "overheated: the bar is the warning")


## v0.3.5 F2: a straight bar; its ticks and its end sit where the sim's heat table puts Hot, Overclock and max.
func test_the_straight_bar_places_its_ticks_from_the_sim_table() -> void:
	var m := _meter()
	var w := _world()
	m.sync(WorldReader.new(w))
	var s := WorldReader.new(w).heat_state()
	var bar := m.bar_rect()
	assert_almost_eq(bar.size.y, HeatMeter.BAR_H, 0.01, "a thin bar")
	assert_gt(bar.size.x, bar.size.y * 40.0, "long and straight")
	var mx := float(s["max"])
	for k: Array in m.marks():
		var want := bar.position.x + bar.size.x * float(k[0]) / mx
		assert_almost_eq(m.x_of(float(k[0])), want, 0.01, "%s at its sim threshold" % k[1])
	assert_almost_eq(
		m.x_of(float(s["hot"])), bar.position.x + bar.size.x * 0.4, 0.01, "Hot at 40 of 100"
	)
	assert_almost_eq(m.x_of(mx), bar.end.x, 0.01, "the overheat point is the bar's end")
	assert_eq(
		m.find_children("*", "", true, false).size(),
		0,
		"one Control, drawn: no frame or segment nodes"
	)


func test_the_visor_and_blade_heat_up_without_changing_a_shader() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var actors := ActorViews.new()
	add_child_autofree(actors)
	var kit := KitView.new()
	add_child_autofree(kit)
	var fx := HeatVisuals.new(kit, actors)
	add_child_autofree(fx)
	actors.sync(r)
	fx.sync(r)
	var node := actors.actor_node(w.actors.ids[0])
	var avatar: PlayerAvatar = node.get_meta(&"avatar")
	var before := DamageFlashKeys.of(node)
	var kit_before := DamageFlashKeys.of(kit)
	var cyan := ThemePalette.color(&"player_core")
	assert_eq(avatar.visor_color(), cyan, "cool: the visor keeps its cyan")
	assert_eq(kit.hue(), kit.color, "and the blade its colour")
	_set_heat(w, 60)
	kit.sync(r)  # v0.5.5 LK (A2): the blade reads its heat tier itself
	fx.sync(r)
	var hot := avatar.visor_color()
	assert_gt(hot.r, cyan.r + 0.3, "Hot: the visor turns toward orange")
	assert_lt(hot.b, cyan.b, "and away from cyan")
	assert_gt(kit.hue().r, kit.color.r + 0.3, "so does the blade")
	assert_eq(kit.hue(), HeatLooks.HOT, "the blade is the meter's Hot orange (v0.5.5 LK, A2)")
	_set_heat(w, 99)
	kit.sync(r)
	fx.sync(r)
	var white := avatar.visor_color()
	assert_gt(white.g + white.b, hot.g + hot.b, "near the overheat point it goes white-hot")
	assert_eq(DamageFlashKeys.of(node), before, "the visor changed no shader")
	assert_eq(DamageFlashKeys.of(kit), kit_before, "nor did the blade")


func test_a_vent_draws_its_ring_at_the_sim_radius_and_overheat_steams() -> void:
	var w := _world([Vector2(1.5, 0)])
	var r := WorldReader.new(w)
	var actors := ActorViews.new()
	add_child_autofree(actors)
	var kit := KitView.new()
	add_child_autofree(kit)
	var fx := HeatVisuals.new(kit, actors)
	add_child_autofree(fx)
	fx.set_process(false)
	actors.sync(r)
	fx.sync(r)
	assert_eq(fx.fx_count(), 0)
	_set_heat(w, 60)
	w.step(InputFrame.make(Vector2i(0, 127), 0, 300, 0, InputFrame.VENT))
	fx.sync(r)
	assert_eq(fx.fx_count_of(&"ring"), 1, "the blast ring")
	assert_eq(fx.fx_count_of(&"blast"), 1, "and its flash disc")
	assert_almost_eq(
		fx.ring_radius(), Heat.vent_radius_m(w), 1e-6, "grows to the blast's real radius"
	)
	assert_gt(fx.fx_count_of(&"ember"), 0, "embers fly")
	Heat.add(w, 100 * HeatTable.MILLI)
	w.step(InputFrame.new())
	fx.sync(r)
	assert_gt(fx.fx_count_of(&"steam"), 5, "overheat: a burst of steam")
	for k in HeatVisuals.FX_FRAMES + 1:
		fx._process(1.0 / 60.0)
	assert_eq(fx.fx_count_of(&"ring"), 0, "effects end")


func test_the_view_tiers_match_the_sim() -> void:
	assert_eq(
		[
			HeatLooks.TIER_COOL,
			HeatLooks.TIER_HOT,
			HeatLooks.TIER_OVERCLOCK,
			HeatLooks.TIER_OVERHEAT
		],
		[Heat.TIER_COOL, Heat.TIER_HOT, Heat.TIER_OVERCLOCK, Heat.TIER_OVERHEAT]
	)


func test_the_glow_share_starts_above_ninety_percent_and_ends_at_overheat() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	assert_eq(HeatLooks.glow_share({}), 0.0, "no heat, no glow")
	_set_heat(w, 90)
	assert_eq(HeatLooks.glow_share(r.heat_state()), 0.0, "at 90 % it has not begun")
	_set_heat(w, 95)
	assert_almost_eq(HeatLooks.glow_share(r.heat_state()), 0.5, 0.01)
	_set_heat(w, 99)
	assert_gt(HeatLooks.glow_share(r.heat_state()), 0.85)
	w.heat.stall = 1
	w.heat.milli = 100 * HeatTable.MILLI
	assert_eq(HeatLooks.glow_share(r.heat_state()), 0.0, "overheated: the steam takes over")


func test_the_hero_blinks_for_a_quarter_second_every_1_2_seconds() -> void:
	var lit := 0
	for t in HeatVisuals.BLINK_EVERY_TICKS:
		if HeatVisuals.glow_level(0.8, t, false) > 0.0:
			lit += 1
	assert_eq(HeatVisuals.BLINK_TICKS, 15, "0.25 s at 60 Hz")
	assert_eq(HeatVisuals.BLINK_EVERY_TICKS, 72, "1.2 s at 60 Hz")
	assert_between(
		lit, HeatVisuals.BLINK_TICKS - 2, HeatVisuals.BLINK_TICKS - 1, "lit only during the blink"
	)
	assert_almost_eq(HeatVisuals.glow_level(0.8, 7, false), 1.0, 0.01, "the blink peaks mid-way")
	assert_eq(HeatVisuals.glow_level(0.8, 40, false), 0.0, "dark between blinks")
	assert_eq(
		HeatVisuals.glow_level(0.8, 72 + 7, false),
		HeatVisuals.glow_level(0.8, 7, false),
		"it repeats"
	)
	assert_eq(
		HeatVisuals.glow_level(0.8, 40, true),
		HeatVisuals.BLINK_STEADY,
		"reduced motion: steady, no blink"
	)
	assert_eq(HeatVisuals.glow_level(0.0, 5, false), 0.0, "no blink at or below 90 %")
	assert_eq(HeatVisuals.glow_level(0.0, 5, true), 0.0)


func test_the_hero_model_blinks_orange_above_ninety_percent_and_is_restored_below() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var actors := ActorViews.new()
	add_child_autofree(actors)
	var kit := KitView.new()
	add_child_autofree(kit)
	var fx := HeatVisuals.new(kit, actors)
	add_child_autofree(fx)
	actors.sync(r)
	fx.sync(r)
	var node := actors.actor_node(w.actors.ids[0])
	var avatar: PlayerAvatar = node.get_meta(&"avatar")
	var before := DamageFlashKeys.of(node)
	_set_heat(w, 85)
	fx.sync(r)
	assert_eq(avatar.heat_glow(), 0.0, "below 90 %: no glow")
	var peak := 0.0
	var dark := false
	var max_emit := 0.0
	for k in HeatVisuals.BLINK_EVERY_TICKS:
		_set_heat(w, 98)
		w.step(InputFrame.new())
		_set_heat(w, 98)
		fx.sync(r)
		peak = maxf(peak, avatar.heat_glow())
		dark = dark or avatar.heat_glow() == 0.0
		max_emit = maxf(max_emit, avatar.hood_emission().r)
	assert_gt(peak, 0.9, "above 90 %: the model lights in a blink")
	assert_true(dark, "and goes dark between blinks")
	assert_gt(
		max_emit, 0.5, "the hood's own emission carries it (the avatar's materials, no circle)"
	)
	assert_eq(DamageFlashKeys.of(node), before, "the blink changed no shader")
	assert_null(fx.find_child("*Glow*", true, false), "no glow circle node")
	_set_heat(w, 85)
	fx.sync(r)
	assert_eq(avatar.heat_glow(), 0.0, "below 90 % the blink is gone")
	assert_eq(avatar.hood_emission(), Color.BLACK, "the emission is restored exactly")


func test_ember_bursts_share_one_mesh_and_drain_without_losing_a_newer_burst() -> void:
	var fx: HeatVisuals = add_child_autofree(HeatVisuals.new(null, null))
	assert_false(fx.is_processing())
	var children := fx.get_child_count()
	for k in 130:
		fx._ember(Vector2(k, 0), 3.5)
	assert_eq(fx.get_child_count(), children)
	assert_eq(fx._ember_mesh.visible_instance_count, 130)
	assert_eq(fx.fx_count_of(&"ember"), 130)
	var e := fx._embers[0]
	var before := e.at
	var speed := e.velocity
	fx._process(0.01)
	assert_true(e.at.is_equal_approx(before + speed * 0.01))
	assert_almost_eq(e.velocity.y, speed.y - 0.09, 0.0001)
	assert_almost_eq(e.tint.a, 23.0 / 24.0, 0.0001)
	fx._ember(Vector2.ZERO, 3.5)
	for k in HeatVisuals.FX_FRAMES - 1:
		fx._process(0.01)
	assert_eq(fx._ember_mesh.visible_instance_count, 1)
	assert_eq(fx.fx_count(), 1)
	fx._process(0.01)
	assert_eq(fx._ember_mesh.visible_instance_count, 0)
	assert_eq(fx.fx_count(), 0)
	assert_false(fx.is_processing())
