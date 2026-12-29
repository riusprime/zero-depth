extends Node3D
## Unique furnishings on the final room of the three alternate floors.
## The whole set is static to the room, independent of the current boss phase.
const BIOMES := [&"wispwood", &"belfry", &"hanging_market"]

const Paving := preload("guardian_paving.gd")
const Forge := preload("device_forge.gd")
const Detail := preload("region_details.gd")
const Craft := preload("region_craft.gd")
const WISP_SHADER := preload("region_scenery.gd").WISP_SHADER
const STAGE := {
	&"wispwood":
	[&"canopy_arch", &"seed_lantern", &"moon_bloom", &"split_oak", &"ivy_pier", &"root_buttress"],
	&"belfry":
	[&"belfry_yoke", &"lancet_pier", &"sundial", &"broken_cogs", &"bell_weight", &"bronze_winch"],
	&"hanging_market":
	[&"fruit_dome", &"flower_pier", &"mooring_crane", &"rug_booth", &"rope_bollard", &"carpet_rack"]
}
const FALLBACK := {
	&"wispwood": [&"wisp_hollow", &"root_masonry", &"shelf_log"],
	&"belfry": [&"rope_winch", &"wall_pillar", &"rope_winch"],
	&"hanging_market": [&"spice_stall", &"spice_cart", &"rug_chest"]
}
var _groups := {}
var _rng := RandomNumberGenerator.new()
var _clearances: Array[Vector2] = []
var _cloth: ShaderMaterial
var _details := {}
var _motes := PackedVector3Array()


## Court pieces are ordinary kit pieces elsewhere. Warm their reduced
## decoration detail with KitModels, before the court creates its batches.
static func warm(biome: StringName) -> void:
	for id: StringName in STAGE.get(biome, []):
		var piece := KitModels.get_piece(id)
		if not piece.is_empty():
			KitModels.decor_mesh(piece.mesh)


func build(
	reader: WorldReader,
	biome: StringName,
	rooms: Array,
	doors: Array,
	q: ViewBuildQueue = null,
	details: Dictionary = {}
) -> void:
	_details = details
	name = "GuardianArena"
	var k := reader.boss_room()
	if k < 0 or k >= rooms.size() or biome not in BIOMES:
		return
	var room: Rect2 = rooms[k]
	position = SimPlane.to_3d(room.get_center())
	_rng.seed = reader.seed_value() ^ 297731
	_clearances.assign([reader.portal_pos(), reader.boss_door_center()])
	if reader.ascension_floor():
		_clearances.append(reader.loop_device_pos())
	_install(biome, room, rooms, doors, k, q)


func _install(
	biome: StringName, room: Rect2, rooms: Array, doors: Array, index: int, q: ViewBuildQueue = null
) -> void:
	if q == null:
		var jobs := ViewBuildQueue.new()
		jobs.add("guardian_set", _install.bind(biome, room, rooms, doors, index, jobs))
		jobs.add("trim", Detail.queue_meshes.bind(jobs, _details))
		jobs.run_all()
		return
	var size := room.size
	_cloth = Craft.material(biome, ViewPrefs.reduced_motion)
	var seed := _rng.randi()
	var supports: Array = []
	# The larger silhouettes go behind the far walls. Foreground pieces sit
	# below the parapet so somebody moving along the edge stays in sight.
	for side in 4:
		var normal: Vector2 = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT][side]
		var along := normal.orthogonal()
		var width := absf(along.dot(size))
		var distance := absf(normal.dot(size)) * 0.5
		var n := maxi(1, floori((width - 2.0) / 7.6))
		if n % 2 == 0:
			n -= 1
		var back := side < 2
		for j in n:
			var x := (j - (n - 1) * 0.5) * (width - 3.0) / n
			var edge := normal * distance + along * x
			var base := room.get_center() + edge
			if not _space(base, normal, rooms, doors, index):
				continue
			var mirror := -1.0 if j % 2 == 0 else 1.0
			var slot: int = 0 if j == n / 2 else (2 if j % 2 == 0 else 3)
			if not back:
				slot = 4 if j % 2 == 0 else 5
			_set_piece(biome, slot, edge, normal, 1.22 if back else 0.81, back)
			if back:
				_set_piece(biome, 1, edge + along * 3.0 * mirror, normal, 1.05, true)
			if back and biome != &"wispwood":
				supports.append([edge, normal])
			if biome == &"wispwood":
				_roots(edge, normal, along, j)
			if biome == &"hanging_market":
				var drapes := edge - along * mirror * 2.7
				_ornament(&"bloom", drapes, normal, j % 3)
				if back and slot != 2:
					_ornament(&"rug", edge - normal * 1.52, normal, 0)
	var packed: Dictionary = {}
	q.add_next_worker(
		"court_geometry", _prepare.bind(biome, size, seed, supports, _rng.state, packed)
	)
	q.add_next("court", _court.bind(packed))
	if not _motes.is_empty():
		q.add_next("court_wisps", _wisps)
	if not supports.is_empty():
		q.add_next("court_wall", _mount.bind(packed))
	for id: StringName in _groups:
		q.add_next("court_props", _batch.bind(id))


## Keep the long chain, flag and stone loops on a worker. The scene and
## shared shader resources are first touched again in _court and _mount.
static func _prepare(
	biome: StringName, size: Vector2, seed: int, supports: Array, state: int, packed: Dictionary
) -> void:
	packed.floor = Paving.new().pack(biome, size, seed)
	if supports.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.state = state
	var wall := Forge.new()
	for support: Array in supports:
		var normal: Vector2 = support[1]
		if biome == &"belfry":
			_chain(wall, support[0], normal.orthogonal(), normal)
		else:
			_flags(wall, rng, support[0], normal.orthogonal(), normal)
	packed.wall = wall.pack()


func _court(packed: Dictionary) -> void:
	var court := Paving.tile_from(packed.floor)
	add_child(court)
	move_child(court, 0)
	packed.erase("floor")


func _mount(packed: Dictionary) -> void:
	var part := MeshInstance3D.new()
	part.name = "ParapetDetail"
	part.mesh = Forge.from_arrays(packed.wall)
	add_child(part)
	packed.erase("wall")


func _space(at: Vector2, normal: Vector2, rooms: Array, doors: Array, index: int) -> bool:
	var zone := Rect2(at + normal * 1.35 - Vector2(3.55, 3.55), Vector2(7.10, 7.10))
	for pos in _clearances:
		if zone.grow(1.65).has_point(pos):
			return false
	for rect: Rect2 in doors:
		if zone.grow(1.75).intersects(rect):
			return false
	for i in rooms.size():
		if i != index and zone.grow(0.5).intersects(rooms[i]):
			return false
	return true


func _set_piece(
	biome: StringName, slot: int, edge: Vector2, normal: Vector2, scale_m: float, back: bool
) -> void:
	var key: StringName = STAGE[biome][slot]
	var piece := KitModels.get_piece(key)
	if piece.is_empty():
		key = FALLBACK[biome][slot % 3]
		piece = KitModels.get_piece(key)
	if piece.is_empty():
		return
	var ext: Vector3 = piece.size * scale_m
	if not back and ext.y > 1.31:
		ext *= 1.31 / ext.y
	if slot == 0 and ext.x > 5.6:
		ext *= 5.6 / ext.x
	var at := edge + normal * (ext.z * 0.49 + 0.12)
	var origin := SimPlane.to_3d(at, 0.42 if back else 0.22)
	var facing := SimPlane.to_3d(-normal)
	var turn := Basis(Vector3.UP, atan2(facing.x, facing.z))
	if not _groups.has(key):
		_groups[key] = []
	_groups[key].append(Transform3D(turn.scaled_local(ext), origin))


func _ornament(key: StringName, p: Vector2, axis: Vector2, variant: int) -> void:
	var item := MeshInstance3D.new()
	Detail.request(_details, key, variant, item)
	item.material_override = _cloth
	item.position = SimPlane.to_3d(p)
	var front := SimPlane.to_3d(-axis)
	item.rotation.y = atan2(front.x, front.z)
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)


func _roots(edge: Vector2, normal: Vector2, along: Vector2, j: int) -> void:
	for sign_x: float in [-1, 1]:
		var at := edge + along * sign_x * 2.15
		_ornament(&"root", at, normal, j % 3)
		_motes.append(SimPlane.to_3d(at - normal * 0.49, 1.52))
		if ViewPrefs.effects_density != "low":
			_motes.append(SimPlane.to_3d(at - normal * 1.0, 0.68))
			_motes.append(SimPlane.to_3d(at + along * 0.55 - normal * 0.24, 2.1))


func _wisps() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(WISP_SHADER)
	mat.set_shader_parameter("wind", 0.0 if ViewPrefs.reduced_motion else 1.0)
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.use_colors = true
	row.mesh = QuadMesh.new()
	row.instance_count = _motes.size()
	for i in _motes.size():
		var extent := _rng.randf_range(0.39, 0.81)
		row.set_instance_transform(
			i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * extent), _motes[i])
		)
		row.set_instance_color(i, Color("#6af8b4") if i % 4 == 0 else Color("#ffb53b"))
	var holder := MultiMeshInstance3D.new()
	holder.multimesh = row
	holder.name = "WallWisps"
	holder.material_override = mat
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holder)


func _batch(id: StringName) -> void:
	var piece := KitModels.get_piece(id)
	var mesh := KitModels.decor_mesh(piece.mesh)
	# Opposite sides of this 60 m court cannot be on camera together. Keep
	# individual bounds, share geometry and let the renderer batch visible copies.
	for placement: Transform3D in _groups[id]:
		var holder := MeshInstance3D.new()
		holder.mesh = mesh
		holder.transform = placement
		holder.material_override = piece.material
		holder.name = String(id)
		add_child(holder)


static func _chain(wall: Forge, edge: Vector2, axis: Vector2, normal: Vector2) -> void:
	var base := SimPlane.to_3d(edge + normal * 0.07, 2.52)
	var along := SimPlane.to_3d(axis)
	var steel := Color("#403036")
	for sign_x: float in [-1, 1]:
		var a := base + along * sign_x * 3.55
		var b := base + along * sign_x * 0.6
		wall.pole(a - Vector3.UP * 2.15, a, 0.091, steel, 0.078, 0.61)
		wall.pole(b - Vector3.UP * 2.15, b, 0.09, steel, 0.078, 0.61)
		for j in 17:
			var t := j / 16.0
			var u := a.lerp(b, t) - Vector3.UP * 3.8 * t * (1.0 - t)
			var dir := ((b - a) - Vector3.UP * 3.8 * (1.0 - 2.0 * t)).normalized()
			wall.oval(u, 0.28, 0.039 if j % 2 == 0 else 0.072, steel, dir)


static func _flags(
	wall: Forge, rng: RandomNumberGenerator, edge: Vector2, axis: Vector2, normal: Vector2
) -> void:
	var base := SimPlane.to_3d(edge + normal * 0.02, 3.58)
	var along := SimPlane.to_3d(axis)
	var timber := Color("#633c29")
	var colors: Array[Color] = [
		Color("#bd4142"), Color("#e4a941"), Color("#286472"), Color("#fde4b2")
	]
	for side: float in [-1, 1]:
		var pole := base + along * side * 3.45
		wall.pole(pole - Vector3.UP * 3.18, pole + Vector3.UP * 0.22, 0.073, timber, 0.056)
		wall.oval(pole + Vector3.UP * 0.23, 0.21, 0.082, colors[1])
	var prev := base - along * 3.45
	for i in 22:
		var t := (i + 1) / 22.0
		var p := base + along * 6.9 * (t - 0.5) - Vector3.UP * 2.49 * t * (1.0 - t)
		wall.pole(prev, p, 0.022, timber)
		if i % 2 == 0:
			var n := SimPlane.to_3d(normal)
			var height := rng.randf_range(0.43, 0.87)
			var side := p - prev
			var body := Basis(side.normalized(), Vector3.UP, n).orthonormalized()
			wall.block(
				p - side * 0.5 - Vector3.UP * height * 0.5,
				Vector3(0.302, height, 0.018),
				colors[(i / 2) % 4],
				body
			)
		prev = p
