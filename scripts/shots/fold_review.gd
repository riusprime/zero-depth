extends SceneTree
## Renderer checks for the gate pair and neighbouring palettes. The review runs through
## the normal floor builder, driver and world view. Saves, unlocks and settings stay in memory.
## --fixed-fps 60 -s scripts/shots/fold_review.gd -- gates D:/path/to/frames
## Studies include void, starfall, wispwood and night_rocks. Append "low" or "calm".

var _main: Main
var _repo: ContentRepository
var _out := ""
var _study := ""
var _variant := ""
var _failed := false
var _world: World
var _reader: WorldReader


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	var args := OS.get_cmdline_user_args()
	if (
		args.size() < 2
		or (
			args[0]
			not in ["gates", "void", "starfall", "wispwood", "night_rocks", "warden", "regent"]
		)
	):
		push_error("Supply a study and output directory")
		quit(2)
		return
	_study = args[0]
	_out = args[1]
	if DirAccess.make_dir_recursive_absolute(_out) != OK:
		quit(3)
		return
	_variant = args[2] if args.size() >= 3 else ""
	print("FOLD_REVIEW ", _study, " ", _variant, " ", RenderingServer.get_video_adapter_name())
	ProfileStore.use_shared(ProfileStore.new(""))
	if args.has("--boost-graphics"):
		GameSettings._first_look(ProfileStore.shared(), true)
	RunSaveStore.use_shared(RunSaveStore.new(""))
	root.size = Vector2i(1600, 900)
	_main = Main.new()
	root.add_child(_main)
	TranslationServer.set_locale("en")
	for child in _main.get_children():
		if child is GameCursor:
			child.set_process(false)
	_main._set_menu(null)
	if not args.has("--play"):
		_main.toast.hold = func() -> bool: return true
	_repo = ContentRepository.load_all()
	await process_frame
	ViewPrefs.reduced_motion = _variant == "calm"
	ViewPrefs.effects_density = "low" if _variant == "low" else "high"
	var plan := _plan()
	if plan == null:
		push_error("No suitable gate pair")
		quit(4)
		return
	_main._adopt_run(plan)
	_main._open_floor_now(plan)
	_main.driver.set_physics_process(false)
	_main.driver.set_process(false)
	_main.hints.hide()
	_main.ui.hide()
	_main.toast.hide()
	_world = _main.driver.world
	_reader = _main.driver.reader
	_world.actors.invuln[0] = 10000000
	_world.spawner = null
	if _study == "gates":
		await _gates()
	elif _study == "warden":
		await _warden()
	elif _study == "regent":
		await _regent()
	else:
		await _region()
	_main._end_stage()
	await process_frame
	AstralCardArt.finish_icons()
	_main.queue_free()
	await process_frame
	PackFx.finish_reads()
	WorldViewRoot.drop_prebuilt()
	BossPieceModels.clear_cache()
	await process_frame
	await process_frame
	quit(1 if _failed else 0)


func _build_id() -> StringName:
	return &"gun"


func _plan() -> FloorPlan:
	var def: RunDefinition = _repo.get_def(&"run", RunSaver.RUN_ID)
	var require_forge := _study == "void" and _variant == "record"
	for seed_value in range(42, 298 if require_forge else 68):
		# The recording covers both devices. A normal gameplay seed can now lack a forge.
		if require_forge and FusionShrine.roll(seed_value, def.floors) != 3:
			continue
		var run := RunState.start(seed_value, ContentCompiler.compile_run(def), _build_id())
		run.floor_index = 3
		run.routes = PackedInt32Array([0, 0, 0])
		if _study == "regent":
			run.floor_index = 4
			run.routes.append(Routes.Route.DEEP)
			run.purple_floors.append(3)
		elif _study == "void":
			run.routes[2] = Routes.Route.DEEP
			run.purple_floors.append(2)
		else:
			var id := &"ruins" if _study in ["gates", "warden"] else StringName(_study)
			run.biome_order[2] = def.biomes.find(id)
		var plan := FloorPlan.next_floor(run, def.biomes, {}, ViewPrefs.reduced_motion)
		plan.repo = _repo
		plan.build()
		var f := plan.world.floor_layout
		if (
			_study == "gates"
			and (
				plan.world.purple == null
				or f.portal_angle != f.deep_portal_angle
				or f.portal_pos.distance_to(f.deep_portal_pos) > 8.0
			)
		):
			continue
		print("FOLD_SEED ", run.run_seed, " floor ", run.floor_index, " biome ", plan.biome.id)
		return plan
	return null


func _step(count: int) -> void:
	step_review(_main, count)


static func step_review(main: Main, count: int) -> void:
	var driver := main.driver
	for step in count:
		driver.world.step(InputFrame.new())
		driver.ticked.emit()
	driver.frame_ticked.emit()


func _focus(at: Vector2, width: float = -1.0) -> void:
	var rig := _main.view.rig
	if width > 0.0:
		rig.view_size = width
	rig.snap_to(SimPlane.to_3d(at, 0.55))


func _put(at: Vector2) -> void:
	_world.actors.set_pos(0, at)
	_world.vel = Vector2.ZERO


func _save(label: String, settle: int = 4) -> void:
	for n in settle:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := _out.path_join(_study + "-" + label + ".png")
	if img.save_png(path) != OK:
		push_error("Could not save " + path)
		_failed = true
	print(
		"FOLD_FRAME ",
		path,
		" draw_calls ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" triangles ",
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	)


func _gates() -> void:
	var f := _world.floor_layout
	var b := _world.boss_flow
	_step(b.arrive_left)
	_put(f.purple_pos + Vector2(0.35, 0.0))
	_step(1)
	_world.step(InputFrame.make(Vector2i.ZERO, 0, 1000, InputFrame.INTERACT, InputFrame.INTERACT))
	_main.driver.ticked.emit()
	if not PurpleRunes.earned(_world):
		push_error("Rune interaction failed")
		_failed = true
		return
	_put(f.boss_door_inside(2.4))
	_step(4)
	var center := f.portal_pos.lerp(f.deep_portal_pos, 0.5)
	var front := f.portal_facing()
	print("FOLD_GATE ", front, " ", f.portal_angle, " ", f.deep_portal_angle)
	var player := center + front * 3.2
	_put(player)
	for i in range(1, _world.actors.size()):
		if _world.actors.dead[i] == 0 and _world.actors.teams[i] == ActorStore.TEAM_ENEMY:
			_world.actors.invuln[i] = 0
			var at := _world.actors.pos(i)
			Damage.hit(_world, i, 9999999, 0, 0, _world.take_root(), 0, at, at)
	_step(1)
	var gameplay := _main.view.rig.view_size
	_focus(center + front * 0.9, 8.5)
	for ticks: int in [24, 58, 90, 139, 173]:
		_step(ticks - (_world.tick - b.opened_tick))
		_focus(center + front * 0.9)
		await _save("pair-%03d" % ticks, 8 if ticks < 90 else 32)
	_focus(player, gameplay)
	await _save("gameplay", 16)
	if _variant == "":
		await _sight_lines(center, player, front, gameplay)
	for route: int in [Routes.Route.NORMAL, Routes.Route.DEEP]:
		var pos := f.deep_portal_pos if route else f.portal_pos
		_put(pos + front * 1.67)
		_step(2)
		_focus(pos + front * 0.5, 6.5)
		await _save("near-%d" % route, 22)
		if b.route_taken >= 0:
			push_error("Approach selected a route")
			_failed = true
	_put(f.deep_portal_pos + front * 0.7)
	_step(1)
	if b.route_taken != Routes.Route.DEEP:
		push_error("The Void gate did not take the player")
		_failed = true
		return
	for k in range(1, b.enter_ticks):
		_step(1)
		if k in [b.enter_ticks / 3, b.enter_ticks * 2 / 3, b.enter_ticks * 5 / 6]:
			await _save("in-%02d" % k)
		elif k % 3 == 0:
			await RenderingServer.frame_post_draw


## Check the same pair from each of the four possible walls. Holding scene
## time gives us a control image of the player with the lens removed.
func _sight_lines(center: Vector2, player: Vector2, front: Vector2, size: float) -> void:
	var rig := _main.view.rig
	var home := rig.rotation.y
	var gate := _main.view.deep_gate
	var pos := _world.floor_layout.deep_portal_pos
	for i in 4:
		rig.rotation.y = home + PI * 0.5 * i
		_put(pos + front * 1.64)
		_step(1)
		_focus(center + front * 0.61, 8.5)
		await _save("side-%d" % i, 11)
		if _world.boss_flow.route_taken >= 0:
			push_error("A sight-line check selected a gate")
			_failed = true
		if i >= 2:
			continue
		paused = true
		await _save("lens-%d" % i)
		gate._relief.lens.visible = false
		await _save("control-%d" % i)
		gate._relief.lens.visible = true
		paused = false
	rig.rotation.y = home
	_put(player)
	_step(1)
	_focus(player, size)
	ViewPrefs.effects_density = "low"
	await _save("low", 18)
	ViewPrefs.effects_density = "high"
	ViewPrefs.reduced_motion = true
	await _save("calm", 15)
	ViewPrefs.reduced_motion = false
	await _save("resumed", 20)
	await _cost()


func _cost() -> void:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var gate := _main.view.deep_gate
	paused = true
	for step in [0, 1, 0, 1, 2, 0]:
		gate._relief.lens.visible = step == 0
		gate.visible = step != 2
		_main.view.gate.visible = step != 2
		var times := PackedFloat32Array()
		for f in 30:
			await RenderingServer.frame_post_draw
			if f >= 9:
				times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		times.sort()
		print("FOLD_GPU ", step, " median ms ", times[10], " p90 ", times[18])
	for step in 3:
		gate._relief.lens.visible = step == 0
		gate.visible = step != 2
		_main.view.gate.visible = step != 2
		root.debug_draw = Viewport.DEBUG_DRAW_OVERDRAW
		await _save("overdraw-%d" % step, 6)
	gate._relief.lens.visible = true
	gate.visible = true
	_main.view.gate.visible = true
	root.debug_draw = Viewport.DEBUG_DRAW_DISABLED
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	paused = false


func _region() -> void:
	var f := _world.floor_layout
	var b := _world.boss_flow
	var stage := _main.view.stage
	print("FOLD_MOOD ", stage.prop_style, " ", stage.environment.tonemap_exposure)
	if _study == "void":
		if stage.edge == null or stage.edge.fold == null or stage.kit == null:
			push_error("Missing Fold sky or kit")
			_failed = true
			return
		print("FOLD_GEOMETRY ", stage.kit.proc_nodes, " ", stage.wall_build_ms)
	_step(maxi(1, b.arrive_left / 2))
	_focus(_world.player_pos())
	await _save("arrive", 12)
	_step(b.arrive_left + 2)
	_focus(_world.player_pos())
	await _save("start", 16)
	var picks := PackedInt32Array()
	for i in f.room_count():
		if i == f.start_room or i == f.boss_room or i in _reader.hidden_rooms():
			continue
		if i == f.shop_room or f.spawn_points[i].is_empty():
			continue
		picks.append(i)
		if picks.size() == 3:
			break
	if f.shop_room >= 0:
		picks.append(f.shop_room)
	for i in picks:
		var at := f.rooms[i].get_center()
		_put(at)
		_step(2)
		_focus(at)
		await _save("room-%d" % i, 16)
		if i == picks[0] and not is_equal_approx(stage.environment.tonemap_exposure, 1.05):
			var old := stage.environment.tonemap_exposure
			stage.environment.tonemap_exposure = 1.05
			await _save("exposure-105", 8)
			stage.environment.tonemap_exposure = old
		if _study == "void" and i == picks[0]:
			var edge := f.rooms[i].position
			for k in f.room_count():
				if k != f.boss_room and k not in _reader.hidden_rooms():
					var p := f.rooms[k].position
					if p.x + p.y < edge.x + edge.y:
						edge = p
			_put(edge + Vector2(3.0, 2.9))
			_step(2)
			_focus(edge)
			await _save("cliff", 18)
			_focus(edge + Vector2(7.0, 1.0))
			await _save("rim", 10)
			_focus(edge + Vector2(-4.0, -4.0))
			await _save("abyss", 10)
	if picks.is_empty():
		return
	var room := picks[0]
	var hero := f.rooms[room].get_center()
	_put(hero)
	if _study == "void":
		_world.add_enemy(ActorStore.Kind.VOID_STALKER, hero + Vector2(-4, 0))
		_world.add_enemy(ActorStore.Kind.VOID_SENTRY, hero + Vector2(0, -5))
		_world.add_enemy(ActorStore.Kind.VOID_KNIGHT, hero + Vector2(5, 0))
		for tick in 154:
			_step(1)
			_focus(hero)
			if tick in [31, 57, 78, 92, 113, 141]:
				_log_actors(tick)
				await _save("pack-%03d" % tick)
			elif tick % 3 == 0:
				await RenderingServer.frame_post_draw
	_main.ui.show()
	_step(2)
	_focus(hero)
	await _save("hud")


func _regent() -> void:
	_step(_world.boss_flow.arrive_left + 1)
	var here := _world.player_pos() + Vector2(2.4, -2.35)
	_put(here)
	var at := here - Vector2(4.12, -1.42)
	var id := Elites.spawn(_world, ActorStore.Kind.FAULT_REGENT, at, Elites.Source.DEV)
	var i := _world.actors.index_of(id)
	_world.actors.cd[i] = 62
	_world.actors.fire_cd[i] = 500
	var rig := _main.view.rig
	var normal := rig.view_size
	var home := rig.rotation.y
	var middle := at.lerp(here, 0.62)
	_focus(middle, 9.6)
	for tick in 215:
		_step(1)
		_focus(middle)
		if tick == 59:
			_log_actors(tick)
			await _save("approach", 3)
			_focus(_reader.actor_pos(i) + Vector2(-0.49, 0.49), 6.1)
			await _save("body", 5)
			_focus(middle, 9.6)
		if _reader.actor_state(i) == WorldReader.STATE_WINDUP:
			var state := _reader.actor_state_ticks(i)
			if state == 55:
				var marks: Array = _reader.telegraph_cue(i).obbs
				var center: Vector2 = marks[0].center.lerp(marks[1].center, 0.5)
				print("REGENT gap=", center, " first=", marks[0].center, " last=", marks[1].center)
				_put(center)
			if state == 76:
				for k in 4:
					rig.rotation.y = home + PI * 0.5 * k
					_step(1)
					_focus(middle)
					await _save("side-%d" % k, 5)
				rig.rotation.y = home
				_focus(_world.player_pos(), normal)
				_step(1)
				await _save("gameplay", 5)
				_focus(middle, 9.6)
			if state in [6, 18, 30, 50, 61, 72, 83, 91, 94]:
				await _save("cast-%02d" % state, 1)
		elif _reader.actor_state(i) == WorldReader.STATE_ACTIVE:
			await _save("strike", 1)
		elif _reader.actor_state(i) == WorldReader.STATE_RECOVER:
			var age := _reader.actor_state_ticks(i)
			if age in [4, 8, 24, 55]:
				await _save("recover-%02d" % age, 1)
			if age == 55:
				return
		await RenderingServer.frame_post_draw
	push_error("The Fault Regent did not strike")
	_failed = true


func _warden() -> void:
	_step(_world.boss_flow.arrive_left + 1)
	var hero := _world.player_pos() + Vector2(1.0, 3.3)
	_put(hero)
	var at := hero - Vector2(4, 0)
	var id := _world.add_enemy(ActorStore.Kind.RUBBLE_WARDEN, at)
	var i := _world.actors.index_of(id)
	_focus(at, 5.0)
	for tick in 240:
		_step(1)
		var state := _reader.actor_state(i)
		at = _reader.actor_pos(i)
		_focus(at)
		if tick == 58:
			_log_actors(tick)
			await _save("idle", 8)
		elif state == WorldReader.STATE_WINDUP and _reader.telegraph(i).get("progress", 0) >= 680:
			await _save("windup", 4)
			break
		else:
			await RenderingServer.frame_post_draw
	Damage.hit(_world, i, _world.actors.max_hp[i] * 2 / 3, 0, 0, _world.take_root(), 0, at, at)
	for tick in 52:
		_step(1)
		if tick in [0, 4, 8, 13, 19, 26, 47]:
			await _save("shed-%02d" % tick, 1)
		else:
			await RenderingServer.frame_post_draw
	if _reader.crust_on(i) or _main.view.variant_fx.rock_count() != 1:
		push_error("The Warden failed to release its shell")
		_failed = true
	Damage.hit(_world, i, 99999, 0, 0, _world.take_root(), 0, at, at)
	for tick in 95:
		_step(1)
		if tick in [4, 21, 49, 94]:
			await _save("death-%02d" % tick, 1)
		else:
			await RenderingServer.frame_post_draw


func _log_actors(tick: int) -> void:
	var batch := _main.view.actors.batch
	print("FOLD_PACK ", tick, " vat=", ViewPrefs.enemy_vat, " use_batch=", batch != null)
	for i in range(1, _reader.actor_count()):
		if _reader.actor_dead(i):
			continue
		var kind := _reader.actor_kind(i)
		var id := _reader.actor_id(i)
		print(
			"FOLD_ACTOR id=",
			id,
			" kind=",
			kind,
			" key=",
			ActorStore.Kind.find_key(kind),
			" at=",
			_reader.actor_pos(i),
			" state=",
			_reader.actor_state(i),
			" spawning=",
			_reader.actor_spawning(i),
			" hp=",
			_reader.actor_hp(i)
		)
	for n: MultiMeshInstance3D in _main.view.actors.find_children(
		"*", "MultiMeshInstance3D", true, false
	):
		if (
			n.multimesh != null
			and n.multimesh.visible_instance_count > 0
			and n.is_visible_in_tree()
		):
			print("FOLD_MESH ", n.get_path(), " count=", n.multimesh.visible_instance_count)
