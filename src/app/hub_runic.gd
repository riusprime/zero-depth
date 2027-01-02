class_name HubRunic
extends Node
## RUNIC_STONE.md: the Runic Stone while the hub runs. HubSession hands it the tick (where the hero
## stands) and the interact press at the stone; it asks RunicStone (the profile's learned lines, the 7-press rule),
## draws through HubView (the veins, the pulse) and RuneBubble (the speech), and asks for the hum through
## `cue_requested` (Main plays it). Locked: no prompt, a faint "..." bubble, the press only hums. Awake: the prompt
## reads "Read", the press opens the newest line in runes, the next press the next one (round again), and walking
## away closes it. Nothing here touches a run or the sim; the profile is saved when a line is learned.

signal cue_requested(id: StringName, pos: Variant, pitch: float)

const STATION := &"runic"
## The low cue played by a press on the locked stone: the Void's hum, slowed.
const HUM_CUE := &"void_hum"
const HUM_PITCH := 0.55
const READ_KEY := &"HUB_PROMPT_RUNIC_READ"
## These are written in the stone's cipher. They never enter its ten-feat sequence.
const HINT := "KNOCK AT THE EMPTY PEDESTAL"
const ANSWER := "I KNOW THAT KNOCK"

var stone: RunicStone
var bubble := RuneBubble.new()
var session: HubSession
## Hub ticks since the last input, and the language the stone last saw.
var idle_ticks := 0
var _locale := ""
var _knocks := 0


## `stores` = HubSession.setup's [CodexStore, AchievementStore, CodexCatalog].
func setup(p_session: HubSession, stores: Array) -> void:
	name = "HubRunic"
	session = p_session
	var lines: RunicLinesDefinition = session.repo.get_def(&"runic_lines", &"main")
	stone = RunicStone.new(session.profile, lines)
	if not stone.sync_from(stores[1], stores[0]).is_empty():
		session.profile.save_file()
	session.ui.add_child(bubble)
	bubble.letter_shown.connect(_letter)
	session.view.set_runic(stone.is_awake())
	session.view.set_runic_full(stone.is_full())  # v0.9.5 RS2
	_locale = TranslationServer.get_locale()
	if stone.pending_pulse:  # A line learned since the last visit: the stone pulses once on entry
		stone.pending_pulse = false
		session.view.pulse_runic()


func _letter(index: int) -> void:
	const NOTES := [0, 7, 3, 5, 0, -5, 3, 7]
	cue_requested.emit(&"rune_letter", null, pow(2.0, NOTES[index % NOTES.size()] / 12.0))


func _exit_tree() -> void:
	if bubble != null and is_instance_valid(bubble):
		bubble.queue_free()


## The station's prompt keys at the stone: its name, and "Read" only while awake (none locked).
func keys(at: StringName, base: Array[StringName]) -> Array[StringName]:
	if at != STATION:
		return base
	return [base[0], READ_KEY if stone.is_awake() else &""]


## After every hub tick, with the station the hero stands at.
func tick(at: StringName, near_pedestal := false) -> void:
	_idle()
	if _knocks > 0:
		if near_pedestal:
			return
		_knocks = 0
		bubble.close()
	if at == STATION:
		if stone.is_awake() and session.pedestal_ready() and not bubble.is_open():
			bubble.show_line(RuneCipher.encode(HINT))
		elif not stone.is_awake() and not bubble.is_open():
			bubble.show_dots()
	elif bubble.is_open():
		bubble.close()
		stone.walked_away()


## A knock is a discrete interact press. Walking away resets an unfinished reply.
func knock() -> bool:
	_knocks += 1
	cue_requested.emit(&"rock_hit", null, 0.73 + _knocks * 0.08)
	if _knocks < 3:
		bubble.show_dots(_knocks)
		session.view.knock_pedestal(false)
		return false
	session.view.knock_pedestal(true)
	session.view.pulse_runic()
	bubble.show_line(RuneCipher.encode(ANSWER))
	cue_requested.emit(&"item_pickup", null, 0.88)
	return true


## The interact press at the stone.
func press() -> void:
	if not stone.is_awake():
		cue_requested.emit(HUM_CUE, null, HUM_PITCH)
		return
	var learned := stone.press(session.driver.reader.tick())
	if learned:  # R3: the stone pulses and speaks the new line
		session.profile.save_file()
		session.view.pulse_runic()
		session.view.set_runic_full(stone.is_full())
		stone.pending_pulse = false
	var id := stone.read_next()
	bubble.show_line(RuneCipher.encode(stone.english(id)))


## R5: IDLE_TICKS hub ticks (60 s) with no input at all; a menu, the pause or the walk over the hub starts it over.
func _idle() -> void:
	if session.held or session.overlay != null or session.walking:
		idle_ticks = 0
		return
	idle_ticks += 1
	if idle_ticks == RunicStone.IDLE_TICKS and stone.learn(&"r5"):
		announce()


func _input(_event: InputEvent) -> void:
	idle_ticks = 0


## The language changed while the hub runs with the stone awake.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(bubble) and bubble.get_parent() == null:
		bubble.free()  # never parented (no setup: a test): not left an orphan
		return
	if what != NOTIFICATION_TRANSLATION_CHANGED or stone == null:
		return
	var loc := TranslationServer.get_locale()
	if loc == _locale:
		return
	_locale = loc
	if stone.is_awake() and stone.learn(&"r10"):
		announce()


## A line learned in the hub: saved, the stone pulses at once, the full stone shows its ring, and an open
## bubble speaks the new line.
func announce() -> void:
	session.profile.save_file()
	stone.pending_pulse = false
	session.view.pulse_runic()
	session.view.set_runic_full(stone.is_full())
	if bubble.is_open() and stone.is_awake() and _knocks == 0:
		bubble.show_line(RuneCipher.encode(stone.english(stone.newest_first()[0])))


func _process(_delta: float) -> void:
	if not bubble.is_open() or session == null or session.view == null:
		return
	var cam := session.view.rig.camera
	var top := session.view.runic_top()
	if _knocks > 0:
		top = session.view.alcove.global_position + Vector3.UP * 1.65
	if cam != null and not cam.is_position_behind(top):
		bubble.anchor_px = cam.unproject_position(top)
