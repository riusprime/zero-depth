class_name FinalArenaStage
extends Node3D
## The gate and pylons frame a single ceremonial floor. Only the walls
## tracked by StageView fade for the player. All animation and the seeded
## detail stream are cosmetic and stay outside world state.

const Parapet := preload("crown_parapet.gd")
const Mason := preload("crown_masonry.gd")
const PENNANT := preload("crown_banner.gdshader")
const ASHLAR := preload("res://assets/textures/kit/stone_hollow_crown.png")
const Trim := preload("crown_trim.gd")
const TERRACE := preload("crown_terrace.gdshader")
const THREAD := preload("crown_stairs.gdshader")
const MASONRY := preload("res://assets/textures/kit/tex_wall_night_rocks.png")
const GateBuilder := preload("crown_gate.gd")
const GROUND_TEXTURE := preload("res://assets/textures/kit/ground_hollow_crown.png")
const FLOOR := preload("crown_floor.gdshader")
const Brazier := preload("crown_brazier.gd")
## The art request's ids (§7), each with its size (m, x y z in the piece's frame) as mi2_prep.py prepared it (an owner
## model is fitted to it): the wall segment one sim segment long (z; its arena face -X), the gate 7.6 m across (z; its
## face -X, to the centre), the stair flight 3 m deep (climbing +X) and 6 m across.
const PIECES := {
	&"arena_wall_segment": Vector3(1.324, 1.571, 3.0),
	&"arena_gate": Vector3(3.104, 5.42, 7.6),
	&"arena_pillar": Vector3(2.058, 5.0, 2.224),
	&"arena_brazier": Vector3(0.934, 1.4, 0.937),
	&"approach_stairs": Vector3(3.0, 0.5, 6.0),
}
const WALL_H := 1.5
const SEAT_TIERS := 4
const SEAT_DEPTH := 1.8
const SEAT_RISE := 1.0
## The seating's half arc round the gate's side (radians); the rest of the ring keeps the low wall only.
const SEAT_ARC := 1.9
const PILLARS := 12
const Column := preload("crown_column.gd")
const BRAZIERS := 8
## The causeway's treads, and how wide (radians) the gap is kept clear of pillars and braziers.
const GAP_CLEAR := 0.42
## How wide (radians) the heart room's doorway is kept clear (its pillars would stand on its walls).
const HEART_CLEAR := 0.4

## Built pieces, for tests and the tour.
var wall_nodes: Array[MeshInstance3D] = []
var wall_material: StandardMaterial3D
var wall_faded: StandardMaterial3D
var pillar_count := 0
var brazier_count := 0
var seat_count := 0
var gate: Node3D
var ground: MeshInstance3D
## The causeway's treads (empty off the approach), and the gap's angle (radians, the 3D floor's x-z
## plane; NAN off the approach).
var treads: Array[MeshInstance3D] = []
## Fitted stair flights and the imported assets still in use.
var flights: Array[Node3D] = []
var models_used: Array[StringName] = []
var _gap_a := NAN
## The heart room's doorway's angle (NAN without the room), kept clear as the gap is.
var _heart_a := NAN
var _shards: Array[Node3D] = []
## Each shard's resting height (its node's frame), for the bob.
var _shard_y := PackedFloat32Array()
var _seal_light: OmniLight3D
var _fabric: ShaderMaterial
var _wind := -1.0
var _t := 0.0


## Builds the arena from `reader` (its walls before slab_first are the ring), the palette and the radius.
func build(reader: WorldReader, palette: Dictionary, radius: float, seed_value: int) -> void:
	var q := ViewBuildQueue.new()
	queue_build(q, reader, palette, radius, seed_value)
	q.run_all()


func queue_build(
	q: ViewBuildQueue, reader: WorldReader, palette: Dictionary, radius: float, seed_value: int
) -> void:
	name = "FinalArena"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 4409  # the cosmetic stream: presentation only
	var gate_at := reader.portal_pos()
	var gate_dir := SimPlane.to_3d(gate_at).normalized()
	# Leave a render boundary between detached sections. Otherwise first-use
	# geometry uploads from the steps, seating and pillars can land together.
	var enqueue := q.add if is_inside_tree() else q.add_render
	enqueue.call("arena_ground", _build_ground.bind(radius, gate_dir))
	enqueue.call("arena_walls", _build_walls.bind(reader))
	if reader.final_approach():  # v0.9.0 FA
		var top := SimPlane.to_3d(reader.approach_causeway_top())
		_gap_a = atan2(top.z, top.x)
		enqueue.call("arena_steps", _build_causeway.bind(reader, rng))
	if reader.heart_room():  # No pillar or brazier stands before the heart room's cracked wall
		var door := SimPlane.to_3d(reader.crack_door_center())
		_heart_a = atan2(door.z, door.x)
	enqueue.call("arena_seating", _build_seating.bind(radius, gate_dir))
	enqueue.call("arena_pillars", _build_pillars.bind(radius, gate_dir, rng))
	enqueue.call("arena_braziers", _build_braziers.bind(radius, gate_dir))
	enqueue.call("arena_gate", _build_gate.bind(gate_at, radius))
	enqueue.call("arena_sky", _build_void.bind(radius, palette, rng))


func _process(delta: float) -> void:
	_t += delta
	var still := ViewPrefs.reduced_motion
	if is_instance_valid(_seal_light):
		_seal_light.light_energy = 1.18 if still else 1.18 + 0.14 * sin(_t * 1.82)
	var target := 0.0 if still else 1.0
	if _fabric and _wind != target:
		_wind = target
		_fabric.set_shader_parameter("wind", target)
	if not still:
		for k in _shards.size():
			_shards[k].rotation.y = _t * 0.5 + k
			_shards[k].position.y = _shard_y[k] + 0.075 * sin(_t * 1.4 + k)


func _mat(c: Color, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func _masonry() -> StandardMaterial3D:
	var m := _mat(Color("#766786"))
	m.albedo_texture = MASONRY
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 4.8
	return m


func _box(parent: Node3D, size: Vector3, at: Vector3, yaw: float, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	mi.rotation = Vector3(0, yaw, 0)
	parent.add_child(mi)
	return mi


## The floor: the paving disc (or the owner's texture), and the rock under it.
func _build_ground(radius: float, gate_dir: Vector3) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius + 1.4
	disc.bottom_radius = radius + 1.4
	disc.height = 0.2
	disc.radial_segments = 96
	ground = MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = disc
	ground.position = Vector3(0, -0.1, 0)
	var material := ShaderMaterial.new()
	material.shader = FLOOR
	material.set_shader_parameter("court", GROUND_TEXTURE)
	material.set_shader_parameter("grain", MASONRY)
	material.set_shader_parameter("radius", radius)
	material.set_shader_parameter("gate", Vector2(gate_dir.x, gate_dir.z))
	ground.material_override = material
	add_child(ground)
	var rock := CylinderMesh.new()
	rock.top_radius = radius + 1.48
	rock.bottom_radius = radius * 0.35
	rock.height = 7.0
	rock.radial_segments = 96
	var under := MeshInstance3D.new()
	under.name = "Underside"
	under.mesh = rock
	under.material_override = _masonry()
	under.position = Vector3(0, -3.68, 0)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(under)


## The ring and long stair parapets still belong to the simulation. The
## material swap in StageView fades a whole bay, including the cap and gems.
func _build_walls(reader: WorldReader) -> void:
	wall_material = _mat(Color.WHITE)
	wall_material.albedo_texture = ASHLAR
	wall_material.vertex_color_use_as_albedo = true
	wall_material.vertex_color_is_srgb = true
	wall_material.roughness = 0.71
	wall_material.emission_enabled = true
	wall_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	wall_material.emission = Color.WHITE
	wall_material.emission_energy_multiplier = 0.085
	wall_faded = wall_material.duplicate()
	wall_faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wall_faded.albedo_color.a = 0.3
	var cache := {}
	var portal := reader.portal_pos().normalized()
	for i in reader.wall_count():
		if reader.wall_class(i) != 0:
			continue
		var w := reader.wall(i)
		var along := w.half.x > w.half.y
		var length := 2.0 * maxf(w.half.x, w.half.y)
		var radius := reader.final_arena_radius() + w.half.x
		var ring := not along and absf(w.center.length() - radius) < 0.02
		var key := Vector3i(roundi(length * 1000), int(along), int(ring))
		if not cache.has(key):
			cache[key] = (
				Mason.new().wall(length, along, radius)
				if ring
				else Parapet.new().wall(length, along)
			)
		var node := MeshInstance3D.new()
		node.name = "Wall%d" % i
		node.mesh = cache[key]
		node.material_override = wall_material
		node.position = SimPlane.to_3d(w.center, WALL_H * 0.5)
		node.rotation.y = SimPlane.yaw_of(w.angle)
		# Lower only the visual coping under the solid gateway. The arena's
		# collision ring and the navigation exit remain in place.
		if ring and w.center.normalized().dot(portal) > cos(0.254):
			node.position.y -= WALL_H + 0.065
		# The camera looks over this wall at the spawn marker.
		if not along and not ring and reader.final_approach():
			node.scale.y = 0.72
			node.position.y *= node.scale.y
		if not along and node.basis.x.dot(node.position) < 0.0:
			node.rotation.y += PI
		add_child(node)
		wall_nodes.append(node)


## Continuous banks of carved seats. The profile includes a bevel at the lip
## and returns below the arena, including at the two exposed ends.
func _build_seating(radius: float, gate_dir: Vector3) -> void:
	var seats := Node3D.new()
	seats.name = "Seating"
	add_child(seats)
	var gilt := _mat(Color("#6B4546"), Color("#E49B54"), 0.11)
	gilt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gate_a := atan2(gate_dir.z, gate_dir.x)
	for tier in SEAT_TIERS:
		var r := radius + 1.32 + SEAT_DEPTH * tier
		var h := WALL_H + SEAT_RISE * (tier + 1)
		var count := ceili(2 * SEAT_ARC * r / 1.5)
		var bank := MeshInstance3D.new()
		bank.name = "Bank%d" % tier
		seats.add_child(bank)
		var section: Array[Vector2] = [
			Vector2(r, -0.5),
			Vector2(r, h - 0.18),
			Vector2(r + 0.12, h),
			Vector2(r + SEAT_DEPTH + 0.04, h),
			Vector2(r + SEAT_DEPTH + 0.04, -0.5)
		]
		bank.mesh = _sweep(section, gate_a, count, true)
		var masonry := ShaderMaterial.new()
		masonry.shader = TERRACE
		masonry.set_shader_parameter("masonry", ASHLAR)
		masonry.set_shader_parameter("angle", gate_a)
		masonry.set_shader_parameter("radius", r)
		masonry.set_shader_parameter("height", h)
		bank.material_override = masonry
		var trim := MeshInstance3D.new()
		trim.mesh = _sweep(
			[Vector2(r + 0.18, h + 0.01), Vector2(r + 0.24, h + 0.01)], gate_a, count, false
		)
		trim.material_override = gilt
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bank.add_child(trim)
		seat_count += count
	var ends := []
	for side: int in [-1, 1]:
		var a := gate_a + side * SEAT_ARC
		var radial := Vector3(cos(a), 0, sin(a))
		ends.append(Transform3D(Basis(Vector3.UP, -a), radial * (radius + 1.32)))
	var end_wall := Mason.new().return_wall(SEAT_DEPTH, SEAT_RISE, SEAT_TIERS, WALL_H)
	_multi("Returns", end_wall, ends, wall_material)
	var piers := []
	var tips := []
	for side: int in [-1, 1]:
		for i in 6:
			var a := gate_a + side * (0.285 + 0.312 * i)
			var radial := Vector3(cos(a), 0, sin(a))
			var at := radial * (radius + 1.32) + Vector3.UP * WALL_H
			var turn := Basis(Vector3.UP, -a)
			piers.append(Transform3D(turn, at))
			at += radial * (SEAT_DEPTH * SEAT_TIERS - 0.67)
			at.y += SEAT_RISE * SEAT_TIERS + 1.16
			var size := 1.12 - 0.082 * i
			tips.append(Transform3D(turn.scaled(Vector3.ONE * size), at))
	var buttress := Mason.new().buttress(SEAT_DEPTH, SEAT_RISE, SEAT_TIERS)
	_multi("Buttresses", buttress, piers, wall_material)
	_multi("Crest", Trim.new().finial(), tips, null)
	# Sparse banners sit behind the inner pillars. Their hem never enters
	# the camera's near edge or the playable area.
	var flags := []
	for side: int in [-1, 1]:
		for offset: float in [0.405, 0.935, 1.47]:
			var a := gate_a + side * offset
			var pos := Vector3(cos(a), 0, sin(a)) * (radius + 1.32 + SEAT_DEPTH * 2.51)
			pos.y = WALL_H + 3 * SEAT_RISE
			flags.append(Transform3D(Basis(Vector3.UP, -a), pos))
	_multi("Standards", Mason.new().standard(), flags, wall_material)
	_fabric = ShaderMaterial.new()
	_fabric.shader = PENNANT
	_fabric.set_shader_parameter("wind", 0.0 if ViewPrefs.reduced_motion else 1.0)
	_multi("Banners", Mason.new().banner(), flags, _fabric)


func _sweep(profile: Array[Vector2], angle: float, count: int, closed: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var last: Array[Vector3] = []
	for k in count + 1:
		var a := angle + lerpf(-SEAT_ARC, SEAT_ARC, float(k) / count)
		var radial := Vector3(cos(a), 0, sin(a))
		var row: Array[Vector3] = []
		for p in profile:
			row.append(radial * p.x + Vector3.UP * p.y)
		if k > 0:
			for i in range(1, row.size()):
				for point: Vector3 in [
					last[i - 1], row[i - 1], row[i], last[i - 1], row[i], last[i]
				]:
					st.add_vertex(point)
		if closed and (k == 0 or k == count):
			for i in range(2, row.size()):
				st.add_vertex(row[0])
				st.add_vertex(row[i - 1])
				st.add_vertex(row[i])
		last = row
	st.generate_normals()
	return st.commit()


## Columns round the ring, tall on the far side and broken stumps on the near, each tall one with a floating shard.
func _build_pillars(radius: float, gate_dir: Vector3, rng: RandomNumberGenerator) -> void:
	var base_mesh := Mason.new().plinth()
	var shaft := Column.new().shaft()
	var ruby := Column.new().garnet()
	var gate_a := atan2(gate_dir.z, gate_dir.x)
	for k in PILLARS:
		var a := gate_a + TAU * (k + 0.5) / PILLARS
		var offset := absf(wrapf(a - gate_a, -PI, PI))
		if _in_gap(a):
			continue
		var radial := Vector3(cos(a), 0, sin(a))
		var root := Node3D.new()
		root.name = "Pillar%d" % k
		root.rotation.y = -a
		add_child(root)
		pillar_count += 1
		if offset > SEAT_ARC:
			var stump := MeshInstance3D.new()
			root.position = radial * (radius + 1.6)
			stump.mesh = base_mesh
			stump.material_override = wall_material
			stump.scale.y = rng.randf_range(0.82, 1.0)
			root.add_child(stump)
			continue
		# Raise the foot onto the first tier. Lower the side pair to keep a
		# clear line of sight toward the far edge of the combat circle.
		root.position = radial * (radius + 1.32 + SEAT_DEPTH * 0.5)
		root.position.y = WALL_H + SEAT_RISE - 0.11
		root.scale = Vector3.ONE * (0.95 - 0.20 * offset / SEAT_ARC)
		var post := MeshInstance3D.new()
		post.name = "Shaft"
		post.mesh = shaft
		post.material_override = wall_material
		root.add_child(post)
		var shard := MeshInstance3D.new()
		shard.name = "shard"
		shard.mesh = ruby
		shard.position.y = Column.JEWEL_HEIGHT
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shard)
		_shards.append(shard)
		_shard_y.append(shard.position.y)


## Stone bowls with violet fire along the inner wall.
func _build_braziers(radius: float, gate_dir: Vector3) -> void:
	var gate_a := atan2(gate_dir.z, gate_dir.x)
	var fire := Brazier.new()
	fire.name = "VioletFire"
	add_child(fire)
	for k in BRAZIERS:
		var a := gate_a + TAU * (k + 0.5) / BRAZIERS
		if _in_gap(a):
			continue
		var root := Node3D.new()
		root.name = "Brazier%d" % k
		root.position = Vector3(cos(a), 0, sin(a)) * (radius + 0.6) + Vector3.UP * WALL_H
		add_child(root)
		fire.mount(root, k)
		brazier_count += 1


## Angle `a` (radians on the 3D floor) falls in the approach's gap.
func _in_gap(a: float) -> bool:
	return (
		not is_nan(_gap_a) and absf(wrapf(a - _gap_a, -PI, PI)) <= GAP_CLEAR
		or (not is_nan(_heart_a) and absf(wrapf(a - _heart_a, -PI, PI)) <= HEART_CLEAR)
	)


## The stair causeway from the ring's gap down to the foot: worn treads with lit edges over a rock spine.
func _build_causeway(reader: WorldReader, _rng: RandomNumberGenerator) -> void:
	var top := SimPlane.to_3d(reader.approach_causeway_top())
	var foot := SimPlane.to_3d(reader.approach_causeway_foot())
	var axis := (foot - top).normalized()
	var width := reader.approach_causeway_half_width() * 2.0
	var yaw := atan2(-axis.z, axis.x)
	var root := Node3D.new()
	root.name = "Causeway"
	add_child(root)
	# The threshold overlaps the paving disc. The final landing extends past
	# the spawn point to the closing wall. Keep a solid bed under every joint.
	const CAUSEWAY := preload("crown_causeway.gd")
	var span := top.distance_to(foot) + CAUSEWAY.BEHIND_SPAWN
	var length := span + 1.2
	var center := top + axis * (length * 0.5 - 1.2)
	var masonry := _masonry()
	masonry.albedo_texture = ASHLAR
	var bed := _box(
		root, Vector3(length + 0.38, 0.82, width + 0.64), center - Vector3.UP * 0.57, yaw, masonry
	)
	bed.name = "Landing"
	var spine := _box(
		root, Vector3(length - 0.8, 1.3, width * 0.88), center - Vector3.UP * 1.52, yaw, masonry
	)
	spine.name = "Spine"
	spine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	const FOUNDATION := preload("crown_foundation.gd")
	FOUNDATION.new().place(root, top + axis * span, yaw, width * 0.5)
	var material := ShaderMaterial.new()
	material.shader = THREAD
	material.set_shader_parameter("stone", ASHLAR)
	var start := top + axis * 0.55
	flights = CAUSEWAY.new().build(root, start, axis, span - 0.55, width * 0.5, material)


func _build_gate(at: Vector2, radius: float) -> void:
	gate = Node3D.new()
	gate.name = "Gate"
	var out := SimPlane.to_3d(at).normalized()
	gate.position = out * (radius + 1.07) + Vector3.UP * 0.145
	gate.rotation.y = atan2(-out.z, out.x)
	add_child(gate)
	gate.add_child(GateBuilder.new().build())
	var sill := MeshInstance3D.new()
	sill.name = "Threshold"
	sill.mesh = Mason.new().threshold()
	sill.material_override = wall_material
	gate.add_child(sill)
	_seal_light = OmniLight3D.new()
	_seal_light.name = "SealGlow"
	_seal_light.position = Vector3(-1.14, 1.86, 0)
	_seal_light.light_color = Color("#FF583A")
	_seal_light.omni_range = 4.12
	_seal_light.light_energy = 1.18
	_seal_light.shadow_enabled = false
	gate.add_child(_seal_light)


## The star-lit void round the floating arena: Starfall's stars and nebulae below and around it.
func _build_void(radius: float, palette: Dictionary, rng: RandomNumberGenerator) -> void:
	var reach := radius + SEAT_DEPTH * SEAT_TIERS + 4.0
	var keep: Array = [Rect2(-reach, -reach, reach * 2.0, reach * 2.0)]
	var bounds := Rect2(-reach - 30.0, -reach - 30.0, (reach + 30.0) * 2.0, (reach + 30.0) * 2.0)
	var sky := StarVoid.star_xforms(keep, bounds, rng)
	_multi("Stars", StarVoid.star_mesh(), sky[0], StarVoid.star_material(), sky[1])
	var skybox := BiomeBackdrop.new()
	add_child(skybox)
	skybox.build(&"starfall", palette["edge"])
	# Keep the drifting sky secondary to the violet flames.
	var deep := skybox.deep.material_override as ShaderMaterial
	var mid := skybox.mid.material_override as ShaderMaterial
	deep.set_shader_parameter("brightness", 0.30)
	deep.set_shader_parameter("tile_m", 88.0)
	mid.set_shader_parameter("brightness", 0.40)
	mid.set_shader_parameter("tile_m", 69.0)
	var isles := StarVoid.island_xforms(keep, bounds, rng)
	var model := StarVoid.model_piece(&"floating_island_starfall", true)
	if not model.is_empty():
		_multi("Islands", model["mesh"], isles[0], model["material"])
		return
	_multi(
		"Islands", StarVoid.island_mesh(), isles[0], StarVoid.drift_material(palette["edge"], false)
	)


func _multi(n: String, mesh: Mesh, xforms: Array, mat: Material, colors: Array = []) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
		if mm.use_colors:
			mm.set_instance_color(k, colors[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Every art id this stage draws (the request list; a test pins it to ART_LIST §7).
static func art_ids() -> Array[StringName]:
	var out: Array[StringName] = [&"ground_arena"]
	for id: StringName in PIECES:
		if id != &"approach_stairs":  # v0.9.0's (its art list), not §7's
			out.append(id)
	return out
