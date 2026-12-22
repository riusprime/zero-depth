extends SceneTree
## One actual Trial spell in a fresh arena for each study. A fixed camera and
## idle weapon keep the origin and targets comparable. These are staged casts.
## Use --fixed-fps 60 --resolution 1280x720 --disable-vsync -s scripts/shots/trial_casts.gd
## Optional arguments after -- select spell IDs, e.g. ice_lances blood_thorns.
## The Windows shader recorder runs the same scenes from a packed game.
## In that case the project is read-only and we only need the draw calls.

const Session := preload("res://src/app/the_trials/trial_session.gd")
const Ledger := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const FRAMES := [2, 4, 8, 15, 23, 31, 42, 52, 65, 78, 96, 114]
const TARGET_COUNT := 5
const OUTPUT := "res://build/trial-studies/"
var _session: Session
var _failed := false
var _record := OS.get_environment("ZERO_DEPTH_RECORD_SHADERS") == "1"


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	if (
		not _record
		and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT)) != OK
	):
		quit(3)
		return
	Main.fixed_seed = 113
	_session = Session.new()
	root.add_child(_session)
	var args := OS.get_cmdline_user_args()
	var count := 0
	for id: StringName in Ledger.SPELLS:
		if not args.is_empty() and not args.has(String(id)):
			continue
		if count:
			_session._restart()
		for i in 20000:
			if _session.ready_to_play:
				break
			await process_frame
		if not _session.ready_to_play:
			push_error("Trial arena did not load for %s" % id)
			quit(4)
			return
		var driver := _session.driver
		driver.set_physics_process(false)
		_session.hud.hide()
		for child in _session.get_children():
			if child is GameCursor:
				child.set_process(false)
		TranslationServer.set_locale("en")
		await _capture(id)
		count += 1
	_session.queue_free()
	await process_frame
	await process_frame
	print("STUDIES ", count)
	quit(1 if _failed or not count else 0)


func _capture(id: StringName) -> void:
	var w := _session.sim
	var rig := _session.view.rig
	w.actors.set_pos(0, w.altars[1])
	w.step(InputFrame.new())
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	# Let the introductory card read its starter before isolating the base spell.
	_session._sync()
	w.actors.set_pos(0, w.centre)
	w.actors.invuln[0] = 1000000
	w.director.finish(w)
	# Phase one starts with an opponent already present. Keep the player,
	# then set up the identical ring of five wardens for every spell.
	if w.actors.size() > 1:
		w.actors.remove_sorted(PackedInt32Array(range(1, w.actors.size())))
	# The next formation is normally signalled as the five targets wait.
	# Cap this staged room at those five so no extra marks enter the frame.
	w.director.limit = TARGET_COUNT
	w.ledger.spells.assign([id])
	w.ledger.mutations.clear()
	w._apply_build()
	rig.shake_enabled = false
	rig.view_size = 9.75
	rig.snap_to(SimPlane.to_3d(w.centre, 0.3))
	for n in TARGET_COUNT:
		var j := w.actors.size()
		w.add_enemy(ActorStore.Kind.WARDEN, w.centre + Kin.dir(175 + n * 819) * 3.45)
		w.actors.invuln[j] = 0
		w.actors.max_hp[j] = 9000
		w.actors.hp[j] = 9000
	var start := -1
	for tick in 215:
		# Hold the five wardens in recovery. Their own attack warnings would
		# otherwise cover delayed impacts such as Meteor and Glacier Gate.
		for k in range(1, w.actors.size()):
			w.actors.state[k] = EnemyAi.State.RECOVER
			w.actors.state_t[k] = 0
		var input := InputFrame.new()
		if id == &"thunderstep" and start >= 0 and tick == start + 5:
			# This spell charges the next dash. Follow the line of the first target.
			var move := Vector2i(Kin.dir(175) * 127.0)
			input = InputFrame.make(move, 175, 400, InputFrame.DASH, InputFrame.DASH)
		w.step(input)
		if w.actors.size() != TARGET_COUNT + 1 or not w.director.marks.is_empty():
			push_error("Unexpected formation in %s" % id)
			_failed = true
			return
		_session.view.note_tick()
		_session._sync()
		rig.snap_to(SimPlane.to_3d(w.centre, 0.3))
		if start < 0 and w.spell_cast_tick[0] >= 0:
			start = tick
			print("SPELL ", id, " at ", tick)
		if start < 0:
			continue
		var age := tick - start
		if age in FRAMES:
			await RenderingServer.frame_post_draw
			if not _record:
				var file := OUTPUT + "%s-%03d.png" % [id, age]
				if (
					root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
					!= OK
				):
					push_error("Failed to save " + file)
					_failed = true
		elif age % 2 == 0:
			await process_frame
		if age >= FRAMES[-1]:
			return
	push_error("No complete spell cast for %s" % id)
	_failed = true
