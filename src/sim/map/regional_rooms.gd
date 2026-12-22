class_name RegionalRooms
extends RefCounted
## Each district has a large landmark and its own family of cover pieces.
## Furnishing happens before spawn points, items and the boss-room attachment.
## Keep these draws independent of the map stream and of every other room.

const REVISION := 1
const LANDMARKS := {
	&"wispwood": &"wispwood_glade",
	&"belfry": &"belfry_nave",
	&"hanging_market": &"market_court"
}

## Metres in the piece's local frame, matching the art kit. The same box is
## used for collision, pathfinding, item clearance and fitting the mesh.
const SIZE := {
	&"wisp_hollow": Vector2(4.89, 4.59),
	&"root_masonry": Vector2(2.18, 1.80),
	&"shelf_log": Vector2(1.90, 1.29),
	&"root_buttress": Vector2(3.20, 1.65),
	&"ivy_pier": Vector2(1.35, 1.35),
	&"saffron_stump": Vector2(1.60, 1.50),
	&"fallen_arch": Vector2(3.50, 1.55),
	&"seed_lantern": Vector2(1.15, 1.10),
	&"moon_bloom": Vector2(1.32, 1.30),
	&"split_oak": Vector2(2.71, 2.10),
	&"rope_winch": Vector2(2.61, 1.42),
	&"belfry_pier": Vector2(0.94, 0.94),
	&"lancet_pier": Vector2(1.18, 1.18),
	&"bronze_winch": Vector2(3.25, 1.65),
	&"belfry_yoke": Vector2(5.70, 2.90),
	&"clapper_cradle": Vector2(2.85, 1.35),
	&"sundial": Vector2(1.80, 1.72),
	&"broken_cogs": Vector2(2.20, 1.40),
	&"bell_weight": Vector2(1.36, 1.22),
	&"fallen_bell": Vector2(2.32, 1.87),
	&"dry_basin": Vector2(2.29, 2.29),
	&"clay_urn": Vector2(0.82, 0.75),
	&"spice_stall": Vector2(3.26, 2.44),
	&"spice_cart": Vector2(2.47, 2.01),
	&"rug_chest": Vector2(1.65, 1.18),
	&"rug_booth": Vector2(3.70, 2.48),
	&"flower_pier": Vector2(1.46, 1.33),
	&"spice_baskets": Vector2(1.86, 1.43),
	&"mosaic_font": Vector2(2.68, 2.68),
	&"carpet_rack": Vector2(2.60, 1.48),
	&"rope_bollard": Vector2(1.36, 1.26),
	&"fruit_dome": Vector2(2.20, 1.82),
}
## Cover roles in the ordinary rooms, ordered from a single post through
## walk-around cover, longer screens, a wall feature and a contrasting detail.
const KIT := {
	&"wispwood": [&"ivy_pier", &"root_masonry", &"shelf_log", &"root_buttress", &"saffron_stump"],
	&"belfry": [&"belfry_pier", &"rope_winch", &"clapper_cradle", &"bronze_winch", &"lancet_pier"],
	&"hanging_market": [&"clay_urn", &"spice_cart", &"rug_chest", &"spice_stall", &"spice_baskets"]
}
const OTHER := {
	&"wispwood": [&"seed_lantern", &"saffron_stump", &"fallen_arch", &"split_oak", &"moon_bloom"],
	&"belfry": [&"bell_weight", &"sundial", &"broken_cogs", &"fallen_bell", &"belfry_pier"],
	&"hanging_market": [&"rope_bollard", &"dry_basin", &"carpet_rack", &"fruit_dome", &"flower_pier"]
}
const PATTERNS := [
	&"crossing", &"island", &"shelter", &"steps", &"lane", &"court", &"fork", &"terrace"
]

var _floor: FloorLayout
var _params: FloorParams
var _room: int
var _bounds: Rect2
var _walls: Array[Obb]
var _structural: int
var _doors: Array[Rect2]
var _rng: RngStream
var _turn: int
var _flip: int
var _tags: Array[StringName] = []
var _check_each := false


## Choose a large through-room on the route rather than a locked side branch.
## Every floor has a 3×3 arrival hall to use when the route has no wide room.
## No extra cells or links, so the floor's topology remains seed-identical.
static func plan(f: FloorLayout, biome: StringName) -> void:
	f.district = biome
	f.landmark_room = f.start_room
	var best := 0
	var path := OverrunRooms.shortest_path(f, f.start_room, f.portal_room, -1)
	for room in path:
		if room == f.start_room or room == f.portal_room:
			continue
		var cells := RoomLayouts.key(f.room_cells[room].size)
		if cells.x < 3 or cells.y < 2:
			continue
		var score := f.room_cell_count(room) * 10 - f.hops[room]
		if score > best:
			f.landmark_room = room
			best = score
	# Deal a fresh shuffled bag per footprint family. Do not let the last card
	# in one bag and the first in the next show the same pattern.
	var bags := {}
	var last := {}
	var rng := RngStream.derive(f.seed_value, "map:regional_layouts")
	for room in f.room_count():
		if room == f.landmark_room:
			f.room_layout[room] = LANDMARKS[biome]
			continue
		if room == f.start_room:
			f.room_layout[room] = &"arrival_court"
			continue
		var shape := RoomLayouts.key(f.room_cells[room].size)
		var bag: Array = bags.get(shape, [])
		if bag.is_empty():
			bag = PATTERNS.duplicate()
			bags[shape] = bag
		var index := rng.range_int(0, bag.size() - 1)
		if bag[index] == last.get(shape, &"") and bag.size() > 1:
			index = (index + 1) % bag.size()
		var pattern: StringName = bag.pop_at(index)
		last[shape] = pattern
		f.room_layout[room] = pattern
		f.room_mirror[room] = rng.range_int(0, 1)
		var turns := RoomLayouts.turns_for(f.room_cells[room].size)
		f.room_turn[room] = turns[rng.range_int(0, turns.size() - 1)]


func furnish(f: FloorLayout, p: FloorParams, room: int, walls: Array[Obb]) -> void:
	_floor = f
	_params = p
	_room = room
	_bounds = f.rooms[room]
	_walls = walls
	_structural = walls.size()
	_doors = FloorGenerator.door_boxes(f, p, room)
	_turn = f.room_turn[room]
	_flip = 1 if f.room_mirror[room] == 0 else -1
	_compose(f, room)
	# All pieces have already passed geometry tests. Flood once per room.
	# On a disconnected layout replay its private stream with the original
	# per-piece connectivity test, before publishing any tags or collisions.
	if not FloorGenerator.room_is_whole(f, p, room, _walls):
		_walls.resize(_structural)
		_tags.clear()
		_check_each = true
		_compose(f, room)
	for i in _tags.size():
		var piece := _walls[_structural + i]
		var key := FloorLayout.piece_key(piece)
		f.piece_tags[key] = _tags[i]
		f.piece_heights[key] = 0.0
		f.walls.append(piece)


func _compose(f: FloorLayout, room: int) -> void:
	_rng = RngStream.derive(f.seed_value, "map:district:%d" % room)
	if room == f.landmark_room:
		match f.district:
			&"wispwood":
				_glade()
			&"belfry":
				_nave()
			&"hanging_market":
				_market()
	elif room == f.start_room:
		_arrival()
	else:
		var kit: Array = KIT[f.district].duplicate()
		for i in kit.size():
			if _rng.chance_permille(400):
				kit[i] = OTHER[f.district][i]
		_ordinary(f.layout_of(room), kit)


## Positions are in thousandths of the remaining half-room after the piece
## has been inset. ±1000 rests flush against the chosen wall without a slit.
func _put(id: StringName, x: int, y: int, along_y := false) -> bool:
	var size: Vector2 = SIZE[id]
	if along_y:
		size = Vector2(size.y, size.x)
	var half := size * 0.5
	var travel := _bounds.size * 0.5 - half - Vector2.ONE * RoomLayouts.FLUSH_INSET
	if travel.x < 0.0 or travel.y < 0.0:
		return false
	var at := _bounds.get_center() + travel * Vector2(x, y) / 1000.0
	return _place(id, at, half)


func _place(id: StringName, at: Vector2, half: Vector2) -> bool:
	var piece := Obb.make(at, half, 0)
	for box in _doors:
		if piece.bounds().intersects(box):
			return false
	var group: Array[Obb] = [piece]
	if _check_each:
		if not FloorGenerator.vignette_fits(_floor, _params, _room, _walls, _structural, group):
			return false
	elif not FloorGenerator.vignette_space(_floor, _params, _room, _walls, _structural, group):
		return false
	_walls.append(piece)
	_tags.append(id)
	return true


## The two far walls face the camera. Leave the low foreground clear for
## projectiles. Move along a wall first, then try the adjacent wall.
func _feature(id: StringName, x: int) -> void:
	for offset: int in [x, x - 270, x + 290, 440, -720, 780, 0]:
		if absi(offset) <= 970 and _put(id, offset, 1000):
			return
	for y in [560, -150, -660, 0, 840]:
		if _put(id, -1000, y, true):
			return
	# Rare combination of several doors on both sides.
	_put(id, -270, 570)


## Cluster a companion around the principal silhouette at world scale,
## even in a 4×4 hall. The local y axis runs into the room from its wall.
func _beside(id: StringName, along: float, forward: float, across := false) -> bool:
	if _walls.size() <= _structural:
		return false
	var main := _walls[_structural]
	var size: Vector2 = SIZE[id]
	var west := main.half.y > main.half.x
	var offset := Vector2(forward, along) if west else Vector2(along, -forward)
	if west != across:
		size = Vector2(size.y, size.x)
	return _place(id, main.center + offset, size * 0.5)


## Old stone foundations emerge through two banks of roots. A staggered
## pair of stumps leaves a diagonal shot past the hollow tree.
func _glade() -> void:
	var mirror := _rng.range_int(0, 1) * 2 - 1
	_feature(&"wisp_hollow", -540)
	_beside(&"root_masonry", 5.95, 1.1)
	_beside(&"seed_lantern", -5.6, 2.6)
	_beside(&"moon_bloom", -2.0, 5.95)
	_put(&"root_buttress", 170, 1000)
	_put(&"root_masonry", 765, 1000)
	_put(&"root_buttress", -1000, -180, true)
	_put(&"fallen_arch", 1000, -360, true)
	_put(&"shelf_log", -180, -1000)
	_put(&"ivy_pier", -470, 380)
	_put(&"saffron_stump", 425, -305 * mirror)
	_put(&"root_masonry", -225, -455)
	_put(&"shelf_log", 415, -1000)
	_put(&"split_oak", -1000, -790, true)
	_put(&"ivy_pier", 1000, 500)


## A wide central aisle beneath the bell. Paired piers let the player
## slalom or take cover while the clear centre carries a ringing wave.
func _nave() -> void:
	_feature(&"belfry_yoke", _rng.range_int(-160, 40))
	_beside(&"rope_winch", -7.25, 2.15, true)
	_beside(&"bronze_winch", 7.65, 2.1)
	_beside(&"belfry_pier", -3.4, 5.65)
	_put(&"bronze_winch", 680, 1000)
	_put(&"rope_winch", -1000, 540, true)
	_put(&"clapper_cradle", -540, -1000)
	_put(&"bronze_winch", 1000, -390, true)
	var aisle := _rng.range_int(335, 455)
	for side in [-1, 1]:
		_put(&"lancet_pier", side * aisle, 415)
		_put(&"belfry_pier", side * aisle, -385)
	_put(&"sundial", 470, -1000)
	_put(&"clapper_cradle", -1000, -440, true)


## Two awnings turn the back corner. The low fountain sits off the direct
## line between them and the cart, leaving a broad lane for rolling cargo.
func _market() -> void:
	_feature(&"rug_booth", -515)
	if not _beside(&"spice_stall", -5.8, 3.75, true):
		_put(&"spice_stall", -1000, 435, true)
	_beside(&"spice_baskets", 4.55, 3.15)
	_beside(&"carpet_rack", 9.2, 3.35)
	_put(&"rug_chest", -150, 1000)
	_put(&"spice_cart", 640, 1000)
	_put(&"spice_baskets", 1000, 315, true)
	_put(&"flower_pier", -1000, -635)
	_put(&"clay_urn", -1000, -115)
	_put(&"mosaic_font", _rng.range_int(-425, -280), -390)
	_put(&"spice_cart", 440, 175, true)
	_put(&"rug_chest", 340, -1000)
	_put(&"clay_urn", 1000, -570)


## The plaza is further along this route. Keep a view from the arrival pad
## towards the exit, with a pair of flanking screens and low cover.
func _arrival() -> void:
	var kit: Array = KIT[_floor.district]
	for side in [-1, 1]:
		_put(kit[3], 460 * side, 1000)
		_put(kit[1], 1000 * side, 195, true)
		_put(kit[0], 455 * side, -240)
		_put(kit[2], 205 * side, -1000)
	_put(kit[4], -175, 415)


## Author ordinary rooms along the longer axis. Reflection changes which
## approach has cover without turning tall scenery in front of the player.
func _cover(id: StringName, x: int, y: int, upright := false) -> bool:
	var q := Vector2i(x * _flip, y)
	for quarter in _turn:
		q = Vector2i(-q.y, q.x)
		upright = not upright
	# Keep canopy fronts on the far two walls so a tall piece cannot mask the hero.
	if id in [&"spice_stall", &"split_oak"]:
		if q.x == 1000:
			q.x = -1000
		if q.y == -1000:
			q.y = 1000
	return _put(id, q.x, q.y, upright)


func _ordinary(pattern: StringName, k: Array) -> void:
	var long := maxf(_bounds.size.x, _bounds.size.y)
	var wide := minf(_bounds.size.x, _bounds.size.y)
	var shift := _rng.range_int(-88, 88)
	match pattern:
		&"crossing":
			_cover(k[1], -1000, 575, true)
			_cover(k[2], 1000, -435, true)
		&"island":
			_cover(k[1], 0, shift)
			_cover(k[0], -1000, -1000)
		&"shelter":
			_cover(k[3], -250 + shift, 1000)
			_cover(k[4], 740, -1000)
		&"steps":
			_cover(k[2], -450, -1000)
			_cover(k[0], 135, 0)
			_cover(k[4], 615, 1000)
		&"lane":
			_cover(k[1], 0, 1000)
			_cover(k[2], 0, -1000)
		&"court":
			_cover(k[4], -1000, 1000)
			_cover(k[0], 1000, 1000)
			_cover(k[2], -1000, -1000)
		&"fork":
			_cover(k[0], -255 + shift, 0)
			_cover(k[0], 385 + shift, 0)
		&"terrace":
			_cover(k[3], -1000, 510, true)
			_cover(k[4], 1000, 145, true)
			_cover(k[0], 200, -1000)
	# The same module gets further pockets when the room stretches. Preserve
	# at least one clear route along the full length, even in narrow galleries.
	if long > 17.0:
		_cover(k[4], -570, 1000)
		_cover(k[0], 510, -1000)
		_cover(k[2], -455, 0, true)
	if long > 29.0:
		_cover(k[1], 555, shift, true)
		_cover(k[0], 1000, -765)
	if wide > 16.0:
		_cover(k[1], 315, 465)
		_cover(k[4], -195, -410)
		_cover(k[2], 1000, 285, true)
	if wide > 26.0:
		_cover(k[3], -340, 1000)
		_cover(k[2], 245, -480)
		_cover(k[0], -640, -325)
	if _walls.size() == _structural:
		# Opposing doors can veto both anchors of a small crossing.
		for corner in [Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
			if _cover(k[0], 1000 * corner.x, 1000 * corner.y):
				return
