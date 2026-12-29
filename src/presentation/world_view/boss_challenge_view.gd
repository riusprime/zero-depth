class_name BossChallengeView
extends Node3D
## The boss challenge's own visuals (PLAN v0.3.0 BX; owner lines L17, L20), read through WorldReader only (EI-07):
## - the closing arena: the band that hurts now (a solid hazard strip along the walls) and, while the next step is
##   marked, its outline with a fill that grows with the warning, from WorldReader.boss_arena_band (the same shape
##   BossChallenge.resolve_arena hits with);
## - the vortex of a pull (a telegraph whose move is MOVE_PULL): spiral arms turning inward out to its reach;
## - enemies dissolving as the boss is summoned (ENEMY_DISSOLVED): a column of motes rising from where each stood and
##   a ring that fades;
## - v0.5.5 DS a phase gate (WorldReader.boss_gate_permille): a violet shell around the boss that swells as the
##   transition runs (it can't be hurt meanwhile), and a ground ring as wide as the adds' ring.
## Meshes are rebuilt each tick (ImmediateMesh) with kept materials; only colours change. Nothing here feeds back.

const Y := 0.04
const EDGE := 0.08
const VORTEX_ARMS := 5
const VORTEX_STEPS := 24
## Motes per dissolving enemy.
const MOTES := 10
const BAND_COLOR := Color("#FF5A2A")
## A pale gold, kept off the hero's cyan: the ring and motes read as the boss's summoning, not the player's.
const DISSOLVE_COLOR := Color("#F2CF8A")
const GATE_COLOR := Color("#B48CFF")

const DISSOLVE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float elapsed;
uniform vec3 gold : source_color;
varying float strength;
void vertex() {
	float t = clamp((elapsed - INSTANCE_CUSTOM.y) / 0.75, 0.0, 1.0);
	float life = 1.0 - t;
	if (INSTANCE_CUSTOM.z > 0.5) {
		VERTEX.xz *= 2.4 - 1.4 * life * life;
		VERTEX.y *= life;
		strength = 0.65 * life * life;
	} else {
		VERTEX *= life;
		VERTEX.y += (0.9 + INSTANCE_CUSTOM.x * 1.05) * t;
		strength = 1.35 * life;
	}
}
void fragment() {
	ALBEDO = gold;
	ALPHA = strength;
}
"""

var actors: ActorViews
var band_mesh := MeshInstance3D.new()
var warn_mesh := MeshInstance3D.new()
var vortex_mesh := MeshInstance3D.new()
## The phase gate's shell and ground ring (hidden outside a gate).
var gate_shell := MeshInstance3D.new()
var gate_ring := MeshInstance3D.new()
var _gate_mat := StandardMaterial3D.new()
var _gate_ring_mat := StandardMaterial3D.new()
var _gate_at := Vector3.ZERO
var _gate_radius := 0.0
var _gate_p := -1.0
var _band_mat := StandardMaterial3D.new()
var _warn_fill_mat := StandardMaterial3D.new()
var _warn_edge_mat := StandardMaterial3D.new()
var _vortex_mat := StandardMaterial3D.new()
var _pending: Array[Vector3] = []
var _sent := 0
var _elapsed := 0.0
var _last_birth := 0.0
var _material := ShaderMaterial.new()
var _motes: MultiMesh
var _rings: MultiMesh
var _last_seq := 0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _band := {}
var _vortices: Array = []
var _dissolved := 0


func _init() -> void:
	name = "BossChallengeView"
	_rng.seed = 7  # cosmetic only (EI-05)
	for m: StandardMaterial3D in [
		_band_mat, _warn_fill_mat, _warn_edge_mat, _vortex_mat, _gate_mat, _gate_ring_mat
	]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_band_mat.albedo_color = Color(BAND_COLOR, 0.55)
	_warn_fill_mat.albedo_color = Color(BAND_COLOR, 0.22)
	_warn_edge_mat.albedo_color = Color(BAND_COLOR, 0.95)
	_vortex_mat.albedo_color = Color(ThemePalette.color(&"telegraph_hostile"), 0.8)
	_make_dissolve()
	for mi: MeshInstance3D in [band_mesh, warn_mesh, vortex_mesh]:
		mi.mesh = ImmediateMesh.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	band_mesh.name = "Band"
	_gate_mat.albedo_color = Color(GATE_COLOR, 0.28)
	_gate_ring_mat.albedo_color = Color(GATE_COLOR, 0.7)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	gate_shell.mesh = sphere
	gate_shell.material_override = _gate_mat
	gate_shell.name = "GateShell"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.0
	gate_ring.mesh = torus
	gate_ring.material_override = _gate_ring_mat
	gate_ring.name = "GateRing"
	for mi: MeshInstance3D in [gate_shell, gate_ring]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
	warn_mesh.name = "BandWarning"
	vortex_mesh.name = "Vortex"


func sync(reader: WorldReader) -> void:
	_band = reader.boss_arena_band()
	_vortices.clear()
	_gate_p = -1.0
	for i in reader.boss_indices():
		if reader.boss_in_gate(i):  # v0.5.5 DS
			_gate_p = reader.boss_gate_permille(i) / 1000.0
			_gate_at = SimPlane.to_3d(reader.actor_pos(i))
			_gate_radius = reader.actor_radius(i)
		var tg := reader.telegraph(i)
		if not tg.is_empty() and tg.get("move", -1) == WorldReader.MOVE_PULL:
			_vortices.append([tg["center"], float(tg["pull_m"]), float(tg["progress"]) / 1000.0])
	var wave: Array[SimEvent] = []
	for e in reader.events_since(_last_seq):
		_last_seq = e.seq
		if e.kind == SimEvent.Kind.ENEMY_DISSOLVED:
			wave.append(e)
	if not wave.is_empty():
		_begin_wave(wave, reader.player_pos())
	_draw_band()


## The band showing now: {} or the reader's dictionary (tests).
func band() -> Dictionary:
	return _band


## 0..1: the phase gate shown now, or -1 when none (tests).
func gate_progress() -> float:
	return _gate_p if gate_shell.visible else -1.0


## How many vortices are drawn (tests).
func vortex_count() -> int:
	return _vortices.size()


## How many enemies have dissolved on screen so far (tests).
func dissolved_count() -> int:
	return _dissolved


func _process(delta: float) -> void:
	_t += delta
	_draw_vortices()
	_draw_gate()
	if _pending.is_empty():
		return
	_elapsed += delta
	# Spread uploads over at most ten frames at normal speed. The shader
	# animates every released particle from a single clock.
	_emit_wave()
	_material.set_shader_parameter("elapsed", _elapsed)
	if _elapsed >= _last_birth + 0.75 and _sent == _pending.size():
		_pending.clear()
		_motes.visible_instance_count = 0
		_rings.visible_instance_count = 0


func _make_dissolve() -> void:
	_material.shader = FxTextures.shader(DISSOLVE_SHADER)
	_material.set_shader_parameter("gold", DISSOLVE_COLOR)
	var mote := BoxMesh.new()
	mote.size = Vector3.ONE * 0.12
	_motes = _make_batch(mote)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.45
	torus.outer_radius = 0.55
	torus.rings = 20
	torus.ring_segments = 6
	_rings = _make_batch(torus)


func _make_batch(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 3.0
	add_child(node)
	return mm


func _begin_wave(events: Array[SimEvent], hero: Vector2) -> void:
	_dissolved += events.size()
	events.sort_custom(
		func(a: SimEvent, b: SimEvent) -> bool:
			return a.pos.distance_squared_to(hero) < b.pos.distance_squared_to(hero)
	)
	_pending.clear()
	for e in events:
		if actors != null and actors.batch != null:
			actors.batch.retirement.hide(actors.batch, e.target_id)
		var p := SimPlane.to_3d(e.pos)
		if actors == null or actors.cull == null or actors.cull.shows(p, 4.0):
			_pending.append(p)
	_sent = 0
	_elapsed = 0.0
	_material.set_shader_parameter("elapsed", 0.0)
	_motes.visible_instance_count = 0
	_rings.visible_instance_count = 0
	if _rings.instance_count < _pending.size():
		_rings.instance_count = _pending.size()
		_motes.instance_count = _pending.size() * MOTES
	_emit_wave()


func _emit_wave() -> void:
	if _sent >= _pending.size():
		return
	var per_frame := maxi(8, ceili(_pending.size() * 0.1))
	var stop := mini(_sent + per_frame, _pending.size())
	_last_birth = _elapsed
	for i in range(_sent, stop):
		var pos := _pending[i]
		_rings.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos + Vector3.UP * Y))
		_rings.set_instance_custom_data(i, Color(0, _elapsed, 1))
		for k in MOTES:
			var idx := i * MOTES + k
			var offset := Vector3(
				_rng.randf_range(-0.35, 0.35),
				_rng.randf_range(0.1, 1.0),
				_rng.randf_range(-0.35, 0.35)
			)
			_motes.set_instance_transform(idx, Transform3D(Basis.IDENTITY, pos + offset))
			_motes.set_instance_custom_data(idx, Color(_rng.randf(), _elapsed, 0))
	_sent = stop
	_motes.visible_instance_count = stop * MOTES
	_rings.visible_instance_count = stop


## The phase gate: the shell swells and pulses around the boss; the ring marks where the adds rise.
func _draw_gate() -> void:
	var on := _gate_p >= 0.0
	gate_shell.visible = on
	gate_ring.visible = on
	if not on:
		return
	var pulse := 1.0 + 0.06 * sin(_t * 18.0)
	var r := (_gate_radius + 0.4 + 0.5 * _gate_p) * pulse
	gate_shell.position = _gate_at + Vector3(0, _gate_radius * 0.8, 0)
	gate_shell.scale = Vector3.ONE * r
	gate_ring.position = _gate_at + Vector3(0, Y, 0)
	gate_ring.scale = Vector3.ONE * WorldReader.GATE_ADD_RING_M
	_gate_mat.albedo_color = Color(GATE_COLOR, 0.2 + 0.15 * (1.0 - _gate_p))


func _draw_band() -> void:
	var fill: ImmediateMesh = band_mesh.mesh
	var warn: ImmediateMesh = warn_mesh.mesh
	# An empty mesh is left alone: clearing it still has the renderer update every instance of it
	if fill.get_surface_count() > 0:
		fill.clear_surfaces()
	if warn.get_surface_count() > 0:
		warn.clear_surfaces()
	if _band.is_empty():
		return
	var arena: Rect2 = _band["arena"]
	var depth: Vector2 = _band["depth"]
	var bt := []
	_strips(bt, arena, depth)
	_emit(fill, bt, _band_mat)
	if int(_band["warn"]) < 0:
		return
	var next: Vector2 = _band["next"]
	var p := float(_band["warn"]) / 1000.0
	var wt := []
	_strips(wt, arena, depth + (next - depth) * p)
	_emit(warn, wt, _warn_fill_mat)
	var et := []
	var inner := Rect2(arena.position + next, arena.size - next * 2.0)
	_outline(et, inner)
	_emit(warn, et, _warn_edge_mat)


## The band `depth` deep inside `arena` (per axis), as triangles: two strips along x's ends, two along y's.
func _strips(out: Array, arena: Rect2, depth: Vector2) -> void:
	var a := arena.position
	var b := arena.end
	if depth.x > 0.0:
		_quad(out, a, Vector2(a.x + depth.x, a.y), Vector2(a.x + depth.x, b.y), Vector2(a.x, b.y))
		_quad(out, Vector2(b.x - depth.x, a.y), Vector2(b.x, a.y), b, Vector2(b.x - depth.x, b.y))
	if depth.y > 0.0:
		_quad(out, a, Vector2(b.x, a.y), Vector2(b.x, a.y + depth.y), Vector2(a.x, a.y + depth.y))
		_quad(out, Vector2(a.x, b.y - depth.y), Vector2(b.x, b.y - depth.y), b, Vector2(a.x, b.y))


func _outline(out: Array, r: Rect2) -> void:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		var p: Vector2 = c[k]
		var q: Vector2 = c[(k + 1) % 4]
		var d := (q - p).normalized()
		var side := Vector2(-d.y, d.x) * EDGE * 0.5
		_quad(out, p - side, q - side, q + side, p + side)


func _draw_vortices() -> void:
	var im: ImmediateMesh = vortex_mesh.mesh
	if im.get_surface_count() > 0:
		im.clear_surfaces()
	var pts := []
	for v: Array in _vortices:
		var c: Vector2 = v[0]
		var reach: float = v[1]
		var turn := -_t * 2.4
		for arm in VORTEX_ARMS:
			var base := TAU * arm / VORTEX_ARMS + turn
			for k in VORTEX_STEPS:
				var f0 := float(k) / VORTEX_STEPS
				var f1 := float(k + 1) / VORTEX_STEPS
				var p0 := _spiral(c, reach, base, f0)
				var p1 := _spiral(c, reach, base, f1)
				var d := (p1 - p0).normalized()
				var w := 0.08 + 0.16 * (1.0 - f0)
				var side := Vector2(-d.y, d.x) * w
				_quad(pts, p0 - side, p1 - side, p1 + side, p0 + side)
	_emit(im, pts, _vortex_mat)


## A point on a vortex arm: f = 0 at the rim, 1 at the centre, curling a third of a turn inward.
func _spiral(c: Vector2, reach: float, base: float, f: float) -> Vector2:
	var r := reach * (1.0 - f) + 0.4 * f
	var a := base + f * TAU * 0.35
	return c + Vector2(cos(a), sin(a)) * r


func _quad(out: Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	out.append_array([a, b, c, a, c, d])


func _emit(im: ImmediateMesh, pts: Array, mat: Material) -> void:
	if pts.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for q: Vector2 in pts:
		im.surface_set_normal(Vector3.UP)
		im.surface_add_vertex(SimPlane.to_3d(q, Y))
	im.surface_end()
