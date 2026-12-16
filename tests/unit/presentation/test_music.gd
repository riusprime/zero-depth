extends GutTest

const Music := preload("res://src/presentation/audio/music_director.gd")
var music := Music.new()
var host: Node


func before_each() -> void:
	GameSettings.ensure_buses()
	host = add_child_autofree(Node.new())
	music = Music.new()
	music.build(host)


func _step(reader: WorldReader, seconds := 3.0) -> void:
	music.finish_warm()
	music.advance(seconds, reader, false, 0.0)


func _playing() -> Array:
	return host.get_children().filter(func(p: AudioStreamPlayer) -> bool: return p.playing)


func test_every_biome_and_encounter_has_a_loop_on_music() -> void:
	var w := BossLab.world()
	var reader := WorldReader.new(w)
	var boss := BossLab.ready_boss(w, &"gatekeeper")
	music.menu()
	_step(null)
	assert_eq(music.current, &"menu")
	for region: StringName in Music.FIGHTS:
		w.actors.dead[boss] = 1
		music.floor_music(region, reader)
		_step(reader)
		assert_eq(music.current, region)
		w.actors.dead[boss] = 0
		_step(reader)
		assert_eq(music.current, Music.FIGHTS[region])
		assert_eq(_playing().size(), 1)
		var deck := _playing()[0] as AudioStreamPlayer
		assert_eq(deck.bus, &"Music")
		assert_true((deck.stream as AudioStreamOggVorbis).loop)
		assert_gt(deck.stream.get_length(), 60.0)


func test_boss_crossfade_reverses_without_restarting_the_region_and_ducks() -> void:
	var w := BossLab.world()
	var reader := WorldReader.new(w)
	music.floor_music(&"ruins", reader)
	_step(reader)
	var deck := _playing()[0] as AudioStreamPlayer
	var full := deck.volume_db
	var boss := BossLab.ready_boss(w, &"twin_wardens")
	var other := BossTwin.partner_of(w, boss)
	_step(reader, 0.4)
	assert_eq(_playing().size(), 2)
	assert_lt(deck.volume_db, full)
	w.actors.dead[boss] = 1
	_step(reader, 0.1)
	assert_eq(music.current, &"iron")
	w.actors.dead[other] = 1
	_step(reader)
	assert_eq(music.current, &"ruins")
	assert_eq(_playing(), [deck])
	music.advance(0.5, reader, false, -9.0)
	assert_lt(deck.volume_db, full)
	music.advance(0.5, reader, true, 0.0)
	assert_almost_eq(deck.volume_db, full - 7.0, 0.01)
	_step(null)
	assert_eq(music.current, &"ruins", "preserve the outgoing score under the cover")
	assert_almost_eq(deck.volume_db, full, 0.01)


func test_final_theme_survives_the_shatter_and_releases_at_victory() -> void:
	var w := FinalLab.arena(FinalLab.run_state(304))
	var reader := WorldReader.new(w)
	music.floor_music(&"starfall", reader)
	_step(reader)
	assert_eq(music.current, &"final")
	FinalLab.past_rise(w)
	FinalLab.end_segment(w)
	assert_true(reader.final_shattering())
	_step(reader)
	assert_eq(music.current, &"final")
	w.final_fight.won = true
	_step(reader)
	assert_eq(music.current, &"starfall")


func test_music_setting_leaves_ambience_and_effects_alone() -> void:
	var ambience := AudioServer.get_bus_index("Ambience")
	var effects := AudioServer.get_bus_index("Effects")
	var music_bus := AudioServer.get_bus_index("Music")
	var old_music := AudioServer.get_bus_volume_db(music_bus)
	var old_ambience := AudioServer.get_bus_volume_db(ambience)
	var old_effects := AudioServer.get_bus_volume_db(effects)
	GameSettings.set_value(ProfileStore.new(""), "audio/music", 25)
	assert_almost_eq(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.25), 0.01)
	assert_eq(AudioServer.get_bus_volume_db(ambience), old_ambience)
	assert_eq(AudioServer.get_bus_volume_db(effects), old_effects)
	AudioServer.set_bus_volume_db(music_bus, old_music)
