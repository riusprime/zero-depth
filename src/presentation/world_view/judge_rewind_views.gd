class_name JudgeRewindViews
extends Node3D
## The three patterns are built once. Every danger indicator is positioned from
## the reader, including the broken section and the exact positions of frozen bolts.
## Decorative movement is separate so reduced motion cannot hide a reverse stroke.

const Trim := preload("judge_regalia.gd")
const COPPER := Color(1.0, 0.27, 0.055)
const GOLD := JudgeViews.GOLD
const HOT := JudgeViews.HOT
const MINT := Color("#6fe8cf")
const EFFECT_RETURN := &"judge_return"
const EFFECT_BELL_VERDICT := &"judge_bell_verdict"
const FLASHES := 4
const FLASH_S := 0.45
const STREAK_S := 0.3
const BOLTS := 8
const HAND_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float sweep;
uniform float angle;
uniform float reach;
uniform float inner;
uniform float half_width;
uniform vec2 opening;
uniform float windup;
uniform float reversal;
uniform bool returning;
uniform bool stopped;
varying vec2 floor_pos;
void vertex() { floor_pos = vec2(VERTEX.x, -VERTEX.z); }

float stripe(float d, float width, float aa) {
	return 1.0 - smoothstep(width, width + aa, abs(d));
}
void fragment() {
	vec2 p = floor_pos;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float u = a / (2.0 * sweep) + 0.5;
	float aa = max(fwidth(r), 0.012);
	float sector = step(abs(a), sweep) * step(inner, r) * step(r, reach);
	float space = step(opening.x, r) * step(r, opening.y) * float(returning);
	float side = stripe((abs(a) - sweep) * r, 0.036, aa);
	float rim = max(stripe(r - reach, 0.065, aa), stripe(r - inner, 0.04, aa));
	float in_arc = step(abs(a), sweep + 0.01);
	float in_ring = step(inner - 0.03, r) * step(r, reach + 0.05);
	float marks = stripe((fract(24.0 * u + 0.5) - 0.5) * r, 0.39, aa) *
		step(reach - 0.34 - 0.24 * step(0.94, cos(u * 37.6991)), r);
	float edging = max(side * in_ring, max(rim, marks * in_ring) * in_arc);
	float gap_rims = max(stripe(r - opening.x, 0.055, aa),
		stripe(r - opening.y, 0.055, aa)) * float(returning) * in_arc;
	float relative = (a - angle) * (returning ? 1.0 : -1.0);
	float wake = sector * (1.0 - space) * step(0.0, relative) * (1.0 - smoothstep(0.0, 0.37, relative));
	vec3 brass = vec3(1.0, 0.54, 0.10);
	vec3 teal = vec3(0.12, 0.94, 0.68);
	vec3 white = vec3(1.5, 1.29, 0.64);
	vec3 danger = returning ? vec3(1.0, 0.22, 0.06) : brass;
	vec3 ink = vec3(0.05, 0.025, 0.007);
	vec3 fill = mix(danger, teal, space);
	float opacity = sector * (0.055 + 0.065 * windup + 0.08 * space + 0.19 * wake);
	fill = mix(fill, brass, edging);
	fill = mix(fill, teal, gap_rims);
	opacity = max(opacity, max(0.75 * edging, gap_rims));
	vec2 dir = vec2(cos(angle), sin(angle));
	float x = dot(p, dir);
	float y = abs(p.x * dir.y - p.y * dir.x);
	float first_end = returning ? opening.x : reach;
	float arm = length(vec2(y, x - clamp(x, inner, first_end)));
	if (returning) { arm = min(arm, length(vec2(y, x - clamp(x, opening.y, reach)))); }
	float outer = stripe(arm, half_width + 0.06, aa);
	float metal = stripe(arm, half_width, aa);
	float core = stripe(arm, half_width * 0.35, aa);
	float ridge = stripe(arm - half_width * 0.78, 0.022, aa);
	vec3 jewel = stopped ? mix(teal, white, reversal) : white;
	vec3 hand = mix(ink, danger, metal);
	hand = mix(hand, jewel, max(core, ridge));
	fill = mix(fill, hand, outer);
	opacity = max(opacity, outer * (0.48 + 0.52 * windup));
	ALBEDO = fill;
	ALPHA = opacity;
}
"""

var pack_fx: PackFx = null
var quiet := false
var _time := {}
var _boss_at := Vector3.ZERO
var _last_seq := 0
var _primed := false
var _clock := 0.0
var _hand := MeshInstance3D.new()
var _hand_mat := ShaderMaterial.new()
var _clasp := Node3D.new()
var _chapter: MeshInstance3D
var _passages: Array[MeshInstance3D] = []
var _lane_nodes: Array[MeshInstance3D] = []
var _bolt_nodes: Array[Node3D] = []
var _blades: Array[MeshInstance3D] = []
var _wakes: Array[MeshInstance3D] = []
var _trails: Array[MeshInstance3D] = []
var _crowns: Array[MeshInstance3D] = []
var _bursts: Array[MeshInstance3D] = []
var _bezels: Array[MeshInstance3D] = []
var _face_nodes: Array[MeshInstance3D] = []
var _face_mats: Array[ShaderMaterial] = []
var _streak := MeshInstance3D.new()
var _streak_mat := StandardMaterial3D.new()
var _streak_t := STREAK_S
var _flashes: Array[MeshInstance3D] = []
var _flash_mats: Array[StandardMaterial3D] = []
var _flash_t: Array[float] = []
var _flash_next := 0
var _squares := TelegraphViews.new()


func idle_pieces() -> Array[Node]:
	return _squares.idle_pieces()


func _init() -> void:
	name = "JudgeRewindViews"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_squares.name = "HourInlays"
	add_child(_squares)
	var sector := PlaneMesh.new()
	sector.size = Vector2.ONE * 30.0
	_hand_mat.shader = FxTextures.shader(HAND_SHADER)
	_hand.mesh = sector
	_hand.material_override = _hand_mat
	_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand.visible = false
	_hand.set_meta(ShaderWarmup.WARM_META, true)
	add_child(_hand)
	_chapter = Trim.mount(_hand, &"chapter", false)
	for k in 2:
		_passages.append(Trim.mount(_hand, &"passage"))
	_clasp.visible = false
	_clasp.set_meta(ShaderWarmup.WARM_META, true)
	add_child(_clasp)
	var gear := _piece(_clasp, JudgeGearMesh.mesh(), JudgeGearMesh.material(), Vector3.ZERO)
	gear.scale = Vector3(0.37, 0.37, 0.15)
	gear.rotation.x = -PI * 0.5
	for k in 2:
		var blade := Trim.mount(self, &"blade", false)
		blade.visible = false
		_blades.append(blade)
		var wake := Trim.mount(self, &"plume")
		wake.visible = false
		_wakes.append(wake)
		if k == 0:
			blade.set_meta(ShaderWarmup.WARM_META, true)
			wake.set_meta(ShaderWarmup.WARM_META, true)
	var sphere := SphereMesh.new()
	sphere.radius = 0.68
	sphere.height = 1.36
	sphere.radial_segments = 12
	sphere.rings = 6
	var core := StandardMaterial3D.new()
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.albedo_color = HOT * 1.5
	for k in BOLTS:
		var strip := Trim.mount(self, &"track")
		strip.visible = false
		_lane_nodes.append(strip)
		var bolt := Node3D.new()
		add_child(bolt)
		bolt.visible = false
		_bolt_nodes.append(bolt)
		_piece(bolt, sphere, core, Vector3.ZERO)
		var cap := _piece(bolt, JudgeGearMesh.mesh(), JudgeGearMesh.material(), Vector3.ZERO)
		cap.rotation.x = -PI * 0.5
		cap.scale.z = 0.65
		_trails.append(Trim.mount(bolt, &"meteor"))
		if k == 0:
			strip.set_meta(ShaderWarmup.WARM_META, true)
			bolt.set_meta(ShaderWarmup.WARM_META, true)
	var dial := PlaneMesh.new()
	dial.size = Vector2.ONE * 2.0
	var face_shader := FxTextures.shader(JudgeViews.ECHO_MARKER_SHADER)
	for k in 3:
		var mat := ShaderMaterial.new()
		mat.shader = face_shader
		var face := _piece(self, dial, mat, Vector3.ZERO)
		face.visible = false
		if k == 0:
			face.set_meta(ShaderWarmup.WARM_META, true)
		_face_nodes.append(face)
		_face_mats.append(mat)
		_bezels.append(Trim.mount(face, &"bezel", false))
		_crowns.append(Trim.mount(face, &"corona"))
		_bursts.append(Trim.mount(face, &"burst"))
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 0.02, 1.0)
	_glow(_streak_mat, Color.WHITE, 0.0)
	_streak.mesh = box
	_streak.material_override = _streak_mat
	_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streak.visible = false
	add_child(_streak)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 40
	for k in FLASHES:
		var mat := StandardMaterial3D.new()
		_glow(mat, HOT, 0.0)
		var ring := _piece(self, torus, mat, Vector3.ZERO)
		ring.visible = false
		_flashes.append(ring)
		_flash_mats.append(mat)
		_flash_t.append(FLASH_S)


static func _glow(m: StandardMaterial3D, c: Color, a: float) -> void:
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(c, a)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED


static func _piece(to: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi


func sync(reader: WorldReader) -> void:
	if pack_fx == null and is_inside_tree():
		pack_fx = GapPack.pack_of(self)
	var boss_was := _boss_at
	_time = reader.boss_time()
	if not _time.is_empty():
		_boss_at = SimPlane.to_3d(reader.actor_pos(int(_time["boss"])))
	var tgs := []
	for face: Dictionary in _time.get("faces", []):
		if not face["finished"] and int(face["progress"]) > 0:
			(
				tgs
				. append(
					{
						"shape": &"disc",
						"center": face["centre"],
						"radius": face["radius"],
						"progress": face["progress"],
					}
				)
			)
	_squares.draw_extra(tgs, &"cj_verdict")
	if not _primed:
		_primed = true
		for e in reader.events_since(0):
			_last_seq = e.seq
	for e in reader.events_since(_last_seq):
		_last_seq = e.seq
		if e.kind == SimEvent.Kind.STATUS_APPLY and e.effect_id == EFFECT_RETURN:
			_snap(boss_was, SimPlane.to_3d(e.pos), GOLD, 2.2)


func _draw_hand() -> void:
	var aim := SimPlane.yaw_of(_time["aim"])
	var theta := SimPlane.yaw_of(_time["angle"])
	var reach := float(_time["reach"])
	_hand.position = SimPlane.to_3d(_time["pivot"], 0.075)
	_hand.rotation.y = aim
	_hand_mat.set_shader_parameter("sweep", SimPlane.yaw_of(_time["half_arc"]))
	_hand_mat.set_shader_parameter("angle", theta - aim)
	_hand_mat.set_shader_parameter("inner", _time["inner"])
	_hand_mat.set_shader_parameter("reach", reach)
	_hand_mat.set_shader_parameter("half_width", _time["half_width"])
	_hand_mat.set_shader_parameter("opening", Vector2(_time["gap_from"], _time["gap_to"]))
	_hand_mat.set_shader_parameter("windup", float(_time["bell"]) / 1000.0)
	_hand_mat.set_shader_parameter("reversal", float(_time["turn"]) / 1000.0)
	_hand_mat.set_shader_parameter("returning", _time["reverse"])
	_hand_mat.set_shader_parameter("stopped", _time["frozen"])
	_clasp.position = _hand.position + Vector3(cos(theta) * reach, 0.12, -sin(theta) * reach)
	_clasp.rotation.y = 0.0 if ViewPrefs.reduced_motion else theta * 5.0
	var reverse := bool(_time["reverse"])
	_chapter.scale = Vector3(reach, 1.0, reach)
	Trim.tint(_chapter, Color.WHITE, 0.78 + 0.22 * float(_time["bell"]) / 1000.0)
	for k in 2:
		var gate := _passages[k]
		gate.visible = reverse
		if reverse:
			var r := float(_time["gap_from"] if k == 0 else _time["gap_to"])
			gate.scale = Vector3(r, 1.0 + 0.24 * sin(_clock * 4), r)
			Trim.tint(gate, MINT, 0.96)
	_arm(0, theta, _time["inner"], _time["gap_from"] if reverse else reach)
	if reverse:
		_arm(1, theta, _time["gap_to"], reach)
	else:
		_blades[1].visible = false
		_wakes[1].visible = false


## Separate meshes leave the return passage open all the way through the wake.
func _arm(k: int, theta: float, start: float, end: float) -> void:
	var blade := _blades[k]
	var wake := _wakes[k]
	var reverse := bool(_time["reverse"])
	var span := end - start
	var power := float(_time["bell"]) / 1000.0
	blade.visible = span > 0.01
	if not blade.visible:
		wake.visible = false
		return
	blade.rotation.y = theta
	blade.position = _hand.position + Vector3(cos(theta) * start, 0.07, -sin(theta) * start)
	blade.scale = Vector3(span, 0.65 + power * 0.35, _time["half_width"])
	Trim.tint(blade, Color(1, 0.64, 0.43) if reverse else Color.WHITE, 0.6 + power * 0.4)
	wake.visible = not ViewPrefs.reduced_motion and not _time["frozen"] and int(_time["age"]) > 0
	if wake.visible:
		var side := -1.0 if reverse else 1.0
		wake.position = blade.position
		wake.basis = (
			Basis(Vector3.UP, theta)
			* Basis.from_scale(Vector3(span, 1.0, side * minf(span * 0.31, 2.4)))
		)
		Trim.tint(wake, COPPER if reverse else GOLD, 0.92)


func _draw_lanes() -> void:
	var lanes: Array = _time.get("lanes", [])
	for k in BOLTS:
		var line := _lane_nodes[k]
		var bolt := _bolt_nodes[k]
		line.visible = k < lanes.size()
		bolt.visible = false
		if not line.visible:
			continue
		var lane: Dictionary = lanes[k]
		var reverse := bool(_time["reverse"])
		var clear := reverse and bool(lane["cleared"])
		line.visible = not clear or bool(_time["frozen"])
		if not line.visible:
			continue
		var a := SimPlane.to_3d(lane["from"], 0.08)
		var b := SimPlane.to_3d(lane["to"], 0.08)
		var d := b - a
		var r := float(_time["radius"])
		line.position = (a + b) * 0.5
		line.rotation.y = atan2(-d.z, d.x)
		line.scale = Vector3(d.length(), 1, r * 2.0)
		var ink := COPPER if reverse else GOLD
		var power := float(_time["bell"]) / 1000.0
		Trim.tint(line, MINT if clear else ink, 0.48 + power * 0.52)
		bolt.visible = not clear and int(_time["age"]) >= 0
		if bolt.visible:
			bolt.position = SimPlane.to_3d(lane["bolt"], 0.25)
			bolt.scale = Vector3.ONE * r
			bolt.rotation.y = line.rotation.y + (PI if reverse else 0.0)
			var trail := _trails[k]
			var held := bool(_time["frozen"])
			trail.scale.x = 0.16 if held or ViewPrefs.reduced_motion else 1.0
			trail.rotation.x = _clock * 3.2
			Trim.tint(trail, MINT if held else ink, 1.0)


func _draw_faces() -> void:
	var faces: Array = _time.get("faces", [])
	for k in 3:
		var node := _face_nodes[k]
		node.visible = k < faces.size()
		if not node.visible:
			continue
		var face: Dictionary = faces[k]
		node.visible = not face["finished"] or int(face["flash"]) >= 0
		if not node.visible:
			continue
		var progress := float(face["progress"]) / 1000.0
		var flash := int(face["flash"])
		var radius := float(face["radius"])
		node.position = SimPlane.to_3d(face["centre"], 0.095)
		node.scale = Vector3.ONE * radius
		var mat := _face_mats[k]
		var accent := COPPER if _time["reverse"] else GOLD
		var rim := _bezels[k]
		Trim.tint(rim, Color.WHITE, 0.54 + progress * 0.46)
		rim.rotation.y = 0.0 if ViewPrefs.reduced_motion else _clock * 0.16
		var crown := _crowns[k]
		crown.visible = progress > 0.0
		crown.rotation.y = _clock * (-1.6 if _time["reverse"] else 1.6)
		crown.scale.y = 0.15 + 1.28 * progress
		Trim.tint(crown, accent, 0.45 + progress * 0.55)
		var burst := _bursts[k]
		burst.visible = flash >= 0
		if burst.visible:
			var u := float(flash) / 12.0
			var h := 0.35 if ViewPrefs.reduced_motion else 1.0 + u
			burst.scale = Vector3(0.7 + u * 0.3, h, 0.7 + u * 0.3)
			Trim.tint(burst, HOT.lerp(accent, u), 1.0 - u)
		mat.set_shader_parameter("gold", accent if progress > 0.0 else JudgeViews.BRASS)
		mat.set_shader_parameter("heat", progress if flash < 0 else 1.0)
		mat.set_shader_parameter("hot", HOT if flash < 0 else HOT * 1.5)
		mat.set_shader_parameter("alpha", 1.0 if progress > 0.0 or flash >= 0 else 0.52)
		mat.set_shader_parameter("clock", _clock)


func _snap(from: Vector3, to: Vector3, c: Color, radius: float) -> void:
	for at: Vector3 in [from, to]:
		var k := _flash_next
		_flash_next = (_flash_next + 1) % FLASHES
		_flashes[k].position = at + Vector3(0, 0.08, 0)
		_flashes[k].set_meta(&"radius", radius)
		_flash_mats[k].albedo_color = Color(c * 1.6, 0.0)
		_flash_t[k] = 0.0
		if pack_fx != null and pack_fx.has_id(&"cj_pulse") and pack_fx.has_room(&"impact"):
			var cols := {&"primary": c.lerp(Color.WHITE, 0.5), &"secondary": c}
			pack_fx.spawn(&"cj_pulse", at + Vector3(0, 0.1, 0), radius * 0.45, cols)
	if not ViewPrefs.reduced_motion and from.distance_to(to) > 0.05:
		_stretch(_streak, from + Vector3(0, 0.9, 0), to + Vector3(0, 0.9, 0), 0.22)
		_streak_mat.albedo_color = Color(c.lerp(Color.WHITE, 0.5), 0.9)
		_streak_t = 0.0


## Lays the unit strip `mi` from `a` to `b`, `width` wide.
static func _stretch(mi: MeshInstance3D, a: Vector3, b: Vector3, width: float) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		mi.visible = false
		return
	mi.visible = true
	mi.transform = Transform3D(
		Basis.looking_at(d / l, Vector3.UP) * Basis.from_scale(Vector3(width, 1, l)), (a + b) * 0.5
	)


func _process(delta: float) -> void:
	advance(delta)


## Frame-time animation (the tests and the shot scripts call it too).
func advance(delta: float) -> void:
	var on := bool(_time.get("rewind", false))
	if not on and _settled():
		if quiet:
			return
		quiet = true
	else:
		quiet = false
	_clock += delta * (0.0 if ViewPrefs.reduced_motion else 1.0)
	_hand.visible = _time.has("angle")
	_clasp.visible = _hand.visible
	if _hand.visible:
		_draw_hand()
	else:
		for k in 2:
			_blades[k].visible = false
			_wakes[k].visible = false
	_draw_lanes()
	_draw_faces()
	_draw_flashes(delta)


func _settled() -> bool:
	if _streak_t < STREAK_S:
		return false
	for t in _flash_t:
		if t < FLASH_S:
			return false
	return true


func _draw_flashes(delta: float) -> void:
	for k in FLASHES:
		_flash_t[k] = minf(FLASH_S, _flash_t[k] + delta)
		var u := _flash_t[k] / FLASH_S
		_flashes[k].visible = u < 1.0
		if u < 1.0:
			var r := float(_flashes[k].get_meta(&"radius", 1.0)) * lerpf(0.4, 1.8, ease(u, 0.5))
			_flashes[k].scale = Vector3(r, 0.5, r)
			_flash_mats[k].albedo_color.a = 0.9 * (1.0 - u)
	_streak_t = minf(STREAK_S, _streak_t + delta)
	if _streak_t >= STREAK_S:
		_streak.visible = false
	else:
		_streak_mat.albedo_color.a = 0.9 * (1.0 - _streak_t / STREAK_S)


func bell_shown() -> bool:
	return _hand.visible or _lane_nodes[0].visible or _face_nodes[0].visible


func hand_open() -> bool:
	return _hand.visible and bool(_hand_mat.get_shader_parameter("returning"))


func bolts_shown() -> int:
	return _bolt_nodes.filter(func(n: Node3D) -> bool: return n.visible).size()


func faces_shown() -> int:
	return _face_nodes.filter(func(n: Node3D) -> bool: return n.visible).size()


func flashes_shown() -> int:
	return _flashes.filter(func(f: MeshInstance3D) -> bool: return f.visible).size()


func streak_shown() -> bool:
	return _streak.visible
