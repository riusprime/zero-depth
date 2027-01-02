extends GutTest

## Known direct resource IDs in source-sheet order. Deleting a PNG or changing
## a lookup cannot quietly shrink the test's input.
const A := preload("res://src/presentation/hud/astral_card_art.gd")
const TRIAL := preload("res://src/app/the_trials/rewards/trial_reward_text.gd")
const TRIAL_REWARDS := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const INVENTORY := [
	# spells-atlas-01
	"spell_ball_lightning spell_blizzard spell_blood_thorns spell_burning_ground",
	"spell_fireball spell_frost_nova spell_hemorrhage spell_ice_lances",
	"spell_leech spell_meteor spell_sky_strike spell_spitter_vine",
	"spell_static_field spell_toxic_cloud spell_venom_orb bubble",
	# powers-atlas-02
	"bellringer crossfire wall_of_needles passing_sentence",
	"pressure_valve spell_rune_beetle spell_fault_line spell_second_hand",
	"field_hospital draw_cut treasure_fleet bad_luck_charm",
	"scatter_blast lunge_cleave city_heart shrine_fusion",
	# fusion-atlas-03
	"fusion_live_rail fusion_harvest_moon fusion_event_horizon fusion_earthbreaker",
	"fusion_ice_mill fusion_return_stroke fusion_calving_tide fusion_seal_of_ruin",
	"fusion_storm_roost fusion_furnace_choir area armour",
	"cooldowns crit_damage move_speed pickup_range",
	"fusion_sunwheel fusion_briar_tide fusion_thunderhead fusion_glass_lance",
	"fusion_iron_wake fusion_counterweight fusion_scissor_blades fusion_blade_halo",
	"fusion_undertow fusion_outer_edge fusion_harpoon fusion_piston",
	"fusion_backswing fusion_fault_fan fusion_crosscut fusion_blade_stitch",
	"fusion_orrery fusion_crownfall fusion_starcrusher fusion_prism_bloom",
	"fusion_afterimage fusion_relay_sigil fusion_murmuration fusion_comet_nest",
	"fusion_twin_reap fusion_riptide fusion_fault_star fusion_fireflies",
	"flywheel blood_mirror last_light",
	# fortune-atlas-04
	"regen shard_gain melee_damage shot_damage",
	"dash_cooldown heat_capacity fortune_broken lucky_red",
	"blood_harvest shatter_dash slipstream spiked_phase",
	"spell_cinder_wheel spell_furnace_wall spell_hail_volley spell_glacier_gate",
	# pairs-atlas-05
	"spell_arc_lash spell_thunderstep spell_acid_fan spell_blight_bloom",
	"spell_crescent_blades spell_red_thread pair_thermal_shock pair_toxic_fumes",
	"pair_ignition_arc pair_boiling_blood pair_cold_circuit pair_black_ice",
	"pair_brittle pair_neurotoxin pair_arterial_arc pair_sepsis",
	# blade-passives-06
	"blade_orbit blade_storm chain_blast chain_cut",
	"counter echo_slash finisher_plus fissure",
	"flurry heavy long_shadow lunge_step",
	"parry_edge riposte_chain shared_stress_mark split_wave",
	# item-passives-07
	"cold_snap executioner heat_sink kinetic_dash",
	"meltdown momentum phase_strike swift_feet",
	"thermal_edge thorn_mantle vampiric_core wildfire",
	"aegis blink combo_sword pulse_gun",
	# stat-passives-08
	"adrenaline close_quarters fast_hands glass_cannon",
	"heat_shield hoarder lifesprout onrush",
	"overkill reflex scavenger third_strike",
	"vent_mend",
	# core-passives-09
	"attack_speed crit_chance damage max_hp",
	"ember_core frost_core shared_bleed storm_core",
	"venom_core double_slash gun_backfire gun_ring",
	"gun_twin halo_shot",
	# modifiers-10
	"thrust whirl wide_arc gun_big_shot",
	"gun_echo gun_homing gun_mine gun_pierce",
	"gun_rapid_fire gun_ricochet gun_spiral gun_swirl",
	"gun_threadline orbit_rounds split_shot gun_glaive",
	# Keeper wand modifiers
	"gun_accelerator gun_expansion gun_shotgun gun_burst gun_rewind",
	# machines-13
	"engineer_00 engineer_01 engineer_02 engineer_03",
	"engineer_04 engineer_05 engineer_06 engineer_07",
	"engineer_08 engineer_09 engineer_10 engineer_11",
	"engineer_12 engineer_13 engineer_14 engineer_15",
	# forms-11
	"gun_lance gun_laser gun_rune_explosion gun_seekers",
	"gun_void gun_wave gun_wisps decoy",
	"starbound_arc_jump starbound_detonation starbound_echo_cast starbound_fervour",
	"starbound_rising_edge recall engineer_barrier engineer_bomb",
	# spirits-12
	"summoner_00 summoner_01 summoner_02 summoner_03",
	"summoner_04 summoner_05 summoner_06 summoner_07",
	"summoner_08 summoner_09 summoner_10 summoner_11",
	"summoner_12 summoner_13 spirit_swap summoner",
	# trials-15
	"thorn_guard pilgrims_thread storm_quill first_light",
	"dusk_mirror ruby_heart glass_star storm_dial",
	"void_boots iron_vow spark_engine choir_bell",
	"extra_projectile spell_cooldown spell_damage luck",
	# constellations-16
	"starfire royal_edge equinox ironheart",
	"twin_fangs hunters_eye timeweaver bulwark",
	"const_deep_wounds const_glass_sky const_hunters_sky const_meteor",
	"const_prism const_starfall const_supernova const_twin_star",
	# tools-curses-14-b
	"engineer_16 engineer_17 engineer_18 engineer_19",
	"engineer engineer_tether engineer_ram engineer_detonate",
	"engineer_drop blood_price brittle fevered",
	"glass_heart heavy_hands rooted tunnel_vision",
]


func _direct(id: StringName) -> Texture2D:
	var texture := A.icon(id)
	assert_true(A.has_icon(id), id)
	assert_not_null(texture, id)
	assert_ne(texture, A.icon(A.UNKNOWN), id)
	if texture != null:
		assert_eq(texture.resource_path, A.ICON_DIR + "icon_%s.png" % id)
	return texture


func test_every_direct_painting_is_distinct_visible_and_clear_of_the_outer_edge() -> void:
	A.warm_icons(true)
	A.finish_icons()
	var found := {}
	var stamps := {}
	for row: String in INVENTORY:
		for key in row.split(" "):
			var id := StringName(key)
			assert_false(found.has(id), key)
			found[id] = true
			var art := _direct(id)
			if art == null or art == A.icon(A.UNKNOWN):
				continue
			# The dummy renderer has no pixels to read back. Inspect the source
			# belonging to the very texture the medallion received.
			var path := ProjectSettings.globalize_path(art.resource_path)
			var image := Image.load_from_file(path)
			assert_not_null(image, key)
			if image == null:
				continue
			assert_eq(image.get_size(), Vector2i(256, 256), key)
			var used := image.get_used_rect()
			assert_gt(used.get_area(), 6000, key)
			assert_true(Rect2i(1, 1, 254, 254).encloses(used), key)
			var digest := FileAccess.get_sha256(path)
			assert_false(stamps.has(digest), "%s duplicates %s" % [key, stamps.get(digest, "")])
			stamps[digest] = id
			image.resize(28, 28, Image.INTERPOLATE_LANCZOS)
			var solid := 0
			for i in 28:
				for j in 28:
					if image.get_pixel(i, j).a > 0.62:
						solid += 1
			assert_gt(solid, 33, key)
	assert_eq(found.size(), 287)
	for path in ResourceLoader.list_directory(A.ICON_DIR):
		if not path.begins_with("icon_") or not path.ends_with(".png"):
			continue
		var id := path.trim_prefix("icon_").trim_suffix(".png")
		if id not in ["unknown", "trial_spells", "trial_first", "trial_second"]:
			assert_true(found.has(id), "%s needs a known consuming view" % id)
	assert_eq(A.icon(&"mystery_undiscovered_card"), A.icon(A.UNKNOWN))


func test_campaign_content_quick_slots_and_fusion_outputs_share_their_card_art() -> void:
	var repo := ContentRepository.load_all()
	for category: StringName in [&"items", &"ability", &"spells", &"stat_card", &"relic"]:
		var defs := repo.all_of(category)
		assert_gt(defs.size(), 0, String(category))
		for def: ContentDef in defs:
			_direct(def.id)
	for k in FusionRecipes.ROWS.size():
		_direct(FusionRecipes.id(k))
		_direct(FusionRecipes.primary(k))
		_direct(FusionRecipes.secondary(k))
	for id in RunPowers.IDS:
		_direct(id)
	for id: StringName in AbilitySquares.ICON_OF:
		_direct(AbilitySquares.card_icon(id))
	var row: SpellSquares = add_child_autofree(SpellSquares.new())
	var spells := repo.all_of(&"spells")
	assert_eq(spells.size(), 18)
	for def: SpellDefinition in spells:
		assert_eq(row.slot_art(def.id), _direct(def.id))


func test_every_trial_spell_and_mutation_reaches_its_correct_atlas() -> void:
	var count := 0
	for base in TRIAL_REWARDS.SPELLS:
		_direct(StringName("spell_" + String(base)))
		var ids := TRIAL.mutations_of(base)
		ids.push_front(base)
		for index in ids.size():
			var art := TRIAL.icon(ids[index]) as AtlasTexture
			assert_not_null(art, ids[index])
			if art != null:
				assert_eq(art.atlas, _direct(TRIAL.SHEETS[index].id))
				assert_true(art.region.has_area())
				assert_true(art.filter_clip)
				count += 1
	assert_eq(count, 75)
	for key: StringName in TRIAL.ICONS:
		if key in TRIAL_REWARDS.SPELLS or TRIAL_REWARDS.MUTATIONS.has(key):
			continue
		assert_eq(TRIAL.icon(key), _direct(TRIAL.ICONS[key]), key)
