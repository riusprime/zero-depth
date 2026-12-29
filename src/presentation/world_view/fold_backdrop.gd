extends Node3D
## The ledges, upside-down city and moving debris are real meshes, all of
## them below the walking surface. Only the gas below them is a single plane.
const Stone := preload("fold_stone.gd")
const Abyss := preload("fold_abyss.gdshader")
const Tide := preload("fold_tide.gdshader")
const Updraft := preload("fold_updraft.gdshader")
const CLOUDS := "res://assets/textures/vfx/fx_void_noise.png"
const WELL_M := 26.0
const DEPTH := -11.8
const PARALLAX := 0.776

var fighting := false
var clock := 0.0
var strength := 1.0
var sky: ShaderMaterial
var dust: ShaderMaterial
var rise: ShaderMaterial
var stone: ShaderMaterial
var fragments: MultiMeshInstance3D
var _materials: Array[ShaderMaterial] = []


static func warm() -> void:
	Abyss.get_rid()
	Tide.get_rid()
	Updraft.get_rid()
	Stone.program(true).get_rid()
	Stone.program(false).get_rid()


## One generated rock cluster per blocker, even when the kit would have
## tiled several pieces across it. Keep named puzzle parts and lights.
static func cover(walls: Array, placements: Array, seed_value: int) -> Dictionary:
	var surfaces := {}
	for i in range(placements.size() - 1, -1, -1):
		var p: Dictionary = placements[i]
		var owner: int = p.wall
		if (
			p.kind != &"cover"
			or p.piece != &"rock_large"
			or owner < 0
			or int(walls[owner][3]) != 1
			or p.has("legs")
		):
			continue
		placements.remove_at(i)
		if surfaces.has(owner):
			continue
		var stones := Stone.new()
		stones.random.seed = seed_value * 7919 + owner * 37 + 777
		surfaces[owner] = [stones.obstacle(walls[owner])]
	return surfaces


## The low growth along the room side is part of the owning wall mesh.
## It follows the wall's reveal and fade. Leave every approach clear.
static func rims(
	walls: Array, placements: Array, rooms: Array, blocked: Array, keep: Array, seed_value: int
) -> Dictionary:
	var surfaces := {}
	var clear := keep.duplicate()
	for p: Dictionary in placements:
		if p.kind == &"light":
			clear.append(SimPlane.to_sim((p.xform as Transform3D).origin))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 20491
	for owner in walls.size():
		var wall: Array = walls[owner]
		if not ProceduralWall.handles(wall):
			continue
		var frame := StageDresser._frame(wall)
		var count := floori(float(frame.length) / 3.3)
		var stones: Stone
		for i in count:
			var along := ((i + rng.randf_range(0.22, 0.78)) / count - 0.5) * float(frame.length)
			var base: Vector3 = frame.center + frame.axis * along
			for side: int in [-1, 1]:
				var yaw := float(frame.yaw) + (0.0 if side > 0 else PI)
				var facing := Basis(Vector3.UP, yaw)
				var at := base + facing.z * (0.5 * float(frame.depth) + 0.133)
				var q := SimPlane.to_sim(at)
				if not StageDresser._near_any_rect(q, rooms, 0.0):
					continue
				if StageDresser._near_any_rect(q, blocked, StageDresser.DOOR_CLEAR):
					continue
				if StageDresser._near_any_point(q, clear, StageDresser.KEEP_CLEAR):
					continue
				if rng.randf() > 0.76:
					continue
				if stones == null:
					stones = Stone.new()
					stones.random.seed = seed_value * 7919 + owner * 37 + 213
				var front := SimPlane.to_sim(facing.z).dot(ShardDressing.TO_CAMERA)
				var h := rng.randf_range(0.48, 0.63) if front > 0 else rng.randf_range(0.36, 0.43)
				stones.geode(at, facing, h)
		if stones != null:
			surfaces[owner] = [stones.pack()]
	return surfaces


## Everything here is computed on the layout worker. The seed belongs to
## presentation and never consumes from encounter or reward streams.
static func layout(ground: Array, bounds: Rect2, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 27973
	var out := {
		"ledge": Stone.new().ledge(),
		"city": Stone.new().city(),
		"island": Stone.new().island(),
		"column": Stone.new().spire(),
		"rift": Stone.new().fracture(),
		"tide": Stone.new().tide(),
		"column_rock": Stone.new().driftstone(),
		"updraft": Stone.new().updraft(),
		"plumes": [],
		"drift": [],
		"cliffs": [],
		"citadels": [],
		"isles": [],
		"spires": [],
		"rafts": []
	}
	for r: Rect2 in ground:
		var corners := [
			r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)
		]
		for side in 4:
			var a: Vector2 = corners[side]
			var b: Vector2 = corners[(side + 1) % 4]
			var along := (b - a).normalized()
			var outside := Vector2(along.y, -along.x)
			var n := maxi(1, roundi(a.distance_to(b) / 1.34))
			var span := a.distance_to(b) / n
			for i in n:
				var p := a.lerp(b, (i + 0.5) / n)
				if StarVoid._in_any(p + outside * 0.22, ground, 0.0):
					continue
				var tall := rng.randf_range(0.7, 1.71)
				var depth := rng.randf_range(0.81, 1.11)
				var basis := Basis(Vector3.UP, along.angle())
				basis *= Basis.from_scale(Vector3(span, tall, depth))
				var foot := SimPlane.to_3d(p - outside * 0.31, -0.035)
				out.cliffs.append(Transform3D(basis, foot))
	# Keep some empty space for the gas. Both layers reach behind the ordinary
	# floor, so silhouettes appear in gaps between rooms as well as outside.
	for tier in 2:
		var city := tier == 0
		var cell := 13.5 if city else 5.85
		var rect := bounds.grow(21.0)
		var grid: Array = out.citadels
		var shape := 0
		for row in ceili(rect.size.y / cell):
			for col in ceili(rect.size.x / cell):
				if rng.randf() > (0.84 if city else 0.69):
					continue
				var jitter := Vector2(rng.randf(), rng.randf()) * 0.58 + Vector2.ONE * 0.21
				var p := rect.position + (Vector2(col, row) + jitter) * cell
				var size := rng.randf_range(0.77, 1.41) if city else rng.randf_range(0.4, 1.31)
				var y := rng.randf_range(-4.3, -1.7) if city else rng.randf_range(-6.3, -1.65)
				# At the default iso angle, a point at depth k appears k metres
				# farther along +X, -Y than its projection on the floor.
				var visible_from := p - Vector2(y, -y)
				if _behind_floor(visible_from, ground, 2.7 if city else 1.7):
					continue
				# Descend to the front of the default isometric view. Back-facing
				# staircases otherwise flatten to a glowing sawtooth at this angle.
				var yaw := rng.randi_range(0, 1) * PI * 1.5 if city else rng.randf() * TAU
				var dims := Vector3.ONE * size
				if not city:
					shape += 1
					if shape % 7 < 2:
						grid = out.spires
						dims *= Vector3(0.72, 0.97, 0.72)
					elif shape % 7 == 2:
						grid = out.isles
						dims *= Vector3(0.82, 0.84, 0.82)
					else:
						grid = out.rafts
						dims *= Vector3(0.8, 0.74, 0.84)
				var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(dims)
				grid.append(Transform3D(basis, SimPlane.to_3d(p, y)))
	_upwellings(out, ground, rng)
	return out


## Keep enough negative space between plumes for the hanging city and the
## lower gravity wells to read. A second ground rect may cap a narrow crack.
static func _upwellings(out: Dictionary, ground: Array, rng: RandomNumberGenerator) -> void:
	var skip := 0
	for edge: Transform3D in out.cliffs:
		if skip > 0:
			skip -= 1
			continue
		var forward := edge.basis.z.normalized()
		var right := edge.basis.x.normalized()
		var source := edge.origin + forward * rng.randf_range(1.0, 1.91)
		if StarVoid._in_any(SimPlane.to_sim(source), ground, 0.21):
			continue
		var w := rng.randf_range(0.82, 1.38)
		var h := rng.randf_range(0.68, 1.12)
		var mat := Basis.from_scale(Vector3(w, h, w))
		source.y = -0.29
		out.plumes.append(Transform3D(mat, source))
		skip = rng.randi_range(3, 7)
		if rng.randf() >= 0.41:
			continue
		var at := source + forward * rng.randf_range(0.56, 1.55)
		at += right * rng.randf_range(-1.35, 1.35)
		at.y = rng.randf_range(-2.87, -1.32)
		if StarVoid._in_any(SimPlane.to_sim(at), ground, 0.75):
			continue
		var r := rng.randf_range(0.49, 1.15)
		var rot := Basis(Vector3.UP, rng.randf_range(-PI, PI))
		var scale_xz := Vector3(r, rng.randf_range(0.62, 1.45), r)
		out.drift.append(Transform3D(rot * Basis.from_scale(scale_xz), at))


static func _behind_floor(point: Vector2, ground: Array, reach: float) -> bool:
	for r: Rect2 in ground:
		if minf(r.size.x, r.size.y) > 2.0 * reach and r.grow(-reach).has_point(point):
			return true
	return false


func build(edge: Node3D, data: Dictionary) -> void:
	name = "TheFold"
	edge.add_child(self)
	stone = Stone.material(false)
	var edge_data: Dictionary = data.fold
	edge._multi("BrokenLedges", _mesh(edge_data.ledge), edge_data.cliffs, stone)
	edge._multi("InvertedTowers", _mesh(edge_data.city), edge_data.citadels, stone)
	edge._multi("Basalt", _mesh(edge_data.island), edge_data.isles, stone)
	edge._multi("Spires", _mesh(edge_data.column), edge_data.spires, stone)
	edge._multi("Rafts", _mesh(edge_data.rift), edge_data.rafts, stone)
	edge._multi("FloatingColumns", _mesh(edge_data.column_rock), edge_data.drift, stone)
	rise = ShaderMaterial.new()
	rise.shader = Updraft
	rise.set_shader_parameter(&"clouds", FxTextures.texture_at(CLOUDS))
	edge._multi("Upwellings", _mesh(edge_data.updraft), edge_data.plumes, rise)
	sky = ShaderMaterial.new()
	sky.shader = Abyss
	sky.set_shader_parameter(&"clouds", FxTextures.texture_at(CLOUDS))
	sky.set_shader_parameter(&"pitch_m", WELL_M)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 140.0
	var floor_node := MeshInstance3D.new()
	floor_node.name = "GravityWells"
	floor_node.mesh = plane
	floor_node.material_override = sky
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_node)
	dust = ShaderMaterial.new()
	dust.shader = Tide
	dust.set_shader_parameter(&"pitch_m", WELL_M)
	_materials = [sky, dust, stone, rise]
	var cells := []
	for z in range(-1, 2):
		for x in range(-1, 2):
			cells.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, z) * WELL_M))
	fragments = edge._batch(self, "TidalFragments", _mesh(edge_data.tide), cells, dust, [])
	fragments.extra_cull_margin = WELL_M
	position.y = DEPTH
	_update(0.0)


static func _mesh(arr: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Share the clock with the ground currents and both states of cover, even
## while an occluding rock switches from solid to transparent over the hero.
func set_cover(mats: Array[ShaderMaterial]) -> void:
	_materials.append_array(mats)
	_update(0.0)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var down := -cam.global_transform.basis.z
	if down.y > -0.001:
		return
	var focus := cam.global_position + down * ((DEPTH - cam.global_position.y) / down.y)
	position = focus
	var here := Vector2(focus.x, focus.z) * PARALLAX
	sky.set_shader_parameter(&"focus", here)
	dust.set_shader_parameter(&"focus", here)
	_update(delta)


## Slow and dim the flow under a fight. Freeze the same phase when reduced
## motion is enabled, even if the player changes settings during a visit.
func _update(delta: float) -> void:
	var low := ViewPrefs.effects_density == "low"
	var gain := 0.58 if fighting else 1.0
	strength = move_toward(strength, gain * (0.72 if low else 1.0), delta * 0.67)
	if not ViewPrefs.reduced_motion:
		clock += delta * strength
	fragments.visible = not low and not ViewPrefs.reduced_motion
	for mat in _materials:
		mat.set_shader_parameter(&"time_s", clock)
		mat.set_shader_parameter(&"strength", strength)
