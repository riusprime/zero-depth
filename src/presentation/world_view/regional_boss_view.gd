extends Node3D
## The three encounters use the simulation's selected targets, exact radii and
## live clocks. A room resumed during a puzzle shows the correct pose at once.
const Targets := preload("res://src/presentation/world_view/regional_boss_targets.gd")
const Fx := preload("res://src/presentation/world_view/regional_boss_fx.gd")
const Beacon := preload("guardian_beacon.gd")
const Lanes := preload("guardian_lanes.gd")
const TREE := &"graftheart"
const BELL := &"tollmaster"
const MANTA := &"silk_leviathan"
const HONEY := Color("#ffd978")
const OPEN := Color("#b2ff8a")
const SILK := Color("#ffeac4")
const ACTION := {TREE: &"seed_snare", BELL: &"resonance", MANTA: &"mooring"}
const Y := Vector3.UP
const X := Vector3.RIGHT

var _id := &""
var _art := {}
var _sites: Array[Dictionary] = []
var _route: MeshInstance3D
var _wind: MeshInstance3D
var _room: MeshInstance3D
var _flights: Array[MeshInstance3D] = []
var _bundles: Array[MeshInstance3D] = []
var _contacts: MultiMesh
var _prints := 0
var _lanes: Lanes


func _init() -> void:
	name = "RegionalEncounter"
	visible = false


static func encounter_id(kind: int) -> StringName:
	match kind:
		WorldReader.KIND_GRAFTHEART:
			return TREE
		WorldReader.KIND_TOLLMASTER:
			return BELL
		WorldReader.KIND_SILK_LEVIATHAN:
			return MANTA
	return &""


## Keep rehearsal sources identical to the ones used by Fx and Beacon.
static func shader_sources() -> Array[String]:
	return [
		Fx.GROUND + Fx.ROUTE,
		Fx.GROUND + Fx.TOLL,
		Fx.CONTACT,
		Fx.GROUND + Beacon.FLOOR,
		Beacon.COLUMN,
		Fx.GROUND + Fx.RING,
		Fx.CABLE,
		Fx.GROUND + Fx.VOLLEY,
		Fx.GROUND + Lanes.LINE,
	]


## The puzzle can start with two live targets. Keep both hidden until show_state places them.
func prepare(id: StringName) -> void:
	if id == &"" or _id == id:
		return
	_reset(id)
	for index in 2:
		var site := _site(index)
		(site.base as Node3D).hide()
	if id == MANTA:
		_art.cargo = Targets.bundle()
	_flights.append(Fx.ground(self, "Volley0", Fx.VOLLEY))


func _reset(id: StringName) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sites.clear()
	_bundles.clear()
	_flights.clear()
	_id = id
	_art = Targets.pieces(id)
	_route = Fx.ground(self, "Guidance", Fx.ROUTE)
	_wind = Fx.ground(self, "Wind", Fx.ROUTE)
	_room = Fx.ground(self, "Resonance", Fx.TOLL)
	(_room.material_override as ShaderMaterial).set_shader_parameter(
		"noise_tex", ProjectileMeshes.noise()
	)
	_contacts = Fx.footing(self)
	_lanes = null
	if id != BELL:
		_lanes = Lanes.new(id == TREE)
		add_child(_lanes)


func _model(parent: Node3D, label: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	if label != "Base" and not label.begins_with("Cargo"):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _site(k: int) -> Dictionary:
	if k < _sites.size():
		return _sites[k]
	var base := Node3D.new()
	base.name = "Target%d" % k
	add_child(base)
	var body := Node3D.new()
	body.name = "Housing"
	base.add_child(body)
	_model(body, "Base", _art.base)
	var moving: Array[MeshInstance3D] = []
	for i in 6 if _id == TREE else 1:
		moving.append(_model(body, "Joint%d" % i, _art.moving))
	var marker := Beacon.new(_id)
	base.add_child(marker)
	var info := {
		"destination": marker,
		"base": base,
		"body": body,
		"moving": moving,
		"light": _model(body, "Heart", _art.glow),
		"tell": Fx.ground(base, "Window", Fx.RING),
		"cable": Fx.tether(base),
		"lure": Fx.ground(base, "Lure", Fx.ROUTE) if _id == TREE else null
	}
	_sites.append(info)
	return info


## This method is also used to inspect fixed states in the art review room.
func show_state(d: Dictionary, player: Vector2, tick: int, telegraph: Dictionary = {}) -> void:
	visible = not d.is_empty()
	if not visible:
		return
	if d.id != _id:
		_reset(d.id)
	_route.visible = false
	_wind.visible = false
	_room.visible = false
	_prints = 0
	var chord: bool = d.attack == &"silk_chord"
	var live: bool = (chord or d.attack == ACTION[_id]) and d.state == &"windup"
	var stunned: bool = d.stun > 0 or d.state == &"stunned"
	var points: PackedVector2Array = d.spots
	var still := ViewPrefs.reduced_motion
	if _lanes != null:
		_lanes.draw_lines(d.get("sequence", []), player, still)
	var beat := 0.0 if still else sin(tick * 0.153)
	_warn_shots(d, still)
	var progress := clampf(float(d.age) / maxi(1, d.duration), 0.0, 1.0)
	if _id == MANTA:
		_cargo(d, telegraph, player, still)
	var radius := maxf(0.35, d.radius)
	for k in range(points.size(), _sites.size()):
		_sites[k].base.visible = false
	for k in points.size():
		var site := _site(k)
		var pos := points[k]
		site.base.visible = d.phase > 0 and d.state != &"gate"
		if not site.base.visible:
			continue
		site.base.position = SimPlane.to_3d(pos)
		_contact(pos, 0.0, clampf(radius * 0.80, 0.55, 1.05), 0.0, 0.62, 0.71)
		var done: bool = (d.solved & (1 << k)) != 0 and (live or stunned)
		var next: bool = live and (d.window if chord else k == d.active)
		var candidate: bool = next or (live and _id == TREE and d.window)
		var open: bool = next and (_id == TREE or d.window)
		var over := player.distance_to(pos) <= radius
		var tint := OPEN if open or done else HONEY
		site.light.visible = candidate or done
		site.tell.visible = (candidate or done)
		site.cable.visible = false
		var marker := site.destination as Beacon
		marker.visible = false
		if candidate and not done:
			if _id == TREE:
				if d.window:
					_bait(marker, d, pos, player, tint, tick, still)
			else:
				marker.show_target(Vector2.ZERO, radius, tint, tick, over, still, player)
		if site.tell.visible:
			_ring(site.tell, radius, tint, _timer(d, progress), beat, open, done)
		match _id:
			TREE:
				_flower(site, candidate, open, done, progress, beat)
				if marker.visible and not next:
					var direction := Vector2(pos - d.origin).normalized()
					var toward := SimPlane.to_sim(marker.position)
					Fx.route(
						site.lure,
						direction * (radius + .05),
						toward,
						HONEY,
						0. if still else tick * .022
					)
				else:
					site.lure.visible = false
			BELL:
				_plate(site, radius, candidate, open, done, beat)
			MANTA:
				_mooring(site, d.wind, candidate, done, over, beat)
		if _id != BELL and done:
			var start := 0.61 if _id == TREE else 0.55
			var to := SimPlane.to_3d(d.pos - pos, 0.89 if stunned else 1.17)
			if _id == MANTA:
				to = _wing_harness(d, points, k, to)
			Fx.tie(site.cable, Y * start, to, _id == TREE)
		if next and _id != TREE and not over and (not chord or k == d.active):
			_guide(player, pos, radius, tint, tick, still)
	_contacts.visible_instance_count = _prints
	if _id == BELL and d.attack == &"resonance" and not stunned:
		_resonance(d, progress, live, still)
	if _id == MANTA and d.wind != Vector2.ZERO and not stunned and not still:
		var dir: Vector2 = d.wind.normalized()
		Fx.route(_wind, player - dir * 4.2, player + dir * 4.2, SILK, tick * 0.021, true)


## The anchors can line up perfectly with the boss. The cables still span
## two separate bridles under its wings. Use the nearer pairing to avoid a cross.
func _wing_harness(d: Dictionary, points: PackedVector2Array, k: int, to: Vector3) -> Vector3:
	var wing: Vector3 = d.get("wing", Vector3.BACK)
	if points.size() == 2:
		var right := 0 if SimPlane.to_3d(points[0] - points[1]).dot(wing) >= 0.0 else 1
		if k != right:
			wing = -wing
	return to + wing * 1.19 + Y * 0.26


func _cargo(d: Dictionary, telegraph: Dictionary, player: Vector2, still: bool) -> void:
	for bundle in _bundles:
		bundle.visible = false
	if still or d.attack != &"cargo_rain" or d.state != &"windup":
		return
	var remain: int = d.duration - d.age
	if remain > 19 or not telegraph.has("centers"):
		return
	if not _art.has("cargo"):
		_art.cargo = Targets.bundle()
	var descent := 1.0 - clampf(remain / 19.0, 0.0, 1.0)
	var points: PackedVector2Array = telegraph.centers
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eyes := SimPlane.to_3d(player, 0.64)
	for i in points.size():
		if i >= _bundles.size():
			_bundles.append(_model(self, "Cargo%d" % i, _art.cargo))
		var box := _bundles[i]
		var y := 0.417 + 3.9 * (1.0 - descent * descent)
		box.position = SimPlane.to_3d(points[i], y)
		box.rotation = Vector3(
			0.29 - descent * 0.22, 0.81 * i + 0.4 * descent, -0.23 + 0.3 * descent
		)
		# A falling crate can pass in front of the player even if its impact is
		# several metres away on the floor. Keep the hero and shots legible.
		var separation := points[i].distance_to(player)
		if camera != null:
			var offset := camera.global_basis.inverse() * (box.global_position - eyes)
			separation = Vector2(offset.x, offset.y).length()
		box.transparency = 0.76 * (1.0 - smoothstep(0.48, 1.17, separation))
		_contact(
			points[i],
			box.rotation.y,
			lerpf(0.91, 0.68, descent),
			descent,
			lerpf(0.97, 0.54, descent),
			0.33 + 0.59 * descent
		)
		box.visible = true


func _contact(
	pos: Vector2, yaw: float, size_m: float, square: float, softness: float, alpha: float
) -> void:
	if _prints >= _contacts.instance_count:
		return
	var frame := Basis(Vector3.UP, yaw).scaled_local(Vector3(size_m, 1, size_m))
	_contacts.set_instance_transform(_prints, Transform3D(frame, SimPlane.to_3d(pos, 0.028)))
	_contacts.set_instance_custom_data(_prints, Color(square, softness, alpha, 0))
	_prints += 1


## Either pod works. The centre of each pool is collinear with the pod and
## the locked source. Pull it closer beside walls, never outside the court.
func _bait(
	marker: Beacon,
	d: Dictionary,
	pod: Vector2,
	player: Vector2,
	tint: Color,
	tick: int,
	still: bool
) -> void:
	var away := (pod - Vector2(d.origin)).normalized()
	var arena := (d.arena as Rect2).grow(-.82)
	var extent := 2.61
	while extent > 0.0 and not arena.has_point(pod + away * extent):
		extent -= .15
	var spot := away * maxf(0.0, extent)
	marker.show_target(spot, .81, tint, tick, player.distance_to(pod + spot) <= .87, still, player)


func _timer(d: Dictionary, progress: float) -> float:
	var left: int = d.duration - d.age
	var length := maxi(1, d.window_ticks)
	# Empty the first arc at the commit tick. The second arc measures
	# time to clear the frozen lane or ring the charged plate.
	if _id == BELL or _id == TREE:
		if d.window == (_id == BELL):
			return clampf(float(left) / length, 0.0, 1.0)
		return clampf(float(left - length) / maxi(1, d.duration - length), 0.0, 1.0)
	return 1.0 - progress


func _ring(
	part: MeshInstance3D,
	radius: float,
	tint: Color,
	left: float,
	beat: float,
	lit: bool,
	solved: bool
) -> void:
	part.scale = Vector3(radius * 1.4, 1.0, radius * 1.4)
	part.position.y = 0.172 if _id == BELL else 0.061
	var m := part.material_override as ShaderMaterial
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("lit", lit)
	m.set_shader_parameter("beat", beat)
	m.set_shader_parameter("time_left", left)
	m.set_shader_parameter("solved", solved)


func _flower(
	site: Dictionary, live: bool, lined: bool, done: bool, progress: float, beat: float
) -> void:
	var amount := 0.0
	if live:
		amount = 1.0 if lined or ViewPrefs.reduced_motion else minf(1.0, progress * 8.0)
	for i in 6:
		var joint := site.moving[i] as MeshInstance3D
		var az := Basis(Y, i * TAU / 6.0)
		var tilt := lerpf(0.305, -1.03, amount) + float(i % 2) * 0.079
		joint.transform = Transform3D(az * Basis(Vector3.BACK, tilt), az * X * 0.251 + Y * 0.19)
	site.light.position = Y * (0.5 + 0.259 * amount + beat * 0.04)
	site.light.scale = Vector3.ONE * (1.16 if lined else 0.82)
	site.body.scale = Vector3.ONE * (0.82 if done else 1.0)


func _plate(
	site: Dictionary, radius: float, live: bool, open: bool, done: bool, beat: float
) -> void:
	site.body.scale = Vector3(radius, 1.0, radius)
	var y := 0.097 if live else 0.06
	if open:
		y += beat * 0.018
	if done:
		y = 0.01
	site.moving[0].position.y = y
	site.light.position.y = y - 0.074


func _mooring(
	site: Dictionary, wind: Vector2, live: bool, done: bool, over: bool, beat: float
) -> void:
	var mast := site.moving[0] as MeshInstance3D
	var d := SimPlane.to_3d(wind)
	mast.rotation.y = atan2(-d.z, d.x) + beat * 0.14 if wind != Vector2.ZERO else 0.0
	mast.scale.y = 1.0 if live else 0.86
	site.light.scale.y = mast.scale.y
	site.body.scale = Vector3.ONE * (0.65 if over else (0.82 if done else 1.0))


func _guide(player: Vector2, pos: Vector2, r: float, tint: Color, tick: int, still: bool) -> void:
	var toward := pos - player
	var span := minf(4.4, toward.length() - r - 0.45)
	if span <= 1.0:
		return
	var dir := toward.normalized()
	var start := player + dir * 0.52
	Fx.route(_route, start, start + dir * span, tint, 0.0 if still else tick * 0.026)


func _warn_shots(d: Dictionary, still: bool) -> void:
	var windup: Dictionary = d.get("volley", {})
	var directions: PackedVector2Array = windup.get("dirs", PackedVector2Array())
	for j in range(directions.size(), _flights.size()):
		_flights[j].visible = false
	for j in directions.size():
		if j >= _flights.size():
			_flights.append(Fx.ground(self, "Volley%d" % j, Fx.VOLLEY))
		var v := directions[j]
		var line := _flights[j]
		line.visible = true
		line.position = SimPlane.to_3d(d.origin + v * (windup.muzzle + 1.50), 0.076)
		line.rotation.y = v.angle()
		line.scale = Vector3(1.5, 1.0, 0.27)
		var m := line.material_override as ShaderMaterial
		m.set_shader_parameter("charge", 1.0 if still else 1.0 - float(windup.ticks) / 30.0)


func _resonance(d: Dictionary, progress: float, live: bool, still: bool) -> void:
	var hit: bool = d.state == &"active" and d.age < 13
	var box: Rect2 = d.arena
	if box.size.x <= 0.0 or box.size.y <= 0.0 or not (live or hit):
		return
	_room.visible = true
	_room.position = SimPlane.to_3d(box.get_center(), 0.021)
	_room.scale = Vector3(box.size.x * 0.5, 1.0, box.size.y * 0.5)
	var m := _room.material_override as ShaderMaterial
	m.set_shader_parameter("size_m", box.size)
	var delta := SimPlane.to_3d(d.pos - box.get_center())
	m.set_shader_parameter("bell", Vector2(delta.x, delta.z))
	m.set_shader_parameter("time", 0.0 if still else progress * 12.23)
	m.set_shader_parameter("progress", 1.0 if hit else progress)
	m.set_shader_parameter("on_beat", 1.0 if d.window else 0.0)
	m.set_shader_parameter("hit", 1.0 - d.age / 13.0 if hit and not still else 0.0)
