class_name AudioDirector
extends Node
## Plays the game's sounds (PLAN v0.3.0 L27, presentation only, EI-07): world SFX from AudioEvents after every
## tick, the biome's ambience loop with a crossfade on a floor change, menu sounds, and the caption line. Voices
## are limited per cue (SfxMixer); each play is pitched a little by presentation's own RNG; world sounds are
## panned by where they happen on screen; boss telegraphs duck the world sounds so the warning reads.
## A file named like a cue in user://audio_override/ or res://assets/audio/override/ (.wav or .ogg) replaces the
## shipped one (docs/audio/README.md). Every cue's sound loads ahead, on a loader thread from boot, and a floor's
## build waits for what is left (AudioStreamBank); sounds play on players made once (AudioVoicePool), so a busy
## fight frame neither reads the disk nor makes nodes.

const CUES_DIR := "res://data/audio/cues"
const BUS_NAMES := {&"sfx": "SFX", &"ui": "UI", &"ambience": "Ambience"}
## How far the sfx bus drops under a ducking cue, and how fast it moves (dB per second). Starting values.
const DUCK_DB := -9.0
const DUCK_RATE_DB := 60.0
## After the brass attack, restore the world over 150 ms. Longer material
## tails on the UI bus must leave a short windup's actual strike audible.
const WARNING_DUCK_S := 0.25
## Ambience crossfade length on a floor change (seconds, starting value).
const AMBIENCE_FADE_S := 1.5
const SILENT_DB := -60.0
## A menu focus move right after a confirm or back is the new menu taking focus: no tick on top.
const UI_MOVE_QUIET_S := 0.12
## How long a caption stays up (seconds).
const CAPTION_S := 2.5
const LOG_MAX := 256
const LISTENER_HEIGHT := 8.0
## The held sounds the game turns on and off in a fight (the Laser's hum, the heat hiss, the ammo cart's fuse):
## their players are made at boot.
const HELD_CUES: Array[StringName] = [
	&"laser_loop", &"prism_ray", &"lance_draw", &"heat_hiss", SiegeCues.ROLL_CUE
]
## The heat hiss's volume (dB under the cue's own) and pitch at the start and at the end of the last tenth of heat.
const HISS_DB_RANGE := Vector2(-14.0, 0.0)
const HISS_PITCH_RANGE := Vector2(0.85, 1.35)

## Cue id -> AudioCueDefinition.
var cues := {}
## Every cue that was allowed to play, newest last (tests read it; trimmed to LOG_MAX).
var played_log: Array[StringName] = []
var music := preload("res://src/presentation/audio/music_director.gd").new()
var mixer := SfxMixer.new()
var events := AudioEvents.new()
## The sounds of things near the hero: items, chests, a cracked wall, enemies.
var proximity := ProximityLoops.new()
var profile: ProfileStore
## The caption line's text while one is up ("" when none).
var caption_text := ""
## Captions follow the profile's "captions" setting; tests may force them.
var captions_forced := -1
## Returns whether the game is paused (Main sets it); the proximity loops go quiet while it does.
var paused_source := Callable()

var _reader: WorldReader
var _now := 0.0
var _rng := RandomNumberGenerator.new()
var _bank := AudioStreamBank.new()
## A timed door, rune door or arena can reuse the same recording immediately
## before the boss gate. Its one-voice limit must not swallow the boss cue.
var _door_mixer := SfxMixer.new()
var _pool := AudioVoicePool.new()
## The camera sits 60 m back. Listen just above the hero so the stereo image
## follows screen left/right and the hero's own releases stay centred.
var _listener: AudioListener3D
var _duck_until := 0.0
var _duck_db := 0.0
var _door_trim_db := 0.0
var _ambience_id := &""
var _fold_fight := false
var _abyss_room := false
var _collapse_db := 0.0
var _amb_players: Array[AudioStreamPlayer] = []
var _amb_target: Array[float] = [SILENT_DB, SILENT_DB]
var _amb_active := 0
var _ui_quiet_until := -1.0
var _caption_until := 0.0
var _caption_layer := CanvasLayer.new()
var _caption_label := Label.new()
## The held sounds playing now (cue id -> its looping player; hold()).
var _held := {}
## Cue id -> the looping player its held sound uses, made on its first hold and kept.
var _held_players := {}
## A beam that started just behind a doorway can still be heard on entry.
## Remember its start time without taking a voice or starting a cooldown.
var _nearby_heals: Dictionary[int, float] = {}


func _init() -> void:
	name = "Audio"
	_rng.seed = 7  # presentation's own stream: pitch jitter never touches the sim (EI-05)
	for path in ContentScanner.scan(CUES_DIR):
		var c := load(path) as AudioCueDefinition
		if c != null:
			cues[c.id] = c


## Scan cue overrides and queue streams on the splash's preparation task.
## Standalone callers still reach the same idempotent warm-up in _ready.
func prepare_streams() -> void:
	_bank.warm(cues)


func _ready() -> void:
	GameSettings.ensure_buses()
	music.build(self)
	for k in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Ambience%d" % k
		p.bus = BUS_NAMES[&"ambience"]
		p.volume_db = SILENT_DB
		add_child(p)
		_amb_players.append(p)
	_build_caption()
	_bank.warm(cues)
	_pool.build(self, cues)
	_listener = AudioListener3D.new()
	_listener.rotation_degrees = Vector3(-90.0, IsoRig.YAW_DEG, 0)
	add_child(_listener)
	proximity.build(self, cues, _bank)
	for id in AbyssCues.BEDS:
		if cues.has(id):
			_held_player(id)
	for id in HELD_CUES:
		if cues.has(id):
			_held_player(id)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	get_tree().node_added.connect(_on_node_added)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# The splash can close after prepare_streams but before _ready.
		# A detached director never receives _exit_tree.
		_bank.finish()
		for child: Variant in [_caption_label, _caption_layer]:
			if is_instance_valid(child) and child.get_parent() == null:
				child.free()


func _exit_tree() -> void:
	# A menu or a short session can close before attach() collects the
	# threaded requests. Pair each queued stream with a completed read.
	finish_warm()


func setup(p_profile: ProfileStore) -> void:
	profile = p_profile


## A floor starts: its sounds come from `reader` from now on, and its biome's loop fades in.
func attach(reader: WorldReader, biome: StringName) -> void:
	finish_warm()
	proximity.silence()
	_pool.attach(reader)
	_nearby_heals.clear()
	_reader = reader
	_fold_fight = false
	if _listener != null:
		_listener.position = SimPlane.to_3d(reader.player_pos(), LISTENER_HEIGHT)
		_listener.make_current()
	events.prime(reader)
	if _abyss_room:
		for id in AbyssCues.BEDS:
			hold(id, false)
	_collapse_db = 0.0
	_abyss_room = not reader.abyss_sound().is_empty()
	if _abyss_room:
		_heart_voices()
	music.floor_music(biome, reader)
	set_ambience(biome)
	if not reader.floor_receiver() or not reader.arriving():
		play(&"floor_enter")


## Waits for every cue's sound still loading (a floor's build, behind its cover).
func finish_warm() -> void:
	_bank.finish()
	music.finish_warm()


func detach() -> void:
	_pool.attach(null)
	_nearby_heals.clear()
	_reader = null
	_abyss_room = false
	_collapse_db = 0.0
	if _listener != null and _listener.is_current():
		_listener.clear_current()
	proximity.silence()
	for id: StringName in _held.keys():
		hold(id, false)


## A held sound (the Laser's `laser_loop`): one looping voice of cue `id` while `on`, `gain_db` over the cue's own
## volume at `pitch`; it starts once (logged in played_log) and stops when `on` goes false. A missing file plays
## nothing.
func hold(id: StringName, on: bool, gain_db := 0.0, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _held.get(id)
	if not on:
		if p != null:
			_held.erase(id)
			p.stop()
		return
	if p != null:
		return
	var cue: AudioCueDefinition = cues.get(id)
	if cue == null:
		return
	if _held.size() >= AudioVoicePool.MAX_ACTIVE:
		return
	_pool.make_room(_now, _held.size())
	p = _held_player(id)
	p.stream = _bank.looped_stream(id, cue)
	p.stream_paused = false
	p.volume_db = cue.volume_db + gain_db
	p.pitch_scale = pitch
	p.bus = BUS_NAMES[cue.bus]
	_held[id] = p
	_log(id)
	if is_inside_tree() and p.stream != null:
		p.play()


## The hiss of a hero near the overheat point: off at 0, else louder and higher the nearer `share` (0 to 1) is to 1.
func set_heat_hiss(share: float) -> void:
	if share <= 0.0:
		hold(&"heat_hiss", false)
		return
	hold(&"heat_hiss", true)
	var p: AudioStreamPlayer = _held.get(&"heat_hiss")
	var cue: AudioCueDefinition = cues.get(&"heat_hiss")
	if p == null or cue == null:
		return
	p.volume_db = cue.volume_db + lerpf(HISS_DB_RANGE.x, HISS_DB_RANGE.y, share)
	p.pitch_scale = lerpf(HISS_PITCH_RANGE.x, HISS_PITCH_RANGE.y, share)


func _held_player(id: StringName) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = _held_players.get(id)
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = "Held_%s" % id
		_held_players[id] = p
		add_child(p)
	return p


## Whether held sound `id` is on now (tests).
func holding(id: StringName) -> bool:
	return _held.has(id)


## Called after every tick (SimDriver.ticked); a reader from a floor already left is ignored.
func sync(reader: WorldReader = null) -> void:
	if _reader == null or (reader != null and reader != _reader):
		return
	if _listener != null:
		_listener.position = SimPlane.to_3d(_reader.player_pos(), LISTENER_HEIGHT)
	_pool.update(_now)
	var requests := events.collect(_reader)
	for i in requests.size():
		var req: Array = requests[i]
		play(
			req[0],
			req[1],
			req[2],
			req[3] if req.size() > 3 else 0.0,
			req[4] if req.size() > 4 else &"",
			events.sources.get(i, SfxMixer.LOCAL)
		)
	# A new beam gets first use of the shared heal cooldown on room entry.
	if not _nearby_heals.is_empty():
		_resume_heals()
	if _abyss_room:
		_heart_voices()
	hold(&"prism_ray", events.impacts.prism_live)
	hold(&"laser_loop", _reader.beam_firing())  # The beam's hum while it fires
	_set_lance_draw(_reader.lance_charge())
	proximity.update(_reader)
	if _ambience_id == &"void" and _reader.tick() % 10 == 0:
		_fold_fight = (
			_reader.room_sealed(_reader.floor_room_of(_reader.player_pos()))
			or _reader.boss_door_sealed()
		)
	set_heat_hiss(HeatLooks.glow_share(_reader.heat_state()))
	var rolling := SiegeCues.rolling(_reader)  # The ammo cart's fuse, louder, while it rolls
	hold(SiegeCues.ROLL_CUE, rolling, SiegeCues.ROLL_GAIN_DB, SiegeCues.ROLL_PITCH)


## Stay silent on a tap. Release, dash and interruption all drop the field.
func _heart_voices() -> void:
	var a := _reader.abyss_sound()
	for id in AbyssCues.BEDS:
		var tune := AbyssCues.bed(a, id)
		hold(id, tune.y > 0.0, tune.x, tune.y)
		var p: AudioStreamPlayer = _held.get(id)
		if p != null:
			var cue: AudioCueDefinition = cues[id]
			p.pitch_scale = tune.y
			p.volume_db = cue.volume_db + tune.x


func _set_lance_draw(charge: float) -> void:
	hold(&"lance_draw", charge >= 0.1)
	var p: AudioStreamPlayer = _held.get(&"lance_draw")
	if p != null:
		var cue: AudioCueDefinition = cues[&"lance_draw"]
		p.volume_db = cue.volume_db + lerpf(-15.0, 0.0, charge)
		p.pitch_scale = lerpf(0.7, 1.53, charge)


func _process(delta: float) -> void:
	advance(delta)


## Moves the director's clock: voices end, the duck and the ambience fade move, the caption times out.
func advance(delta: float) -> void:
	_now += delta
	_bank.poll()
	var paused: bool = paused_source.is_valid() and paused_source.call()
	if _abyss_room:
		for id in AbyssCues.BEDS:
			var voice: AudioStreamPlayer = _held.get(id)
			if voice != null and voice.stream_paused != paused:
				voice.stream_paused = paused
		var a := _reader.abyss_sound()
		var collapse: bool = a.get("state") == &"victory" and a.age < a.burst_tick
		_collapse_db = move_toward(_collapse_db, -34.0, delta * 125.0) if collapse else 0.0
	proximity.quiet = paused
	if paused and holding(&"heat_hiss"):
		hold(&"heat_hiss", false)  # the sim sends no new share while paused; the next tick brings it back
	proximity.advance(delta)
	var duck_target := DUCK_DB if _now < _duck_until else 0.0
	_duck_db = move_toward(_duck_db, duck_target, DUCK_RATE_DB * delta)
	music.advance(delta, _reader, paused, _duck_db)
	# Keep gameplay cues audible while the player decides when to cross.
	var waiting := _reader != null and _reader.awaiting_boss_entry()
	_door_trim_db = move_toward(_door_trim_db, -18.0 if waiting else 0.0, 90.0 * delta)
	var sfx_bus := AudioServer.get_bus_index(BUS_NAMES[&"sfx"])
	if sfx_bus >= 0:
		AudioServer.set_bus_volume_db(
			sfx_bus, minf(_collapse_db, minf(_duck_db, _door_trim_db / 4.0))
		)
	var step := (0.0 - SILENT_DB) * delta / AMBIENCE_FADE_S
	for k in _amb_players.size():
		var p := _amb_players[k]
		var fold_trim := (
			-5.0 if _ambience_id == &"void" and _fold_fight and k == _amb_active else 0.0
		)
		var target := maxf(SILENT_DB, _amb_target[k] + _door_trim_db + fold_trim + _collapse_db)
		p.volume_db = move_toward(p.volume_db, target, step)
		if p.playing and _amb_target[k] <= SILENT_DB and p.volume_db <= SILENT_DB:
			p.stop()
	if caption_text != "" and _now >= _caption_until:
		caption_text = ""
		_caption_layer.visible = false


func _resume_heals() -> void:
	var sound := stream_for(&"mender_heal")
	var tail_source := 0
	var tail_age := INF
	var origin := Vector2.ZERO
	for source: int in _nearby_heals.keys():
		var age := _now - _nearby_heals[source]
		var i := _reader.actor_index(source)
		if sound == null or age >= sound.get_length() or i < 0 or _reader.actor_dead(i):
			_nearby_heals.erase(source)
			continue
		var at := _reader.actor_pos(i)
		if SfxMixer.same_room(_reader, at):
			_nearby_heals.erase(source)
			# Resume just the freshest audible tail. Older simultaneous tails
			# must not occupy both voices before the next live heal.
			if age < tail_age and SfxMixer.world_gain(_reader.player_pos().distance_to(at)) > 0.0:
				tail_source = source
				tail_age = age
				origin = at
	if tail_source > 0:
		play(&"mender_heal", origin, 1.0, 0.0, &"", tail_source, tail_age)


func _in_range(cue: AudioCueDefinition, pos: Variant, source: int) -> bool:
	if _reader == null or not pos is Vector2 or cue.bus != &"sfx" or source == SfxMixer.BOSS:
		return true
	if SfxMixer.world_gain(_reader.player_pos().distance_to(pos)) == 0.0:
		return false
	if cue.id == &"mender_heal" and not SfxMixer.same_room(_reader, pos):
		if source > 0:
			_nearby_heals[source] = _now
		return false
	return true


## Plays cue `id` (at sim-plane `pos` when given; null = not positional), unless its voice limit or cooldown
## refuses. Returns whether it was allowed. A cue whose file is missing still shows its caption.
func play(
	id: StringName,
	pos: Variant = null,
	pitch: float = 1.0,
	gain_db := 0.0,
	bus: StringName = &"",
	source := SfxMixer.LOCAL,
	offset_s := 0.0
) -> bool:
	var cue: AudioCueDefinition = cues.get(id)
	if cue == null or not _in_range(cue, pos, source):
		return false
	if id == &"ui_move" and _now < _ui_quiet_until:
		return false
	var policy := _door_mixer if bus == &"BossDoor" else mixer
	if not policy.allows(cue, _now):
		return false
	var count := _pool.busy(_now) + _held.size()
	var priority := (
		cue.duck
		or source == SfxMixer.BOSS
		or cue.bus != &"sfx"
		or bus != &""
		or cue.voice_key() == &"warnings"
		or id in [&"player_death", &"hit_taken"]
	)
	if count >= AudioVoicePool.MAX_ACTIVE - 1 and not priority:
		return false
	if count >= AudioVoicePool.MAX_ACTIVE:
		if _held.size() >= AudioVoicePool.MAX_ACTIVE:
			return false
		_pool.make_room(_now, _held.size())
	var stream := _bank.next_take(id, cue, policy.is_repeat(cue, _now))
	var ps := pitch * (1.0 + _rng.randf_range(-cue.pitch_jitter, cue.pitch_jitter))
	var seconds := (stream.get_length() - offset_s) / ps if stream != null else 0.5
	if cue.bus == &"sfx" and bus == &"" and pos is Vector2:
		gain_db += policy.combat_gain(cue, _now)
		if cue.takes > 1:
			gain_db += _rng.randf_range(-1.25, 0.85)
	policy.note_play(cue, _now, seconds, offset_s if id == &"mender_heal" else 0.0)
	if cue.duck:
		_duck_until = maxf(_duck_until, _now + minf(seconds, WARNING_DUCK_S))
	if id == &"ui_confirm" or id == &"ui_back":
		_ui_quiet_until = _now + UI_MOVE_QUIET_S
	if cue.caption_key != &"":
		show_caption(cue.caption_key)
	_log(id)
	if stream != null and is_inside_tree():
		var panned := pos is Vector2 and cue.bus == &"sfx"
		var at := SimPlane.to_3d(pos, 0.5) if panned else Vector3.ZERO
		_pool.start(
			stream,
			cue.volume_db + gain_db,
			ps,
			BUS_NAMES[cue.bus] if bus == &"" else bus,
			panned,
			at,
			_now,
			seconds,
			source,
			offset_s
		)
	return true


func _log(id: StringName) -> void:
	played_log.append(id)
	if played_log.size() > LOG_MAX:
		played_log.pop_front()


## The stream for cue `id`: an override file when one exists, else the shipped file (loaded ahead).
func stream_for(id: StringName) -> AudioStream:
	return _bank.stream(id, cues.get(id))


## How many players the one-shot sounds have, and how many sound at the director's clock now (tests).
func voice_pool_size() -> int:
	return _pool.size()


func voices_busy() -> int:
	return _pool.busy(_now) + _held.size()


## Fades the biome loop `biome` in (and the current one out) over AMBIENCE_FADE_S; &"" fades to silence.
func set_ambience(biome: StringName) -> void:
	if biome == _ambience_id:
		return
	_ambience_id = biome
	_amb_target[_amb_active] = SILENT_DB
	var cue: AudioCueDefinition = cues.get(biome)
	if cue == null or cue.kind != &"ambience" or _amb_players.is_empty():
		return
	_amb_active = 1 - _amb_active
	var p := _amb_players[_amb_active]
	p.stream = stream_for(biome)
	p.volume_db = SILENT_DB
	_amb_target[_amb_active] = cue.volume_db
	if p.stream != null:
		p.play()


func ambience_id() -> StringName:
	return _ambience_id


## The ambience player that is fading in or holding (tests read its stream and volume).
func ambience_player() -> AudioStreamPlayer:
	return _amb_players[_amb_active] if not _amb_players.is_empty() else null


func captions_on() -> bool:
	if captions_forced >= 0:
		return captions_forced == 1
	return profile != null and String(GameSettings.get_value(profile, "captions")) == "on"


func show_caption(key: StringName) -> void:
	if not captions_on():
		return
	caption_text = tr(key)
	_caption_label.text = caption_text
	_caption_layer.visible = true
	_caption_until = _now + CAPTION_S


func _build_caption() -> void:
	_caption_layer.name = "Captions"
	_caption_layer.layer = 40
	_caption_layer.visible = false
	add_child(_caption_layer)
	var panel := PanelContainer.new()
	panel.name = "CaptionPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Leave the lower strip to the Heat gauge and its Vent control.
	panel.offset_bottom = -78
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.04, 0.06, 0.72)
	bg.set_content_margin_all(6)
	bg.content_margin_left = 14
	bg.content_margin_right = 14
	panel.add_theme_stylebox_override("panel", bg)
	_caption_label.name = "Caption"
	_caption_label.add_theme_font_size_override("font_size", 18)
	_caption_label.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0))
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_caption_label)
	_caption_layer.add_child(panel)


# --- menus ---------------------------------------------------------------------------------------------------


func _on_focus_changed(_c: Control) -> void:
	play(&"ui_move")


## Every button in the game confirms with a sound; one named "Back" goes back.
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta(&"ui_sfx"):
		n.set_meta(&"ui_sfx", true)
		(n as BaseButton).pressed.connect(_on_button_pressed.bind(n))


func _on_button_pressed(b: BaseButton) -> void:
	play(&"ui_back" if b.name == &"Back" else &"ui_confirm")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and get_viewport().gui_get_focus_owner() != null:
		play(&"ui_back")
