class_name SeekersView
extends Node3D
## The Seekers' look. Each dart in flight (WorldReader.projectile_is_dart)
## is a thin needle of light stretched along its flight, camera-facing, in the element's colours (BeamLooks: default
## energy, Fire, Lightning, Frost, Venom, Bleed), trailing TRAIL fading motes where it was the last syncs, so the curve
## each dart draws toward its enemy reads at a glance.
## VFX_AUDIT.md: V2 the first element's centre and the second's edge; V27 the volley's muzzle spark fanned
## three ways (AttackFormView); V29 with the effects layer on the trail motes become the element's own sprites (an
## ember, a crackle, a shard, a drop: HeroFx.mote), same count; V47 Low keeps LOW_MOTES a dart; V48 in-place buffers.
## Presentation only (EI-07): it reads the reader, never writes.

const DARTS_MAX := 48
## Ring's lightning rings where a dart hit (the Glaive's ring look): at most ARCS_MAX at once; the ring
## shader's phase that puts its band at ARC_FRONT of the quad's half-width (0.25 + 0.72 u), so a ring of radius r is
## drawn at r / ARC_FRONT.
const ARCS_MAX := 8
const ARC_U := 0.7
const ARC_FRONT := 0.754
const TRAIL := 5
const HEIGHT := SimPlane.CORE_HEIGHT
## A dart's needle: its length (m, along its flight) and width (m); a trail mote's size (m).
const NEEDLE := Vector2(0.5, 0.11)
const MOTE := 0.16
## v0.9.0 VX V47: Effects density Low keeps this many trail motes a dart.
const LOW_MOTES := 2
## VFX_PACK R2: each dart is the pack's javelin (mprojectile_javelin, the element's scene and colours)
## following it, its own trail replacing the needle and the motes (false: the needles, for before/after shots).
const PACK_DARTS := true
## The javelin scene drawn at this scale (its head and trail are about 2.7 m long, the needle 0.5 m).
const JAVELIN_SCALE := 0.4

const NEEDLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 core : source_color = vec4(1.0);
uniform vec4 edge : source_color = vec4(0.3, 0.6, 1.0, 1.0);
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float head = smoothstep(-1.0, 0.8, d.x);
	float r = d.y * d.y * 5.0 + max(d.x - 0.75, 0.0) * 8.0;
	float glow = exp(-r * 1.6) * head;
	float hot = exp(-r * 7.0) * smoothstep(0.2, 0.9, d.x);
	ALBEDO = (edge.rgb * glow + core.rgb * hot * 2.2) * 1.7;
}
"""
const MOTE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 edge : source_color = vec4(0.3, 0.6, 1.0, 1.0);
uniform float fade = 1.0;
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	ALBEDO = edge.rgb * exp(-dot(d, d) * 4.0) * fade * 1.3 * (1.0 - smoothstep(0.8, 1.0, length(d)));
}
"""

static var _shaders := {}

## What the last sync showed (tests read them): the darts drawn, the trail motes drawn, the look.
var darts := 0
var motes := 0
var look := &"default"
## The lightning rings drawn now.
var arcs := 0
## True once a sync with nothing to show hid it all: later empty syncs return at once.
var quiet := false
## v0.9.0 VX V29: the effects layer is on (WorldViewRoot sets it): an element's trail motes become its own sprites
## (draw_fx), the round motes hide. Same count, so the cost stays the same.
var vfx_on := false
## The pack the darts draw with (WorldViewRoot hands it in) and the javelins it holds, by dart id.
var pack_fx: PackFx = null:
	set(v):
		pack_fx = v
		hold.pack = v if PACK_DARTS else null
var hold := FormPackHold.new()

var _placed_basis := Basis()
var _writer: Object
var _pack_rows: Array = []
var _round_motes := false
var _pack_id: StringName
var _pack_colors := {}
var _dart_ids: PackedInt32Array = PackedInt32Array()
var _needles: Array[MeshInstance3D] = []
var _needle_mat: Array[ShaderMaterial] = []
var _motes: Array[MeshInstance3D] = []
var _mote_mat: Array[ShaderMaterial] = []
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _sizes := PackedFloat32Array()
var _mote_pos: Array[Vector2] = []
var _mote_sizes := PackedFloat32Array()
var _mote_fade: PackedFloat32Array = PackedFloat32Array()
var _mote_id: PackedInt32Array = PackedInt32Array()
## Past positions and sizes (x, y, scale) by projectile id, nearest first.
var _trail := {}
var _seen := {}
var _form := FormLook.new()
var _arcs: Array[MeshInstance3D] = []


## The pool of lightning rings (one shared material, the Glaive's ring look).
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


## Ring's lightning ring where each dart hit.
func _place_arcs(rows: Array) -> void:
	arcs = 0
	for row in rows:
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


func _ready() -> void:
	set_process(darts > 0)


func _init() -> void:
	name = "SeekersView"
	hold.batch_projectiles = true
	if ClassDB.class_exists(EnemyBatch.NATIVE_CLASS):
		var writer: Object = ClassDB.instantiate(EnemyBatch.NATIVE_CLASS)
		if writer.has_method(&"dart_transforms"):
			_writer = writer
	_make_arcs()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for k in DARTS_MAX:
		var n := _node(quad, NEEDLE_SHADER)
		_needles.append(n)
		_needle_mat.append(n.material_override as ShaderMaterial)
	for k in DARTS_MAX * TRAIL:
		var n := _node(quad, MOTE_SHADER)
		_motes.append(n)
		_mote_mat.append(n.material_override as ShaderMaterial)


func _node(mesh: Mesh, code: String) -> MeshInstance3D:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


## Each tick: the darts in flight and their trails (V47: Effects density Low keeps LOW_MOTES a dart).
func sync(reader: WorldReader) -> void:
	var changed := _form.refresh(reader)
	look = _form.look
	var keep_n := LOW_MOTES if ViewPrefs.effects_density == "low" else TRAIL
	_pos.clear()
	_vel.clear()
	_sizes.clear()
	_mote_pos.clear()
	_mote_sizes.clear()
	_mote_fade.clear()
	_mote_id.clear()
	var previous_ids := _dart_ids
	_dart_ids = PackedInt32Array()
	_seen.clear()
	for i in LatchedReader.shots(reader, LatchedReader.KIND_DART):
		var id := reader.projectile_id(i)
		var p := reader.projectile_pos(i)
		_seen[id] = true
		if not _trail.has(id):
			_trail[id] = []
		var past: Array = _trail[id]
		var lane := reader.keeper_lane(i)
		var size := float(lane.get("size", 1.0))
		var velocity := reader.projectile_vel(i)
		if lane.get("returning", false) and past.size() >= 2:
			var last_step: Vector3 = past[0] - past[1]
			if Vector2(last_step.x, last_step.y).dot(velocity) < 0.0:
				past.clear()
		if _pos.size() < DARTS_MAX:
			_pos.append(p)
			_vel.append(velocity)
			_sizes.append(size)
			_dart_ids.append(id)
			for g in mini(past.size(), keep_n):
				var sample: Vector3 = past[g]
				_mote_pos.append(Vector2(sample.x, sample.y))
				_mote_sizes.append(sample.z)
				_mote_fade.append(1.0 - float(g + 1) / float(TRAIL + 1))
				_mote_id.append(id * 8 + g)
		past.push_front(Vector3(p.x, p.y, size))
		if past.size() > TRAIL:
			past.pop_back()
	for id: int in _trail.keys():
		if not _seen.has(id):
			_trail.erase(id)
	var rings := reader.seeker_rings()
	# Nothing in flight, no ring, the same look: the last sync hid it all already
	if _pos.is_empty() and rings.is_empty() and not changed:
		if quiet:
			return
		quiet = true
	else:
		quiet = false
	_place_arcs(rings)
	var previous_darts := darts
	var previous_motes := motes
	darts = _pos.size()
	motes = _mote_pos.size()
	if (previous_darts > 0) != (darts > 0):
		set_process(darts > 0)
	_pack_rows.clear()
	if darts > 0 and hold.active():
		_pack_id = PackLooks.id_of("jav", _form.element)
		_pack_colors = PackLooks.colors(_form.elements)
		if _writer != null:
			_pack_rows = _writer.call(&"dart_transforms", _pos, _vel, HEIGHT, JAVELIN_SCALE)
	var round := not vfx_on or _form.kind == &""
	for k in DARTS_MAX if changed else maxi(darts, previous_darts):
		if k >= darts:
			_needles[k].visible = false
		if changed:
			_needle_mat[k].set_shader_parameter(&"core", _form.core)
			_needle_mat[k].set_shader_parameter(&"edge", _form.edge)
	var write_motes := maxi(motes, previous_motes) if round or _round_motes else 0
	_round_motes = round
	for k in _motes.size() if changed else write_motes:
		_motes[k].visible = k < motes and round
		if changed:
			_mote_mat[k].set_shader_parameter(&"edge", _form.edge)
		if k < motes and round:
			_mote_mat[k].set_shader_parameter(&"fade", _mote_fade[k])
	_place()
	var latched := reader as LatchedReader
	for k in darts:
		var id := _dart_ids[k]
		if _needles[k].visible:
			var fresh := k >= previous_ids.size() or previous_ids[k] != id
			LatchedReader.seed_shot(_needles[k], latched, id, _pos[k], fresh)
		elif latched != null and latched.projectile_pos_before(id) != null:
			LatchedReader.seed_shot(hold.node(id), latched, id, _pos[k], false)


func _process(_delta: float) -> void:
	if darts > 0:
		_place(false)


## The needles and motes face the camera (each frame: the camera moves between ticks).
func _place(moved: bool = true) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var camera_basis := Basis() if cam == null else cam.global_transform.basis
	if not moved and camera_basis == _placed_basis and hold.intact():
		return
	_placed_basis = camera_basis
	var view := Vector3(0, 1, 1).normalized() if cam == null else cam.global_transform.basis.z
	hold.begin()
	for k in darts:
		if not _pack_rows.is_empty() and _pack_dart(k, _pack_rows[k]):
			_needles[k].visible = false
			continue
		var v := _vel[k]
		var dir2 := v.normalized() if v.length_squared() > 1e-8 else Vector2.RIGHT
		var x := SimPlane.to_3d(dir2, 0.0).normalized()
		if (
			hold.active()
			and _pack_rows.is_empty()
			and _pack_dart(
				k, Transform3D(PackLooks.facing(x, JAVELIN_SCALE), SimPlane.to_3d(_pos[k], HEIGHT))
			)
		):
			_needles[k].visible = false  # The pack's javelin is the dart
			continue
		_needles[k].visible = true
		var y := x.cross(view).normalized()
		if y.length_squared() < 0.5:
			y = Vector3.UP.cross(x).normalized()
		var n := x.cross(y).normalized()
		var needle := NEEDLE * _sizes[k]
		var at := SimPlane.to_3d(_pos[k], HEIGHT) - x * (needle.x * 0.35)
		_needles[k].transform = Transform3D(Basis(x * needle.x, y * needle.y, n), at)
	hold.end()
	if not _round_motes:
		return
	var right := Vector3.RIGHT if cam == null else cam.global_transform.basis.x
	var up := view.cross(right).normalized()
	for k in motes:
		if hold.has(_mote_id[k] >> 3):  # a javelin's own trail replaces its motes
			_motes[k].visible = false
			continue
		_motes[k].visible = true
		var size := MOTE * _mote_sizes[k]
		var b := Basis(right * size, up * size, view)
		_motes[k].transform = Transform3D(b, SimPlane.to_3d(_mote_pos[k], HEIGHT))


## Keep admission in projectile order, including when a full pack falls back to needles.
func _pack_dart(k: int, xf: Transform3D) -> bool:
	# Both native rows and the script fallback start at JAVELIN_SCALE.
	if _sizes[k] != 1.0:
		xf.basis = xf.basis.scaled(Vector3.ONE * _sizes[k])
	return hold.put(_dart_ids[k], _pack_id, &"projectile", xf, _pack_colors) != null


## The effects layer's drawer (WorldViewRoot appends it): V29's element motes, one sprite where each round mote was.
func draw_fx(layer: VfxCore) -> void:
	if not vfx_on or _form.kind == &"" or hold.count() == darts:
		return
	for k in motes:
		if hold.has(_mote_id[k] >> 3):
			continue
		var q := SimPlane.to_3d(_mote_pos[k], HEIGHT)
		HeroFx.mote(layer, _form.kind, _form.element, q, _mote_fade[k], _mote_id[k], _mote_sizes[k])
