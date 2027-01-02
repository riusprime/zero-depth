class_name VentLesson
extends Node
## A floor-local hold between ticks. Only the ordinary Vent input can earn the refund.

const ID := &"perfect_vent"

var waiting := false
var _main: Main
var _meter: HeatMeter
var _after := -1
var _due := false


func _init(main: Main, meter: HeatMeter) -> void:
	_main = main
	_meter = meter
	_due = main.hint_store.due(ID)


func refresh() -> void:
	_due = _main.hint_store.due(ID)
	if not _due and waiting:
		_release()


func observe() -> void:
	if not _due:
		return
	var reader := _main.driver.reader
	if _after >= 0:
		for ev in reader.events_since(_after):
			if ev.kind == SimEvent.Kind.DASH_REFUND:
				_main.hint_store.mark(ID)
				_main.hints.dash_restored()
				_due = false
				return
		# A Vent press can be buffered through hit-stop.
		if reader.freeze_ticks() > 0:
			return
		_after = -1
	if (
		reader.heat_tier() < HeatLooks.TIER_OVERCLOCK
		or reader.outcome() != 0
		or reader.freeze_ticks() > 0
	):
		return
	var heat := reader.heat_state()
	if not heat["vent_ready"] or not heat["can_stall"] or heat["heat"] < heat["perfect_from"]:
		return
	if (
		reader.arriving()
		or reader.boss_alive()
		or reader.room_sealed(reader.forgotten_room())
		or reader.transit_holds()
		or reader.choosing()
		or reader.swapping()
		or reader.constellation_open()
		or reader.challenge_open()
		or reader.shop_open()
		or reader.event_open()
		or reader.fusion_open()
	):
		return
	waiting = true
	_meter.teaching = true
	_main.hints.prompt_vent(true)
	_main._sync_pause()


func _input(event: InputEvent) -> void:
	if not waiting or _main._pause != null or _main._devm != null:
		return
	if event.is_action_pressed(&"vent"):
		_after = _main.driver.reader.last_event_seq()
		_release()
		# Input propagates from this child to SimDriver, which latches this very press.


func _release() -> void:
	waiting = false
	_meter.teaching = false
	_main.driver.latch.drop_presses()
	_main.hints.prompt_vent(false)
	_main._sync_pause()
