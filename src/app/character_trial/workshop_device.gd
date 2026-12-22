class_name WorkshopDevice
extends RefCounted

var pos: Vector2
var end: Vector2
var start: Vector2
var finish: Vector2
var echo_from: Vector2
var echo_to: Vector2
var direction := 1
var active := false
var manual := false
var arc_tick := 0
var powered := false
var charged_until := 0
var echo_at := -1
var queued_echoes: Array[Dictionary] = []
var dash_id := -1
var next := 0
var landing := -1
var armed := false
var surge_until := 0
var ram_id := -1
var root := 0
var next_root := 0
var rail := Vector2.INF
var used_rails: Array[Vector2] = []
var split := {}
var preview := {}
var chain_root := 0
var bent_until := 0
var bend := Vector2.ZERO
var burst_early := false
var centered := false
var salvo := false
var fired := -100
var driven := -100
var chain_at := -1


func _init(at := Vector2.ZERO) -> void:
	pos = at
	end = at
	start = at
	finish = at


func live(tick: int) -> bool:
	return powered or charged_until > tick


func schedule_echo(tick: int, a: Vector2, b: Vector2) -> void:
	if echo_at >= 0:
		queued_echoes.append({"tick": tick, "a": a, "b": b})
		return
	echo_at = tick
	echo_from = a
	echo_to = b


func advance_echo() -> void:
	echo_at = -1
	if not queued_echoes.is_empty():
		var echo: Dictionary = queued_echoes.pop_front()
		echo_at = echo.tick
		echo_from = echo.a
		echo_to = echo.b
