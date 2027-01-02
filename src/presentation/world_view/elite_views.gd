class_name EliteViews
extends Node3D
## ELITES.md E0-E3; W67: "a short spawn effect … Avoid lengthy cinematic introductions": what the elites
## add on the ground and in the air, read from the sim each tick (WorldReader; EI-07), beside TelegraphViews (which
## draws each ability's hit area from the same function the hit resolves: the slam's filling circle, the rift mark,
## the beam's line):
## - the arrival: a gold sigil on the ground where it rises and a burst ring opening out, ARRIVE_S long (no pause, no
##   banner);
## - Rift Hunter: the seam widens on lock, then a pair of crossed cuts meet inside the marked disc.
## - Conduit fires the straight teal beam for BEAM_S.
## - Breaker dust meets the warning. Camera shake only applies within THUD_M when enabled.
## Reduced motion: the same marks, nothing turns or pulses.
## The rings and the arrival sigil are pooled
## and made at the floor's load (prepare), the Conduit's pack beams too (WorldViewRoot); same marks, same look.

const ARRIVE_S := 0.7
const BEAM_S := 0.35
const DUST_S := 0.45
const THUD := 0.35
const THUD_M := 6.0
const Y := 0.05
const Strokes := preload("elite_strokes.gd")
const BreakerWaves := preload("breaker_waves.gd")
const CUT_S := .24
const GOLD := Color("#F2C14E")
const BEAM := Color("#B8FFF4")
## The arrival sigil is a MagicArea and the Conduit's beam the pack's; false: the old ones.
const PACK_SIGILS := true
const PACK_BEAMS := true
const SIGIL_R := 1.6

## One shared mesh per effect, with separate pooled instances for opacity and placement.
const PREFILL := {
	&"arrive": 1, &"dust": 2, &"rift": 2, &"cut": 2, &"shaft": 2, &"sword": 1, &"staff": 1
}
## Idle pack beams (the Conduit's, pack_ids) made at the floor's load (WorldViewRoot).
const PACK_PREFILL := 2

var actors: ActorViews


## The arrival sigil, kept and played again (prepare): a MagicArea that hides when its fade ends instead of
## freeing itself (a new one loads and compiles its shaders and builds its meshes, materials and particles).
class PooledSigil:
	extends MagicArea

	func _process(delta: float) -> void:
		if _phase == FADING and _t + delta >= _fade:
			park()
			return
		super(delta)

	## The loading view may be detached. MagicArea normally builds at tree
	## entry, which would defer this expensive work until the first elite.
	func prepare_parts() -> void:
		if _dirty:
			_build()

	## Hidden and still until play() (its sparks off); out of the tree (EliteViews keeps it).
	func park() -> void:
		_phase = IDLE
		if _sparks != null:
			_sparks.emitting = false
		visible = false
		set_process(false)
		if get_parent() != null:
			get_parent().remove_child(self)


var impacts: GroundSlamViews
## Nodes alive, each [node, seconds left, seconds total, kind, optional radius].
var _fx: Array = []
## Idle rings by use (PREFILL), and their shared meshes. v0.10.5 PC (owner PERF_PLAYLOG_2: idle pool nodes in
## the tree cost every frame): the idle rings and the parked sigil wait outside the tree, kept here (freed with the
## view).
var _idle := {}
var _meshes := {}
var _sigil: PooledSigil = null
## The rift marks shown now, by elite id.
var _marks := {}
var _arrive_tick := -1
## Elites seen in their active window, so a held hit only plays once.
var _slams := {}
var _warned := {}
var _thud := false
var _waves: Array[BreakerWaves] = []
var _links := preload("elite_links.gd").new()


func _init() -> void:
	add_child(_links)


func _wave(k: int) -> BreakerWaves:
	if k == _waves.size():
		var n := BreakerWaves.new()
		_waves.append(n)
		add_child(n)
	return _waves[k]


## True once for a slam that landed near the hero (WorldViewRoot thuds the camera).
func take_thud() -> bool:
	var t := _thud
	_thud = false
	return t


func fx_count() -> int:
	return _fx.size()


## The floor's elite effects made now (WorldViewRoot, at the floor's load behind the cover): PREFILL rings of
## each use and the arrival sigil, all hidden. The view is marked ShaderWarmup.WARM_META, so the warm-up draws each
## piece once (their shaders and pipelines compile on the cover, not at the first elite).
func prepare() -> void:
	set_meta(ShaderWarmup.WARM_META, true)
	_wave(0)
	for use: StringName in PREFILL:
		var idle: Array = _idle.get_or_add(use, [])
		while idle.size() < int(PREFILL[use]):
			var n := _new_ring(use)
			_park(n)
	if _sigil == null and PACK_SIGILS and MagicArea.kinds().has("circle"):
		_sigil = PooledSigil.new()
		_sigil.element = "shadow"
		_sigil.kind = "circle"
		for key: StringName in _sigil_options():
			_sigil.set_option(key, _sigil_options()[key])
		_sigil.autoplay = false
		_sigil.visible = false
		_sigil.prepare_parts()
		add_child(_sigil)
		_sigil.park()


## The pack ids the elites spawn (the Conduit's beam), for WorldViewRoot to fill their pools at the load.
static func pack_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if PACK_BEAMS:
		out.append(BossPackHold.beam_id(BEAM))
	return out


## The pooled rings waiting by use (tests).
func idle_rings(use: StringName) -> int:
	return (_idle.get(use, []) as Array).size()


func has_pooled_sigil() -> bool:
	return _sigil != null


func mark_count() -> int:
	return _marks.size()


func sync(reader: WorldReader) -> void:
	var d := reader.elites()
	if bool(d.get("active", false)) and int(d["arrive_tick"]) != _arrive_tick:
		if _arrive_tick != -1 or reader.tick() - int(d["arrive_tick"]) < 30:
			_arrival(d["arrive_pos"])
		_arrive_tick = int(d["arrive_tick"])
	var seen := {}
	_links.begin()
	var waves := 0
	for i in reader.elite_indices():
		var kind := reader.actor_kind(i)
		var id := reader.actor_id(i)
		if reader.actor_dead(i):
			_warned.erase(id)
			_slams.erase(id)
			continue
		var tg := reader.telegraph(i)
		if kind == WorldReader.KIND_HARPOONER:
			_links.tether(reader, i, EliteAvatar.active(actors, id))
		elif kind == WorldReader.KIND_STANDARD_BEARER:
			_links.standard(reader, i)
		elif kind == WorldReader.KIND_BREAKER:
			var mark := reader.breaker_waves(i)
			if not mark.is_empty():
				_wave(waves).sync(mark)
				waves += 1
		if tg.get("shape", &"") == &"disc":
			_warned[id] = tg
		if kind == WorldReader.KIND_RIFT_HUNTER and tg.get("shape", &"") == &"disc":
			seen[id] = true
			_rift(id, tg)
		var beam := reader.elite_beam(i) if kind == WorldReader.KIND_CONDUIT else null
		if beam != null and not _slams.has(id):
			_slams[id] = true
			_beam(beam)
		var striking := reader.actor_state(i) == WorldReader.STATE_ACTIVE
		var ability := reader.elite_attack(i) == WorldReader.ELITE_ABILITY
		if striking and ability and kind != WorldReader.KIND_CONDUIT and not _slams.has(id):
			_slams[id] = true
			var last: Dictionary = _warned.get(id, {})
			var at: Vector2 = last.get("center", reader.actor_pos(i))
			if kind == WorldReader.KIND_BREAKER and not reader.breaker_charging(i):
				_dust(at, float(last.get("radius", 3.0)))
				if at.distance_to(reader.player_pos()) <= THUD_M:
					_thud = true
			elif kind == WorldReader.KIND_RIFT_HUNTER:
				_cut(at, float(last.get("radius", 2.2)), reader.actor_facing(i))
		var sweeping := false
		if (
			not ability
			and (kind == WorldReader.KIND_IRON_DUELIST or kind == WorldReader.KIND_STANDARD_BEARER)
		):
			var shape := reader.elite_sweep(i)
			sweeping = not shape.is_empty()
			if sweeping and not _slams.has(id):
				_slams[id] = true
				_sweep(shape, reader.actor_facing(i))
		if tg.is_empty():
			_warned.erase(id)
		if beam == null and not (striking and ability) and not sweeping:
			_slams.erase(id)
	for k in range(waves, _waves.size()):
		_waves[k].visible = false
	for id in _marks.keys():
		if not seen.has(id):
			_park(_marks[id] as Node3D)
			_marks.erase(id)


func _process(delta: float) -> void:
	var calm := ViewPrefs.reduced_motion
	for k in range(_fx.size() - 1, -1, -1):
		var e: Array = _fx[k]
		e[1] -= delta
		var n: Node3D = e[0]
		if e[1] <= 0.0:
			if n.has_meta(&"ring_use"):
				_park(n)
			else:
				n.queue_free()
			_fx.remove_at(k)
			continue
		var u: float = 1.0 - e[1] / e[2]
		var m := (n.get_child(0) as GeometryInstance3D).material_override as StandardMaterial3D
		match e[3]:
			&"arrive":
				n.scale = Vector3.ONE * (0.6 + 0.6 * u)
				m.albedo_color.a = 0.85 * (1.0 - u)
			&"dust":
				var r: float = e[4] if e.size() > 4 else 1.0
				var spread := .92 if calm else 1.0 - .68 * (1.0 - u) * (1.0 - u)
				n.scale = Vector3.ONE * spread * r
				m.albedo_color.a = .84 * (1.0 - u)
			&"sweep":
				# Keep the radius true from the first frame, even at low detail.
				m.albedo_color.a = .96 * (1.0 - smoothstep(.08, 1.0, u))
			&"cut":
				var r: float = e[4]
				var span := .96 if calm else .77 + .23 * smoothstep(.0, .45, u)
				n.scale = Vector3(r * span, 1.0, r * span)
				m.albedo_color.a = .95 * (1.0 - smoothstep(.1, 1.0, u))
			_:
				m.albedo_color.a = 0.9 * (1.0 - u)


func _arrival(at: Vector2) -> void:
	if PACK_SIGILS and MagicArea.kinds().has("circle"):
		# The sigil is a magic circle in the shadow element (it forms, fades and frees itself in about ARRIVE_S;
		# The pooled one hides instead, and the next arrival plays it again)
		if _sigil != null and not _sigil.visible:
			_sigil.seed = randf() * 10.0  # (as MagicArea.add gives each new one)
			_sigil.position = SimPlane.to_3d(at, Y)
			if _sigil.get_parent() == null:
				add_child(_sigil)  # (parked outside the tree)
			_sigil.visible = true
			_sigil.set_process(true)
			_sigil.play()
		else:
			var options := _sigil_options()
			options[&"position"] = SimPlane.to_3d(at, Y)
			MagicArea.add(self, "shadow_circle", options)
	else:
		var sigil := _disc(SIGIL_R, GOLD, 0.85)
		sigil.position = SimPlane.to_3d(at, Y)
		add_child(sigil)
		_fx.append([sigil, ARRIVE_S, ARRIVE_S, &"arrive"])
	var ring := _ring_for(&"arrive")
	ring.position = SimPlane.to_3d(at, Y + 0.01)
	ring.scale = Vector3.ONE * .35
	_fx.append([ring, ARRIVE_S, ARRIVE_S, &"dust"])


## The arrival sigil's MagicArea options, its position aside.
static func _sigil_options() -> Dictionary:
	return {
		&"radius": SIGIL_R,
		&"light": false,
		&"one_shot": true,
		&"appear": ARRIVE_S * 0.2,
		&"duration": 0.0,
	}


func _rift(id: int, tg: Dictionary) -> void:
	var n: Node3D = _marks.get(id)
	if n == null:
		n = _ring_for(&"rift")
		_marks[id] = n
	var r: float = tg["radius"]
	n.position = SimPlane.to_3d(tg["center"], Y + 0.02)
	var locked := bool(tg.get("locked", false))
	var size := r * (.62 if locked else .37)
	n.scale = Vector3(size, 1, size)
	n.rotation.y = (
		.42
		if ViewPrefs.reduced_motion or locked
		else .16 + .26 * minf(1, float(tg.get("progress", 0)) / 555.0)
	)
	var m := (n.get_child(0) as GeometryInstance3D).material_override as StandardMaterial3D
	m.albedo_color = Color(Color.WHITE, .95 if locked else .47)


func _beam(o: Obb) -> void:
	var pack := BossPackHold.find(self) if PACK_BEAMS else null
	if pack != null and pack.has_room(&"beam"):  # The pack's beam along the Conduit's line for BEAM_S
		var from := SimPlane.to_3d(o.center - o.axis_u * o.half.x, 0.9)
		var to := SimPlane.to_3d(o.center + o.axis_u * o.half.x, 0.9)
		var pn := pack.spawn(BossPackHold.beam_id(BEAM), from, 1.0, {}, BEAM_S)
		if pn != null:
			BossPackHold.beam_place(pn, from, to, o.half.y * 0.7)
			return
	var n := _ring_for(&"shaft")
	n.scale = Vector3(o.half.x, 1.0, o.half.y)
	n.position = SimPlane.to_3d(o.center, 0.9)
	n.rotation = Vector3(0, SimPlane.yaw_of(o.angle), 0)
	_fx.append([n, BEAM_S, BEAM_S, &"beam"])


func _cut(at: Vector2, radius: float, facing: int) -> void:
	var n := _ring_for(&"cut")
	n.position = SimPlane.to_3d(at, Y)
	n.rotation.y = SimPlane.yaw_of(facing)
	n.scale = Vector3(radius * .77, 1, radius * .77)
	_fx.append([n, CUT_S, CUT_S, &"cut", radius])


func _sweep(shape: Dictionary, facing: int) -> void:
	var arc: bool = shape.shape == &"arc"
	var n := _ring_for(&"sword" if arc else &"staff")
	var radius: float = shape.reach if arc else shape.radius
	n.position = SimPlane.to_3d(shape.center)
	n.rotation.y = SimPlane.yaw_of(shape.angle if arc else facing)
	n.scale = Vector3(radius, 1.0, radius)
	_fx.append([n, .16, .16, &"sweep"])


func _dust(at: Vector2, radius := 3.0) -> void:
	var n := _ring_for(&"dust")
	n.position = SimPlane.to_3d(at, Y)
	n.scale = Vector3.ONE * (.32 * radius / 3.0)
	_fx.append([n, DUST_S, DUST_S, &"dust", radius / 3.0])
	if impacts != null and ArtLayers.has(ArtLayers.EFFECTS):
		var parts := GroundSlamViews.P_CRACK
		if not ViewPrefs.reduced_motion and ViewPrefs.effects_density != "low":
			parts |= GroundSlamViews.P_GRIT | GroundSlamViews.P_PLATES | GroundSlamViews.P_MID
		impacts.slam(
			SimPlane.to_3d(at), radius, {"parts": parts, "amount": .62, "tint": Color(GOLD, .19)}
		)


func _disc(r: float, c: Color, a: float) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.01
	cyl.radial_segments = 32
	mi.mesh = cyl
	mi.material_override = _mat(c, a)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


## Reuse a stroke with neutral transform and fresh opacity, growing the pool only if necessary.
func _ring_for(use: StringName) -> Node3D:
	var idle: Array = _idle.get(use, [])
	if idle.is_empty():
		return _new_ring(use)
	var n: Node3D = idle.pop_back()
	if n.get_parent() == null:
		add_child(n)  # (idle outside the tree)
	n.transform = Transform3D.IDENTITY
	var m := (n.get_child(0) as GeometryInstance3D).material_override as StandardMaterial3D
	m.albedo_color = Color(Color.WHITE, 0.9)
	n.visible = true
	return n


func _new_ring(use: StringName) -> Node3D:
	var n := _stroke(use)
	n.set_meta(&"ring_use", use)
	add_child(n)
	return n


## Back to its pool, hidden and out of the tree.
func _park(n: Node3D) -> void:
	n.visible = false
	(_idle.get_or_add(n.get_meta(&"ring_use"), []) as Array).append(n)
	if n.get_parent() == self:
		remove_child(n)


## The idle pieces outside the tree (ShaderWarmup draws them once at the load).
func idle_pieces() -> Array[Node]:
	var out: Array[Node] = []
	for use: StringName in _idle:
		for n: Variant in _idle[use]:  # (a Variant: freeing the view frees its in-tree pieces first)
			if is_instance_valid(n) and (n as Node).get_parent() == null:
				out.append(n)
	if is_instance_valid(_sigil) and _sigil.get_parent() == null:
		out.append(_sigil)
	return out


## How many idle pieces wait outside the tree (tests, scripts/checks/pool_node_count.gd).
func idle_outside() -> int:
	return idle_pieces().size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:  # the pieces outside the tree go with the view
		for n in idle_pieces():
			n.free()
		_idle.clear()
		_sigil = null


func _stroke(use: StringName) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	if not _meshes.has(use):
		_meshes[use] = Strokes.new().build(use)
	mi.mesh = _meshes[use]
	var ink := _mat(Color.WHITE, .9)
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	ink.render_priority = 1
	mi.material_override = ink
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


func _mat(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, a)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
