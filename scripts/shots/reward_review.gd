extends "fold_review.gd"
## Capture a three-card offer and the Fortune Shrine using the campaign HUD.
## -- starfall OUTPUT [normal|calm|es] [--film] at --fixed-fps 60
## This sets up the offer, the purse and two seeded outcomes. Movement,
## card deal and flight, bonus application, rolls and receipts are live.

const Reel := preload("review_sequence.gd")
var _film := Reel.new()


func _plan() -> FloorPlan:
	var def: RunDefinition = _repo.get_def(&"run", RunSaver.RUN_ID)
	for seed_value in range(42, 110):
		var run := RunState.start(seed_value, ContentCompiler.compile_run(def), &"gun")
		run.floor_index = 3
		run.routes = PackedInt32Array([0, 0, 0])
		run.biome_order[2] = def.biomes.find(StringName(_study))
		var plan := FloorPlan.next_floor(run, def.biomes, {}, ViewPrefs.reduced_motion)
		plan.repo = _repo
		plan.build()
		if plan.world != null and Gamble.present(plan.world):
			print("REWARD seed ", seed_value, " ", plan.biome.id)
			return plan
	return null


func _region() -> void:
	if _variant == "es":
		TranslationServer.set_locale("es")
	_world.shards = 360
	_step(_world.boss_flow.arrive_left + 2)
	_main.ui.show()
	_main.hints.hide()
	var at := _world.gamble_pos
	var approach := Gamble.front(at, _world.floor_layout.start_pos)
	_put(approach)
	_step(1)
	_focus(at)
	for n in 156:
		await RenderingServer.frame_post_draw
	var reward := _world.add_reward(RewardStore.Kind.ALTAR, approach, 0)
	var i := _world.rewards.index_of(reward)
	var offer := PackedInt32Array(
		[
			Offers.power_code(RunPowers.Kind.FLEET),
			Offers.spell_code(Spells.SECOND_HAND),
			Offers.power_code(RunPowers.Kind.CHARM)
		]
	)
	_world.rewards.set_offer(i, offer)
	_world.choosing = reward
	_world.actors.set_pos(0, approach)
	var cards := _main._hud.pick_panel()
	_film.begin(_out, "deal")
	for t in 232:
		var frame := InputFrame.new()
		if t == 132:
			cards._set_focus(2)
		if t == 160:
			cards._on_clicked(2)
			frame = _main.driver.latch.close_frame(Vector2.ZERO, Vector2.RIGHT, 1.0)
		await _tick(frame)
		if t in [10, 36, 57, 91, 150, 166, 186, 212]:
			await _save("card-%03d" % t, 0)
	_film.finish()
	if _reader.choosing() or RunPowers.copies(_world, RunPowers.Kind.CHARM) != 1:
		_failed = true
		push_error("The card never reached the inventory")
		return
	_focus(at, 15.0)
	_put(approach)
	_step(2)
	for n in 20:
		await RenderingServer.frame_post_draw
	_film.begin(_out, "fortune")
	for t in 274:
		var frame := InputFrame.new()
		if t in [12, 144]:
			_put(approach)
			_world.gamble_table.fail_permille = 0 if t == 12 else 1000
			frame.pressed = InputFrame.INTERACT
			frame.held = InputFrame.INTERACT
		await _tick(frame)
		if t in [0, 29, 66, 104, 127, 163, 210, 230, 273]:
			await _save("fortune-%03d" % t, 0)
	_film.finish()
	if _world.gamble_uses != 2 or _world.gamble_wins != 1 or _world.gamble_fail_tick < 0:
		_failed = true
		push_error("Expected one win and one die")


func _tick(frame: InputFrame) -> void:
	_world.step(frame)
	_main.driver.ticked.emit()
	_main.driver.frame_ticked.emit()
	await RenderingServer.frame_post_draw
	_film.write(root)
