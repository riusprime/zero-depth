extends RefCounted
## Physical expansion joint between the tiled floor and the singularity.
## Each socket owns exactly one stone. A replacement rises through the
## opening only after the previous piece has disappeared into the horizon.
const Art := preload("abyss_art.gd")
const FIELD := preload("chasm.gdshader")
const Pit := preload("sinkhole.gd")
const Paver := preload("paver.gd")
const PropRig := preload("../prop_vat.gd")
const BOUNDS := AABB(Vector3(-10, -3, -10), Vector3(20, 12, 20))
const HALF := 7
const CELLS := 6.91
const SIZE := 0.92
const ARCADES := 8
const UP := Vector3.UP
const FORWARD := Vector3.RIGHT


class Socket:
	var origin: Vector3
	var turn: Basis
	var gate: float
	var phase: float
	var speed: float
	var bearing: float
	var height: float
	var spin: float
	var split: float
	var weight: float
	var reach: float
	var detached := false
	var asleep := false
	var fragment := false
	var chip := false


var paving: MultiMeshInstance3D
var ruins: MultiMeshInstance3D
var ledge: MeshInstance3D
var shadow: MeshInstance3D
var wall: ShaderMaterial
var cracks: MeshInstance3D
var field: ShaderMaterial
var stones: Array[Socket] = []
var fragments: Array[Socket] = []
var chips: Array[Socket] = []
var cell := 0.0
var flow := 0.0
var pressure := 0.0
var align := 0.0
var release := 0.0
var dive := 0.0
var fall := 0.0
var consume := 0.0
var loose := 0
var _dir := FORWARD
var _across := Vector3.BACK
var _heart := 0.0
var _calm := false
var _low := false
var _last := 0.0


func build(host: Node3D) -> void:
	paving = PropRig.draw_set(Paver.KEY, Paver.build, HALF * HALF * 4 + Pit.LIP.size(), BOUNDS)
	paving.name = "LoosePaving"
	ruins = PropRig.draw_set(Paver.KEY, Paver.build.bind(true), ARCADES, BOUNDS, "arcade")
	ruins.name = "SwallowedLintels"
	for batch in [paving, ruins]:
		host.add_child(batch)
		Art.stencil(batch, -1.0, false, true)
	field = Art.optical(FIELD, 0)
	field.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	cracks = Art.piece(host, "Fracture", Art.plate(1.0), field)
	cracks.position.y = -0.56
	cracks.hide()
	wall = Art.optical(preload("recess.gdshader"), 0)
	ledge = Art.piece(host, "FracturedThroat", Pit.lining(), wall)
	var depth := Art.optical(FIELD, 0)
	depth.set_shader_parameter(&"bottom", true)
	depth.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	shadow = Art.piece(host, "UnlitSink", Art.plate(1.0), depth)
	ledge.hide()
	shadow.hide()


func _carve(size: float) -> void:
	cell = size
	flow = 0.0
	stones.clear()
	fragments.clear()
	chips.clear()
	for i in range(-HALF, HALF):
		for j in range(-HALF, HALF):
			var source := Vector3(i + 0.5, 0, j + 0.5)
			if source.length_squared() >= CELLS * CELLS or source.length() * SIZE < Pit.CUT:
				continue
			var index := (i + HALF) * (2 * HALF) + j + HALF
			var block := Socket.new()
			_seed(block, index, source)
			stones.append(block)
	# Start each chip just inside its own broken edge. Permuting these
	# points lets lower effects settings retain a spread around the lip.
	for i in Pit.LIP.size():
		var corner := (i * 13) % Pit.LIP.size()
		var lip := Pit.rim(corner) * (float(Pit.LIP[corner]) - 0.036)
		var flint := Socket.new()
		_seed(flint, i + 330, lip / SIZE)
		flint.detached = true
		flint.fragment = true
		flint.chip = true
		flint.speed *= 1.37 + 0.24 * sin(1.34 * i)
		flint.bearing = 4.6 + 0.74 * cos(i * 3.27)
		chips.append(flint)
	# Bridge pieces break from deeper in the exposed wall of the pit.
	for i in ARCADES:
		var old := Socket.new()
		var angle := i * 2.4
		var distance_m := (2.78 + 0.13 * sin(1.94 * i)) / SIZE
		_seed(old, i + 224, Vector3(cos(angle), 0.0, sin(angle)) * distance_m)
		old.fragment = true
		old.detached = true
		old.gate = -1.0
		old.speed *= 1.29
		fragments.append(old)
	var ext := size * (CELLS + 2.0)
	var ratio := cell / SIZE
	ledge.scale = Vector3.ONE * ratio
	shadow.scale = Vector3(5.1, 1, 5.1) * ratio
	shadow.position = -Vector3.ONE * (3.51 * ratio)
	cracks.scale = Vector3(ext, 1, ext)


func _seed(s: Socket, i: int, point: Vector3) -> void:
	var phase := i * 1.731
	var rank := fposmod(i * 0.620945 + 0.179 * sin(phase), 1.0)
	var reach := point.length() / CELLS
	s.origin = point * cell
	s.turn = Basis(UP, PI * 0.5 * (i % 4))
	s.phase = fposmod(i * 0.4247 + 0.329 * cos(phase * 0.39), 1.0)
	s.speed = 0.263 + 0.056 * cos(i * 11.74)
	s.reach = reach
	s.height = 0.31 + 0.84 * rank
	s.bearing = 3.9 + 1.51 * sin(phase * 0.71)
	s.spin = 4.37 * cos(i * 0.461)
	s.split = 0.63 + 0.31 * sin(i * 0.623)
	s.weight = (1.0 - smoothstep(0.13, 0.93, reach)) * (0.32 + rank * 0.66)
	# Inner rows are already unmoored. Across the next courses only the
	# keystones move at rest. The outside course stays level with the tiles.
	s.gate = 1.44 * reach + rank - 1.41
	if reach > 0.879:
		s.gate = 2.0
	s.detached = s.gate < 0.0


func _forces(s: Dictionary, sub: float) -> void:
	pressure = 0.0
	consume = 0.0
	release = 0.0
	align = 0.0
	dive = 0.0
	fall = 0.0
	_heart = Art.crown(s)
	_calm = ViewPrefs.reduced_motion
	_low = ViewPrefs.effects_density == "low"
	var age := float(s.age) + sub
	if s.state == &"victory":
		dive = smoothstep(0.08, 0.88, Art.fraction(age, float(s.burst_tick)))
	elif s.state == &"collapse":
		dive = smoothstep(0.58, 0.90, Art.progress(s, sub))
		consume = smoothstep(0.0, 0.51, Art.progress(s, sub))
		pressure = 1.61 * consume
	elif s.state == &"consume":
		var fade := smoothstep(0.0, 29.0, age)
		consume = 1.0 if s.broken or s.consumed else fade
		pressure = consume
	elif s.state == &"rupture" or s.exposed > 0:
		var landing := smoothstep(0.0, 26.0, age)
		fall = landing * smoothstep(0.0, 39.0, float(s.exposed))
		consume = 1.0 - landing
		pressure = consume
	else:
		for well: Dictionary in s.wells:
			var tick := float(well.age) + sub
			var pull := smoothstep(float(well.warning) - 12.0, float(well.warning) + 10.0, tick)
			pull *= smoothstep(0.0, 24.0, float(well.length) - tick)
			pressure = maxf(pressure, pull * 0.82)
		if not s.ray.is_empty():
			var cast: StringName = s.get("cast_state", s.state)
			var yaw := SimPlane.yaw_of(s.ray.angle)
			_dir = FORWARD.rotated(UP, yaw)
			_across = _dir.cross(UP)
			if cast == &"charge":
				align = smoothstep(0.14, 0.94, Art.progress(s, sub))
			elif cast == &"fire":
				align = 1.0 - smoothstep(0.0, 31.0, age)
				release = sin(PI * Art.fraction(age, 37.0))
			elif cast in [&"lock", &"target"]:
				align = 1.0
			pressure = align * 0.34
	pressure += 0.65 * float(s.get("lift", 0.0)) + 0.46 * float(s.get("gravity", 0.0))


func draw(s: Dictionary, hero: Vector3, time: float, sub: float, cut: bool) -> void:
	var hidden: bool = s.state == &"cleared" or not bool(s.active)
	if not hidden:
		_forces(s, sub)
		hidden = dive >= 1.0
	if hidden:
		paving.multimesh.visible_instance_count = 0
		ruins.multimesh.visible_instance_count = 0
		cracks.hide()
		ledge.hide()
		shadow.hide()
		return
	var size := SIZE * float(s.arena_radius) / 18.0
	if size != cell:
		_carve(size)
	var dt := clampf(time - _last, 0.0, 0.05)
	_last = time
	if not _calm and s.state != &"victory":
		var rate := 1.0 + 0.17 * float(s.phase) + pressure * 0.91 + consume * 0.54
		rate += float(s.get("gravity", 0.0)) * 1.15
		flow += dt * rate * (1.0 - fall)
	cracks.visible = cut
	ledge.visible = cut
	shadow.visible = cut
	if cut:
		wall.set_shader_parameter(&"time_s", flow)
		wall.set_shader_parameter(&"tension", pressure)
		ledge.position.y = -dive * 1.08
		field.set_shader_parameter(&"time_s", flow)
		field.set_shader_parameter(&"tension", pressure - fall * 0.7)
		field.set_shader_parameter(&"dark", dive)
	(paving.material_override as ShaderMaterial).set_shader_parameter(&"abyss_hero", hero)
	(ruins.material_override as ShaderMaterial).set_shader_parameter(&"abyss_hero", hero)
	loose = 0
	for i in stones.size():
		var block := stones[i]
		var phase := fposmod(flow * block.speed + block.phase, 1.0)
		# Latch at rest. Changing pressure must never recall a stone from midair.
		if phase > 0.18 and phase < 0.39:
			block.detached = _release(block)
		if block.detached:
			loose += 1
		var sleeping := not block.detached and pressure == 0.0 and dive == 0.0 and fall == 0.0
		if not sleeping or not block.asleep:
			_pose(paving, i, block, phase)
		block.asleep = sleeping
	var slivers := 0 if _calm else (10 if _low else chips.size())
	for i in slivers:
		var chip := chips[i]
		var phase := fposmod(flow * chip.speed + chip.phase, 1.0)
		_pose(paving, stones.size() + i, chip, phase)
	paving.multimesh.visible_instance_count = stones.size() + slivers
	var count := 0 if _calm else (3 if _low else ARCADES)
	for i in count:
		var shard := fragments[i]
		var phase := fposmod(flow * shard.speed + shard.phase, 1.0)
		_pose(ruins, i, shard, phase)
	ruins.multimesh.visible_instance_count = count


func _release(block: Socket) -> bool:
	var budget := -0.23 if _low else 0.0
	return block.gate < budget + 0.67 * pressure


func _pose(batch: MultiMeshInstance3D, slot: int, b: Socket, phase: float) -> Transform3D:
	var age := phase if b.detached else 0.29
	var rise := smoothstep(0.0, 0.172, age)
	var tip := smoothstep(0.385, 0.61, age)
	var u := clampf((age - 0.487) / 0.513, 0.0, 1.0)
	if b.fragment:
		rise = smoothstep(0.0, 0.28, age)
		tip = rise
		u = clampf((age - 0.077) / 0.923, 0.0, 1.0)
	var stone := cell * (0.983 - 0.149 * b.weight)
	var curl := u * u
	var fall_in := curl * (0.72 + 0.28 * u)
	var wind := tip * (1.0 - fall)
	var tilt := b.weight * 0.41 + wind * 0.63
	var weight := b.weight * (0.17 + 0.22 * pressure)
	var size := stone * (1.0 - smoothstep(0.515, 0.974, u)) * rise
	# Lift off the actual socket, gain angular speed, drift above the shell
	# and disappear into its black centre. Smaller chips join from below.
	var angle := b.bearing * curl
	var p := b.origin.rotated(UP, angle) * (1.0 - fall_in)
	var lift := (0.77 + b.height * 0.71 + pressure * 0.48 + consume * 0.59) * tip
	p.y = -0.92 * (1.0 - rise) + weight + lift + 0.011
	if b.chip:
		# Slivers rise free of the side faces earlier than the heavy blocks.
		# Keep them low until they are over open space.
		p.y = -0.44 * (1.0 - rise) + rise * (0.25 + 0.85 * b.height + u * 0.56 + pressure * 0.72)
		size *= (0.10 + 0.18 * b.height) * (1.0 - smoothstep(0.33, 0.91, fall))
	elif b.fragment:
		p.y += rise * (0.56 + b.height)
		size *= 0.74 + 0.14 * b.height
	p.y = lerpf(lerpf(p.y, _heart, fall_in), 0.004, fall)
	var spin := b.spin * u * (1.0 - fall)
	if (align > 0.0 or release > 0.0) and wind > 0.0 and not _calm:
		# Two converging rails frame the locked width. The launch throws
		# them sideways and clears the path as the real beam arrives.
		var side := p.dot(_across)
		var lane := signf(side) * (1.34 + 0.33 * b.height)
		var gap := (lane - side) * align + signf(side) * b.height * 2.67 * release
		p += _across * gap * wind
		p.y += 0.39 * release * wind
		spin = lerpf(spin, -b.spin, wind * release)
	if dive > 0.0:
		var gather := dive * (0.58 + 0.42 * dive)
		p = p.rotated(UP, gather * (0.0 if _calm else 2.41))
		p = p.lerp(UP * _heart, gather)
		size *= 1.0 - smoothstep(0.23, 0.96, dive)
		tilt += dive * 0.93
	var basis := b.turn
	if spin != 0.0:
		basis = Basis(UP, spin) * basis * Basis(FORWARD, spin * 0.64)
	var xf := Transform3D(basis * Basis.from_scale(Vector3.ONE * maxf(0.0001, size)), p)
	var part := b.split * minf(1.0, 0.21 * b.weight + 0.94 * wind + dive)
	var light := 0.11 + 0.24 * b.weight + 0.75 * wind + 0.17 * pressure
	if b.chip:
		light = 1.46 + 0.32 * b.height + 0.06 * pressure
	PropRig.set_pose(batch, slot, xf, Vector4(minf(1.0, tilt), part, 0, 0), light)
	return xf
