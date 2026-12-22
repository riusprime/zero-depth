extends SceneTree
## Staged art review on the real Trials session and gameplay camera.
## The sets grant spells directly. They aren't evidence for progression.
## godot --path . --audio-driver Dummy --resolution 1600x900 --position -10000,-10000
##   -s scripts/shots/trials_court.gd -- fire [ice storm blood venom] [events] [seals] [draft] [es]
##   -- crowd [duel] [perf] tests the late camera at 60 simulation ticks/s.
##   Add low or still for the accessibility variants without changing the profile.
##   Add profile to perf for separate simulation, sync and viewport timings.
##   Add breakdown for the main thread’s average cost by subsystem.
##   Add impacts to stage durable targets at the start of each spell set.
##   Add burst to catch the beginning, peak and decay of a fire impact.
##   Add last for the final discovery slot or full for a completed loadout.
## With --fixed-fps 60 and --disable-vsync the perf run reports real wall time
## per displayed frame, excluding load, warmup and all screenshot readbacks.

const Session := preload("res://src/app/the_trials/trial_session.gd")
const Trials := preload("res://src/app/the_trials/trial_world.gd")
const Player := preload("res://scripts/balance/trials_playtest.gd")
const SETS := {
	"fire": [&"fireball", &"burning_ground", &"furnace_wall"],
	"blood": [&"blood_thorns", &"red_thread", &"crescent_blades"],
	"ice": [&"frost_nova", &"hail_volley", &"glacier_gate"],
	"storm": [&"sky_strike", &"arc_lash", &"thunderstep"],
	"venom": [&"venom_orb", &"blight_bloom", &"acid_fan"],
	"meteor": [&"meteor", &"cinder_wheel", &"fireball"],
	"blizzard": [&"blizzard", &"ice_lances", &"ball_lightning"],
	"vine": [&"toxic_cloud", &"spitter_vine", &"static_field"],
	"leech": [&"hemorrhage", &"leech", &"blood_thorns"],
}
var _session: Session
var _w: Trials
var _args := OS.get_cmdline_user_args()
var _failed := false
var _sample := false
var _probes := {}
var _last_views := {}


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	Main.fixed_seed = 113
	_session = Session.new()
	root.add_child(_session)
	for i in 20000:
		if _session.ready_to_play:
			break
		await process_frame
	if not _session.ready_to_play:
		quit(4)
		return
	_session.driver.set_physics_process(false)
	_w = _session.sim
	TranslationServer.set_locale("es" if _args.has("es") else "en")
	if _args.has("low"):
		ViewPrefs.effects_density = "low"
	if _args.has("still"):
		ViewPrefs.reduced_motion = true
		HudStyle.reduced_motion = true
		_session.view.rig.shake_enabled = false
	_session.hud._controls(false)
	var starter := 0 if _args.has("blade") else (2 if _args.has("quill") else 1)
	if _args.has("crowd"):
		_w.ledger.wave = 29 if _args.has("duel") else 28
	elif _args.has("last"):
		_w.ledger.wave = 6
	elif _args.has("full"):
		_w.ledger.wave = 22
	_w.actors.set_pos(0, _w.altars[starter])
	_w.step(InputFrame.new())
	_w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	_w.actors.set_pos(0, _w.centre)
	_w.actors.invuln[0] = 1000000
	_session.view.rig.snap_to(SimPlane.to_3d(_w.player_pos()))
	_session._sync()
	if _args.has("crowd"):
		await _crowd()
	for group: String in SETS:
		if not _args.has(group):
			continue
		var frames := [23, 62, 110, 169]
		if _args.has("impacts"):
			await _reset_stage()
			for i in range(1, _w.actors.size()):
				_w.actors.max_hp[i] = 9000
				_w.actors.hp[i] = 9000
			frames = [19, 24, 31, 63, 117, 169]
		_equip(SETS[group])
		var first_hit := -1
		var review := _args.has("burst")
		var prior := _w.spell_fx_kind.size()
		for i in 194:
			_advance()
			if review:
				if first_hit < 0:
					for k in range(prior, _w.spell_fx_kind.size()):
						if _w.spell_fx_kind[k] in [Spells.FX_BURST, Spells.FX_STRIKE]:
							first_hit = i
							break
					prior = _w.spell_fx_kind.size()
				if first_hit >= 0 and i - first_hit in [1, 5, 10, 15, 22]:
					await _shot("%s-burst-%d" % [group, i - first_hit], 1)
				else:
					await process_frame
			elif i in frames:
				await _shot("%s-%d" % [group, i])
			elif i % 4 == 0:
				await process_frame
	if _args.has("events") or _args.has("seals"):
		await _reset_stage()
	if _args.has("seals"):
		await _seals()
	if _args.has("events"):
		await _events()
	if _args.has("last"):
		_equip([&"fireball", &"venom_orb", &"blizzard", &"sky_strike"])
		_session._sync()
	elif _args.has("full") and not _args.has("crowd"):
		_equip([&"fireball", &"venom_orb", &"blizzard", &"sky_strike", &"blood_thorns"])
		_w.ledger.spell_ranks = {&"fireball": 2, &"blizzard": 1, &"sky_strike": 3}
		_w.ledger.relics.append_array(
			[&"glass_star", &"dusk_mirror", &"choir_bell", &"ruby_heart", &"void_boots"]
		)
		_w.ledger.luck = 28
		_w.ledger.crowns = 19
		_w._apply_build()
		_session._sync()
		await _shot("five")
	if _args.has("draft"):
		_session.menu.present(_w, true, false)
		await _shot("pause")
		_session.menu.hide()
		_w._finish_phase()
		_session._show_offer()
		await _shot("deal", 48)
		if not _w.ledger.school_offers.is_empty():
			_session.draft._school(1)
		else:
			_session.draft._select(2)
		await _shot("draft", 100)
	_session.queue_free()
	await process_frame
	await process_frame
	quit(1 if _failed else 0)


func _equip(ids: Array) -> void:
	var book := _w.ledger
	book.spells.assign(ids)
	book.mutations.clear()
	for id: StringName in _w.Ledger.MUTATIONS:
		if _w.Ledger.MUTATIONS[id] in book.spells:
			book.mutations.append(id)
	_w._apply_build()
	_session.hud.new_phase()


func _advance() -> void:
	var start := Time.get_ticks_usec() if _sample else 0
	_w.step(Player.play(_w))
	var advanced := Time.get_ticks_usec() if _sample else 0
	_session.view.note_tick()
	_session._sync()
	if _sample:
		_record("play and step ms", (advanced - start) * 0.001)
		_record("sync ms", (Time.get_ticks_usec() - advanced) * 0.001)
		var rid := root.get_viewport_rid()
		_record("render CPU ms", RenderingServer.viewport_get_measured_render_time_cpu(rid))
		_record("render GPU ms", RenderingServer.viewport_get_measured_render_time_gpu(rid))
		_record("draw calls", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _record(label: String, value: float) -> void:
	if not _probes.has(label):
		_probes[label] = []
	_probes[label].append(value)


## Match long frames to simulation time and the first visible marked enemy.
## The measured step and sync belong to the interval that just ended.
func _trace_frame(wall_ms: float, arrived: bool) -> void:
	if not _sample or (wall_ms < 40.0 and not arrived):
		return
	print(
		"SLOW OR MARK ",
		_w.combat_ticks,
		" arrival=",
		arrived,
		" frame=",
		wall_ms,
		" step=",
		_probes["play and step ms"].back(),
		" sync=",
		_probes["sync ms"].back(),
		" actors=",
		_probes["actor sync ms"].back()
	)
	var views := _session.view.sync_profile
	for key: StringName in views:
		var elapsed := float(views[key]) - float(_last_views.get(key, 0.0))
		if elapsed >= 2.0:
			print("VIEW DELAY ", _w.combat_ticks, " ", key, " ", snappedf(elapsed, 0.001))


func _report_profile() -> void:
	for label: String in _probes:
		var times: Array = _probes[label]
		times.sort()
		var p := times.size()
		print(label, " p50=", times[p / 2], " p95=", times[p * 95 / 100], " max=", times[-1])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), false)


func _breakdown(frames: int) -> void:
	PerfMarks.on = false
	_session.view.profile_sync = false
	if frames > 0:
		for key: StringName in PerfMarks.us:
			var ms := float(PerfMarks.us[key]) / (frames * 1000)
			if ms >= 0.08:
				print("MARK ", key, " ", snappedf(ms, 0.001), " ms/frame")
		for key: StringName in _session.view.sync_profile:
			var ms := float(_session.view.sync_profile[key]) / frames
			if ms >= 0.08:
				print("VIEW ", key, " ", snappedf(ms, 0.001), " ms/frame")
	PerfMarks.clear()
	_session.view.sync_profile.clear()


func _crowd() -> void:
	var book := _w.ledger
	book.upgrades = {&"spell_damage": 3, &"damage": 2, &"attack_speed": 2, &"max_hp": 2}
	book.extra_shots = PackedInt32Array([40, 55])
	book.luck = 13
	book.crowns = 19
	_equip([&"fireball", &"venom_orb", &"blizzard", &"sky_strike", &"blood_thorns"])
	var perf := _args.has("perf")
	var profile := perf and _args.has("profile")
	var breakdown := perf and _args.has("breakdown")
	if profile:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("DENSITY ", ViewPrefs.effects_density)
	var times := PackedFloat64Array()
	var peak := 0
	var last := Time.get_ticks_usec()
	var samples := 0
	var seen_mark := false
	var actor_time := 0.0
	var length := 1750 if perf else 2370
	for i in length:
		var frame := Time.get_ticks_usec()
		if i == 300 and breakdown:
			PerfMarks.clear()
			PerfMarks.on = true
			_session.view.profile_sync = true
		if i >= 300 and perf:
			times.append((frame - last) * 0.001)
			if profile and breakdown:
				if _sample:
					var total := float(_session.view.sync_profile.get(&"actors", 0.0))
					_record("actor sync ms", total - actor_time)
					actor_time = total
					_trace_frame(times[-1], _w.star_id >= 0 and not seen_mark)
				_last_views = _session.view.sync_profile.duplicate()
				seen_mark = _w.star_id >= 0
			_sample = profile
		last = frame
		_advance()
		peak = maxi(peak, _w.actors.size() - 1)
		if _w.choosing_card() or _w.player_dead():
			_failed = true
			break
		await process_frame
		if not perf and i in [180, 400, 645, 829, 1002, 1184, 1252, 1438, 1599, 1820, 2047, 2242]:
			var title := "duel" if _args.has("duel") else "crowd"
			await _shot("%s-%02d" % [title, samples], 1)
			samples += 1
	_sample = false
	if breakdown:
		_breakdown(times.size())
	if profile:
		_report_profile()
	print("SCENE ", _w.phase_number, " ", _w.director.arena.kind, " peak ", peak)
	if times.size() > 0:
		times.sort()
		print(
			"FRAME WALL MS n=",
			times.size(),
			" p50=",
			times[times.size() / 2],
			" p95=",
			times[times.size() * 95 / 100],
			" p99=",
			times[times.size() * 99 / 100],
			" max=",
			times[-1]
		)


func _reset_stage() -> void:
	_w.director.finish(_w)
	_w.seal.active = false
	_w.trial_spells.clear_phase(_w)
	_w._clear_actions()
	_w.projectiles = ProjectileStore.new()
	_w.actors.invuln[0] = 1000000
	_w.actors.set_pos(0, _w.centre)
	_session.view.rig.snap_to(SimPlane.to_3d(_w.centre))
	while _w.actors.size() < 5:
		var p := _w.centre + Kin.dir(_w.actors.size() * 1291) * 3.7
		_w.add_enemy(ActorStore.Kind.WARDEN, p)
	for k in range(1, _w.actors.size()):
		_w.actors.state[k] = EnemyAi.State.MOVE
		_w.actors.invuln[k] = 0
		_w.actors.state_t[k] = 45
	for i in 60:
		_w.tick += 1
		_session.view.note_tick()
		_session._sync()
		await process_frame


func _seals() -> void:
	for kind in _w.Seal.COUNT:
		_w.seal.start(_w, _w.RADIUS, 920, 2.4, kind)
		for age in [74, 103 if kind != _w.Seal.SWEEP else 207]:
			_w.seal.age = age
			_session._sync()
			await _shot("seal-%d-%d" % [kind, age])
	_w.seal.active = false


func _events() -> void:
	for kind: StringName in [
		&"hunt",
		&"blackout",
		&"double_trouble",
		&"flood",
		&"divide",
		&"echoing_steps",
		&"crowns_gaze",
		&"tithe"
	]:
		_w.director.arena.finish(_w)
		_w.director.arena = preload("res://src/app/the_trials/trial_arena.gd").new()
		var arena := _w.director.arena
		arena.begin(_w, kind, _w.RADIUS, 17, 100)
		arena.duration = _w.director.duration
		_w.actors.set_pos(0, _w.centre)
		_session.view.rig.snap_to(SimPlane.to_3d(_w.centre))
		for index in range(1, _w.actors.size()):
			arena.landed(_w, index, index - 1)
		_session.hud.new_phase()
		var length := 72
		match kind:
			&"flood":
				length = 599
			&"echoing_steps":
				length = 270
			&"crowns_gaze":
				length = 251
			&"tithe":
				length = 339
			&"divide":
				length = 491
		for i in range(1, length + 1):
			if kind == &"echoing_steps":
				_w.actors.set_pos(0, _w.centre + _w.RIGHT * (i - 214) * 0.075)
			arena.advance(_w, i)
		_session._sync()
		await _shot(kind)
		if kind == &"crowns_gaze":
			arena.advance(_w, 271)
			_session._sync()
			await _shot("gaze-active")


func _shot(label: String, frames := 5) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var suffix := "-es" if _args.has("es") else ""
	if _args.has("last"):
		suffix += "-last"
	elif _args.has("full"):
		suffix += "-full"
	if _args.has("impacts"):
		suffix += "-hit"
	if _args.has("low"):
		suffix += "-low"
	if _args.has("still"):
		suffix += "-still"
	var file := "res://build/trials2-%s%s.png" % [label, suffix]
	var img := root.get_texture().get_image()
	var err := img.save_png(ProjectSettings.globalize_path(file))
	if err != OK:
		push_error("Image capture failed %s" % err)
		_failed = true
	print("FRAME ", label, " at ", _w.tick, " in phase ", _w.phase_number)
