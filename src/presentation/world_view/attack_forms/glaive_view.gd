class_name GlaiveView
extends Node3D
## The Glaive's look. Each disc in flight (WorldReader.projectile_is_disc)
## is a flat spinning blade-disc lying on the core plane: a bright rim, three curved blades turning round a hot hub,
## in the element's colours (BeamLooks: default energy, Fire, Lightning, Frost, Venom, Bleed), with two fading
## afterimages where it was the last syncs (its whirl). On its way back (WorldReader.disc_coming_back) it spins the
## other way and burns brighter, so the return reads at a glance.
## VFX_AUDIT.md: V2 the first element's centre and the second's edge; V25 the rim sheds its element's
## accent;
## V26 a small catch flash at the hero's hand; V47 Effects density Low drops the afterimages; V48 fixed buffers.
## Presentation only (EI-07): it reads the reader, never writes; the spin is cosmetic (sim ticks, and frame time
## between them), never an outcome.

const DISCS_MAX := 12
const GHOSTS := 2
const HEIGHT := SimPlane.CORE_HEIGHT
## The disc's drawn diameter (m) and its spin (radians a tick).
const SIZE := 1.0
const SPIN := 0.55
## The afterimages' strength, nearest first.
const GHOST_FADE: Array[float] = [0.45, 0.2]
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

## VFX_PACK N4: the pack's ring (data/vfx/pack_fx_vx7.tres, pulse_area_03 in the disc's colours), held on
## each disc, turning with it, over the disc and its afterimages (they stay). false: the disc as before.
const PACK_RING := true
const RING_ID := &"vx7_glaive_ring"
## The ring's scale per metre of the disc's diameter (a pulse ring grows to about 2.2 m round), and its lift over it.
const RING_PER_M := 0.4
const RING_LIFT := 0.03

const DISC_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 core : source_color = vec4(1.0);
uniform vec4 edge : source_color = vec4(0.3, 0.6, 1.0, 1.0);
uniform float spin = 0.0;
uniform float fade = 1.0;
uniform float hot = 0.0;
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float a = atan(d.y, d.x) + spin;
	float rim = smoothstep(0.09, 0.0, abs(r - 0.78));
	float blade = pow(max(0.0, sin(a * 3.0 + r * 5.0)), 5.0);
	blade *= smoothstep(0.98, 0.78, r) * smoothstep(0.18, 0.4, r);
	float hub = smoothstep(0.28, 0.08, r);
	float glow = exp(-r * r * 2.5) * 0.35 * smoothstep(1.0, 0.8, r);
	vec3 c = edge.rgb * (rim + blade + glow) + core.rgb * (hub * 1.6 + blade * 0.5 + rim * 0.3);
	ALBEDO = c * (1.4 + hot * 0.8) * fade;
}
"""

static var _shader: Shader

## What the last sync showed (tests read them): the discs drawn, those coming back, the look; the
## afterimages drawn (none at Low, V47), the catch flashes playing and caught since the view began.
var discs := 0
var returning := 0
var look := &"default"
var ghosts := 0
var catches := 0
var caught := 0
## The lightning rings drawn now (the tests read it).
var arcs := 0

## The pack effects (found through the parent, or set directly: tests, the shot tool) and the rings held
## on the discs, by projectile id.
var pack_fx: PackFx = null:
	set(v):
		pack_fx = v
		ring_hold.pack = v if PACK_RING else null
var ring_hold := FormPackHold.new()
var _nodes: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _ghosts: Array[MeshInstance3D] = []
var _ghost_mats: Array[ShaderMaterial] = []
## v0.9.0 VX V48: each disc drawn in fixed buffers (no Dictionary or slice a disc a sync): its place, coming back, its
## afterimages' count and places (GHOSTS a disc), its id.
var _pos: Array[Vector2] = []
var _back: Array[bool] = []
var _ghost_n: PackedInt32Array = PackedInt32Array()
var _ghost_pos: Array[Vector2] = []
var _ids: PackedInt32Array = PackedInt32Array()
## Past positions by projectile id (the afterimages, nearest first), updated in place; whether each was coming back.
var _trail := {}
var _was_back := {}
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
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_make_arcs()
	_ghost_pos.resize(DISCS_MAX * GHOSTS)
	for k in DISCS_MAX:
		var n := _node(plane)
		_nodes.append(n)
		_mats.append(n.material_override as ShaderMaterial)
		for g in GHOSTS:
			var h := _node(plane)
			_ghosts.append(h)
			_ghost_mats.append(h.material_override as ShaderMaterial)


## The pool of lightning rings (one shared material, the Lance's ring look).
func _make_arcs() -> void:
	var flat := PlaneMesh.new()
	flat.size = Vector2(2.0, 2.0)
	var shader := Shader.new()
	shader.code = BombView.RING_SHADER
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


func _node(mesh: Mesh) -> MeshInstance3D:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = DISC_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


## Each tick: the discs in flight, their afterimages, the spin; a disc that came back to the hand flashes.
func sync(reader: WorldReader) -> void:
	_tick = float(reader.tick())
	_spin = _tick * SPIN
	_hero = reader.player_pos()
	var changed := _form.refresh(reader)
	look = _form.look
	if pack_fx == null and PACK_RING:
		pack_fx = GapPack.pack_of(self)
	var low := ViewPrefs.effects_density == "low"  # Low drops the afterimages
	_pos.clear()
	_back.clear()
	_ghost_n.clear()
	var previous_ids := _ids
	_ids = PackedInt32Array()
	_seen.clear()
	returning = 0
	ghosts = 0
	for i in LatchedReader.shots(reader, LatchedReader.KIND_DISC):
		var id := reader.projectile_id(i)
		var p := reader.projectile_pos(i)
		_seen[id] = true
		var past: Array = _trail.get(id, [])
		if past.is_empty():
			_trail[id] = past
		var back := reader.disc_coming_back(i)
		_was_back[id] = back
		if _pos.size() < DISCS_MAX:
			var k := _pos.size()
			_pos.append(p)
			_back.append(back)
			_ids.append(id)
			returning += 1 if back else 0
			var gn := 0 if low else mini(GHOSTS, past.size())
			_ghost_n.append(gn)
			for g in gn:
				_ghost_pos[k * GHOSTS + g] = past[g]
			ghosts += gn
		past.push_front(p)
		if past.size() > GHOSTS:
			past.pop_back()
	_drop_gone()
	_place_arcs(reader)
	discs = _pos.size()
	if previous_ids.is_empty() != (discs == 0):
		set_process(discs > 0)
	for k in DISCS_MAX:
		var on := k < discs
		_nodes[k].visible = on
		for g in GHOSTS:
			_ghosts[k * GHOSTS + g].visible = on and g < _ghost_n[k]
		if changed:
			_colour(k)
		if on:
			_mats[k].set_shader_parameter(&"hot", 1.0 if _back[k] else 0.0)
	_place()
	for k in discs:
		var fresh := k >= previous_ids.size() or previous_ids[k] != _ids[k]
		LatchedReader.seed_shot(_nodes[k], reader as LatchedReader, _ids[k], _pos[k], fresh)
	_pack_rings()


func _colour(k: int) -> void:
	_mats[k].set_shader_parameter(&"core", _form.core)
	_mats[k].set_shader_parameter(&"edge", _form.edge)
	for g in GHOSTS:
		var m := _ghost_mats[k * GHOSTS + g]
		m.set_shader_parameter(&"core", _form.core)
		m.set_shader_parameter(&"edge", _form.edge)
		m.set_shader_parameter(&"fade", GHOST_FADE[g])


## The discs that left since the last sync: one coming back that left within CATCH_M of the hero was caught.
func _drop_gone() -> void:
	for id: int in _trail.keys():
		if _seen.has(id):
			continue
		var past: Array = _trail[id]
		if bool(_was_back.get(id, false)) and not past.is_empty():
			if (past[0] as Vector2).distance_to(_hero) < CATCH_M:
				caught += 1
				_catches.append([_hero, _tick])
		_trail.erase(id)
		_was_back.erase(id)
	while _catches.size() > CATCHES_MAX:
		_catches.pop_front()
	while not _catches.is_empty() and _tick - float(_catches[0][1]) >= CATCH_TICKS:
		_catches.pop_front()
	catches = _catches.size()


func _process(delta: float) -> void:
	if discs > 0:
		_spin += delta * 60.0 * SPIN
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


func _ring_xf(k: int) -> Transform3D:
	var s := -_spin if _back[k] else _spin
	var basis := Basis(Vector3.UP, s).scaled(Vector3.ONE * SIZE * RING_PER_M)
	return Transform3D(basis, SimPlane.to_3d(_pos[k], HEIGHT + RING_LIFT))


func _place(moved: bool = true) -> void:
	for k in discs:
		var s := -_spin if _back[k] else _spin
		if moved:
			_nodes[k].transform = _at(_pos[k], 1.0)
		_mats[k].set_shader_parameter(&"spin", s)
		for g in _ghost_n[k]:
			if moved:
				_ghosts[k * GHOSTS + g].transform = _at(_ghost_pos[k * GHOSTS + g], 0.92 - 0.06 * g)
			_ghost_mats[k * GHOSTS + g].set_shader_parameter(&"spin", s - 0.4 * (g + 1))


static func _at(p: Vector2, scale: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SIZE * scale), SimPlane.to_3d(p, HEIGHT))


## The effects layer's drawer (WorldViewRoot appends it): V25 the rim sheds its element's accent (1-2 pieces a disc a
## frame: embers, an arc between two blades, frost shards and glints, drips), V26 the catch flash at the hero's hand.
func draw_fx(layer: VfxCore) -> void:
	var now := layer.now()
	if _form.kind != &"":
		for k in discs:
			var a := _spin * (-1.0 if _back[k] else 1.0) + float(_ids[k])
			var rim := Vector3(cos(a), 0.0, sin(a)) * SIZE * 0.42
			var at := SimPlane.to_3d(_pos[k], HEIGHT) + rim
			var tangent := Vector3(-sin(a), 0.0, cos(a))
			HeroFx.accent(layer, _form.kind, _form.element, at, tangent, _ids[k] * 11 + 3, 0.8)
	for k in _catches.size():
		var u := clampf((now - float(_catches[k][1])) / CATCH_TICKS, 0.0, 1.0)
		var hand := SimPlane.to_3d(_catches[k][0], HEIGHT)
		HeroFx.flash(layer, hand, _form.core, _form.edge, u, 0.9, 5501 + k * 7, 4, true)
