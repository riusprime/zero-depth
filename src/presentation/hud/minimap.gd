class_name Minimap
extends Control
## The minimap (a corner map under the shard counter that reveals rooms as you enter them, and the full map while the
## map action is held (Tab / pad Select). Both draw one MinimapState; the HUD calls sync() each tick. Presentation
## only: it reads WorldReader and the held action, and decides nothing. The corner map fades to FIGHT_ALPHA while a
## fight is on, so it stays out of the way of the action.

const ACTION := &"map"

var state := MinimapState.new()
var corner := MinimapView.new(false)
var full_map := MinimapView.new(true)
var _reader: WorldReader
var _fight := false


func _init() -> void:
	name = "MinimapRoot"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v: MinimapView in [corner, full_map]:
		v.state = state
		add_child(v)
	corner.visible = false


func sync(reader: WorldReader) -> void:
	_reader = reader
	corner.reader = reader
	full_map.reader = reader
	state.update(reader)
	_fight = fight_on(reader)
	_show()


func _process(delta: float) -> void:
	_fade(delta)
	_show()


## The full map is up while the action is held; the corner map otherwise. Neither without a floor.
func full_map_showing() -> bool:
	return full_map.visible


## A fight is on: a live enemy stands in the hero's room, or the hero's room is sealed (an arena, a lockdown, the
## boss's room once its door has shut).
static func fight_on(reader: WorldReader) -> bool:
	if reader == null or not reader.has_floor():
		return false
	var room := reader.floor_room_of(reader.player_pos())
	if reader.boss_door_sealed():
		return true
	if room >= 0:
		if int(reader.arenas().get("sealed", -1)) == room:
			return true
		if reader.has_lockdowns() and int(reader.lockdown().get("sealed", -1)) == room:
			return true
	for i in range(1, reader.actor_count()):
		if (
			reader.actor_team(i) == WorldReader.TEAM_ENEMY
			and not reader.actor_dead(i)
			and reader.floor_room_of(reader.actor_pos(i)) == room
		):
			return true
	return false


## The corner map's opacity now (1 calm, FIGHT_ALPHA in a fight).
func corner_alpha() -> float:
	return corner.modulate.a


## Eases the corner map to its opacity over FIGHT_FADE_S; reduced motion switches at once.
func _fade(delta: float) -> void:
	var target := MinimapStyle.FIGHT_ALPHA if _fight else 1.0
	var a := corner.modulate.a
	if ViewPrefs.reduced_motion or a == target:
		a = target
	else:
		a = move_toward(
			a, target, delta * (1.0 - MinimapStyle.FIGHT_ALPHA) / MinimapStyle.FIGHT_FADE_S
		)
	corner.modulate.a = a


func _show() -> void:
	var on_floor := _reader != null and _reader.has_floor() and not _reader.minimap_blind()  # CU
	var held := on_floor and InputMap.has_action(ACTION) and Input.is_action_pressed(ACTION)
	full_map.visible = held
	corner.visible = on_floor and not held
	corner.refresh()
	full_map.refresh()
