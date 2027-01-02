extends Node
## One session, reached from the Aligned Key pedestal or the standalone playtest scene.
## No run saver, campaign unlocks, Codex or achievement tracking is attached.

signal leave_requested

const TrialWorld := preload("trial_world.gd")
const Court := preload("arena/court.gd")
const SealView := preload("seal_view.gd")
const CourtMagic := preload("arena/court_magic.gd")
const EVENT_SOUNDS := {
	&"hunt": &"elite_arrive",
	&"blackout": &"boss_shade_snuff",
	&"double_trouble": &"boss_twin_chain",
	&"flood": &"boss_tide_pull",
	&"divide": &"boss_door_seal",
}
const TrialHud := preload("trial_hud.gd")
const TrialMenu := preload("trial_menu.gd")
const Draft := preload("rewards/trial_reward_screen.gd")
const BIOME := &"starfall"
const Altars := preload("arena/relic_altars.gd")

var embedded := false
var sim: TrialWorld
var driver: SimDriver
var view: WorldViewRoot
var court: Court
var band: SealView
var magic: CourtMagic
var altars: Altars
var hud := TrialHud.new()
var draft := Draft.new()
var menu := TrialMenu.new()
var ready_to_play := false
var _ui := CanvasLayer.new()
var _cover := ColorRect.new()
var _label := Label.new()
var _repo: ContentRepository
var _profile: ProfileStore
var _audio: AudioDirector
var _seeds: RunSeeds
var _loads: CoverLoads
var _shown_phase := 0
var _sound_phase := 0
var _sound_tick := -1
var _leaving := false
var _elapsed := 0.0


func _ready() -> void:
	if embedded:
		return
	if not NativeCheck.passes(self):
		return
	get_tree().set_auto_accept_quit(false)
	get_window().title = "Zero Depth  /  The Trials"
	get_window().theme = load(ThemePalette.UI_THEME)
	InputDefaults.apply()
	var profile := ProfileStore.shared()
	InputRemap.apply(profile)
	GameSettings.apply_all(profile)
	ViewPrefs.apply_settings(profile)
	var audio := AudioDirector.new()
	audio.setup(profile)
	add_child(audio)
	add_child(GameCursor.new())
	_install_ui()
	await get_tree().process_frame
	await get_tree().process_frame
	await start(ContentRepository.load_all(), profile, audio)


func _install_ui() -> void:
	_ui.layer = 0
	add_child(_ui)
	_ui.add_child(hud)
	_ui.add_child(draft)
	_ui.add_child(menu)
	_ui.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.color = Color("#07091b")
	_cover.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	AstralUi.title(_label, 32)
	_label.text = tr("TR_LOAD")
	draft.requested.connect(_choose)
	draft.revealed.connect(_reward_sound)
	menu.resume_requested.connect(_resume)
	menu.retry_requested.connect(_restart)
	menu.leave_requested.connect(_leave)


func start(
	repo: ContentRepository, profile: ProfileStore, audio: AudioDirector, loads: CoverLoads = null
) -> void:
	_repo = repo
	_profile = profile
	_audio = audio
	_loads = loads
	_seeds = RunSeeds.new(RunSeeds.resolve(Main.fixed_seed, Main.STAGE_SEED))
	if embedded:
		_install_ui()
	await _build()


func _build() -> void:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", BIOME)
	sim = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, TrialWorld, _seeds.next()
	)
	sim.prepare(_repo)
	driver = SimDriver.new()
	driver.name = "TrialDriver"
	driver.setup(sim)
	driver.paused = true
	add_child(driver)
	view = WorldViewRoot.new()
	view.name = "TrialView"
	# Prepare these bodies under the cover. The court has no campaign boss rooms.
	view.encounter_bosses = PackedInt32Array(sim.CHAMPIONS)
	view.stage.prop_style = biome.id
	view.stage.mood = biome.mood
	view.stage.look = biome.look
	view.actors.shared_parts.footlight = true
	view.telegraphs.use_runic_marks()
	view.actors.hero_look = Wardrobe.look(
		_repo, Wardrobe.worn_robe(_repo, _profile), Wardrobe.chosen_affinity(_repo, _profile)
	)
	add_child(view)
	var jobs := ViewBuildQueue.new()
	view.queue_pools(jobs, driver.reader, biome.palette, false)
	jobs.add("court", _build_court)
	view.queue_stage(jobs, biome.palette, sim.RADIUS, false)
	if _loads != null:
		await _loads.build_view(get_tree(), jobs)
	else:
		while not jobs.step(9.0):
			await get_tree().process_frame
	# Use the very same IsoRig as the campaign. WorldViewRoot follows the Keeper.
	view.status_fx.compact_crowds = true
	view.rig.snap_to(SimPlane.to_3d(sim.player_pos()))
	view.rig.shake_enabled = GameSettings.get_value(_profile, "shake") == "on"
	view.ink.set_style(InkPass.style_from_setting(GameSettings.get_value(_profile, "outline")))
	var controls := PlayerInput.new(view.rig, driver.reader, AimAssist.make(_repo, _profile))
	controls.actors = view.actors
	view.add_child(controls)
	driver.input_source = controls.sample
	_audio.attach(driver.reader, BIOME)
	driver.ticked.connect(view.note_tick)
	driver.ticked.connect(_audio.sync.bind(driver.reader))
	driver.ticked.connect(_tick)
	driver.frame_ticked.connect(_sync)
	hud.setup(sim, driver.reader)
	_shown_phase = 0
	_sound_phase = 0
	_sound_tick = -1
	ready_to_play = true
	_cover.hide()
	_pause(false)
	_sync()
	if not embedded:
		print("The Trials ready")


func _build_court() -> void:
	court = Court.new()
	view.add_child(court)
	court.setup(sim.centre, sim.RADIUS)
	band = SealView.new()
	view.add_child(band)
	band.setup(sim.centre, sim.RADIUS)
	magic = CourtMagic.new()
	view.add_child(magic)
	magic.setup(sim.centre, sim.RADIUS)
	altars = Altars.new()
	view.add_child(altars)
	altars.setup(sim.centre)


func _pause(on: bool) -> void:
	driver.paused = on
	driver.latch.drop_presses()
	view.process_mode = PROCESS_MODE_DISABLED if on else PROCESS_MODE_INHERIT
	hud.visible = not on


func _show_offer() -> void:
	_pause(true)
	draft.present(sim.ledger, sim.recovered, sim)
	if sim.ledger.phase == &"shop":
		_audio.play(&"shop_open", null, 1.0, -4.0)


func _reward_sound(tier: int) -> void:
	# Cue the rarest face once, including a skipped deal or reduced motion.
	if CardDeal.high(tier):
		_audio.play(&"altar_open", null, 1.16 if tier == CardFrames.LEGENDARY_TIER else 1.0, -4.0)
	else:
		_audio.play(&"chest_open", null, 1.1 if tier == 1 else 1.0, -5.0)


func _choose(index: int) -> void:
	if not ready_to_play or menu.visible or not draft.visible:
		return
	if not sim.choose(index, draft.school):
		return
	if index >= 0:
		_audio.play(&"item_pickup", null, 1.12, -3.0)
	if sim.choosing_card():
		_show_offer()
	else:
		draft.hide()
		if sim.at_altars():
			view.rig.snap_to(SimPlane.to_3d(sim.player_pos()))
		_pause(false)
		_sync()


func _tick() -> void:
	if sim.player_dead():
		_pause(true)
		_audio.play(&"boss_door_seal", null, 0.8)
		menu.present(sim, not embedded, hud.pad_active)
		return
	if _sound_phase != sim.phase_number:
		_sound_phase = sim.phase_number
		_sound_tick = -1
	# Hit-stop advances the world tick while the combat clock stands still.
	if _sound_tick == sim.combat_ticks:
		return
	_sound_tick = sim.combat_ticks
	if sim.combat_ticks > 0 and sim.combat_ticks == sim.director.duration:
		_audio.play(&"boss_telegraph_tidecaller", null, 1.16, -3.0)
	if sim.court.frenzy_tick == sim.tick:
		_audio.play(&"deep_portal_open", null, 1.15)
	elif sim.court.stir_tick == sim.tick:
		_audio.play(&"boss_judge_echo", null, 1.1, -3.0)
	if sim.choosing_card():
		if sim.round_in_cycle() == sim.Ledger.CYCLE:
			_audio.play(&"boss_phase", null, 0.8)
			# Prepare a fresh body for the next rotation during the reward break.
			view.actors.bosses.keep(view.actors, sim.director.star_kind)
		_show_offer()
		return
	if sim.at_altars():
		return
	if sim.altar_tick == sim.tick:
		_audio.play(&"item_pickup", null, 1.12, -3.0)
	if sim.director.marked() and sim.combat_ticks == sim.Director.STAR_AT - sim.Director.TELL:
		_audio.play(&"boss_door_seal", null, 0.96, -2.0)
	if sim.director.arena.active:
		_event_audio()
	if not sim.seal.active or sim.seal.updated_at != sim.tick:
		return
	if sim.seal.age == 1:
		_audio.play(&"boss_shade_relight", null, 0.9)
		hud.hazard(sim.seal.pattern)
	if sim.seal.age == sim.seal.impact_tick():
		_audio.play(&"boss_laser", null, 0.82, -4.0)
	if sim.seal.elite_hit:
		hud.announce(tr("TR_SEAL_HIT"), "", hud.MINT)


func _event_audio() -> void:
	var a := sim.director.arena
	if a.age == 1:
		var cue: StringName = &"curse_gain" if a.is_curse() else EVENT_SOUNDS[a.kind]
		_audio.play(cue, null, 0.91, -2.0)
	if a.casting and a.warning_fraction() == 0.0:
		match a.kind:
			&"flood":
				_audio.play(&"boss_tide_pull", null, 1.08, -3.0)
			&"divide":
				_audio.play(&"boss_judge_echo", null, 1.04, -3.0)
			&"crowns_gaze":
				_audio.play(&"boss_telegraph_colossus", null, 1.0, -3.0)
	if a.kind == &"tithe" and a.blast_tick == sim.tick:
		_audio.play(&"altar_open", null, 1.13, -2.0)


func _sync() -> void:
	view.sync()
	band.sync(sim.seal)
	magic.sync(sim)
	altars.sync(sim.altars, sim.altar_ids, sim.nearby)
	court.react(
		sim.court.points >= sim.Crowd.STIR,
		sim.tick < sim.trial_spells.frenzied_until,
		sim.director.arena.active and sim.director.arena.is_curse()
	)
	if _shown_phase != sim.phase_number:
		_shown_phase = sim.phase_number
		court.set_cycle(sim.cycle())
		hud.new_phase()
	hud.track_keeper(view.rig.camera)


func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play or _leaving:
		return
	if not event.is_action_pressed(&"pause") and not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if menu.visible:
		if not sim.player_dead():
			_resume()
	elif not sim.player_dead():
		_pause(true)
		draft.hide()
		menu.present(sim, not embedded, hud.pad_active)


func _resume() -> void:
	menu.hide()
	if sim.choosing_card():
		# Keep the selected school, focus and deal progress across Pause.
		draft.show()
	else:
		_pause(false)


func _restart() -> void:
	if not ready_to_play or _leaving or (_loads != null and _loads.busy()):
		return
	ready_to_play = false
	menu.hide()
	_cover.show()
	_audio.detach()
	if _loads != null:
		await _loads.behind(get_tree(), _loads.cover.get_parent(), _rebuild, Main.FADE_SECONDS)
	else:
		await _rebuild()


func _rebuild() -> void:
	await get_tree().process_frame
	driver.queue_free()
	if _loads != null:
		_loads.retire(get_tree(), view)
	else:
		view.queue_free()
	await get_tree().process_frame
	await _build()


func _leave() -> void:
	if not ready_to_play or _leaving or (_loads != null and _loads.busy()):
		return
	_leaving = true
	_audio.detach()
	if embedded:
		leave_requested.emit()
	else:
		get_tree().quit()


func _process(delta: float) -> void:
	if _cover.visible and not ViewPrefs.reduced_motion:
		_elapsed += delta
		_label.modulate.a = 0.76 + 0.24 * cos(_elapsed * 3.5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not embedded and not _leaving:
		# Let any in-flight view builder hand its resources back before quitting.
		_leaving = true
		while not ready_to_play:
			await get_tree().process_frame
		_audio.detach()
		get_tree().quit()


func _exit_tree() -> void:
	if not embedded:
		WorldViewRoot.drop_prebuilt()
		BossPieceModels.clear_cache()
