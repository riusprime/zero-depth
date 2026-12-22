class_name WorkshopDevice
extends RefCounted

## A machine can be hit by a passing shot, but it never becomes a target
## or consumes the shot. Each volley can only cost one plate.
const PLATES := 3
const PLATE_TIME := 8 * SimTick.TICKS_PER_SECOND
const HIT_GUARD := 4 * SimTick.TICKS_PER_SECOND
const CASE_RADIUS := 0.44

var plates := PLATES
var wear := 0
var engaged_until := -1
var protected_until := 0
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
var bomb_id := -1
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


## Observe the part of a hostile shot's path before a wall or the player.
## Friendly shots and harmless telegraphs cannot chip the casing.
func in_crossfire(w: World) -> bool:
	if w.tick < protected_until:
		return false
	var shots := w.projectiles
	for i in shots.size():
		if shots.team[i] != ActorStore.TEAM_ENEMY or shots.damage[i] <= 0:
			continue
		var from := Vector2(shots.pos_x[i], shots.pos_y[i])
		var v := Vector2(shots.vel_x[i], shots.vel_y[i])
		var r := shots.radius[i]
		var reach := CASE_RADIUS + r + absf(v.x) + absf(v.y)
		if from.distance_squared_to(pos) > reach * reach or v.is_zero_approx():
			continue
		var to := from + v
		var t := Collide.sweep_vs_circle(from, to, r, pos, CASE_RADIUS)
		if t < 0.0 or (t == 0.0 and shots.life[i] < shots.life0[i]):
			continue
		var player := Collide.sweep_vs_circle(from, to, r, w.player_pos(), w.actors.radius[0])
		if player >= 0.0 and player <= t:
			continue
		var contact := from.lerp(to, t)
		if w.sees(contact, pos) and _clear(w, from, contact, r):
			return true
	return false


func _clear(w: World, from: Vector2, to: Vector2, r: float) -> bool:
	for wall in w.walls_along(from, to, r):
		if Collide.sweep_vs_obb(from, to, r, w.walls[wall]) >= 0:
			return false
	return true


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
