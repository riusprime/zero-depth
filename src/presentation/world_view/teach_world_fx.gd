class_name TeachWorldFx
extends Node3D
## The wordless cues' marks in the world (TeachCues drives them): a soft ring at the vent blast's radius that pulses
## around the hero, a short trail of ghosts along a dash, and a brief ripple on the hero. All faint and short, drawn
## flat on the floor or as pale shapes that fade, so none covers the fight. Looks only (EI-07); the clock is the
## screen's.
## Reduced motion: the ring glows steady (no pulsing) and the ripple does not grow.

## One pulse of the ring (s) and how many play.
const PULSE_S := 0.9
const PULSES := 3
## The ring's brightest alpha, and its steady alpha with reduced motion.
const RING_ALPHA := 0.34
const STEADY_ALPHA := 0.2
const STEADY_S := 1.8
const RING_Y := 0.12
## The ghosts: how many at most, how long each takes to fade (s), their brightest alpha.
const GHOSTS := 5
const GHOST_S := 0.55
const GHOST_ALPHA := 0.26
const RIPPLE_S := 0.32
const RIPPLE_ALPHA := 0.45

var _glow_template := HeatVisuals.make_glow_template()
## Ghosts are plain alpha (not added), so overlapping ones do not pile up into a bright streak.
var _ghost_template := HeatVisuals._make_fx_template()
var _ring := _make_ring()
var _capsule := _make_capsule()
var _ring_node := MeshInstance3D.new()
var _ring_mat: StandardMaterial3D
var _ring_t := -1.0
var _ring_len := 0.0
var _ring_reduced := false
var _ripple_node := MeshInstance3D.new()
var _ripple_mat: StandardMaterial3D
var _ripple_t := -1.0
var _ripple_reduced := false
## Live ghosts: [node, material, seconds left, brightest alpha].
var _ghosts: Array = []


func _init() -> void:
	name = "TeachWorldFx"
	_ring_mat = _glow_template.duplicate() as StandardMaterial3D
	_ring_node.mesh = _ring
	_ring_node.material_override = _ring_mat
	_ripple_mat = _glow_template.duplicate() as StandardMaterial3D
	_ripple_node.mesh = _ring
	_ripple_node.material_override = _ripple_mat
	for n: MeshInstance3D in [_ring_node, _ripple_node]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		n.visible = false
		add_child(n)


## The ring starts (or restarts) at `radius` m around the hero.
func start_ring(radius: float, reduced: bool) -> void:
	_ring_node.scale = Vector3(radius, 0.3, radius)
	_ring_mat.albedo_color = Color(HudStyle.A_HEAT, 0.0)
	_ring_reduced = reduced
	_ring_len = STEADY_S if reduced else PULSE_S * PULSES
	_ring_t = 0.0
	_ring_node.visible = true


func stop_ring() -> void:
	_ring_t = -1.0
	_ring_node.visible = false


## The ring follows the hero (`at`, sim metres).
func follow(at: Vector2) -> void:
	_ring_node.position = SimPlane.to_3d(at, RING_Y)


## A faint ripple on the hero where they are now.
func ripple(at: Vector2, reduced: bool) -> void:
	_ripple_node.position = SimPlane.to_3d(at, RING_Y + 0.02)
	_ripple_mat.albedo_color = Color(HudStyle.A_ACCENT, 0.0)
	_ripple_reduced = reduced
	_ripple_t = 0.0
	_ripple_node.visible = true


## Ghosts of the hero along `path` (sim metres, in order), at most GHOSTS of them, the older ones fainter.
func ghost_trail(path: PackedVector2Array) -> void:
	var n := mini(GHOSTS, path.size())
	for k in n:
		var idx := roundi(float(k) * (path.size() - 1) / float(n - 1)) if n > 1 else 0
		var alpha := GHOST_ALPHA * float(k + 1) / float(n)
		var node := MeshInstance3D.new()
		node.mesh = _capsule
		node.position = SimPlane.to_3d(path[idx], 0.45)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var m := _ghost_template.duplicate() as StandardMaterial3D
		m.albedo_color = Color(HudStyle.A_ACCENT, alpha)
		node.material_override = m
		add_child(node)
		_ghosts.append([node, m, GHOST_S, alpha])


func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	if _ring_t >= 0.0:
		_ring_t += dt
		if _ring_t >= _ring_len:
			stop_ring()
		else:
			_ring_mat.albedo_color.a = ring_alpha(_ring_t, _ring_reduced)
	if _ripple_t >= 0.0:
		_ripple_t += dt
		if _ripple_t >= RIPPLE_S:
			_ripple_t = -1.0
			_ripple_node.visible = false
		else:
			var u := _ripple_t / RIPPLE_S
			_ripple_mat.albedo_color.a = RIPPLE_ALPHA * sin(PI * u)
			var r := 0.8 if _ripple_reduced else lerpf(0.5, 1.0, u)
			_ripple_node.scale = Vector3(r, 0.3, r)
	for k in range(_ghosts.size() - 1, -1, -1):
		var g: Array = _ghosts[k]
		g[2] -= dt
		if g[2] <= 0.0:
			(g[0] as Node3D).queue_free()
			_ghosts.remove_at(k)
		else:
			(g[1] as StandardMaterial3D).albedo_color.a = float(g[3]) * g[2] / GHOST_S


## The ring's alpha `t` s in: pulses that rise and fall, or with reduced motion one steady glow that fades in and out.
static func ring_alpha(t: float, reduced: bool) -> float:
	if reduced:
		return STEADY_ALPHA * sin(PI * clampf(t / STEADY_S, 0.0, 1.0))
	return RING_ALPHA * sin(PI * fmod(t, PULSE_S) / PULSE_S)


func ring_live() -> bool:
	return _ring_t >= 0.0


## The radius the ring was set to (m), 0 when none.
func ring_radius() -> float:
	return _ring_node.scale.x if _ring_node.visible else 0.0


func ghost_count() -> int:
	return _ghosts.size()


func ripple_live() -> bool:
	return _ripple_t >= 0.0


## A thin band (the blast's own ring is wider).
static func _make_ring() -> TorusMesh:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.0
	return torus


static func _make_capsule() -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = 0.22
	c.height = 0.9
	c.radial_segments = 12
	c.rings = 4
	return c
