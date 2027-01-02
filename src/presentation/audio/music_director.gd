extends RefCounted
## Two music decks persist across covers. Load only the current region and its
## encounter in the background. The old track keeps playing until the next is ready.

const FIGHTS := {
	&"ruins": &"iron",
	&"red_canyon": &"iron",
	&"night_rocks": &"tempest",
	&"frozen_shore": &"tempest",
	&"starfall": &"eclipse",
}
const REGION_SCORE := {
	&"wispwood": &"night_rocks",
	&"belfry": &"starfall",
	&"void": &"starfall",
	&"hanging_market": &"red_canyon",
}
const DOOR_FADE_S := 0.18
const HEART: Array[StringName] = [&"heart", &"heart_orbit", &"heart_unbound"]
const MENU := &"menu"
const FINAL := &"final"

var current := &""
var _region := &""
var _started := false
var _bank := AudioStreamBank.new()
var _players: Array[AudioStreamPlayer] = []
var _keys: Array[StringName] = [&"", &""]
var _power: Array[float] = [0.0, 0.0]
var _resume := {}
var _active := 0
var _abyss_room := false
var _target := &""
var _trim := 0.0


func build(parent: Node) -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Music%d" % i
		p.bus = &"Music"
		p.volume_linear = 0.0
		parent.add_child(p)
		_players.append(p)


func menu() -> void:
	_started = true
	_region = &""
	_abyss_room = false
	_request(MENU)


func floor_music(biome: StringName, reader: WorldReader) -> void:
	_started = true
	var score: StringName = REGION_SCORE.get(biome, biome)
	_region = score if FIGHTS.has(score) else &"ruins"
	_request(_region)
	_abyss_room = biome == &"void" or not reader.abyss_sound().is_empty()
	if _abyss_room:
		for key in HEART:
			_request(key)
	if reader.abyss_sound().is_empty():
		_request(FIGHTS[_region])
	if reader.final_arena() or reader.final_fight():
		_request(FINAL)


func _request(key: StringName) -> void:
	_bank.warm_file(key, "res://assets/audio/music/%s.ogg" % key)


func finish_warm() -> void:
	_bank.finish()


func _track(reader: WorldReader, heart: Dictionary) -> StringName:
	if _region == &"":
		return MENU
	if reader == null:
		return _target  # Between floors, under the loading cover.
	if reader.awaiting_boss_entry():
		return &""
	if reader.final_fight():
		return _region if reader.final_won() else FINAL
	if heart.get("active", false):
		var arrangement := HEART[clampi(heart.phase, 0, HEART.size() - 1)]
		return &"" if heart.state == &"victory" else arrangement
	return FIGHTS[_region] if reader.boss_alive() else _region


func advance(delta: float, reader: WorldReader, paused: bool, duck_db: float) -> void:
	if not _started or _players.is_empty():
		return
	var heart := reader.abyss_sound() if _abyss_room and reader != null else {}
	var desired := _track(reader, heart)
	if desired != _target:
		_target = desired
		if desired != &"":
			_request(desired)  # Covers a final boss summoned in the Playground.
	_bank.poll()
	if _target == &"":
		current = &""
		for i in 2:
			if _keys[i] != &"":
				var level := move_toward(sqrt(_power[i]), 0.0, delta / DOOR_FADE_S)
				_power[i] = level * level
				_set_level(i)
		return
	var changing := current != _target and _bank.ready_stream(_target) != null
	var other := 1 - _active
	# On a third request, briefly finish the previous fade before reusing its deck.
	if changing and (_power[other] == 0.0 or _keys[other] == _target):
		var from := _active
		_active = other
		current = _target
		if _keys[_active] != current:
			var p := _players[_active]
			_keys[_active] = current
			p.stream = AudioStreamBank.looped(_bank.ready_stream(current))
			# Three arrangements of the same 24 bars. Keep the current beat
			# during a rupture instead of restarting the score on beat one.
			var at: float = _resume.get(current, 0.0)
			if current in HEART and _keys[from] in HEART:
				at = fposmod(_players[from].get_playback_position(), p.stream.get_length())
			p.play(at)
		changing = false
	var trim := -7.0 if paused else duck_db * 0.4
	if reader != null and reader.forgotten_cinematic():
		trim = minf(trim, -12.0)
	elif heart.get("state") == &"consume":
		trim -= 6.0
	elif heart.get("state") == &"rupture" and heart.get("cycle", 0) > 0:
		trim -= 14.0
	elif heart.get("state") == &"collapse":
		trim -= 22.0
	_trim = move_toward(_trim, trim, 30.0 * delta)
	var fight := current != MENU and not FIGHTS.has(current)
	var seconds := 0.16 if changing else (0.95 if fight else 2.4)

	for i in 2:
		if _keys[i] == &"":
			continue
		_power[i] = move_toward(_power[i], 1.0 if i == _active else 0.0, delta / seconds)
		_set_level(i)


func _set_level(i: int) -> void:
	var p := _players[i]
	var gain := db_to_linear(_trim - (4.0 if _keys[i] == MENU else 7.0))
	# The aligned arrangements share their foundation. A linear crossfade
	# keeps those common instruments at their normal level.
	var aligned := _keys[i] in HEART and _keys[1 - i] in HEART
	var volume := gain * (_power[i] if aligned else sqrt(_power[i]))
	if not is_equal_approx(p.volume_linear, volume):
		p.volume_linear = volume
	if _power[i] == 0.0 and (i != _active or current == &""):
		if FIGHTS.has(_keys[i]):
			_resume[_keys[i]] = p.get_playback_position()
		p.stop()
		_keys[i] = &""
