class_name LaserView
extends Node3D
## Laser lances follow the simulation's trace, including Homing and Ricochet.
## The beam, muzzle and impact share one draw per path. Echo's advance warning
## stays a pale ribbon, with Ring and Mine drawn by the pooled effects layer.

const GHOSTS_MAX := 16
const RING_COLOUR_MUL := 1.6
const HEIGHT := SimPlane.CORE_HEIGHT
const TILES_PER_M := 0.6
const JOIN_M := 0.08

const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D strip : source_color, repeat_enable, filter_linear;
uniform vec4 core : source_color = vec4(1.0);
uniform vec4 edge : source_color = vec4(0.3, 0.6, 1.0, 1.0);
uniform vec4 deep : source_color = vec4(0.1, 0.3, 0.8, 1.0);
uniform float length_m = 1.0;
uniform float tiles = 0.6;
uniform float scroll = 2.0;
uniform float energy = 1.7;
uniform float core_frac = 1.0;
uniform float glow = 0.0;
void fragment() {
	// v0.10.5 W3-O8: the strip draws in the ribbon's middle core_frac (the core), a soft halo fills the rest.
	float y = (UV.y - 0.5) / core_frac + 0.5;
	float inside = step(0.0, y) * step(y, 1.0);
	vec2 uv = vec2(UV.x * length_m * tiles - TIME * scroll, clamp(y, 0.0, 1.0));
	vec4 t = texture(strip, uv) * inside;
	float ends = smoothstep(0.0, 0.04, UV.x) * smoothstep(1.0, 0.97, UV.x);
	// v0.9.0 VX: three tones, the outer glow in the element's deep tone, the body its colour, the centre white-hot.
	vec3 body = mix(deep.rgb, edge.rgb, smoothstep(0.0, 0.35, t.r));
	vec3 col = mix(body, core.rgb, smoothstep(0.35, 1.0, t.r)) * t.a * energy * ends;
	float halo = exp(-pow((UV.y - 0.5) * 2.0, 2.0) * 3.0) * glow;
	ALBEDO = col + mix(deep.rgb, edge.rgb, 0.6) * halo * energy * ends;
}
"""
static var _shaders := {}

## What the last sync showed (tests read them): the beams drawn, their look, and the impacts.
var shown := 0
var look := &"default"
var impacts := 0
## The points of the drawn beams' centre lines (more than 2 a beam: a curve).
var points_shown := 0
## LaserWeight: the start flash now (0..1) and the ribbons' width factor now (the tests read them).
var flash_now := 0.0
var width_now := 1.0
## The share of the lance drawn out now and its glow (LaserWeight.lance_drawn, lance_fade).
var drawn_now := 1.0
var fade_now := 1.0
## The pack tubes (one a lance path) and how many the last draw laid.
var tubes: Array[LaserPackTube] = []
var tubes_shown := 0
## What the last sync showed of the cards' extras (tests read them): ghost ribbons, rings, mines.
var ghosts_shown := 0
var rings_shown := 0
var mines_shown := 0
## WorldViewRoot provides the pack before shader warm-up.
var pack_fx: PackFx:
	set(v):
		pack_fx = v
		if v != null and tubes.is_empty():
			_grow(1)
			tubes[0].trace(PackedVector2Array([Vector2.ZERO, Vector2(0.1, 0)]))
			tubes[0].lay(1, 1, 1, 0.18, 1, 0.5, 0.5)
			tubes[0].visible = false

var _rested := false
var _ghost_ribbons: Array[MeshInstance3D] = []
var _ghost_mat: Array[ShaderMaterial] = []
var _ghosts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _mines: Array[Dictionary] = []
var _quad: QuadMesh
var _beams: Array[Dictionary] = []
var _look_set := &""
var _form := FormLook.new()
var _tick := 0.0
var _fire_start := 0.0
## The lance's age at the last sync (ticks since its shot), its glow ticks, and the seconds since.
var _age := 0.0
var _glow_ticks := 30.0
var _since := 0.0
## The frame the lances were last placed in (sync and _process both land in a frame; once is enough).
var _placed_frame := -1


func _init() -> void:
	name = "LaserView"
	_quad = QuadMesh.new()
	_quad.size = Vector2.ONE


func _grow(n: int) -> void:
	while tubes.size() < n:
		var tube := LaserPackTube.new()
		add_child(tube)
		tube.style(_form)
		tubes.append(tube)


func _grow_ghosts(n: int) -> void:
	while _ghost_ribbons.size() < mini(n, GHOSTS_MAX):
		var bm := ShaderMaterial.new()
		bm.shader = _shader(BEAM_SHADER)
		var r := MeshInstance3D.new()
		r.mesh = _quad
		r.material_override = bm
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.visible = false
		add_child(r)
		_ghost_ribbons.append(r)
		_ghost_mat.append(bm)
		if _look_set != &"":
			_style_ghost(_ghost_ribbons.size() - 1)


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


## Each tick: the beams now and their look (v0.9.0 VX V48: read again only when the build changes).
func sync(reader: WorldReader) -> void:
	var read := reader.beams()
	var ghosts := reader.laser_ghosts()
	var mines := reader.laser_mines()
	var none := read.is_empty() and ghosts.is_empty() and mines.is_empty()
	if none and _rested:
		_tick = float(reader.tick())
		_since = 0.0
		width_now = LaserWeight.width_mul(_tick, 0.0)
		return
	_rested = none
	_beams = []
	_rings = []
	for b in read:
		if b.has("circle"):
			_rings.append(b)
		else:
			_beams.append(b)
	_beams = _join(_beams)
	_tick = float(reader.tick())
	_since = 0.0
	if not _beams.is_empty():
		_age = float(_beams[0].get("age", 0))
		_glow_ticks = float(_beams[0].get("glow", 30))
	if _beams.size() > 0 and shown == 0:
		_fire_start = _tick  # W3-O8: a firing starts (the flash)
	_ghosts = ghosts
	_mines = mines
	ghosts_shown = mini(_ghosts.size(), GHOSTS_MAX)
	rings_shown = _rings.size()
	mines_shown = _mines.size()
	var d := reader.attack_digest() + String(ElementLooks.energy_style)
	if not _form.read_once or d != _form.digest:
		_form.read_once = true
		_form.digest = d
		_form.set_elements(reader.beam_elements())
		look = _form.look
		_look_set = look
		for tube in tubes:
			tube.style(_form)
		for k in _ghost_ribbons.size():
			_style_ghost(k)
	shown = _beams.size()
	points_shown = 0
	var lanes := 0
	for b in _beams:
		points_shown += (b["pts"] as PackedVector2Array).size()
		if b.chain:
			lanes += 1
	var crowd := clampf((lanes - 1) / 6.0, 0.0, 1.0)
	_grow(shown)
	_grow_ghosts(ghosts_shown)
	impacts = 0
	for k in shown:
		tubes[k].trace(_beams[k]["pts"], _beams[k].radii)
		tubes[k].converge(crowd if _beams[k].chain else 0.0)
		if _hit(_beams[k]):
			impacts += 1
	for k in range(shown, tubes.size()):
		tubes[k].visible = false
	for k in _ghost_ribbons.size():
		_ghost_ribbons[k].visible = k < ghosts_shown
	flash_now = LaserWeight.flash(_tick - _fire_start) if shown > 0 else 0.0
	width_now = LaserWeight.width_mul(_tick, flash_now)
	tubes_shown = shown
	if shown > 0 or ghosts_shown > 0:
		_place_ribbons()


func _process(delta: float) -> void:
	_since += delta
	if (shown > 0 or ghosts_shown > 0) and _placed_frame != Engine.get_process_frames():
		_place_ribbons()


func _place_ribbons() -> void:
	_placed_frame = Engine.get_process_frames()
	var age := _age + _since * 60.0
	drawn_now = LaserWeight.lance_drawn(age)
	fade_now = LaserWeight.lance_fade(age, _glow_ticks)
	var grow := 1.0 + 0.55 * flash_now
	for k in shown:
		var b := _beams[k]
		var radius := beam_half_width(b)
		if radius <= 0.0:
			radius = BeamLooks.width(look) * 0.5 * float(b.get("wmul", 1000)) / 1000.0
		# The simulation has already clipped an advancing or retracting front.
		var front := bool(b.get("front", false))
		var back := bool(b.get("returning", false))
		var drawn := 1.0 if front else drawn_now
		var muzzle := 0.76 * grow if k == 0 and not back else 0.0
		var tip := 0.40 + 0.18 * (1.0 - drawn)
		if _hit(b):
			tip = 0.62 * LaserWeight.IMPACT_MUL
		# A final reversed slice must not linger at the muzzle for half a second.
		var fade := 1.0 - smoothstep(1.0, 4.0, age) if back else fade_now
		tubes[k].lay(drawn, fade, age, radius, width_now, muzzle, 0.56 if back else tip)
	if ghosts_shown == 0:
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var view := Vector3(0, 1, 1).normalized() if cam == null else cam.global_transform.basis.z
	var w := BeamLooks.width(look)
	for k in ghosts_shown:
		var g: Dictionary = _ghosts[k]
		_lay(_ghost_ribbons[k], _ghost_mat[k], g["from"], g["to"], w * 0.8, view)
		_ghost_mat[k].set_shader_parameter(
			&"energy", 1.2 * float(g["left"]) / maxf(1.0, float(g["total"]))
		)


## Whether beam `b` ends on something (an enemy or a wall): it has an impact.
static func _hit(b: Dictionary) -> bool:
	var hits: PackedInt32Array = b["hits"]
	return bool(b.get("impact", hits.size() > 0 or bool(b["wall"])))


## The visible half-width before the extra actor margin (m; WorldReader.beams' r, 0 when not given).
static func beam_half_width(b: Dictionary) -> float:
	return float(b.get("r", 0.0))


## The beams as drawn: each lane's chain of main legs (Homing's curve, a Ricochet bounce) is one beam
## {pts (its centre line), from, to, hits, wall, impact, wmul}; the other beams stay as they are (pts: their
## two ends). The hits and the impact are the chain's last leg's; every point is a point of the sim's own trace.
static func _join(beams: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in beams:
		var main := StringName(b.get("kind", &"main")) == &"main"
		var last: Dictionary = out.back() if not out.is_empty() else {}
		if (
			main
			and not last.is_empty()
			and bool(last.get("chain", false))
			and last.get("returning", false) == b.get("returning", false)
			and last.get("front", false) == b.get("front", false)
			and int(last.get("lane", 0)) == int(b.get("lane", 0))
			and (last["to"] as Vector2).distance_to(b["from"]) <= JOIN_M
		):
			var pts: PackedVector2Array = last["pts"]  # (a packed array is a copy: written back)
			pts.append(b["to"])
			last.radii.append(beam_half_width(b))
			last["pts"] = pts
			last["to"] = b["to"]
			last["hits"] = b["hits"]
			last["wall"] = b["wall"]
			last["impact"] = b.get(
				"impact", (b["hits"] as PackedInt32Array).size() > 0 or bool(b["wall"])
			)
			continue
		var d := b.duplicate()
		d["pts"] = PackedVector2Array([b["from"], b["to"]])
		d.radii = PackedFloat32Array([beam_half_width(b)])
		d["chain"] = main
		out.append(d)
	return out


## One ribbon from `p0` to `p1` (sim plane), `w` wide, facing the camera `view`.
func _lay(
	r: MeshInstance3D, mat: ShaderMaterial, p0: Vector2, p1: Vector2, w: float, view: Vector3
) -> void:
	var a := SimPlane.to_3d(p0, HEIGHT)
	var e := SimPlane.to_3d(p1, HEIGHT)
	var along := e - a
	var len := along.length()
	if len < 0.01:
		r.visible = false
		return
	var x := along / len
	var y := x.cross(view).normalized()
	if y.length_squared() < 0.5:
		y = Vector3.UP.cross(x).normalized()
	var n := x.cross(y).normalized()
	r.transform = Transform3D(Basis(x * len, y * w, n), (a + e) * 0.5)
	mat.set_shader_parameter(&"length_m", len)


## Ghost ribbon `k`: the look paler (colours mixed toward white).
func _style_ghost(k: int) -> void:
	var l := _look_set
	var bm := _ghost_mat[k]
	bm.set_shader_parameter(&"strip", BeamLooks.texture(l))
	bm.set_shader_parameter(&"core", Color.WHITE)
	bm.set_shader_parameter(&"edge", _form.edge.lerp(Color.WHITE, 0.55))
	bm.set_shader_parameter(&"deep", _form.glow.lerp(Color.WHITE, 0.4))
	bm.set_shader_parameter(&"scroll", BeamLooks.scroll(l))
	bm.set_shader_parameter(&"tiles", TILES_PER_M)


## VfxLayer's drawer (WorldViewRoot appends it): Ring's circle and the mines. nothing along the lance or at
## its hit; the element is its colour.
func draw_fx(layer: VfxCore) -> void:
	_draw_extras(layer)


## Ring's circle at the tip (the lightning ring's flat look, pulsing with the tick) and the mines on the floor (the Mine
## look: a flat ring, a spark in it); fog and edge masks are the pools' own.
func _draw_extras(layer: VfxCore) -> void:
	var now := layer.now()
	var col := _form.edge
	for b in _rings:
		var at := SimPlane.to_3d(b["to"], 0.05)
		var pulse := 0.9 + 0.1 * sin(now * 0.5)
		var c := Color(
			col.r * RING_COLOUR_MUL, col.g * RING_COLOUR_MUL, col.b * RING_COLOUR_MUL, 0.9
		)
		layer.flat_sprite(&"ring", at, float(b["circle"]) * 2.0 * pulse, c, 0, 0.0)
	for mn in _mines:
		var at := SimPlane.to_3d(mn["pos"], 0.05)
		var blink := 0.6 + 0.4 * absf(sin(now * 0.12))
		layer.flat_sprite(
			&"ring", at, 0.9, Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, blink), 0, 0.0
		)
		layer.sprite(
			&"spark",
			at + Vector3(0, 0.15, 0),
			0.25,
			Color(col.r * 2.0, col.g * 2.0, col.b * 2.0, blink),
			0,
			0.0
		)
