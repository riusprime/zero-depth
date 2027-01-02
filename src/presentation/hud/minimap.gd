class_name Minimap
extends Control
## The minimap (a corner map under the shard counter that reveals rooms as you enter them, and the full map while the
## map action is held (Tab / pad Select). Both draw one MinimapState; the HUD calls sync() each tick. Presentation
## only: it reads WorldReader and the held action, and decides nothing. The corner map fades to FIGHT_ALPHA while a
## fight is on, so it stays out of the way of the action.

const ACTION := &"map"
const BUILD_GAP := 16.0

var state := MinimapState.new()
var corner := MinimapView.new(false)
var inspection: BuildInspection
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


func attach_build(rows: Array[Control]) -> void:
	inspection = BuildInspection.new()
	full_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	inspection.build(rows)
	add_child(inspection)
	move_child(inspection, 0)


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
	if reader.room_sealed(room):
		return true
	var teams := reader.actor_teams_column()
	var dead := reader.actor_dead_column()
	var xs := reader.actor_pos_x_column()
	var ys := reader.actor_pos_y_column()
	var bounds := reader.floor_room(room) if room >= 0 else Rect2()
	for i in range(1, teams.size()):
		if teams[i] != WorldReader.TEAM_ENEMY or dead[i] == 1:
			continue
		var point := Vector2(xs[i], ys[i])
		if room >= 0 and not bounds.has_point(point):
			continue
		if reader.floor_room_of(point) == room:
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
	var held := (
		_reader != null
		and _reader.has_floor()
		and InputMap.has_action(ACTION)
		and Input.is_action_pressed(ACTION)
	)
	if inspection != null:
		if held:
			_layout_overlay(on_floor)
		inspection.inspect(_reader, held)
	full_map.visible = held and on_floor
	corner.visible = on_floor and not held
	corner.refresh()
	full_map.refresh()


func _layout_overlay(has_map: bool) -> void:
	var build_width := minf(560.0, minf(size.x * 0.385, size.y * 0.66))
	inspection.size = Vector2(roundf(build_width), BuildInspection.FOOT)
	var map_width := minf(760.0, size.x * 0.70)
	var map_height := minf(448.0, size.y * 0.48)
	var map_space := map_height + BUILD_GAP if has_map else 0.0
	var top := (size.y - map_space - inspection.size.y) * 0.5
	full_map.size = Vector2(map_width, map_height).round()
	full_map.position = Vector2((size.x - full_map.size.x) * 0.5, top).round()
	inspection.position = Vector2((size.x - inspection.size.x) * 0.5, top + map_space).round()
