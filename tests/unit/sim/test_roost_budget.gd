extends GutTest
## Compare the base missile work of a tight window to a legal unlimited volley.
## Inspect the actual queued dart damage, radius and thousandths carried to
## the next trigger. Hits, crits and enemy mitigation happen afterwards.

const W := preload("res://tests/support/mx4_world.gd")


func _seekers(level: int, fused: bool) -> World:
	var w := FusionLab.world(
		&"gun", [&"gun_seekers", &"storm_core", &"gun_twin", &"gun_rapid_fire", &"gun_pierce"]
	)
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(
		W.repo().get_def(&"loot_pacing", &"pacing")
	)
	w.loop = 5
	CardLevels.set_level(w, W.item(w, &"gun_seekers"), 4)
	CardLevels.set_level(w, W.item(w, &"gun_twin"), level)
	CardLevels.set_level(w, W.item(w, &"gun_rapid_fire"), 3)
	if fused:
		FusionLab.fuse(w, FusionRecipes.Recipe.STORM_ROOST)
		assert_eq(w.forge.result, FusionRecipes.Recipe.STORM_ROOST)
		for j in 4:
			assert_true(Fusions.upgrade(w, 0))
	Modifiers.invalidate(w)
	return w


## Predict the next shot without advancing the hero's fractional damage on idle frames.
func _next_bolt(w: World, spec: AttackSpec) -> int:
	var base := Attacks.bolt_base_damage(spec)
	var share := PlayerBuild.bolt_permille(w)
	return base if share == 1000 else (base * share + w.build_state.bolt_residue) / 1000


func _launch(w: World, space: int) -> Dictionary:
	var spec := Modifiers.bolt(w)
	var slots := w.slot_table
	var want := WandForecast.shots(w, spec)
	var fit := mini(space, want)
	var dmg := _next_bolt(w, spec)
	var m := SeekerMods.mask(spec)
	var ideal := SeekerMods.dart_milli(w, spec, dmg, m) * want
	var radius := spec.radius_m * SeekerMods.wide(w, m) / 1000.0
	var growth := ShotCap.grow_permille(want, fit, slots.merge_radius_max_permille)
	var prefill := slots.shots_per_second_max - ShotCap.reserve(w) - space + 1
	ShotCap.spend(w, prefill)
	w.mx.sk_carry = 731
	PlayerKit._fire_bolt(w)
	assert_eq(w._pending_projectiles.size(), fit)
	var total := 0
	var stored := 0
	for p in w._pending_projectiles:
		total += int(p[4])
		stored += int(p[15])
		assert_almost_eq(float(p[5]), radius * growth / 1000.0, 0.00001)
	var actual := total * 1000 + w.mx.sk_carry - 731
	assert_eq(actual, ideal, "carry and queued darts match the original volley")
	assert_eq(stored, ideal, "later Ring and Split effects inherit the merged damage")
	assert_eq(ShotCap.last_second(w), prefill + fit - 1)
	return {"power": actual, "want": want, "darts": fit, "unit": ideal / want}


func test_every_twin_level_increases_the_volley_even_at_one_remaining_slot() -> void:
	for fused: bool in [false, true]:
		for space: int in [12, 7, 3, 1]:
			var previous := 0
			for level in range(1, 8):
				var w := _seekers(level, fused)
				var result := _launch(w, space)
				assert_eq(result.want, 9 + level)
				assert_gt(result.power, previous)
				previous = result.power


func test_unlimited_volley_and_maximum_merging_agree_with_the_forecast() -> void:
	for level in range(1, 8):
		var w := _seekers(level, true)
		var info: Dictionary = WandForecast.of(w, w.mod_slots).numbers
		var result := _launch(w, 12)
		var count: int = result.darts
		var power: int = result.power
		assert_eq(info.shots, count)
		assert_eq(info.damage, power / count / 1000)
		assert_eq(info.per_second_x10, power * 600 / int(info.period_milli))
		if result.want <= 12:
			for p in w._pending_projectiles:
				assert_eq(p[15], result.unit)


func test_live_rolling_budget_reassigns_all_copies_without_dropping_the_primary() -> void:
	var w := _seekers(7, true)
	var counts := PackedInt32Array()
	counts.resize(ShotCap.WINDOW)
	var peak := 0
	var window := 0
	var tight := false
	var seen := 0
	var want := WandForecast.shots(w, Modifiers.bolt(w))
	for i in 12:
		Stats.add_card(w, Stats.Stat.ATTACK_SPEED, Offers.EPIC)
	# Count the newly launched IDs on the open test floor. No dummy,
	# wall, other weapon or generated spell consumes a projectile here.
	for i in 360:
		var old_id := 0
		if w.projectiles.size() > 0:
			old_id = w.projectiles.ids[-1]
		var before := w.mx.sk_carry
		var spec := Modifiers.bolt(w)
		var amount := _next_bolt(w, spec)
		var full := SeekerMods.dart_milli(w, spec, amount, SeekerMods.mask(spec)) * want
		W.run(w, 1, 0, W.S)
		var emitted := 0
		if w.shot_tick == w.tick - 1:
			seen += 1
			var total := 0
			for j in w.projectiles.size():
				if w.projectiles.ids[j] > old_id:
					emitted += 1
					total += w.projectiles.damage[j]
			assert_gte(emitted, 1)
			assert_lte(emitted, ShotCap.per_attack(w))
			assert_eq(total * 1000 + w.mx.sk_carry - before, full)
			tight = tight or emitted < ShotCap.per_attack(w)
		var slot := i % counts.size()
		window += emitted - counts[slot]
		counts[slot] = emitted
		peak = maxi(peak, window)
	assert_gt(seen, 12)
	assert_true(tight)
	assert_lte(peak, w.slot_table.shots_per_second_max)


func test_twin_previews_show_the_visible_cap_and_equivalent_dart_count() -> void:
	var code := &"gun_twin"
	for level in range(1, 7):
		var w := _seekers(level, true)
		var forecast := CardForecast.of(w, W.item(w, code))
		var want := 10 + level
		assert_eq(forecast.count, want)
		if want <= 12:
			assert_eq(forecast.detail, &"UI_TWIN_SEEKERS")
			assert_false(forecast.has("shot_limit"))
		else:
			assert_eq(forecast.detail, &"UI_TWIN_SEEKERS_MERGED")
			assert_eq(forecast.shot_limit, 12)
			var original := TranslationServer.get_locale()
			for lang in ["en", "es"]:
				TranslationServer.set_locale(lang)
				var face := {"gain": forecast}
				CardGain.wand_face(self, face)
				assert_true(face.form_line.contains("12"))
				assert_true(face.form_line.contains(str(want)))
			TranslationServer.set_locale(original)
