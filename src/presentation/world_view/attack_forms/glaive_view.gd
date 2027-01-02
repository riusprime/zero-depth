class_name GlaiveView
extends Node3D
## Three hooked blades, a crystal hub and a trailing wake. On recall the disc
## reverses its spin and the cutting edges flare. Presentation only.

const DISC_SHADER := preload("res://src/presentation/world_view/attack_forms/glaive_disc.gdshader")
const WAKE_SHADER := preload("res://src/presentation/world_view/attack_forms/glaive_wake.gdshader")
const DISCS_MAX := 64
const HEIGHT := SimPlane.CORE_HEIGHT
const SIZE := 1.0
const SPIN := 0.19
const WAKE_LENGTH := 1.55
## v0.9.0 VX V26: a disc coming back that leaves within CATCH_M of the hero was caught: a flash at the hand for
## CATCH_TICKS (CATCHES_MAX at once).
const CATCH_M := 1.6
const CATCH_TICKS := 4.0
const CATCHES_MAX := 4
## Ring's lightning rings round the discs (the Bomb's ring look, as the Lance's and the Void's): drawn at
## once, and the ring shader's phase that puts its band at ARC_FRONT of the quad's half-width (0.25 + 0.72 u), so a
## ring of radius r is drawn at r / ARC_FRONT.
const ARCS_MAX := 12
const ARC_U := 0.7
const ARC_FRONT := 0.754

## The pack's soft pulse sits inside the cutting edges, behind the blades.
const RING_ID := &"vx7_glaive_ring"
const RING_PER_M := 0.31
const RING_LIFT := 0.03

## What the last sync showed (tests read them): the discs drawn, those coming back, the look; the
## catch flashes playing and caught since the view began.
var discs := 0
var returning := 0
var look := &"default"
var catches := 0
var caught := 0
## The lightning rings drawn now (the tests read it).
var arcs := 0

## The pack effects (found through the parent, or set directly: tests, the shot tool) and the rings held
## on the discs, by projectile id.
var pack_fx: PackFx = null:
	set(v):
		pack_fx = v
		ring_hold.pack = v
var ring_hold := FormPackHold.new()
var _nodes: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _wakes: Array[MeshInstance3D] = []
var _wake_mat := ShaderMaterial.new()
var _plane := PlaneMesh.new()
var _ribbon := PlaneMesh.new()
var _pos: Array[Vector2] = []
var _back: Array[bool] = []
var _ids := PackedInt32Array()
var _previous: Dictionary[int, Vector2] = {}
## Spin angle when a disc changed direction, keyed by projectile, never by pool slot.
var _turned: Dictionary[int, float] = {}
var _seen := {}
## The catches playing ([pos (Vector2), tick (float)]).
var _catches: Array = []
var _spin := 0.0
var _tick := 0.0
var _hero := Vector2.ZERO
var _form := FormLook.new()
var _arcs: Array[MeshInstance3D] = []


func _ready() -> void:
	set_process(discs > 0)


func _init() -> void:
	name = "GlaiveView"
	_plane.size = Vector2.ONE
	_make_arcs()
	_ribbon.size = Vector2(WAKE_LENGTH, SIZE)
	_ribbon.center_offset = Vector3(WAKE_LENGTH * 0.5, 0.0, 0.0)
	_wake_mat.shader = WAKE_SHADER
	_grow(12)


func _grow(count: int) -> void:
	for k in range(_nodes.size(), mini(count, DISCS_MAX)):
		var mat := ShaderMaterial.new()
		mat.shader = DISC_SHADER
		mat.render_priority = 2
		var disc := _node(_plane, mat)
		add_child(disc)
		_nodes.append(disc)
		_mats.append(mat)
		var wake := _node(_ribbon, _wake_mat)
		disc.add_child(wake)
		_wakes.append(wake)
	_colour()


## The pool of lightning rings (one shared material, the Lance's ring look).
func _make_arcs() -> void:
	var flat := PlaneMesh.new()
	flat.size = Vector2(2.0, 2.0)
	var shader := FxTextures.shader(BombView.RING_SHADER)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter(&"has_tex", 0.0)
	m.set_shader_parameter(&"u", ARC_U)
	m.set_shader_parameter(&"core", AttackFormLooks.ground_safe(BeamLooks.core(&"lightning")))
	m.set_shader_parameter(&"edge", AttackFormLooks.ground_safe(BeamLooks.edge(&"lightning")))
	for k in ARCS_MAX:
		var n := MeshInstance3D.new()
		n.mesh = flat
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)
		_arcs.append(n)


## The Ring card's lightning ring round each disc that carries one.
func _place_arcs(reader: WorldReader) -> void:
	arcs = 0
	for row in reader.glaive_rings():
		if arcs >= ARCS_MAX:
			break
		var g := float(row["r"]) / ARC_FRONT
		var arc := _arcs[arcs]
		arc.visible = true
		arc.transform = Transform3D(
			Basis.from_scale(Vector3(g, 1.0, g)), SimPlane.to_3d(row["pos"], 0.1)
		)
		arcs += 1
	for k in range(arcs, ARCS_MAX):
		_arcs[k].visible = false


static func _node(mesh: Mesh, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	return n


## Each tick: the discs in flight, their wakes, the spin; a disc that came back to the hand flashes.
func sync(reader: WorldReader) -> void:
	var repeated := _tick == float(reader.tick())
	_tick = float(reader.tick())
	_spin = _tick * SPIN
	_hero = reader.player_pos()
	if _form.refresh(reader):
		_colour()
	look = _form.look
	if pack_fx == null:
		pack_fx = GapPack.pack_of(self)
	var low := ViewPrefs.effects_density == "low"
	_wake_mat.set_shader_parameter(&"motion", 0.0 if ViewPrefs.reduced_motion else 1.0)
	_pos.clear()
	_back.clear()
	var previous_ids := _ids
	_ids = PackedInt32Array()
	_seen.clear()
	returning = 0
	for i in LatchedReader.shots(reader, LatchedReader.KIND_DISC):
		var id := reader.projectile_id(i)
		var p := reader.projectile_pos(i)
		_seen[id] = true
		var back := reader.disc_coming_back(i)
		var turned := back and not _turned.has(id)
		if turned:
			_turned[id] = _spin
		if _pos.size() < DISCS_MAX:
			var k := _pos.size()
			if k == _nodes.size():
				_grow(k + 4)
			_pos.append(p)
			_back.append(back)
			_ids.append(id)
			returning += 1 if back else 0
			var fresh := k >= previous_ids.size() or previous_ids[k] != id
			if low:
				_wakes[k].visible = false
			elif not repeated or fresh:
				_place_wake(k, Vector2(_previous.get(id, p)) - p, fresh or turned)
		_previous[id] = p
	_drop_gone()
	_place_arcs(reader)
	discs = _pos.size()
	if previous_ids.is_empty() != (discs == 0):
		set_process(discs > 0)
	for k in _nodes.size():
		var on := k < discs
		_nodes[k].visible = on
		if on:
			_mats[k].set_shader_parameter(&"hot", 1.0 if _back[k] else 0.0)
	_place()
	for k in discs:
		var fresh := k >= previous_ids.size() or previous_ids[k] != _ids[k]
		LatchedReader.seed_shot(_nodes[k], reader as LatchedReader, _ids[k], _pos[k], fresh)
	_pack_rings()


## Orient the streak along the last displacement, even on a curved return.
## A reused slot or a reversal should never interpolate through a half-turn.
func _place_wake(k: int, behind: Vector2, reset: bool) -> void:
	var wake := _wakes[k]
	wake.visible = behind.length_squared() > 0.000001
	if wake.visible:
		wake.rotation.y = behind.angle()
		if reset:
			wake.reset_physics_interpolation()


func _colour() -> void:
	_wake_mat.set_shader_parameter(&"core", _form.core)
	_wake_mat.set_shader_parameter(&"edge", _form.edge)
	for m in _mats:
		m.set_shader_parameter(&"core", _form.core)
		m.set_shader_parameter(&"edge", _form.edge)
		m.set_shader_parameter(&"deep", _form.deep)


## The discs that left since the last sync: one coming back that left within CATCH_M of the hero was caught.
func _drop_gone() -> void:
	for id: int in _previous.keys():
		if _seen.has(id):
			continue
		if _turned.has(id) and _previous[id].distance_to(_hero) < CATCH_M:
			caught += 1
			_catches.append([_hero, _tick])
		_previous.erase(id)
		_turned.erase(id)
	while _catches.size() > CATCHES_MAX:
		_catches.pop_front()
	while not _catches.is_empty() and _tick - float(_catches[0][1]) >= CATCH_TICKS:
		_catches.pop_front()
	catches = _catches.size()


func _process(delta: float) -> void:
	if discs > 0 and not ViewPrefs.reduced_motion:
		_spin = minf(_spin + delta * 60.0 * SPIN, (_tick + 1.0) * SPIN)
		_place(false)
		_turn_rings()


## The pack's ring on each disc (held; its colours are the disc's, read when it spawns).
func _pack_rings() -> void:
	ring_hold.begin()
	if ring_hold.active():
		for k in discs:
			var cols := {&"primary": _form.core, &"secondary": _form.edge, &"tertiary": _form.deep}
			ring_hold.put(_ids[k], RING_ID, &"area", _ring_xf(k), cols)
	ring_hold.end()


## Between syncs the rings turn with the discs (_spin runs on the frame's time).
func _turn_rings() -> void:
	if not ring_hold.active():
		return
	for k in discs:
		var n := ring_hold.node(_ids[k])
		if n != null and n.is_inside_tree():
			n.global_transform = _ring_xf(k)


func _angle(k: int) -> float:
	if ViewPrefs.reduced_motion:
		return 0.0
	return 2.0 * _turned[_ids[k]] - _spin if _back[k] else _spin


func _ring_xf(k: int) -> Transform3D:
	var s := _angle(k)
	var basis := Basis(Vector3.UP, s).scaled(Vector3.ONE * SIZE * RING_PER_M)
	return Transform3D(basis, SimPlane.to_3d(_pos[k], HEIGHT + RING_LIFT))


func _place(moved: bool = true) -> void:
	for k in discs:
		var s := _angle(k)
		if moved:
			_nodes[k].position = SimPlane.to_3d(_pos[k], HEIGHT)
		_mats[k].set_shader_parameter(&"spin", s)


## The effects layer's drawer (WorldViewRoot appends it): V25 the rim sheds its element's accent (1-2 pieces a disc a
## frame: embers, an arc between two blades, frost shards and glints, drips), V26 the catch flash at the hero's hand.
func draw_fx(layer: VfxCore) -> void:
	var now := layer.now()
	if _form.kind != &"":
		for k in discs:
			var a := 1.4 - _angle(k)
			var rim := Vector3(cos(a), 0.0, sin(a)) * SIZE * 0.42
			var at := SimPlane.to_3d(_pos[k], HEIGHT) + rim
			var tangent := Vector3(-sin(a), 0.0, cos(a)) * (1.0 if _back[k] else -1.0)
			HeroFx.accent(layer, _form.kind, _form.element, at, tangent, _ids[k] * 11 + 3, 0.8)
	for k in _catches.size():
		var u := clampf((now - float(_catches[k][1])) / CATCH_TICKS, 0.0, 1.0)
		var hand := SimPlane.to_3d(_catches[k][0], HEIGHT)
		HeroFx.flash(layer, hand, _form.core, _form.edge, u, 0.9, 5501 + k * 7, 4, true)
