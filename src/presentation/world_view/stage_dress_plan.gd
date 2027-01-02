extends RefCounted
## A snapshot of everything needed for wall geometry and room decoration.
## Only the constructor reads the world. The bake can safely run alongside
## mesh creation and has no access to the stage or the scene tree.

const Banks := preload("shore_banks.gd")

var snow := {}
var placements: Array = []
var geometry := {}
var wall_build_ms := 0.0
var walls: Array = []
var rooms: Array = []
var doors: Array = []
var keep: Array = []
var _hidden_owners := {}
var _fold_clear: Array = []
var _dressing := {}
var _proc_input := {}
var _hidden_rects: Array[Rect2] = []
var _curse_rect := Rect2()
var _altar_at := Vector2.ZERO
var _altar_r := 0.0


func _init(
	reader: WorldReader, mood: BiomeMood, look: BiomeLook, prop_style: StringName, regional: bool
) -> void:
	for i in reader.wall_count():
		var kind := reader.wall_class(i)
		if kind == 2:
			continue
		var wall := reader.wall(i)
		walls.append(
			[
				wall.center,
				wall.half,
				SimPlane.yaw_of(wall.angle),
				kind,
				reader.wall_piece(i),
				reader.wall_layout_height(i)
			]
		)
	if prop_style == &"frozen_shore":
		_hidden_owners = HiddenRoom.walls(reader)
	if reader.has_floor():
		for room in reader.hidden_rooms():
			_hidden_rects.append(reader.floor_room(room))
	for i in reader.floor_room_count():
		rooms.append(reader.floor_room(i))
	for i in reader.floor_door_count():
		doors.append(reader.floor_door_rect(i))
	keep = [reader.portal_pos()]
	if reader.ascension_floor():
		keep.append(reader.loop_device_pos())
	if reader.floor_receiver():  # Nothing stands on the hero's receiver
		keep.append(reader.floor_start_pos())
	for i in reader.reward_count():
		keep.append(reader.reward_pos(i))
	if reader.shop_stall():  # No rubble where you walk up to the counter
		keep.append(reader.shop_front())
	if reader.event_curse_altar() >= 0:  # Nothing stands on the curse altar
		keep.append(reader.event_pos(reader.event_curse_altar()))
	if reader.has_purple_runes():  # Nothing stands on the purple dais
		keep.append(reader.purple_dais_pos())
	if reader.has_shrines() and reader.shrine()["has_fountain"]:  # Nor on the fountain
		keep.append(reader.shrine()["fountain_pos"])
	var forge := reader.fusion_shrine()
	if not forge.is_empty():
		keep.append(forge.pos)
	if prop_style == &"void":
		for room in reader.pillar_rooms():
			keep.append(reader.floor_room(room).get_center())
			_hidden_rects.append(reader.floor_room(room))
		_fold_clear = _fold_sites(reader)
		# The Heart has its own masonry, crystals and suspended causeways.
		# Reserve the socket and rim as well as the playable circle.
		if reader.has_boss_room() and not reader.abyss().is_empty():
			_hidden_rects.append(reader.floor_room(reader.boss_room()).grow(0.35))
	var dressing := {
		"walls": walls,
		"rooms": rooms,
		"start_room": reader.floor_start_room(),
		"doors": doors,
		"keep_clear": keep,
		"biome": prop_style,
		"seed": reader.seed_value(),
		"props": _layout_props(reader),
		"named_rooms": reader.floor_purpose_rects(),  # Their pieces are drawn as named
	}
	if look != null:  # The biome's own cover and decoration (its piece pools)
		dressing.merge(StageDresser.look_input(look), true)
	# The dressing and the ruin's geometry are pure work (StageDresser and ProceduralWall read only
	# their dictionaries and the cosmetic stream; no node, no mesh): on a worker. Then the nodes, a few a job.
	_dressing = dressing
	# The pact room keeps only its own fixed look (CurseRoomView.strip after the dresser)
	_curse_rect = (
		reader.floor_room(reader.event_curse_room()) if reader.curse_room_furnished() else Rect2()
	)
	_altar_at = reader.floor_start_pos()
	_altar_r = AltarStage.RADIUS + 0.2 if reader.arrival_altar() else 0.0
	_proc_input = {
		"regional": regional,
		"walls": walls,
		"rooms": rooms,
		"doors": doors,
		"seed": reader.seed_value(),
		"face_m": mood.wall_texture_m,
		"top_m": mood.wall_top_texture_m,
		"calm": WallCalm.calm_of(mood),  # The biome's calmer walls
	}


## Snapshot just the clearance points that the Void wall growth also needs.
func _fold_sites(reader: WorldReader) -> Array:
	var spots := keep.duplicate()
	if reader.deep_portal_site():
		spots.append(reader.deep_portal_pos())
	if reader.has_shop():
		spots.append(reader.shop_pos())
	if reader.has_shrine_site():
		spots.append(reader.gamble_pos())
	if reader.has_cracked_wall():
		spots.append(reader.crack_door_center())
	for k in reader.event_count():
		spots.append(reader.event_pos(k))
	for k in reader.breakable_count():
		spots.append(reader.breakable_pos(k))
	if reader.has_timed_door():
		for k in reader.timed_switch_count():
			spots.append(reader.interactable_pos(reader.timed_switch_entry(k)))
	if reader.has_rune_puzzle():
		for k in reader.rune_pillar_count():
			spots.append(reader.interactable_pos(reader.rune_pillar_entry(k)))
	return spots


func bake() -> void:
	placements = CurseRoomView.strip(StageDresser.dress(_dressing), _curse_rect)
	for r in _hidden_rects:  # v0.9.0 TD, RA: no decor or light in a hidden room
		placements = CurseRoomView.strip(placements, r)
	placements = AltarStage.clear_decor(placements, _altar_at, _altar_r)  # v0.9.0 SA
	if _altar_r > 0.0:
		placements = GroundControls.clear_decor(placements, _altar_at)
	if _dressing["biome"] == &"frozen_shore":
		snow = Banks.new().bake(walls, placements, _hidden_owners)
	var t0 := Time.get_ticks_usec()  # v0.8.0 N10 (option A; N15, D53: the only wall style)
	_proc_input["cuts"] = StageDresser.niches(placements)
	geometry = ProceduralWall.build(_proc_input)
	if _dressing["biome"] == &"void":
		const Fold := preload("fold_backdrop.gd")
		var blocked := doors.duplicate()
		blocked.append_array(_hidden_rects)
		if _curse_rect.has_area():
			blocked.append(_curse_rect)
		geometry.fold = Fold.cover(walls, placements, _dressing.seed)
		geometry.fold.merge(
			Fold.rims(walls, placements, rooms, blocked, _fold_clear, _dressing.seed)
		)
	wall_build_ms = (Time.get_ticks_usec() - t0) / 1000.0


## The designed rooms' drawn-only pieces (WorldReader.layout_prop).
static func _layout_props(reader: WorldReader) -> Array:
	var out: Array = []
	for i in reader.layout_prop_count():
		out.append(reader.layout_prop(i))
	return out
