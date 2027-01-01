extends SceneTree
## Reproduce the game views in docs/art/hall/v014. Pick a single study after --.
## Use --fixed-fps 60 and a real renderer. These captures use in-memory campaign
## stores and an isolated profile. All output goes under build/shots/v0.14.0.
const OUT := "res://build/shots/v0.14.0/"
const RUINS := 12151705
const CANYON := 12151718
const SHORE := 12151710
const SETS := {
	"stack": [Spells.FIREBALL, Spells.BURNING_GROUND, Spells.SKY_STRIKE, Spells.STATIC_FIELD],
	"spell-ice_lances": [Spells.ICE_LANCES],
	"spell-blood_thorns": [Spells.BLOOD_THORNS],
	"spell-burning_ground": [Spells.BURNING_GROUND],
	"spell-sky_strike": [Spells.SKY_STRIKE],
	"spell-static_field": [Spells.STATIC_FIELD],
	"spell-fireball": [Spells.FIREBALL],
}
var _main: Main
var _repo: ContentRepository
var _failed := false
var _out := ""


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["spells", "title", "sizes", "shore", "wreck"]:
		push_error("Choose one of spells, title, sizes, shore or wreck.")
		quit(2)
		return
	var study := args[0]
	_out = ProjectSettings.globalize_path(OUT + study + "/")
	if DirAccess.make_dir_recursive_absolute(_out) != OK:
		quit(3)
		return
	var profile := ProfileStore.new()
	if study == "spells":
		FloorPlan.Roster.remember(profile, &"gun")
		Wardrobe.set_robe(profile, Wardrobe.DEFAULT_ROBE)
	ProfileStore.use_shared(profile)
	RunSaveStore.use_shared(RunSaveStore.new())
	root.size = Vector2i(1600, 900) if study in ["title", "sizes"] else Vector2i(1280, 720)
	_main = Main.new()
	root.add_child(_main)
	TranslationServer.set_locale("en")
	for child in _main.get_children():
		if child is GameCursor:
			child.set_process(false)
	match study:
		"title", "sizes":
			await _title(study == "sizes")
		"spells":
			_main._stage_seed = RUINS
			_repo = _main._content()
			await process_frame
			for key: String in SETS:
				await _floor(key, 1)
				if key in ["spell-ice_lances", "spell-blood_thorns"]:
					await _floor(key, 5)
		_:
			_main._set_menu(null)
			_main.toast.hold = func() -> bool: return true
			_repo = ContentRepository.load_all()
			await _floor(study, 1)
	AstralCardArt.finish_icons()
	_main.queue_free()
	await process_frame
	PackFx.finish_reads()
	WorldViewRoot.drop_prebuilt()
	BossPieceModels.clear_cache()
	await process_frame
	await process_frame
	print("Finished ", study, " in ", _out)
	quit(1 if _failed else 0)


func _save(image: Image, label: String, quality := 0.0) -> void:
	image.convert(Image.FORMAT_RGB8)
	var path := _out + label
	var err := (
		image.save_png(path + ".png") if quality == 0.0 else image.save_jpg(path + ".jpg", quality)
	)
	if err != OK:
		push_error("Failed to save " + label)
		_failed = true


func _title(sizes: bool) -> void:
	var frozen := PackedByteArray()
	for i in 198 if sizes else 492:
		await process_frame
		if sizes:
			match i:
				124:
					ViewPrefs.reduced_motion = true
				160:
					TranslationServer.set_locale("es")
					root.size = Vector2i(960, 540)
				181:
					TranslationServer.set_locale("en")
					ViewPrefs.reduced_motion = false
					root.size = Vector2i(1800, 756)
			if i not in [130, 157, 177, 196]:
				continue
		elif i < 12 or i % 2 == 1:
			continue
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if sizes:
			if i == 130:
				frozen = img.get_data()
			if i == 157 and frozen != img.get_data():
				push_error("Title still moves with reduced motion.")
				_failed = true
		else:
			_save(img, "portal-%03d" % int((i - 12) / 2), 0.98)
		if sizes or i == 130:
			_save(img, "title_%03d" % i)


func _retain_wreck_placements(child: Node) -> void:
	if child is WorldViewRoot:
		child.stage.retain_placements = true


func _floor(key: String, level: int) -> void:
	var seed_value := RUINS
	if key == "shore":
		seed_value = SHORE
	elif key == "stack":
		seed_value = CANYON
	var plan := FloorPlan.new_run(Main.RUN_ID, seed_value, &"gun", false)
	plan.repo = _repo
	plan.build()
	_main._adopt_run(plan)
	if key == "wreck":
		_main.child_entered_tree.connect(_retain_wreck_placements)
	_main._open_floor_now(plan)
	if key == "wreck":
		_main.child_entered_tree.disconnect(_retain_wreck_placements)
	var driver := _main.driver
	driver.set_physics_process(false)
	driver.set_process(false)
	_main.hints.hide()
	_main.ui.hide()
	var w := driver.world
	while driver.reader.arriving():
		w.step(InputFrame.new())
		driver.ticked.emit()
	driver.frame_ticked.emit()
	match key:
		"shore":
			await _shore()
		"wreck":
			await _wreck()
		_:
			await _cast(key, level)
	_main._end_stage()
	await process_frame


func _equip(w: World, at: Vector2, key: String, level: int) -> void:
	var marks: Array[Vector2] = [
		Vector2(2.0, -0.9), Vector2(2.5, 0.9), Vector2(4.5, 0.9), Vector2(4.75, -0.8)
	]
	if level > 3:
		w.loop = 2
		marks.append_array([Vector2(0, 2), Vector2(0, -4), Vector2(-1.5, 0.6)])
	for offset: Vector2 in marks:
		if key == "stack":
			var i := w.actors.size()
			w.add_enemy(ActorStore.Kind.EMBER_CHARGER, at + offset)
			w.actors.invuln[i] = 0
			w.actors.hp[i] = 100000
		else:
			w.add_dummy(at + offset, 0.4, 100000)
	w.dummy_speed = 0.0
	for idx: int in SETS[key]:
		var item := Spells.table(w, idx).element_item
		if not w.items_owned.has(item):
			w.add_item(item)
		for n in level:
			Offers.apply(w, Offers.spell_code(idx))
	if key == "stack":
		for i in w.item_tables.size():
			if w.item_tables[i].id == &"gun_laser":
				BuildSlots.take(w, i)
				return
		push_error("Could not equip Laser")
		_failed = true


func _cast(key: String, level: int) -> void:
	var driver := _main.driver
	var w := driver.world
	var rig := _main.view.rig
	var at := w.player_pos() + Vector2(-3.5, -11)
	w.actors.set_pos(0, at)
	w.actors.invuln[0] = 10000000
	var facing := Vector2(1.0, 0.2).normalized()
	var bits := InputFrame.SHOOT if key == "stack" else 0
	for t in range(-18, 62):
		if t == -2:
			_equip(w, at, key, level)
		w.step(
			InputFrame.make(
				Vector2i.ZERO,
				Kin.angle_of(facing),
				400,
				bits if t >= 0 else 0,
				bits if t == 0 else 0
			)
		)
		driver.ticked.emit()
		driver.frame_ticked.emit()
		_main.ui.hide()
		_main._hud._floor_card_left = 0.0
		_main._hud._floor_card.hide()
		_main.toast.hide()
		rig.view_size = 8.6
		rig.snap_to(SimPlane.to_3d(at + facing * 1.85, 0.48))
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var name := "%s-lv%d-%03d" % [key, level, t + 18]
		_save(img, name, 0.975)
		if t in [2, 4, 6, 14, 26, 36]:
			_save(img, name)
		if t == 15:
			print("CAST ", key, " level ", level, " ", w.spell_cast_tick, " ", w.spell_fx_to)
			if w.spell_cast_tick.size() != SETS[key].size() or w.spell_cast_tick.has(-1):
				push_error("Missing cast for " + key)
				_failed = true


func _shore() -> void:
	var driver := _main.driver
	var w := driver.world
	var r := driver.reader
	var f := w.floor_layout
	var rig := _main.view.rig
	var normal := rig.view_size
	var picks := [0]
	for k in range(1, f.room_count()):
		if (
			k not in r.hidden_rooms()
			and k not in [f.boss_room, f.shop_room, f.overrun_room]
			and k not in f.arena_rooms
			and not f.spawn_points[k].is_empty()
		):
			picks.append(k)
			if picks.size() >= 3:
				break
	if f.arena_rooms.size() > 0:
		picks.append(f.arena_rooms[0])
	if f.shop_room > 0:
		picks.append(f.shop_room)
	if f.boss_room > 0:
		picks.append(f.boss_room)
	var idx := 0
	for k: int in picks:
		var at: Vector2 = f.rooms[k].get_center() if k != 0 else w.player_pos()
		w.actors.set_pos(0, at)
		for frame in 132:
			w.actors.invuln[0] = 10000000
			w.step(InputFrame.make(Vector2i.ZERO, 0, 500, 0, 0))
			driver.ticked.emit()
			if frame % 4 != 0:
				continue
			driver.frame_ticked.emit()
			_main.ui.hide()
			_main.hints.hide()
			_main.toast.hide()
			rig.view_size = normal
			rig.snap_to(SimPlane.to_3d(w.player_pos(), 0.55))
			if frame in [48, 128]:
				for draw in 3:
					await RenderingServer.frame_post_draw
				_save(root.get_texture().get_image(), "biome-frozen_shore-%d-%d" % [idx, frame])
				if idx == 1 and frame == 128:
					_main.ui.show()
					for draw in 2:
						await RenderingServer.frame_post_draw
					_save(root.get_texture().get_image(), "hud-frozen_shore")
					_main.ui.hide()
			elif frame % 20 == 0:
				await RenderingServer.frame_post_draw
		idx += 1

	if idx != 6:
		push_error("Expected six Frozen Shore camera stops")
		_failed = true


func _wreck() -> void:
	var driver := _main.driver
	var w := driver.world
	var f := w.floor_layout
	var rig := _main.view.rig
	for t in 12:
		await RenderingServer.frame_post_draw
	var seen := {}
	var stage := _main.view.stage
	var point := w.player_pos()
	for t in stage._placements:
		var key := String(t.piece)
		if key != "car_wreck" or seen.has(key):
			continue
		seen[key] = 1
		var xf: Transform3D = t.xform
		var pos := xf.origin
		var xy := SimPlane.to_sim(pos)
		print("PLACED ", " ", key, " ", xy, " ", xf, " Y ", xf.basis.y.length())
		var room := f.room_of(xy)
		if room >= 0:
			w.actors.set_pos(0, xy + Vector2(3.0, 2.0))
		else:
			w.actors.set_pos(0, point)
		for a in 6:
			w.actors.invuln[0] = 100000
			w.step(InputFrame.new())
			driver.ticked.emit()
			driver.frame_ticked.emit()
			_main.ui.hide()
			_main.hints.hide()
			_main.toast.hide()
			rig.view_size = 9.0
			rig.snap_to(pos + Vector3.UP * 0.9)
			await RenderingServer.frame_post_draw
		_save(root.get_texture().get_image(), "prop-ruins-car_wreck")
		for a in 92:
			w.step(InputFrame.new())
			driver.ticked.emit()
			driver.frame_ticked.emit()
			_main.ui.hide()
			_main.hints.hide()
			_main.toast.hide()
			rig.view_size = 9.0 if a < 70 else 6.3
			rig.snap_to(pos + Vector3.UP * 0.9)
			await RenderingServer.frame_post_draw
			if a in [25, 89]:
				_save(root.get_texture().get_image(), "car-%02d" % a)

	if seen.is_empty():
		push_error("The wreck was not placed on the saved route")
		_failed = true
