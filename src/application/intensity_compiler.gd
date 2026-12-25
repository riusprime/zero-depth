class_name IntensityCompiler
extends RefCounted
## IntensityDirectorDefinition into the sim's IntensityTable (CONTENT_SCHEMA §7). Its own
## file: ContentCompiler is at the lint's length limit.


## The intensity director in ticks and milli (intensity × 1000; per-second rates / 60, rounded); null
## without a definition (the director off).
static func compile(def: IntensityDirectorDefinition) -> IntensityTable:
	if def == null:
		return null
	var t := IntensityTable.new()
	t.close_radius_m = def.close_radius_m
	t.hit_full_hp_gain = def.hit_full_hp_gain * 1000
	t.close_kill_gain = def.close_kill_gain * 1000
	t.close_gain_per_tick = (def.close_gain_per_second * 1000 + 30) / SimTick.TICKS_PER_SECOND
	t.secondary_limit = def.secondary_gain_limit * 1000
	t.drain_per_tick = maxi(1, (def.drain_per_second * 1000 + 30) / SimTick.TICKS_PER_SECOND)
	t.calm_ticks = SimTick.seconds_to_ticks(def.calm_seconds)
	t.peak_level = def.peak_intensity * 1000
	t.peak_ticks_min = SimTick.seconds_to_ticks(def.peak_seconds_min)
	t.peak_ticks_max = SimTick.seconds_to_ticks(def.peak_seconds_max)
	t.pull_back_radius_m = def.pull_back_radius_m
	t.pull_back_enemies = def.pull_back_enemies
	t.pull_back_max_ticks = SimTick.seconds_to_ticks(def.pull_back_max_seconds)
	t.quiet_ticks_min = SimTick.seconds_to_ticks(def.quiet_seconds_min)
	t.quiet_ticks_max = SimTick.seconds_to_ticks(def.quiet_seconds_max)
	t.relax_level = def.relax_intensity * 1000
	t.build_interval_permille = def.build_interval_permille
	t.refill_interval_permille = def.refill_interval_permille
	t.refill_ticks = SimTick.seconds_to_ticks(def.refill_seconds)
	# The hero's live state
	t.struggle_hp_permille = def.struggle_hp_permille
	t.strong_hp_permille = def.strong_hp_permille
	t.expected_kill_permille = def.expected_kill_permille
	t.slow_kill_permille = def.slow_kill_permille
	t.slow_min_alive = def.slow_min_alive
	t.struggle_peak_level = def.struggle_peak_intensity * 1000
	t.struggle_peak_speed = def.struggle_peak_speed
	t.struggle_quiet_permille = def.struggle_quiet_permille
	t.struggle_pack_cut = def.struggle_pack_cut
	return t
