extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const CUES := preload("res://src/presentation/audio/fusion_cues.gd")
const CARDS := [&"gun_laser", &"storm_core"]


func _heard(events: AudioEvents, reader: WorldReader) -> Array:
	var played := []
	for req: Array in events.collect(reader):
		played.append(req[0])
	return played


func test_shrine_socket_cues_follow_confirmation_once_and_never_replay_on_load() -> void:
	var w := F.world(&"gun", CARDS)
	var reader := WorldReader.new(w)
	var events := AudioEvents.new()
	events.prime(reader)
	w.step(W.frame(InputFrame.INTERACT))
	assert_has(_heard(events, reader), &"ui_confirm")
	F.pick(w, InputFrame.PICK_CANCEL)
	assert_has(_heard(events, reader), &"ui_back")
	assert_eq(w.forge.used_tick, -1)
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	var played := _heard(events, reader)
	assert_has(played, &"lance_charge")
	assert_false(played.has(&"item_pickup"))
	var restored := AudioEvents.new()
	restored.prime(reader)
	for i in 80:
		W.run(w, 1)
		played.append_array(_heard(events, reader))
		var silent := _heard(restored, reader)
		assert_false(silent.has(&"forge_strike") or silent.has(&"guard_block"))
	assert_eq(played.count(&"guard_block"), 2)
	assert_eq(played.count(&"forge_strike"), 1)
	assert_eq(played.count(&"shard_collect"), 1)


func test_combat_cues_exist_and_group_overlapping_casts_without_replaying_under_pause() -> void:
	var w := F.world(&"gun", CARDS)
	var reader := WorldReader.new(w)
	var sounds := CUES.new()
	var director: AudioDirector = add_child_autofree(AudioDirector.new())
	for kind: StringName in CUES.SOUNDS:
		var id: StringName = CUES.SOUNDS[kind][0]
		assert_true(director.cues.has(id), String(kind))
		if director.cues.has(id):
			var cue: AudioCueDefinition = director.cues[id]
			assert_ne(cue.voice_group, &"warnings")
			assert_eq(cue.caption_key, &"")
		w.forge.marks.clear()
		sounds.prime(reader)
		for k in 6:
			w.forge.add(0, kind, Vector2.LEFT * k, Vector2.RIGHT * k, 21, 12, 0.3)
		var out := []
		sounds.collect(reader, out)
		sounds.collect(reader, out)
		w.tick += 100
		sounds.collect(reader, out)
		assert_eq(out.size(), 1)
		if out.size() == 1:
			assert_eq(out[0][0], id)
		sounds.prime(reader)
		out.clear()
		sounds.collect(reader, out)
		assert_true(out.is_empty(), String(kind))


func test_live_rail_triggers_one_discharge_for_two_beam_casts() -> void:
	var w := F.world(&"gun", CARDS, [[Vector2(3.0, 0.0), 9000]])
	var reader := WorldReader.new(w)
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	var events := AudioEvents.new()
	events.prime(reader)
	var played := []
	for i in 115:
		W.run(w, 1, 0, W.S)
		played.append_array(_heard(events, reader))
	assert_eq(played.count(&"forge_rail"), 1)
	assert_eq(played.count(&"laser_fire"), 2)
