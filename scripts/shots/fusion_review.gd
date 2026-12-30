extends SceneTree
## Capture helper for the live recipe panel and forged weapon effects. The game camera and HUD
## read deterministic worlds with fixed loadouts. Run with a renderer and -- out=<folder>.

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const PANEL := preload("res://src/presentation/hud/fusion_panel.gd")
const R := FusionRecipes.Recipe

var _out := ""
var _only := ""
var _viewport: SubViewport
var _panel: Control
var _view: WorldViewRoot


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=").trim_suffix("/") + "/"
		elif arg.begins_with("only="):
			_only = arg.trim_prefix("only=")
	if _out == "" or DirAccess.make_dir_recursive_absolute(_out) != OK:
		push_error("Specify an output folder with -- out=<folder>.")
		quit(1)
		return
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1920, 1080)
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	root.add_child(_viewport)
	_render.call_deferred()


func _render() -> void:
	if _only in ["", "book"]:
		await _book()
	TranslationServer.set_locale("en")
	if _only in ["", "pair"]:
		await _pair()
	if _only in ["terrain", "gun"]:
		await _terrain(&"gun", &"ruins")
	if _only in ["terrain", "blade"]:
		await _terrain(&"blade", &"frozen_shore")
	quit(0)


func _book() -> void:
	var w := F.world(&"gun", [&"gun_laser", &"storm_core", &"frost_core", &"gun_homing"])
	CardLevels.set_level(w, W.item(w, &"storm_core"), 3)
	Spells.take(w, Spells.SKY_STRIKE)
	w.step(W.frame(InputFrame.INTERACT))
	var reader := WorldReader.new(w)
	_panel = PANEL.new()
	_viewport.add_child(_panel)
	TranslationServer.set_locale("en")
	_panel.sync(reader)
	await _grab("book_en", 22)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	TranslationServer.set_locale("es")
	await _grab("confirm_es", 22)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	F.pick(w, InputFrame.PICK_CANCEL)
	_panel.sync(reader)
	var codex := CodexStore.new(ProfileStore.new(""))
	var recorder := CodexRecorder.new(codex, CodexCatalog.build(W.repo()))
	recorder.attach(reader)
	F.fuse(w, R.LIVE_RAIL)
	recorder.observe(reader)
	recorder.detach()
	_panel.codex = codex
	var revisit := F.world(&"gun", [&"gun_laser", &"storm_core"])
	revisit.step(W.frame(InputFrame.INTERACT))
	_panel.sync(WorldReader.new(revisit))
	await _grab("known_es", 20)
	F.pick(revisit, InputFrame.PICK_CANCEL)
	_panel.sync(WorldReader.new(revisit))
	var empty := F.world(&"gun", [&"gun_laser"])
	empty.step(W.frame(InputFrame.INTERACT))
	_panel.sync(WorldReader.new(empty))
	await _grab("no_match_es", 20)
	_panel.queue_free()
	await process_frame


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	_panel._input(e)


func _grab(file: String, settle := 6) -> void:
	for k in settle:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := _viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var err := img.save_png(_out + file + ".png")
	if err != OK:
		push_error(error_string(err))
	print("fusion ", file, " -> ", _out)


func _mount(w: World, biome_id: StringName) -> void:
	if _view != null:
		_view.free()
	_view = WorldViewRoot.new()
	_viewport.add_child(_view)
	var biome: BiomeDefinition = W.repo().get_def(&"biomes", biome_id)
	_view.stage.mood = biome.mood
	_view.stage.prop_style = biome.id
	_view.stage.look = biome.look
	_view.setup(WorldReader.new(w), biome.palette, 20.0)
	_view.rig.snap_to(Vector3.ZERO)
	_view.rig.set_process(false)
	_view.rig.set_physics_process(false)
	_view.rig.camera.current = true
	_view.sync()


func _pair() -> void:
	var w := (
		F
		. world(
			&"gun",
			[&"gun_laser", &"storm_core"],
			[
				[Vector2(1.7, 1.55), 50000],
				[Vector2(-1, -1.6), 50000],
				[Vector2(3.0, -0.75), 50000],
			]
		)
	)
	F.fuse(w, R.LIVE_RAIL)
	w.forge.entry = -1
	w.actors.set_pos(0, Vector2(-4.2, 0))
	W.run(w, 1, 0, W.S)
	W.run(w, 29)
	_mount(w, &"red_canyon")
	await _grab("rail_charged", 14)
	w.actors.set_pos(0, Vector2(1.25, -4.1))
	W.run(w, 80)
	W.run(w, 1, 0, W.S, 1024)
	W.run(w, 4)
	_view.sync()
	await _grab("rail_crossed")
	W.run(w, 105)
	_view.sync()
	await _grab("rail_decay")
	w = F.world(&"blade", [&"heavy", &"fissure"])
	F.fuse(w, R.EARTHBREAKER)
	w.forge.entry = -1
	w.actors.set_pos(0, Vector2(-2, 0.5))
	PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
	W.run(w, 14)
	w.actors.set_pos(0, Vector2(0, -1.5))
	PlayerKit.swing_arc(w, 1024, 15, w.take_root(), &"", 1)
	W.run(w, 19)
	w.actors.set_pos(0, Vector2(-2, -2))
	w.add_dummy(Vector2(1.5, 0.3), 0.36, 5000)
	w.add_dummy(Vector2(0.1, 1.3), 0.36, 5000)
	_mount(w, &"frozen_shore")
	await _grab("cracks", 14)
	PlayerKit.swing_arc(w, 512, 16, w.take_root(), &"", w.player.combo.size() - 1)
	W.run(w, 6)
	_view.sync()
	await _grab("eruption")
	W.run(w, 7)
	_view.sync()
	await _grab("aftershock")
	W.run(w, 12)
	_view.sync()
	await _grab("crack_decay")


## Reuse a single dressed, generated room and camera per weapon. Restore the complete arrival
## snapshot between takes so no previous mark, damage, shot, cooldown or blessing leaks across.
func _film_biome() -> StringName:
	match _only:
		"ice":
			return &"frozen_shore"
		"night":
			return &"night_rocks"
	return &"ruins"


func _terrain(weapon: StringName, biome_id: StringName) -> void:
	var repo := W.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(42, ContentCompiler.compile_run(def), weapon)
	run.floor_index = 3
	run.routes = PackedInt32Array([0, 0, 0])
	run.biome_order[2] = def.biomes.find(biome_id)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.stage_seed = 42
	plan.build()
	if plan.world == null or plan.err != "":
		push_error(plan.err)
		return
	var w := plan.world
	var f := w.floor_layout
	w.boss_flow.arrive_left = 0
	var shrine := FusionShrine.read(w)
	w.actors.set_pos(0, Gamble.front(shrine.pos, f.start_pos))
	w.actors.hp[0] = 100000
	w.actors.max_hp[0] = 100000
	var baseline := WorldSnapshot.take(w)
	var floor_walls: Array[Obb] = w.walls.duplicate()
	var center := _playground(w)
	print("TERRAIN ", plan.biome.id, " ", center, " ", f.rooms[f.room_of(center)])
	_mount(w, biome_id)
	_view.rig.view_size = 13.5
	_view.rig.camera.size = 13.5
	_view.rig.snap_to(SimPlane.to_3d(center, 0.41))
	var recipes := (
		[R.EARTHBREAKER, R.ICE_MILL, R.THUNDERHEAD, R.GLASS_LANCE]
		if weapon == &"blade"
		else [
			R.LIVE_RAIL,
			R.HARVEST_MOON,
			R.RETURN_STROKE,
			R.EVENT_HORIZON,
			R.CALVING_TIDE,
			R.SEAL_OF_RUIN,
			R.STORM_ROOST,
			R.FURNACE_CHOIR,
			R.SUNWHEEL,
			R.BRIAR_TIDE,
		]
	)
	for recipe: int in recipes:
		# Live arenas add temporary barriers. Restoration needs the original static geometry.
		w.set_walls(floor_walls.duplicate())
		w.prepare_wall(f.boss_door_wall)
		var err := WorldSnapshot.apply(w, baseline)
		if err != "":
			push_error(err)
			return
		w.add_item(W.item(w, FusionRecipes.primary(recipe)))
		w.add_item(W.item(w, FusionRecipes.secondary(recipe)))
		F.fuse(w, recipe)
		if w.forge.result != recipe:
			push_error("Missing recipe %d" % recipe)
			continue
		w.actors.set_pos(0, center)
		w.vel = Vector2.ZERO
		await _play(w, center, recipe)


func _playground(w: World) -> Vector2:
	var f := w.floor_layout
	for k in f.rooms.size():
		if k in [f.boss_room, f.shop_room, f.start_room]:
			continue
		var hall := f.rooms[k]
		if hall.size.x < 11.0 or hall.size.y < 9.0:
			continue
		var center := hall.get_center()
		if w.wall_entry(center - Vector2(4, 0), center + Vector2(4, 0), 0.7) >= 0.0:
			continue
		if w.wall_entry(center - Vector2(0, 3.3), center + Vector2(0, 3.3), 0.7) >= 0.0:
			continue
		return center
	return f.rooms[f.start_room].get_center()


func _foe(w: World, spot: Vector2, kind := ActorStore.Kind.CHARGER) -> int:
	var id := w.add_enemy(kind, spot)
	var i := w.actors.index_of(id)
	w.actors.invuln[i] = 0
	w.actors.hp[i] = 5000
	w.actors.max_hp[i] = 5000
	w.actors.state[i] = EnemyAi.State.MOVE
	w.actors.cd[i] = 900
	return id


func _scene(w: World, file: String) -> void:
	_view.sync()
	var list := []
	for m in w.forge.marks:
		if not list.has(m.kind):
			list.append(m.kind)
	print("FORGE ", file, " ", w.tick, " ", list)
	await _grab(file, 8)


func _play(w: World, c: Vector2, recipe: int) -> void:
	match recipe:
		R.LIVE_RAIL:
			w.actors.set_pos(0, c - Vector2(4, 0))
			W.run(w, 1, 0, W.S)
			W.run(w, 107)
			w.actors.set_pos(0, c + Vector2(0.7, -3.2))
			_foe(w, c + Vector2(1.7, 0.84))
			_foe(w, c + Vector2(-1.3, -1.32), ActorStore.Kind.NEEDLE)
			W.run(w, 1, 0, W.S, 1024)
			W.run(w, 3)
			await _scene(w, "arena_rail")
		R.EARTHBREAKER:
			w.actors.set_pos(0, c - Vector2(1.85, 0))
			PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
			W.run(w, 11)
			w.actors.set_pos(0, c - Vector2(0, 1.53))
			PlayerKit.swing_arc(w, 1024, 15, w.take_root(), &"", 1)
			W.run(w, 12)
			w.actors.set_pos(0, c - Vector2(1.87, 2.0))
			_foe(w, c + Vector2(1.15, 0.4))
			_foe(w, c + Vector2(0.16, 1.5), ActorStore.Kind.NEEDLE)
			await _scene(w, "arena_faults")
			PlayerKit.swing_arc(w, 512, 16, w.take_root(), &"", w.player.combo.size() - 1)
			W.run(w, 6)
			await _scene(w, "arena_eruption")
			W.run(w, 7)
			await _scene(w, "arena_aftershock")
		R.ICE_MILL:
			var start := c - Vector2(1.7, 0)
			w.actors.set_pos(0, start)
			for side: int in [-1, 1]:
				var id := _foe(w, start + Vector2(2.0, 1.4 * side))
				w.actors.frozen_t[w.actors.index_of(id)] = 150
			PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
			W.run(w, 30)
			await _scene(w, "arena_mill")
			w.actors.set_pos(0, start - Vector2(1.7, 0.6))
			PlayerKit.swing_arc(w, 2048, 15, w.take_root(), &"", 1)
			W.run(w, 8)
			await _scene(w, "arena_recall")
		R.STORM_ROOST:
			var start := c - Vector2(2.1, 0)
			w.actors.set_pos(0, start)
			for side: int in [-1, 0, 1]:
				var id := _foe(w, start + Vector2(3.15, 1.72 * side), ActorStore.Kind.NEEDLE)
				w.actors.frozen_t[w.actors.index_of(id)] = 155
			W.run(w, 1, 0, W.S)
			W.run(w, 33)
			await _scene(w, "arena_feathers")
			W.run(w, 1, 0, W.S)
			await _until(w, &"fork", 44)
			W.run(w, 6)
			await _scene(w, "arena_fork")
		R.SUNWHEEL, R.BRIAR_TIDE:
			w.actors.set_pos(0, c - Vector2(2.4, 0))
			W.run(w, 1, 0, W.S)
			await _until(w, &"sunwheel" if recipe == R.SUNWHEEL else &"briar_bloom", 120)
			W.run(w, 5)
			await _scene(w, "arena_" + FusionRecipes.id(recipe))
		R.THUNDERHEAD, R.GLASS_LANCE:
			w.actors.set_pos(0, c - Vector2(1.46, 0))
			PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
			W.run(w, 6)
			await _scene(w, "arena_" + FusionRecipes.id(recipe))
			await _until(w, &"thunderbolt" if recipe == R.THUNDERHEAD else &"splinter", 96)
			W.run(w, 4)
			await _scene(w, "release_" + FusionRecipes.id(recipe))
		R.FURNACE_CHOIR:
			w.actors.set_pos(0, c - Vector2(1.93, 0))
			var step := FurnaceChoir.gap(w, Modifiers.bolt(w))
			W.run(w, step * 3 - 4, 0, W.S)
			await _scene(w, "arena_choir")
			W.run(w, 4, 0, W.S)
			W.run(w, 12)
			await _scene(w, "arena_ember")
			await _until(w, &"choir_burst", 120)
			W.run(w, 7)
			await _scene(w, "arena_fire")
		R.HARVEST_MOON:
			w.actors.set_pos(0, c - Vector2(3.88, 0))
			W.run(w, 1, 0, W.S)
			W.run(w, 29)
			_foe(w, c + Vector2(2.1, 1.1))
			await _scene(w, "arena_mines")
			await _until(w, &"moon_burst", 46)
			W.run(w, 7)
			await _scene(w, "arena_chain")
		R.RETURN_STROKE:
			w.actors.set_pos(0, c - Vector2(3.87, 0))
			W.run(w, 76, 0, W.S)
			await _until(w, &"spike", 92)
			w.actors.set_pos(0, c + Vector2(-2, 2.6))
			_foe(w, c + Vector2(0.37, 1.6))
			W.run(w, 12)
			await _scene(w, "arena_lance")
			W.run(w, 21)
			await _scene(w, "arena_crest")
		R.EVENT_HORIZON:
			w.actors.set_pos(0, c - Vector2(4, 0))
			W.run(w, 1, 0, W.S)
			W.run(w, 13)
			var owner := _foe(w, c + Vector2(3.6, 2.7), ActorStore.Kind.NEEDLE)
			for k in 5:
				var p := c + Vector2(-0.88, (k - 2) * 0.29)
				w.queue_projectile(owner, ActorStore.TEAM_ENEMY, p, (c - p) * 0.12, 4, 0.13, 70, 2)
			W.run(w, 7)
			await _scene(w, "arena_capture")
			await _until(w, &"shard", 74)
			W.run(w, 7)
			await _scene(w, "arena_shards")
		R.CALVING_TIDE:
			w.actors.set_pos(0, c - Vector2(3.98, 0))
			W.run(w, 1, 0, W.S)
			W.run(w, 89)
			await _scene(w, "arena_fins")
			_foe(w, c + Vector2(1.6, 0.6))
			W.run(w, 1, 0, W.S)
			W.run(w, 30)
			await _scene(w, "arena_surge")
		R.SEAL_OF_RUIN:
			W.run(w, 1, 0, W.S)
			W.run(w, 39)
			await _scene(w, "arena_seals")
			var seals := F.marks(w, &"seal")
			if not seals.is_empty():
				_foe(w, seals[0].a)
				W.run(w, 7)
				await _scene(w, "arena_implosion")
			W.run(w, 29)
			W.run(w, 1, 0, W.S)
			W.run(w, 6)
			await _scene(w, "arena_gather")


func _until(w: World, kind: StringName, limit: int) -> void:
	for k in limit:
		if not F.marks(w, kind).is_empty():
			return
		W.run(w, 1)
