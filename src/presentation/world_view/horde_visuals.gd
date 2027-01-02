class_name HordeVisuals
extends Node3D
## What the horde kinds show besides their models and telegraphs, read through WorldReader (EI-07):
## - each mine on the floor: the hopper's spiked shell and a hot lens inside a toothed idle radius (an
##   armed mine's filling circle is its layer's telegraph, TelegraphViews);
## - each Mender's heal beam: a pale-green ray from its crystal to the ally it heals, pulsing;
## - each Sniper's shot: a bright tracer down its line that fades in TRACER_S.

const TRACER_S := 0.18
const MineParts := preload("mine_parts.gd")
const BEAM_W := 0.06
## The Mender's heal beam is the pack's (the old box where its family is full); false: the box.
const PACK_BEAMS := true
const PACK_BEAM_HALF_W := 0.12

var actors: ActorViews
var _links := {}
var _mines := {}
var _mine_parts := MineParts.new()
var _beams := {}
var _hold: BossPackHold = null
var _tracers: Array = []
var _states := {}
var _t := 0.0
var _beam_mat := StandardMaterial3D.new()
var _pulse := preload("regional_gear/attack_cues.gd").new()


func _ready() -> void:
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.albedo_color = Color(HordeAvatar.MEND, 0.8)


func sync(reader: WorldReader) -> void:
	_sync_mines(reader)
	_hold = BossPackHold.of(self, _hold) if PACK_BEAMS else null
	if _hold != null:
		_hold.begin()
	var beams := {}
	_links.clear()
	_pulse.batch.used = 0
	# Only a Mender (its beam) or a Sniper (its tracer) is read here.
	for i in reader.indices_of_kinds(
		[WorldReader.KIND_MENDER, WorldReader.KIND_SNIPER, WorldReader.KIND_SPLIT_SNIPER]
	):
		var id := reader.actor_id(i)
		var kind := reader.actor_kind(i)
		if kind == WorldReader.KIND_MENDER:
			var j := reader.actor_index(reader.actor_heal_target(i))
			if j >= 0:
				beams[id] = true
				var from := reader.actor_pos(i)
				var to := reader.actor_pos(j)
				_beam(id, from, to, reader.actor_facing(i))
				var key := reader.regional_motion(i)
				if key != &"":
					if _pulse.batch.used == 0:
						_pulse.begin(reader.tick(), reader.player_pos(), false, false)
					_pulse.mend(key, from, to)
		elif WorldReader.body_kind(kind) == WorldReader.KIND_SNIPER:
			var st := reader.actor_state(i)
			if st == WorldReader.STATE_ACTIVE and _states.get(id, st) != st:
				for lane in reader.sniper_lines(i):  # A Split Sniper's line and branches
					_tracer(lane)
			_states[id] = st
	_pulse.batch.finish(self)
	for id in _beams.keys():
		if not beams.has(id):
			_beams[id].queue_free()
			_beams.erase(id)
	if _hold != null:
		_hold.end()
	for id in _states.keys():  # bounded: forget snipers that are gone
		if reader.actor_index(id) < 0:
			_states.erase(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for piece in _pulse.idle_pieces():
			piece.free()


func _process(delta: float) -> void:
	_t += delta
	# The body is sampled after sync. Track its final pose on render frames too.
	for id in _links:
		var link: Array = _links[id]
		var avatar := link[0] as HordeAvatar
		if is_instance_valid(avatar) and avatar.is_inside_tree():
			_place_beam(_beams[id], link[1], _source(avatar), link[2])
	_beam_mat.albedo_color = Color(HordeAvatar.MEND, 0.55 + 0.35 * sin(_t * 14.0))
	for k in range(_tracers.size() - 1, -1, -1):
		var tr_node: MeshInstance3D = _tracers[k][0]
		_tracers[k][1] -= delta
		var left: float = _tracers[k][1]
		if left <= 0.0:
			tr_node.queue_free()
			_tracers.remove_at(k)
		else:
			(tr_node.material_override as StandardMaterial3D).albedo_color.a = left / TRACER_S


## Mines and beams showing (tests).
func mine_count() -> int:
	return _mines.size()


func beam_count() -> int:
	return _beams.size()


func tracer_count() -> int:
	return _tracers.size()


func _sync_mines(reader: WorldReader) -> void:
	var seen := {}
	for k in reader.mine_count():
		var id := reader.mine_id(k)
		seen[id] = true
		var n: Node3D = _mines.get(id)
		if n == null:
			n = _mine_parts.make(reader.mine_radius(k), reader.tick())
			_mines[id] = n
			add_child(n)
		n.position = SimPlane.to_3d(reader.mine_pos(k), 0.0)
		MineParts.pose(n, reader.tick(), id, reader.mine_fuse(k))
	for id in _mines.keys():
		if not seen.has(id):
			_mines[id].queue_free()
			_mines.erase(id)


func _beam(id: int, from: Vector2, to: Vector2, facing: int) -> void:
	var n: MeshInstance3D = _beams.get(id)
	if n == null:
		n = MeshInstance3D.new()
		n.mesh = BoxMesh.new()
		n.material_override = _beam_mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beams[id] = n
		add_child(n)
	var socket := HordeAvatar.MEND_SOURCE.rotated(Vector3.UP, SimPlane.yaw_of(facing))
	var a := SimPlane.to_3d(from) + socket
	var b := SimPlane.to_3d(to, 0.6)
	var avatar: HordeAvatar
	if actors != null:
		var root := actors.actor_node(id)
		if root != null:
			avatar = root.get_meta(&"enemy_avatar", null) as HordeAvatar
			if avatar != null and avatar._rig != null:
				a = _source(avatar)
	var packed: Node3D = null
	if _hold != null:
		packed = _hold.hold(id, BossPackHold.beam_id(HordeAvatar.MEND), a, 1.0, {}, false)
	if avatar != null and avatar._rig != null:
		_links[id] = [avatar, packed, b]
	_place_beam(n, packed, a, b)


func _source(avatar: HordeAvatar) -> Vector3:
	return to_local(avatar.body.to_global(avatar._rig.socket(&"HealTip")))


func _place_beam(n: MeshInstance3D, packed: Node3D, a: Vector3, b: Vector3) -> void:
	n.visible = packed == null
	if packed != null:
		BossPackHold.beam_place(packed, a, b, PACK_BEAM_HALF_W)
		return
	var len := maxf(a.distance_to(b), 0.01)
	(n.mesh as BoxMesh).size = Vector3(BEAM_W, BEAM_W, len)
	n.position = (a + b) * 0.5
	if len > 0.02:
		n.look_at_from_position(
			n.position, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
		)


func _tracer(o: Obb) -> void:
	var n := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(o.half.x * 2.0, 0.05, 0.08)
	n.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = ThemePalette.color(&"proj_hostile")
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = SimPlane.to_3d(o.center, SniperAvatar.MUZZLE_AT.y)  # level with the barrel's tip
	n.rotation = Vector3(0, SimPlane.yaw_of(o.angle), 0)
	add_child(n)
	_tracers.append([n, TRACER_S])
