class_name FloorHud
extends RefCounted
## Builds a run floor's HUD and wires it to the floor's driver. It sets up the "New: ..." line's known enemies,
## the minimap's rooms already entered, the dash and vent cues, the hints' place under the phase lines, and the
## reward panels whose picks are input. Main keeps the floor's lifetime; this keeps the HUD's wiring in one place.


static func build(main: Main, prepared: Hud = null) -> Hud:
	var hud := prepared if prepared != null else Hud.new()
	hud.fusion.codex = main.codex
	if main.codex != null and main.codex_recorder.enabled:  # "New: ..." only for enemies this profile hasn't met
		hud.phase_hud.set_known_kinds(main.codex_catalog().known_kinds(main.codex))
	hud.minimap.state.preset = main.saves.rooms.duplicate()  # The rooms already entered
	if main.view != null and main.view.door_runes != null:  # Their runes dim for those rooms too
		main.view.door_runes.seed_visited(main.saves.rooms)
	if hud.get_parent() == null:
		main.ui.add_child(hud)
		main.ui.move_child(hud, 0)
	else:
		hud.process_mode = Node.PROCESS_MODE_INHERIT
		hud.show()
	main.teach = TeachCues.new()
	var teach_fx := TeachWorldFx.new()
	main.view.add_child(teach_fx)
	main.teach.setup(main.hint_store, hud, teach_fx)
	hud.add_child(main.teach)
	main.hints.stack_under = hud.phase_hud  # A top hint sits under the phase lines
	main.hints.follow_rewards(hud.pick_panel())
	MetaHooks.archive_reward(main, main.view.actors.actor_node(main.driver.reader.actor_id(0)))
	main.vent_lesson = VentLesson.new(main, hud.heat_meter)
	hud.kit_hud.follow_device(main.hints, main.driver.reader)
	set_device(hud, main.hints.device == InputRebind.PAD)
	main.driver.add_child(main.vent_lesson)
	if main.run.floor_index == 1 and main.run.loop == 1:
		var marks := GroundControls.new(
			main.driver.reader, main.hints, main.view.stage.floor_material
		)
		marks.follow_map(hud.minimap.inspection)
		main.view.add_child(marks)
	# Rewards: a pick is input; so is a shop action, a swap answer and a Constellation
	for p: ModalPanel in [hud.pick_panel(), hud.shop.panel, hud.swap, hud.constellation]:
		p.picked.connect(main.driver.latch.note_pick)
	hud.swap.moved.connect(main.driver.latch.queue_wand_move)  # And its reorders and inserts.
	hud.sync(main.driver.reader)
	return hud


## A prepared HUD may have detected a connected but inactive pad.
## Initialize all three action labels from the last input before exposing it.
static func set_device(hud: Hud, pad: bool) -> void:
	hud.ability_squares.pad_active = pad
	hud.boss_bar.heart.pad_active = pad
	hud.boss_bar.heart.joy_name = Input.get_joy_name(0) if pad else ""
	hud.interact.set_device(pad)


static func arrival(main: Main, biome_key: String, fresh: bool) -> void:
	var reader := main.driver.reader
	var run := main.run
	main._hud.show_floor(
		run.floor_index,
		biome_key,
		run.is_deep() and not run.final_fight,
		reader.shards_left_behind() if fresh else 0,
		run.loop,
		RunCarry.hp_grown(run) if fresh else 0,
		LoopRules.newest(run) if fresh else &"",
		fresh or reader.arriving(),
		int(run.carry.get(RunCarry.GATHERED, 0)) if fresh else 0,
		int(run.carry.get(&"shards", 0))
	)
