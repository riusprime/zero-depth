class_name VoidView
extends Node3D
## v0.9.0 VP (owner C §6.4: "The visual should communicate a moving gravitational anomaly, not a stationary vortex";
## PLAN C56): the Void form. Each Void shot in flight (WorldReader.void_shots) is a travelling lensing sphere:
## - a dark core (an unlit black sphere at the shot's height);
## - a camera-facing lens around it that bends the picture behind (the screen texture pulled toward the core, strongest
##   at the rim), with a tilted accretion disk and a thin violet ring; the optional `void_lens` PNG
##   (assets/textures/vfx/, white on transparent) adds texture to the rim;
## - swirling dust: a camera-facing disc of violet arms winding in and turning, and a short trail of fading dust puffs
##   behind it along its flight (so it reads as moving), plus a faint flat ring on the ground at its aura's reach.
## The enemies it pulls lean into it (ActorViews._lean, from WorldReader.void_leans). Pooled (VOIDS_MAX shots drawn,
## the rest skipped). Presentation only (EI-07): the sim decides where, how big and which way; the swirl's clock is the
## shader's.

const Burst := preload("void_burst.gd")
const VOIDS_MAX := 128
const DETAIL := 16
## Ring's lightning rings drawn at once, and the ring shader's phase that puts its band at ARC_FRONT of the
## quad's half-width (0.25 + 0.72 u), so a ring of radius r is drawn at r / ARC_FRONT.
const ARCS_MAX := 6
const ARC_U := 0.7
const ARC_FRONT := 0.754
const TRAIL := 3
## Keep ids in sync with void_elements.gdshaderinc. Zero is plain Void.
const ELEMENTS := [&"", &"ember", &"storm", &"frost", &"venom", &"bleed"]
const PULSE_TICKS := 10.0
const HEIGHT := SimPlane.CORE_HEIGHT
const CORE_SIZE := 0.42
const LENS_SIZE := 1.5
const VIOLET := Color("#8B55FF")
const RIM := Color("#D9C2FF")
## VFX_AUDIT.md V12, V14, V15, V47: the lens grows from a point over GROW_TICKS; a shot that ends collapses
## to a point with a flash over COLLAPSE_TICKS (COLLAPSE_MAX at once).
const GROW_TICKS := 6.0
const COLLAPSE_TICKS := 8.0
const COLLAPSE_MAX := 6
const RIM_TINT := 0.45
## VFX_PACK R7: the shot's body (the dark core, the dust disc and the trail puffs) is the pack's huge orb
## in the Void violet, and its collapse the pack's orb flash (the screen-distortion lens and the ground ring stay).
## False: the old body, for before/after shots. The orbs' scales per metre of the lens (LENS_SIZE).
## Off, with PACK_SPARKS below
## and GapPack.PACK_RIFT; the Void is its v0.9.5 self again (its lens, dark body, dust trail, collapse and ring).
const PACK_VOID := false
const BODY_PER_LENS := 0.35
const COLLAPSE_PER_LENS := 0.5
## VFX_PACK N5: violet sparks (the pack's orb flash, small) now and then along the dust trail, one every
## SPARK_EVERY ticks a shot (Effects density Medium and High: with the dust), SPARK_PER_LENS of the lens' size.
const PACK_SPARKS := false
const SPARK_ID := &"vx7_void_spark"
const SPARK_EVERY := 9
const SPARK_PER_LENS := 0.15
const SPARK_SIDE_M := 0.3
const TRAIL_GAP_M := 0.38
## - the body (core, lens, dust, trail) is sized by the shot's own aura against the plain Void's BASE_AURA_M (clamped
##   to SIZE_MIN..SIZE_MAX), so Split's minis (0.6 m) draw smaller than the void they came from;
## - a void that stands still (Split's minis, a held Mine: the sim reports no flight, its way reads as +x) draws no
##   dust trail and no trail accent: only a shot that moved since the last tick does;
## - the lens and the dust disc are drawn TO_CAMERA_M nearer the camera than the shot, so the enemies it pulls into
##   its middle (a held Mine's catch) no longer bury it;
## - a void collapses from the size it was drawn at (a mini that opened against a wall and ended a tick later: a
##   small pop, not a full-size black ball).
const BASE_AURA_M := 1.0
const SIZE_MIN := 0.5
const SIZE_MAX := 1.6
const TO_CAMERA_M := 1.2

const LENS_SHADER := preload("res://src/presentation/world_view/attack_forms/void_lens.gdshader")
const DUST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 arm_color : source_color = vec4(0.55, 0.33, 1.0, 1.0);
uniform float strength = 1.0;
uniform float orbit = 0.0;
uniform float billboard = 1.0;
uniform float motion = 1.0;
uniform float to_cam = 0.0;
void vertex() {
	if (billboard > 0.5) {
		float s = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s,
			INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
		MODELVIEW_MATRIX[3].z += to_cam;
	}
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// Light pulled into two tightening spirals. A bright crest travels
	// along each stream and disappears inside the lens.
	float angle = atan(p.y, p.x + 0.00001);
	float time = (billboard > 0.5 ? orbit : TIME) * motion;
	float phase = angle + 4.8 * r - 5.2 * time;
	float spiral = sin(phase);
	float crest = fract(1.75 * r + 1.65 * time + 0.13 * cos(phase));
	float bead = smoothstep(0.25, 0.49, crest) * (1.0 - smoothstep(0.49, 0.70, crest));
	float stream = exp2(-spiral * spiral * 6.0);
	float thread = exp2(-spiral * spiral * 46.0);
	float fade = smoothstep(0.15, 0.50, r) * (1.0 - smoothstep(0.56, 0.96, r));
	vec3 light = arm_color.rgb * (0.32 * stream + 0.33 * thread);
	light += mix(arm_color.rgb, vec3(1.0), 0.45) * bead * thread * 1.4;
	ALBEDO = light * strength * fade;
}
"""

static var _shaders := {}

## What the last sync drew (tests read them): the shots and the dust puffs behind them; the collapses
## playing, the shots' lens growth (0..1, the newest shot's) and whether the dust disc shows (Effects density Low: no).
var voids := 0
## The pack's sparks spawned since the view began (the tests read it).
var sparks := 0
var arcs := 0
## True once a sync with nothing to show hid it all: later empty syncs return at once.
var quiet := false
var puffs := 0
var collapses := 0
var growth := 1.0
var dust_on := true
## The body size of each shot drawn (its aura's), whether it moved (its trail shows), the trail puffs
## of the still ones (always 0) and each collapse's start size, in sync order (the tests read them).
var sizes: PackedFloat32Array = PackedFloat32Array()
var moving: Array[bool] = []
var collapse_sizes: PackedFloat32Array = PackedFloat32Array()
## The first element shapes the hot gas. A second element flows around the far side.
var rim_color := RIM
var element_id := 0
var secondary_id := 0
## The pack the shots draw with (WorldViewRoot hands it in) and the orbs it holds, by shot id.
var pack_fx: PackFx = null:
	set(v):
		pack_fx = v
		hold.pack = v if PACK_VOID else null
var hold := FormPackHold.new()

var _burst := Burst.new()
var _cores: Array[MeshInstance3D] = []
var _lenses: Array[MeshInstance3D] = []
var _dust: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _arcs: Array[MeshInstance3D] = []
var _trail: Array[MeshInstance3D] = []
var _trail_mat: Array[ShaderMaterial] = []
var _dust_mats: Array[ShaderMaterial] = []
var _lens_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
## v0.9.0 VX V14: the collapse's own small pool (a core and a lens each, shrinking to a point).
var _gone_cores: Array[MeshInstance3D] = []
var _gone_lenses: Array[MeshInstance3D] = []
## Each shot's first tick (V12's growth), the shots drawn this sync (the effects layer's accents) and the
## collapses playing ([pos (Vector2), tick (float)]). Kept and reused, not rebuilt.
var _born := {}
var _seen := {}
var _at: Array[Vector2] = []
var _dir: Array[Vector2] = []
var _ids: PackedInt32Array = PackedInt32Array()
var _gone: Array = []
var _collapse_ids := PackedInt32Array()
var _last_at := {}
## Each shot's place and tick at the last sync and whether it moved then; its last drawn size.
var _prev: Dictionary[int, Trail] = {}
var _drawn := {}
var _tick := 0.0
var _form := FormLook.new()
var _motion := -1.0


func _init() -> void:
	name = "VoidView"
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.0, 0.0, 0.01)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var flat := PlaneMesh.new()
	flat.size = Vector2(2.0, 2.0)
	var tex := FxTextures.get_tex("void_lens")
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = LENS_SHADER
	_lens_mat.set_shader_parameter(&"has_tex", 1.0 if tex != null else 0.0)
	if tex != null:
		_lens_mat.set_shader_parameter(&"lens_tex", tex)
	_lens_mat.set_shader_parameter(&"rim", RIM)
	_lens_mat.set_shader_parameter(&"glow", VIOLET)
	_lens_mat.set_shader_parameter(&"to_cam", TO_CAMERA_M)
	_lens_mat.render_priority = 1
	_ring_mat = _dust_mat(0.45, false)
	_ring_mat.set_shader_parameter(&"arm_color", AttackFormLooks.ground_safe(VIOLET))  # V49
	_grow(DETAIL, ball, black, quad, flat)
	_burst.setup(self, _cores[0], _lenses[0], _rings[0], VOIDS_MAX - DETAIL)
	_init_impacts(ball, black, quad, flat)


func _grow(count: int, ball: Mesh, black: Material, quad: Mesh, flat: Mesh) -> void:
	for k in range(_cores.size(), count):
		_cores.append(_node(ball, black))
		_lenses.append(_node(quad, _lens_mat))
		var dm := _dust_mat(1.0, true)
		_dust_mats.append(dm)
		_dust.append(_node(quad, dm))
		_rings.append(_node(flat, _ring_mat))
		for t in TRAIL:
			var m := _dust_mat(1.0, true)
			_trail.append(_node(quad, m))
			_trail_mat.append(m)


func _init_impacts(ball: Mesh, black: Material, quad: Mesh, flat: Mesh) -> void:
	var arc_mat := ShaderMaterial.new()  # Ring's lightning ring (the Bomb's ring look)
	arc_mat.shader = _shader(BombView.RING_SHADER)
	arc_mat.set_shader_parameter(&"has_tex", 0.0)
	arc_mat.set_shader_parameter(&"u", ARC_U)
	arc_mat.set_shader_parameter(&"core", AttackFormLooks.ground_safe(BeamLooks.core(&"lightning")))
	arc_mat.set_shader_parameter(&"edge", AttackFormLooks.ground_safe(BeamLooks.edge(&"lightning")))
	for k in ARCS_MAX:
		_arcs.append(_node(flat, arc_mat))
	for k in COLLAPSE_MAX:
		_gone_cores.append(_node(ball, black))
		_gone_lenses.append(_node(quad, _lens_mat))


func _node(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


func _dust_mat(strength: float, billboard: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(DUST_SHADER)
	m.set_shader_parameter(&"arm_color", VIOLET)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"billboard", 1.0 if billboard else 0.0)
	m.set_shader_parameter(&"to_cam", TO_CAMERA_M if billboard else 0.0)
	return m


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


## Each tick: every Void shot in flight, drawn where the sim has it; a shot that left collapses.
func sync(reader: WorldReader) -> void:
	_tick = float(reader.tick())
	var changed := _form.refresh(reader)
	if changed:
		_tint()
	_update_motion()
	dust_on = ViewPrefs.effects_density != "low"  # Low keeps the core, lens and ring
	var shots := reader.void_shots()
	var rings := reader.void_rings()
	# No shot, none collapsing, no ring, the same look: the last sync hid it all already
	if (
		shots.is_empty()
		and rings.is_empty()
		and _born.is_empty()
		and _gone.is_empty()
		and not changed
	):
		if quiet:
			return
		quiet = true
	else:
		quiet = false
	var previous := voids
	var latched := reader as LatchedReader
	voids = 0
	puffs = 0
	growth = 1.0
	_at.clear()
	_dir.clear()
	_ids.resize(mini(VOIDS_MAX, shots.size()))
	_seen.clear()
	sizes.clear()
	moving.clear()
	hold.begin()
	for v: Dictionary in shots:
		if voids >= VOIDS_MAX:
			break
		var id := int(v["id"])
		_seen[id] = true
		if not _born.has(id):
			_born[id] = _tick
		var p: Vector2 = v["pos"]
		var dir: Vector2 = v["dir"]
		_last_at[id] = p
		_at.append(p)
		_dir.append(dir)
		var fresh := voids >= previous or _ids[voids] != id
		_ids[voids] = id
		# The lens grows from a point to full size over its first GROW_TICKS.
		var g := clampf((_tick - float(_born[id]) + 1.0) / GROW_TICKS, 0.0, 1.0)
		g = 1.0 - (1.0 - g) * (1.0 - g)
		# A modified well has a real starting diameter. Don't hide that
		# footprint with a second six-frame expansion or clamp it halfway.
		var factor := float(v.get("size", 1.0))
		if v.get("modified", false):
			g = 1.0
		growth = g
		var fade := float(v.get("fade", 1.0))
		var size := body_size(float(v["aura"]) / maxf(.001, factor)) * factor * fade
		var tempo := float(v.get("tempo", 0.0))
		if v.get("returning", false):
			tempo = -maxf(1.0, tempo)
		var flight := Vector2(dir.angle(), tempo) if tempo != 0.0 else Vector2.ZERO
		var moved := _moved(id, p, tempo)
		sizes.append(size)
		moving.append(moved)
		_drawn[id] = size * g
		var pulse := impact(float(v.get("hit_age", PULSE_TICKS))) if element_id > 0 else 0.0
		var aura := float(v["aura"]) * fade
		if voids < DETAIL:
			_place_shot(voids, p, dir, aura, id, g * size, moved)
			_lenses[voids].set_instance_shader_parameter(&"flight", flight)
			if element_id > 0:
				_lenses[voids].set_instance_shader_parameter(&"contact", pulse)
			_seed_shot(voids, latched, fresh)
		else:
			var dims := Vector3(CORE_SIZE * g * size, LENS_SIZE * maxf(g * size, 0.05), aura)
			var before: Variant = latched.projectile_pos_before(id) if latched != null else null
			_burst.put(voids - DETAIL, p, dims, _orbit(id), pulse, fresh, before, flight)
		voids += 1
	_burst.finish(maxi(0, voids - DETAIL))
	for k in range(voids, mini(previous, DETAIL)):
		_hide_shot(k)
	hold.end()
	_collapse_gone(reader as LatchedReader)
	_place_collapses()
	_place_arcs(rings)  # Ring


## A vanishing shot compacts the live array. Never interpolate a lens or its wake
## from the old occupant of a reused slot, even if it was hidden for only one tick.
func _seed_shot(k: int, reader: LatchedReader, fresh: bool) -> void:
	if not fresh and (reader == null or not reader.has_previous_tick()):
		return
	var id := _ids[k]
	var pos := _at[k]
	LatchedReader.seed_shot(_cores[k], reader, id, pos, fresh)
	LatchedReader.seed_shot(_lenses[k], reader, id, pos, fresh)
	LatchedReader.seed_shot(_rings[k], reader, id, pos, fresh)
	LatchedReader.seed_shot(_dust[k], reader, id, pos, fresh)
	if fresh:
		for t in TRAIL:
			_trail[k * TRAIL + t].reset_physics_interpolation()


## The Ring card's lightning rings growing from where a void ended.
func _place_arcs(rows: Array) -> void:
	arcs = 0
	for row in rows:
		if arcs >= ARCS_MAX:
			break
		var g := (
			clampf(float(row["age"]) / float(row["span"]), 0.0, 1.0) * float(row["r"]) / ARC_FRONT
		)
		var arc := _arcs[arcs]
		arc.visible = g > 0.01
		arc.transform = Transform3D(
			Basis.from_scale(Vector3(g, 1.0, g)), SimPlane.to_3d(row["pos"], 0.1)
		)
		arcs += 1
	for k in range(arcs, ARCS_MAX):
		_arcs[k].visible = false


## W3-O8: the body's size factor for a shot of aura `aura` (m): the plain Void's is 1.
static func body_size(aura: float) -> float:
	return clampf(aura / BASE_AURA_M, SIZE_MIN, SIZE_MAX)


## Follow the actual path. Each wisp lags the one ahead of it, so turns
## bend the trail and a fresh launch grows a wake from the muzzle.
class Trail:
	var at: Vector2
	var tick: float
	var moving := false
	var bias := 0.0
	var returning := false
	var points: Array[Vector2] = []

	func _init(p: Vector2, now: float) -> void:
		at = p
		tick = now
		points.resize(TRAIL)
		points.fill(p)

	func advance(p: Vector2, now: float, tempo: float) -> void:
		if tick == now:
			return
		moving = at.distance_squared_to(p) > 1e-6
		if tempo != 0.0:
			# Integrate the speed change, keeping orbital phase continuous.
			bias += (clampf(tempo, -2.0, 2.0) - 1.0) * (now - tick) / 60.0
		if returning != (tempo < 0.0):
			returning = tempo < 0.0
			points.fill(p)
			moving = false
		var follow := 1.0 - pow(0.7, now - tick)
		var target := p
		for i in TRAIL:
			points[i] = points[i].lerp(target, follow) if moving else p
			target = points[i]
		at = p
		tick = now


func _moved(id: int, p: Vector2, tempo: float) -> bool:
	if not _prev.has(id):
		_prev[id] = Trail.new(p, _tick)
		_prev[id].returning = tempo < 0.0
		return false
	var trail := _prev[id]
	trail.advance(p, _tick, tempo)
	return trail.moving


static func impact(age: float) -> float:
	return clampf(1.0 - age / PULSE_TICKS, 0.0, 1.0)


## Keep the phase with the projectile through pool reuse and collapse.
func _orbit(id: int) -> float:
	return (_tick - float(_born[id])) / 60.0 + float(id % 97) * 0.37 + _prev[id].bias


## `g`: the growth times the body size; `moved`: the dust trail shows (W3-O8).
func _place_shot(
	k: int, p: Vector2, dir: Vector2, aura: float, id: int, g: float, moved: bool
) -> void:
	var at := SimPlane.to_3d(p, HEIGHT)
	var core := _cores[k]
	core.visible = true
	core.transform = Transform3D(Basis.from_scale(Vector3.ONE * CORE_SIZE * g), at)
	var lens := _lenses[k]
	lens.visible = true
	lens.transform = Transform3D(Basis.from_scale(Vector3.ONE * LENS_SIZE * maxf(g, 0.05)), at)
	var dust := _dust[k]
	dust.visible = dust_on and element_id == 0
	dust.transform = Transform3D(Basis.from_scale(Vector3.ONE * LENS_SIZE * 1.35 * g), at)
	var orbit := _orbit(id)
	lens.set_instance_shader_parameter(&"orbit", orbit)
	if dust.visible:
		_dust_mats[k].set_shader_parameter(&"orbit", orbit)
	var ring := _rings[k]
	ring.visible = true
	ring.transform = Transform3D(
		Basis.from_scale(Vector3(aura, 1.0, aura)), SimPlane.to_3d(p, 0.06)
	)
	for t in TRAIL:
		var puff := _trail[k * TRAIL + t]
		var waking := not puff.visible
		puff.visible = dust_on and moved and element_id == 0
		if not puff.visible:
			continue
		var back := _prev[id].points[t]
		var s := LENS_SIZE * (0.9 - 0.2 * t) * g
		puff.transform = Transform3D(
			Basis.from_scale(Vector3.ONE * s), SimPlane.to_3d(back, HEIGHT - 0.05 * t)
		)
		if waking:
			puff.reset_physics_interpolation()
		var m := _trail_mat[k * TRAIL + t]
		m.set_shader_parameter(&"strength", 0.44 / (t + 1))
		m.set_shader_parameter(&"orbit", orbit - 0.055 * (t + 1))
		puffs += 1
	if hold.active():  # The pack's orb is the body; the lens and the ring stay
		var xf := Transform3D(Basis.from_scale(Vector3.ONE * LENS_SIZE * BODY_PER_LENS * g), at)
		var cols := {} if hold.has(id) else PackLooks.violet_colors()
		if hold.put(id, &"vx2_void_body", &"projectile", xf, cols) != null:
			core.visible = false
			dust.visible = false
			for t in TRAIL:
				_trail[k * TRAIL + t].visible = false
		_spark(id, p, dir)


## A violet spark on the dust trail of shot `id` (every SPARK_EVERY ticks, a place on the trail by turn).
func _spark(id: int, p: Vector2, dir: Vector2) -> void:
	var tick := int(_tick)
	if not PACK_SPARKS or not dust_on or not hold.active() or (tick + id) % SPARK_EVERY != 0:
		return
	if not pack_fx.has_room(&"hit"):
		return
	var turn := tick / SPARK_EVERY + id
	var back := p - dir * TRAIL_GAP_M * (turn % TRAIL + 1)
	back += Vector2(-dir.y, dir.x) * SPARK_SIDE_M * (float((turn * 7) % 5) / 2.0 - 1.0)
	var s := LENS_SIZE * SPARK_PER_LENS
	if pack_fx.spawn(SPARK_ID, SimPlane.to_3d(back, HEIGHT), s, PackLooks.violet_colors()) != null:
		sparks += 1


func _hide_shot(k: int) -> void:
	_cores[k].visible = false
	_lenses[k].visible = false
	_dust[k].visible = false
	_rings[k].visible = false
	for t in TRAIL:
		_trail[k * TRAIL + t].visible = false


## Each shot that left since the last sync collapses where it was last seen (the oldest go past COLLAPSE_MAX).
func _collapse_gone(reader: LatchedReader) -> void:
	for id: int in _born.keys():
		if _seen.has(id):
			continue
		var last: Vector2 = _last_at.get(id, Vector2.ZERO)
		var size := float(_drawn.get(id, 1.0))
		# [place, tick, the pack's flash plays, the size it was drawn at, orbit, shot id]
		if reader == null or not reader.swallowed.has(id):
			_gone.append([last, _tick, _pack_collapse(last), size, _orbit(id), id])
		_born.erase(id)
		_last_at.erase(id)
		_prev.erase(id)
		_drawn.erase(id)
	while _gone.size() > COLLAPSE_MAX:
		_gone.pop_front()
	var k := 0
	while k < _gone.size():
		if _tick - float(_gone[k][1]) >= COLLAPSE_TICKS:
			_gone.remove_at(k)
		else:
			k += 1
	collapses = _gone.size()
	collapse_sizes.clear()
	for c: Array in _gone:
		collapse_sizes.append(float(c[3]))


## A shot that left collapses in the pack's orb flash (violet); false: no pack or no room (the
## layer's flash draws).
func _pack_collapse(pos: Vector2) -> bool:
	if not hold.active() or not pack_fx.has_room(&"impact"):
		return false
	var s := LENS_SIZE * COLLAPSE_PER_LENS
	return (
		pack_fx.spawn(
			&"vx2_void_collapse", SimPlane.to_3d(pos, HEIGHT), s, PackLooks.violet_colors()
		)
		!= null
	)


func _place_collapses() -> void:
	var previous := _collapse_ids.size()
	_collapse_ids.resize(_gone.size())
	for k in COLLAPSE_MAX:
		var on := k < _gone.size()
		_gone_cores[k].visible = on
		_gone_lenses[k].visible = on
		if not on:
			continue
		var u := clampf((_tick - float(_gone[k][1])) / COLLAPSE_TICKS, 0.0, 1.0)
		var s := (1.0 - u) * (1.0 - u) * float(_gone[k][3])
		var at := SimPlane.to_3d(_gone[k][0], HEIGHT)
		_gone_cores[k].transform = Transform3D(Basis.from_scale(Vector3.ONE * CORE_SIZE * s), at)
		var orbit := float(_gone[k][4]) + u * COLLAPSE_TICKS / 60.0
		_gone_lenses[k].set_instance_shader_parameter(&"orbit", orbit)
		_gone_lenses[k].set_instance_shader_parameter(&"contact", u if element_id > 0 else 0.0)
		_gone_lenses[k].transform = Transform3D(
			Basis.from_scale(Vector3.ONE * LENS_SIZE * maxf(s, 0.02)), at
		)
		var id := int(_gone[k][5])
		if k >= previous or _collapse_ids[k] != id:
			_gone_cores[k].reset_physics_interpolation()
			_gone_lenses[k].reset_physics_interpolation()
			_collapse_ids[k] = id


## Plain Void keeps its violet wake. With an element the silhouette itself
## carries the effect, even on a stationary mini or at Low density.
func _tint() -> void:
	element_id = maxi(0, ELEMENTS.find(_form.element))
	secondary_id = maxi(0, ELEMENTS.find(ElementLooks.second(_form.elements)))
	if secondary_id == element_id:
		secondary_id = 0
	rim_color = RIM
	var glow := VIOLET
	if element_id > 0:
		rim_color = ElementLooks.hot(_form.element).lerp(_form.edge, RIM_TINT)
		glow = ElementLooks.deep(_form.element).lerp(ElementLooks.core(_form.element), 0.43)
	for mat: ShaderMaterial in [_lens_mat, _burst.material]:
		mat.set_shader_parameter(&"primary", element_id)
		mat.set_shader_parameter(&"secondary", secondary_id)
		mat.set_shader_parameter(&"rim", rim_color)
		mat.set_shader_parameter(&"glow", glow)
	_ring_mat.set_shader_parameter(&"arm_color", AttackFormLooks.ground_safe(glow))


## Reduced motion stills the dust's swirl (the shots and their lens stay).
func _update_motion() -> void:
	var m := 0.0 if ViewPrefs.reduced_motion else 1.0
	if m == _motion:
		return
	_motion = m
	_lens_mat.set_shader_parameter(&"motion", m)
	_burst.material.set_shader_parameter(&"motion", m)
	_ring_mat.set_shader_parameter(&"motion", m)
	for d in _dust_mats:
		d.set_shader_parameter(&"motion", m)
	for d in _trail_mat:
		d.set_shader_parameter(&"motion", m)


## A brief release when the disk collapses. No external element sprites.
func draw_fx(layer: VfxCore) -> void:
	var now := layer.now()
	for k in _gone.size():
		if _gone[k][2]:
			continue  # the pack's flash plays
		var u := clampf((now - float(_gone[k][1])) / COLLAPSE_TICKS, 0.0, 1.0)
		var at := SimPlane.to_3d(_gone[k][0], HEIGHT)
		var size := 1.1 * float(_gone[k][3])
		HeroFx.flash(
			layer,
			at,
			rim_color,
			_form.edge if element_id > 0 else VIOLET.lerp(RIM, 0.4),
			u,
			size,
			811 + int(_gone[k][5]) * 13,
			5
		)
