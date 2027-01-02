extends Node3D
## Architectural surroundings augment real wall faces and the named pieces
## installed by StageKit. No extra collision, repeated floating dioramas or
## unsupported objects over the void. The boss stage owns its own perimeter.
const Detail := preload("region_details.gd")
const Craft := preload("region_craft.gd")
const WISP_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float wind;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float phase = TIME * wind + at.x * 2.3 + at.z * 3.2;
	at += vec3(0.13*sin(phase), 0.12*sin(1.3*phase), 0.04*cos(phase));
	VERTEX = (VIEW_MATRIX * vec4(at, 1.)).xyz + VERTEX * length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(1.);
}
void fragment() {
	float t = clamp(1. - length(UV - 0.5) * 2.0, 0., 1.);
	ALBEDO = COLOR.rgb * (0.92 + 2.45 * smoothstep(0.8, 0.93, t));
	ALPHA = t*t*t;
}
"""
const FOCUS := [&"wisp_hollow", &"belfry_yoke", &"rug_booth"]
const LANDMARKS := {
	&"ruins": &"oath_sentinel",
	&"belfry": &"sun_bell",
	&"frozen_shore": &"camp_tent",
}
const BACK := [Vector2.DOWN, Vector2.LEFT]
const SUN := Color("#ffc26c")
var _rng := RandomNumberGenerator.new()
var _wisps := ShaderMaterial.new()
var _finish: ShaderMaterial
var _meshes := {}
var _reserved: Array[Rect2] = []
var _support: Array[Rect2] = []
var _rooms: Array
var _biome: StringName
var _special := false
var _low := false
var _slot := 0
var _masonry: Material
var _tiles := Vector2.ZERO
var _doors: Array = []
var _stories := 0
var _story_seed := 0


func build(reader: WorldReader, biome: StringName, rooms: Array, doors: Array) -> void:
	var q := ViewBuildQueue.new()
	q.add("scenery", queue_build.bind(q, reader, biome, rooms, doors, _meshes))
	q.add("trim", Detail.queue_meshes.bind(q, _meshes))
	q.run_all()


func queue_build(
	q: ViewBuildQueue,
	reader: WorldReader,
	biome: StringName,
	rooms: Array,
	doors: Array,
	details: Dictionary
) -> void:
	_meshes = details
	name = "RegionScenery"
	_biome = biome
	_rooms = rooms
	_story_seed = reader.seed_value()
	_rng.seed = _story_seed ^ 724517
	_low = ViewPrefs.effects_density == "low"
	_finish = Craft.material(biome, ViewPrefs.reduced_motion)
	if biome == &"wispwood":
		_wisps.shader = FxTextures.shader(WISP_SHADER)
		_wisps.set_shader_parameter("wind", 0.0 if ViewPrefs.reduced_motion else 1.0)
	var excluded := reader.hidden_rooms()
	excluded.append(reader.boss_room())
	if reader.curse_room_furnished():
		excluded.append(reader.event_curse_room())
	_doors = doors
	for r: Rect2 in doors:
		_reserved.append(r.grow(1.18))
	for i in excluded:
		if i >= 0 and i < rooms.size():
			_reserved.append((rooms[i] as Rect2).grow(1.26))
	var focal := _align(reader, excluded)
	for i in rooms.size():
		if i in excluded:
			continue
		q.add_next("scenery_room", _build_room.bind(i, focal, reader.floor_start_room()))
	q.add_next("scenery_end", _finish_rooms)


func _build_room(i: int, focal: Dictionary, entry: int) -> void:
	var room: Rect2 = _rooms[i]
	var regional := _biome in BiomeBackdrop.VISTAS
	if (
		not _low
		and ArtLayers.has(ArtLayers.SCENERY)
		and not focal.has(i)
		and _stories == 0
		and _biome != &"hanging_market"
	):
		_story(i, room)
	if not regional:
		return
	var count := 0
	for outward: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]:
		var rear := outward in BACK
		var width := absf(outward.orthogonal().dot(room.size))
		if width < 3.2:
			continue
		var step := 7.3 if rear else 10.1
		var n := maxi(1, floori(width / (step * 1.35 if _low else step)))
		for k in n:
			var t := (k + _rng.randf_range(.27, .73)) / n - .5
			var edge := (
				room.get_center() + outward * room.size * .5 + outward.orthogonal() * width * t
			)
			var large := rear and not _special and not focal.has(i) and i != entry
			if large and _biome != &"belfry" and _fit(i, edge, outward, 5.2, 2.52):
				_showpiece(_anchor(edge, outward))
				_special = true
				continue
			var size := _width(rear)
			if not _fit(i, edge, outward, size, .77):
				continue
			_dress(_anchor(edge, outward), rear, count)
			_slot += 1
			count += 1
		_fill_wall(i, outward, width, rear)


# Reserve a threshold flank for the guardian, a sheltered corner for the
# expedition. Neither gets a freestanding substitute on an empty wall.
func _sites(room: Rect2, axis: Vector2, width: float) -> Array[Vector2]:
	var middle := room.get_center() + axis * room.size * .5
	var across := axis.orthogonal()
	var sites: Array[Vector2] = []
	if _biome == &"ruins":
		for door: Rect2 in _doors:
			var delta := door.get_center() - middle
			if absf(delta.dot(axis)) > door.size.dot(axis.abs()) * .5 + .35:
				continue
			var offset := door.size.dot(across.abs()) * .5 + 3.65
			for side: float in [-1., 1.]:
				var x := delta.dot(across) + side * offset
				if absf(x) + 2.33 <= width * .5:
					sites.append(middle + across * x)
	elif _biome == &"frozen_shore":
		var toward := Vector2.LEFT if axis == Vector2.DOWN else Vector2.DOWN
		var corner := middle + toward * width * .5
		for wall in _support:
			if wall.has_point(corner + toward * .15 - axis * 1.5):
				sites.append(corner - toward * 2.54)
				break
	else:
		for fraction: float in [0., -.22, .22]:
			sites.append(middle + across * width * fraction)
	return sites


func _dress_site(ledge: MeshInstance3D, key: StringName, model: StringName, dims: Vector3) -> void:
	if key == &"ruins":
		_model(ledge, model, Vector3(.14, .02, 0), dims)
		_model(ledge, &"column_broken", Vector3(-1.48, .02, -.38), Vector3(.87, 1.62, .89))
		_model(ledge, &"rubble_small", Vector3(-1.47, .02, .53), Vector3(.94, .36, .75))
		_model(ledge, &"clay_urn", Vector3(1.59, .02, .38), Vector3(.54, .71, .54))
	elif key == &"frozen_shore":
		_model(ledge, model, Vector3(-.69, .02, -.09), Vector3(2.42, 1.81, 1.88))
		_model(ledge, &"crate_stack", Vector3(1.19, .02, -.48), Vector3(1.13, .86, .87))
		_model(ledge, &"cook_pot", Vector3(.99, .02, .56), Vector3(.71, .62, .72))
		_model(ledge, &"snow_drift", Vector3(1.72, .02, .17), Vector3(.58, .38, 1.73))
	else:
		_model(ledge, model, Vector3(0, .02, 0), dims)


# Keep the stall on the trading floor with the same footprint and fade group.
static func market_variant(pieces: Array) -> Array:
	for i in pieces.size():
		if pieces[i]["piece"] != &"spice_stall":
			continue
		if KitModels.get_piece(&"silk_trader").is_empty():
			break
		var result := pieces.duplicate()
		result[i] = pieces[i].duplicate()
		result[i]["piece"] = &"silk_trader"
		return result
	return pieces


func _story(i: int, room: Rect2) -> void:
	if _stories != 0 or _biome == &"hanging_market":
		return
	for k in 2:
		var axis: Vector2 = BACK[(i + _story_seed + k) & 1]
		var width := absf(axis.orthogonal().dot(room.size))
		if width < 5.2:
			continue
		for edge in _sites(room, axis, width):
			if not _fit(i, edge, axis, 4.65, 2.85):
				continue
			var group := _anchor(edge, axis)
			var key := _biome
			# Seat the plinth above the tallest masonry course, not at floor level.
			var at := Vector3(0, ProceduralWall.MAX_H + .04, -1.25)
			var model: StringName = LANDMARKS.get(key, &"")
			var data := KitModels.get_piece(model) if model != &"" else {}
			var assembly: MeshInstance3D
			if _masonry != null:
				assembly = MeshInstance3D.new()
				assembly.mesh = ProceduralWall.ledge(_tiles, at.y)
				assembly.material_override = _masonry
				assembly.position = at
				group.add_child(assembly)
				if data.is_empty():
					_detail(assembly, key, Vector3.ZERO, 2 + (_story_seed & 1))
			elif data.is_empty():
				assembly = _detail(group, key, at, _story_seed & 1)
			else:
				assembly = _detail(group, &"terrace", at)
			if _masonry != null or not data.is_empty():
				assembly.name = String(key).to_pascal_case()
				if not data.is_empty():
					_dress_site(assembly, key, model, data["size"])
				for child: MeshInstance3D in assembly.get_children():
					child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					child.visibility_range_end = 42.
			assembly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			assembly.visibility_range_end = 42.
			assembly.extra_cull_margin = .45
			_stories += 1
			return


func _finish_rooms() -> void:
	_doors = []
	_rooms = []
	_support.clear()
	_reserved.clear()


## Structural walls are the only valid substrates. Reserve every doorway,
## blocker and mounted light, then locate the real art anchors. The dresser
## scales its meshes to the footprint and jitters height, so use the actual
## rendered transform to place the paired yoke chains and threshold rugs.
func _align(reader: WorldReader, excluded: PackedInt32Array) -> Dictionary:
	var focal := {}
	var kit: StageKit
	if get_parent():
		kit = get_parent().get_node_or_null("Kit") as StageKit
		if kit and kit.masonry and kit.masonry_tiles.x > 0. and kit.masonry_tiles.y > 0.:
			_masonry = kit.masonry
			_tiles = kit.masonry_tiles
	for i in reader.wall_count():
		var wall := reader.wall(i)
		if reader.wall_class(i) == 0:
			_support.append(wall.bounds().grow(.035))
			continue
		_reserved.append(wall.bounds().grow(.25))
		if _biome not in BiomeBackdrop.VISTAS:
			continue
		var key := reader.wall_piece(i)
		if kit == null or i >= kit.wall_pieces.size():
			continue
		var room := reader.floor_room_of(wall.center)
		for mesh: MeshInstance3D in kit.wall_pieces[i]:
			var id: StringName = mesh.get_meta(&"piece", &"")
			if id == &"dry_basin":
				# Part of the cover itself, hidden with its room until revealed.
				_seat_basin(mesh)
			elif room >= 0 and room not in excluded and key in FOCUS and id == key:
				_feature(key, mesh.transform)
				focal[room] = true
				break
	if kit != null:
		for light: Node3D in kit.lights:
			_reserved.append(
				Rect2(SimPlane.to_sim(light.position) - Vector2.ONE * .62, Vector2.ONE * 1.24)
			)
	return focal


## The room builder also uses the octagonal basin on rectangular stretches
## of cover. Fit its authored proportions to the short side. A low tiled
## step still shows the full blocking footprint, including its long ends.
func _seat_basin(basin: MeshInstance3D) -> void:
	var site := basin.transform
	var span := site.basis.get_scale()
	var width := minf(span.x, span.z)
	var model: Dictionary = KitModels.SPECS[&"dry_basin"]
	var height := width * float(model.height) / (model.foot as Vector2).x
	var rise := minf(0.14, absf(span.x - span.z) * 0.3)
	var axes := site.basis.orthonormalized()
	basin.basis = axes * Basis.from_scale(Vector3(width, height, width))
	_detail(basin, &"inlay", Vector3.ZERO)
	if rise > 0.01:
		basin.position.y += rise
		var step := _detail(basin, &"basin_step", Vector3.ZERO)
		site.basis = axes * Basis.from_scale(Vector3(span.x, rise, span.z))
		step.transform = basin.transform.affine_inverse() * site


func _width(rear: bool) -> float:
	if _biome == &"wispwood":
		return 2.63
	if _biome == &"belfry":
		return 3.56
	if rear and _slot % 3 == 0:
		return 5.84
	return 2.22


func _fit(room: int, edge: Vector2, axis: Vector2, length: float, depth: float) -> bool:
	var across := axis.orthogonal()
	for end: float in [-.44, 0., .44]:
		var at := edge + axis * .152 + across * length * end
		var supported := false
		for wall in _support:
			if wall.has_point(at):
				supported = true
				break
		if not supported:
			return false
	var size := across.abs() * length + axis.abs() * (depth + .59)
	var box := Rect2(edge + axis * (depth - .59) * .5 - size * .5, size)
	for zone in _reserved:
		if zone.intersects(box):
			return false
	for i in _rooms.size():
		if i != room and box.grow(.15).intersects(_rooms[i]):
			return false
	_reserved.append(box.grow(.38))
	return true


## Find usable spans after fitting the large anchors. Keep blooms close to
## carts and stalls, keep torch sockets clear and vary the length of ivy.
func _fill_wall(room: int, outward: Vector2, width: float, rear: bool) -> void:
	var forest := _biome == &"wispwood"
	if _biome == &"belfry" or (not rear and _low):
		return
	var edge: Vector2 = _rooms[room].get_center() + outward * _rooms[room].size * .5
	var stride := 3.23 if forest else 4.65
	var count := maxi(1, roundi(width / (stride * (1.4 if _low or not rear else 1.))))
	for i in count:
		var step := (i + .5) * width / count - .5 * width
		var point := edge + outward.orthogonal() * step
		for delta: float in [0., .77, -.77]:
			var shift := .487 * sin((room + i) * 2.67)
			var at := point + outward.orthogonal() * (delta + shift)
			var span := 2.375 if forest else 2.06
			if absf(step + delta + shift) + .5 * span > .5 * width:
				continue
			if not _fit(room, at, outward, span, .58):
				continue
			var parent := _anchor(at, outward)
			var kind := &"ivy" if forest else &"bloom"
			if not forest and (i + room) % 3 == 0:
				_model(parent, &"flower_pier", Vector3(0, 0, -.243), Vector3(1.34, 1.783, .957))
			else:
				var mesh := _detail(parent, kind, Vector3.ZERO, _rng.randi_range(0, 1))
				mesh.scale.x = _rng.randf_range(.85, 1.08)
			break


func _anchor(edge: Vector2, axis: Vector2) -> Node3D:
	var group := Node3D.new()
	group.name = "WallTrim"
	add_child(group)
	group.position = SimPlane.to_3d(edge)
	group.rotation.y = axis.angle() - PI * .5
	return group


func _feature(key: StringName, at: Transform3D) -> void:
	var holder := Node3D.new()
	holder.name = "Landmark"
	add_child(holder)
	holder.transform = at.orthonormalized()
	var dims := at.basis.get_scale()
	match key:
		&"wisp_hollow":
			var lamp := Vector3(.067, .224, .269) * dims
			var seed := _detail(holder, &"seed", lamp)
			seed.scale = dims / Vector3(4.89, 3.8, 4.59)
			# Put the bounce just outside the trunk so it reaches the root bed.
			_lamp(holder, lamp + Vector3(.06, .23, .79), SUN, 1.72)
			_sparks(holder, [lamp], true)
			for side: int in [-1, 1]:
				_detail(
					holder,
					&"root",
					Vector3(side * dims.x * .39, 0., dims.z * .194),
					0 if side == 1 else 1
				)
		&"belfry_yoke":
			var arms := _detail(holder, &"bell", Vector3.ZERO)
			arms.scale = dims / Vector3(5.7, 4.8, 2.9)
			_lamp(holder, Vector3(.22, dims.y * .255, dims.z * .526), Color("#ffae55"), 3.14)
		&"rug_booth":
			_detail(holder, &"rug", Vector3(0, 0, dims.z * .45 + .78))
			_lamp(holder, Vector3(.07, dims.y * .48, dims.z * .401), Color("#ff9849"), 1.08)


func _showpiece(group: Node3D) -> void:
	var forest := _biome == &"wispwood"
	var id := &"canopy_arch" if forest else &"mooring_crane"
	var at := Vector3(0, 0, -1.05)
	if (
		not KitModels.has_structure()
		or not ResourceLoader.exists(KitModels.DIR + String(id) + ".glb")
	):
		_dress(group, true, 0)
		return
	var terrace := _detail(group, &"terrace", at)
	terrace.scale = Vector3(1.24 if forest else .89, 1., 1.129)
	_model(group, id, at, Vector3(4.7, 3.35, 2.22) if forest else Vector3(3.2, 3.55, 2.0))
	if forest:
		_detail(group, &"root", Vector3(-1.61, 0, 0))
		_sparks(group, [Vector3(-1.48, 1.77, .16), Vector3(1.4, 1.17, .13)], false)
	else:
		_detail(group, &"bloom", Vector3(1.23, 0, 0))


func _dress(group: Node3D, rear: bool, index: int) -> void:
	var option := _rng.randi_range(0, 1)
	# Keep the layout's random stream intact. The optional third assembly
	# uses precisely the same wall anchor, reservation and draw.
	if not _low and ArtLayers.has(ArtLayers.SCENERY) and _slot % 4 == 1:
		option = 2
	match _biome:
		&"wispwood":
			if rear or index % 2 == 0:
				_detail(group, &"root", Vector3.ZERO, option)
			else:
				_detail(group, &"ivy", Vector3.ZERO, option)
			var points := [Vector3(.272, .99, .52)]
			if not _low:
				points.append(Vector3(-.552, 1.29, .156))
			_sparks(group, points, false)
		&"belfry":
			_detail(group, &"bracket", Vector3.ZERO, option)
		&"hanging_market":
			if not rear or _slot % 3 == 2:
				_detail(group, &"bloom", Vector3.ZERO, option)
			elif _slot % 3 == 0:
				_detail(group, &"canopy", Vector3.ZERO, option)
			else:
				_detail(group, &"tapestry", Vector3.ZERO, option)


func _detail(holder: Node3D, key: StringName, at: Vector3, variant := 0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = String(key).to_pascal_case()
	Detail.request(_meshes, key, variant, node)
	node.material_override = _finish
	node.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _low or key in [&"rug", &"inlay", &"ivy", &"bloom"]
		else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	)
	node.position = at
	holder.add_child(node)
	return node


func _model(holder: Node3D, key: StringName, at: Vector3, dims: Vector3) -> void:
	var data := KitModels.get_piece(key)
	if data.is_empty():
		return
	var node := MeshInstance3D.new()
	node.name = String(key).to_pascal_case()
	node.mesh = data["mesh"]
	node.material_override = data["material"]
	node.scale = dims
	node.position = at
	holder.add_child(node)


func _lamp(holder: Node3D, at: Vector3, col: Color, power: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = power
	light.light_specular = .09
	light.omni_range = 4.26
	light.omni_attenuation = 1.18
	holder.add_child(light)
	light.position = at


func _sparks(holder: Node3D, points: Array, central: bool) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = quad
	batch.instance_count = points.size()
	for i in points.size():
		var size := .735 if central else _rng.randf_range(0.41, 0.72)
		batch.set_instance_transform(
			i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), points[i])
		)
		batch.set_instance_color(i, Color("#ffb834") if central or i % 3 else Color("#64ffcd"))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = _wisps
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 1.0
	holder.add_child(node)
