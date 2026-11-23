class_name DoorRuneViews
extends Node3D
## Door signposts: a small glowing rune on the floor just outside each doorway into a room that holds something worth
## the walk (a reward, a shop, a shrine, an event or the curse room), in that room's minimap icon shape and colour, so
## the doorway says what lies beyond without a word. The shapes are MapIcons' (the altar's crystal on its plinth, the
## chest with its lid, the shop's awning, the shrine's die, the event's lantern, the curse room's eye).
## It dims once the hero has entered the room. Plain combat rooms,
## the boss door (it has its own seal), the Overrun (its own red rune) and secret rooms get none. Reads WorldReader
## only; the rune is a flat additive quad with a code-drawn glyph, as OverrunDoorViews draws its own.

enum Kind { REWARD_ALTAR, REWARD_CHEST, SHOP, SHRINE, EVENT, CURSE }

const COLORS := {
	Kind.REWARD_ALTAR: MinimapStyle.ALTAR,
	Kind.REWARD_CHEST: MinimapStyle.CHEST,
	Kind.SHOP: MinimapStyle.SHOP,
	Kind.SHRINE: MinimapStyle.SHRINE,
	Kind.EVENT: MinimapStyle.EVENT,
	Kind.CURSE: MapIcons.CURSE,
}
## The map icon each rune wears.
const ICONS := {
	Kind.REWARD_ALTAR: &"altar",
	Kind.REWARD_CHEST: &"chest",
	Kind.SHOP: &"shop",
	Kind.SHRINE: &"shrine",
	Kind.EVENT: &"event",
	Kind.CURSE: &"curse",
}
## The icon's half-size in the glyph's -1..1 square (it sits inside the ring).
const ICON_HALF := 0.7
## Samples a side per glyph pixel (anti-aliasing).
const SAMPLES := 2
## The glow of an unvisited rune (the emission multiplier), its pulse swing, and the dim of a visited room's.
const ENERGY := 1.0
const PULSE := 0.15
const PULSE_HZ := 0.4
const DIM := 0.2
const SIZE_M := 1.1
## How far past the doorway's wall face the rune's middle stands (m), and its height off the floor.
const OUTSIDE_M := 0.7
const LIFT_M := 0.03
const TEX_PX := 64

static var _glyphs := {}

## The runes: {door, room, kind, pos, node}.
var runes: Array[Dictionary] = []
var _reader: WorldReader
var _visited := {}
var _clock := 0.0


func _init() -> void:
	name = "DoorRunes"


## The doorway signposts under `parent`, watching `reader` on their own frames.
static func attach(parent: Node, reader: WorldReader) -> DoorRuneViews:
	var v := DoorRuneViews.new()
	parent.add_child(v)
	v.setup(reader)
	v._reader = reader
	return v


## Rooms already entered (one byte a room, nonzero entered), as a floor resumed from a save keeps them: their runes
## dim at once, not only the rooms the hero walks into from now on.
func seed_visited(rooms: PackedByteArray) -> void:
	for i in rooms.size():
		if rooms[i] != 0:
			_visited[i] = true
	_apply()


## Which doorways get which rune: [{door, room, kind, pos}], the room being the one the rune announces and pos the
## floor point outside the doorway, on the far side from that room.
static func plan(reader: WorldReader) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not reader.has_floor():
		return out
	var kinds := _room_kinds(reader)
	var secret_centers: Array[Vector2] = []
	for s in reader.secret_doors():
		secret_centers.append(s["center"])
	for d in reader.floor_door_count():
		if d == reader.floor_boss_door():
			continue
		var rect := reader.floor_door_rect(d)
		if secret_centers.has(rect.get_center()):
			continue
		var rooms := reader.floor_door_rooms(d)
		for room: int in [rooms.x, rooms.y]:
			if not kinds.has(room):
				continue
			var along_x := reader.floor_door_angle(d) % 2048 == 0  # the gap runs along sim y
			var depth := rect.size.x if along_x else rect.size.y
			var away := Kin.dir(reader.floor_door_angle(d))
			if rooms.y == room:  # the angle runs from .x to .y: flip it to point away from the room
				away = -away
			var at := rect.get_center() + away * (depth * 0.5 + OUTSIDE_M)
			out.append({"door": d, "room": room, "kind": kinds[room], "pos": at})
	return out


## Room -> Kind for the rooms worth a signpost (the shop, shrine and events before the rewards).
static func _room_kinds(reader: WorldReader) -> Dictionary:
	var kinds := {}
	if reader.has_shop():
		kinds[reader.shop_room()] = Kind.SHOP
	if reader.has_shrine_site():
		kinds[reader.floor_room_of(reader.gamble_pos())] = Kind.SHRINE
	for e in reader.event_count():
		kinds[reader.event_room(e)] = Kind.CURSE if e == reader.event_curse_altar() else Kind.EVENT
	for i in reader.reward_count():
		var room := reader.floor_room_of(reader.reward_pos(i))
		if kinds.has(room) or reader.reward_hidden(i):
			continue
		var altar := reader.reward_kind(i) in [WorldReader.REWARD_ALTAR, WorldReader.REWARD_DROP]
		kinds[room] = Kind.REWARD_ALTAR if altar else Kind.REWARD_CHEST
	var skip := PackedInt32Array([reader.boss_room(), reader.floor_start_room()])
	skip.append_array(reader.hidden_rooms())
	var over := reader.overrun()
	if over["active"]:
		skip.append(int(over["room"]))
	for room in skip:
		kinds.erase(room)
	return kinds


func setup(reader: WorldReader) -> void:
	for p in plan(reader):
		p["node"] = _rune(p["pos"], p["kind"])
		runes.append(p)
	_visited[reader.floor_start_room()] = true
	_mark_visited(reader)
	_apply()


## Notes the room the hero stands in as visited and dims its runes.
func sync(reader: WorldReader) -> void:
	if _mark_visited(reader):
		_apply()


## The rune is dimmed (its room was entered).
func is_dim(i: int) -> bool:
	return _visited.has(runes[i]["room"])


func _mark_visited(reader: WorldReader) -> bool:
	var room := reader.floor_room_of(reader.player_pos())
	if room < 0 or _visited.has(room):
		return false
	_visited[room] = true
	return true


func _process(delta: float) -> void:
	if _reader != null:
		sync(_reader)
	_clock += delta
	for r in runes:
		if not _visited.has(r["room"]):
			_tint(r, ENERGY + PULSE * sin(_clock * TAU * PULSE_HZ))


func _apply() -> void:
	for r in runes:
		_tint(r, DIM if _visited.has(r["room"]) else ENERGY)


func _tint(r: Dictionary, e: float) -> void:
	var c: Color = COLORS[r["kind"]]
	var m := (r["node"] as MeshInstance3D).material_override as StandardMaterial3D
	m.albedo_color = Color(c.r * e, c.g * e, c.b * e, 1.0)


func _rune(at: Vector2, kind: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "DoorRune"
	var q := QuadMesh.new()
	q.size = Vector2(SIZE_M, SIZE_M)
	q.orientation = PlaneMesh.FACE_Y  # flat on the floor
	m.mesh = q
	m.position = SimPlane.to_3d(at, LIFT_M)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = glyph(kind)
	mat.render_priority = 1
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


## The map icon's silhouette for `kind`, white on clear inside a faint ring (the material tints it); the alpha fades to
## nothing before the quad's edge so its square never shows.
static func glyph(kind: int) -> ImageTexture:
	if _glyphs.has(kind):
		return _glyphs[kind]
	var polys := MapIcons.fill_polys(ICONS[kind], ICON_HALF)
	var img := Image.create(TEX_PX, TEX_PX, false, Image.FORMAT_RGBA8)
	for y in TEX_PX:
		for x in TEX_PX:
			var u := (float(x) + 0.5) / TEX_PX * 2.0 - 1.0
			var v := (float(y) + 0.5) / TEX_PX * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var ink := 0.45 * clampf(1.0 - absf(r - 0.86) / 0.05, 0.0, 1.0)  # the ring
			ink = maxf(ink, _coverage(polys, u, v))
			var edge := clampf((0.97 - r) / 0.12, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(ink, 0.0, 1.0) * edge))
	var tex := ImageTexture.create_from_image(img)
	_glyphs[kind] = tex
	return tex


## The share of the glyph pixel at (u, v) that the icon's shapes cover.
static func _coverage(polys: Array[PackedVector2Array], u: float, v: float) -> float:
	var px := 2.0 / TEX_PX
	var hit := 0
	for sy in SAMPLES:
		for sx in SAMPLES:
			var at := Vector2(
				u + (float(sx) + 0.5) / SAMPLES * px - px * 0.5,
				v + (float(sy) + 0.5) / SAMPLES * px - px * 0.5
			)
			for poly in polys:
				if Geometry2D.is_point_in_polygon(at, poly):
					hit += 1
					break
	return float(hit) / (SAMPLES * SAMPLES)
