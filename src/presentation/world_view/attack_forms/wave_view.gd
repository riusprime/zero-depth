class_name WaveView
extends Node3D
## One continuous sheet per shot, from the wake up and over the breaking lip.
## Local +X is travel, Z spans the hit band. The sim owns both the position
## and the half width. All surface motion runs from the shot's tick age.

const WAVES_MAX := 128
const LIFT := 0.045
const UNROLL_TICKS := 4.0
const SURFACE := preload("res://src/presentation/world_view/attack_forms/wave_surface.gdshader")
const SEGMENTS := 44
## A cross-section in metres, with additional samples around the curl.
const PROFILE := [
	Vector2(-1.92, 0),
	Vector2(-1.47, 0.01),
	Vector2(-1.04, 0.06),
	Vector2(-0.74, 0.17),
	Vector2(-0.50, 0.36),
	Vector2(-0.33, 0.61),
	Vector2(-0.22, 0.88),
	Vector2(-0.11, 1.06),
	Vector2(0.02, 1.16),
	Vector2(0.15, 1.19),
	Vector2(0.27, 1.15),
	Vector2(0.36, 1.04),
	Vector2(0.38, 0.91),
	Vector2(0.32, 0.8),
	Vector2(0.19, 0.76),
	Vector2(0.09, 0.79),
	Vector2(0.014, 0.62),
	Vector2(-0.02, 0.42),
	Vector2(0.015, 0.20),
	Vector2(0.12, 0.05),
	Vector2(0.31, 0.01)
]

var budget: HeroFxBudget
var waves := 0
var widths: Array[float] = []
var look := &"default"
var pack_fx: PackFx = null:
	set(v):
		pack_fx = v
		pack_look.pack = v
var pack_look := WavePackFx.new()
var _crests: Array[MeshInstance3D] = []
var _form := FormLook.new()
var _swallowed := {}
var _born := {}
var _seen := {}
var _pos: Array[Vector2] = []
var _dir: Array[Vector2] = []
var _half := PackedFloat32Array()
var _ids := PackedInt32Array()
var _colors := {}
var _mat := ShaderMaterial.new()


func _init() -> void:
	name = "WaveView"
	_mat.shader = SURFACE
	_grow(12)


func _grow(count: int) -> void:
	if count <= _crests.size():
		return
	var mesh := crest_mesh() if _crests.is_empty() else _crests[0].mesh
	for k in range(_crests.size(), count):
		var c := MeshInstance3D.new()
		c.mesh = mesh
		c.material_override = _mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.extra_cull_margin = 1.0
		c.visible = false
		add_child(c)
		_crests.append(c)


static func crest_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride := SEGMENTS + 1
	for row in PROFILE.size():
		var p: Vector2 = PROFILE[row]
		for k in stride:
			var u := float(k) / SEGMENTS
			var z := 2.0 * u - 1.0
			verts.append(Vector3(p.x, p.y, z))
			uvs.append(Vector2(u, float(row) / (PROFILE.size() - 1)))
			if k < SEGMENTS and row + 1 < PROFILE.size():
				var i := row * stride + k
				indices.append_array([i, i + 1, i + stride, i + stride, i + 1, i + stride + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func sync(reader: WorldReader) -> void:
	var tick := reader.tick()
	var shots := reader.wave_shots()
	if shots.is_empty() and waves == 0:
		return
	if pack_fx == null:
		pack_fx = GapPack.pack_of(self)
	if _form.refresh(reader) or _colors.is_empty():
		look = _form.look
		_colors = {
			&"primary": _form.edge.lightened(0.3), &"secondary": _form.edge, &"tertiary": _form.deep
		}
		_mat.set_shader_parameter(&"core", _form.core)
		_mat.set_shader_parameter(&"edge", _form.edge)
		_mat.set_shader_parameter(&"deep", _form.deep)
	var previous := waves
	waves = mini(shots.size(), WAVES_MAX)
	_grow(waves)
	for k in range(waves, previous):
		_crests[k].visible = false
	widths.clear()
	_pos.clear()
	_dir.clear()
	_half.clear()
	_ids.clear()
	_seen.clear()
	pack_look.begin(tick, _colors)
	for k in waves:
		var s: Dictionary = shots[k]
		var half := float(s["half"])
		var id := int(s["id"])
		_seen[id] = true
		if not _born.has(id):
			_born[id] = tick
		var age := tick - int(_born[id])
		var grow := smoothstep(0.0, UNROLL_TICKS, float(age + 1))
		# A modified wave already starts at its damaging width. Leave the launch
		# curl to the shader and never restart a returning crest after a reload.
		if s.get("modified", false):
			grow = 1.0
			if s.returning:
				age = maxi(age, 13)
		widths.append(half * 2.0)
		_pos.append(s["pos"])
		_dir.append(s["dir"])
		_half.append(half * grow)
		_ids.append(id)
		_place(k, age, tick)
	for id: int in _born.keys():
		if not _seen.has(id):
			_born.erase(id)
			_swallowed.erase(id)


func _place(k: int, age: int, tick: int) -> void:
	var x := SimPlane.to_3d(_dir[k], 0.0).normalized()
	var z := SimPlane.to_3d(Vector2(-_dir[k].y, _dir[k].x), 0.0).normalized()
	var base := SimPlane.to_3d(_pos[k], LIFT)
	var c := _crests[k]
	# The last volley is frozen for the whole collapse. Let each crest fold down, then
	# remember just its ID until it leaves the shot column, even across a skipped gift.
	var dissolve := budget.victory_fade if budget != null else 0.0
	if dissolve >= 1.0 or _swallowed.has(_ids[k]):
		_swallowed[_ids[k]] = true
		c.visible = false
		return
	var opening := budget.chasm(_pos[k]) if budget != null else 0.0
	var fall := 1.0 - dissolve
	var height := (1.0 - 0.74 * opening) * fall
	c.transparency = 1.0 - fall * (1.0 - 0.84 * opening)
	# Preserve the two ends of the wave's hit band for as long as it can deal damage.
	c.transform = Transform3D(Basis(x * fall, Vector3.UP * height, z * _half[k] * fall), base)
	c.set_instance_shader_parameter(
		&"clock",
		Vector3(
			float(age + 1) / 60.0, float(_ids[k] % 41), 0.0 if ViewPrefs.reduced_motion else 1.0
		)
	)
	c.visible = true
	if c.transparency == 0.0:
		pack_look.bursts(_ids[k], tick, base, x, z, _half[k])


## The effects layer's drawer (WorldViewRoot appends it): at each wave's foot its element's accent, or a skim of dust
## (lit matter) without one; Medium and High only.
func draw_fx(layer: VfxCore) -> void:
	if layer.density < HeroFx.LOW:
		return
	var packed := pack_look.pack != null
	var pieces := 2 if packed else 4
	var n := pieces if layer.density >= 0.7 else pieces / 2
	var s := 0.55 if packed else 1.0
	var now := layer.now()
	for k in _pos.size():
		if not _crests[k].visible or _crests[k].transparency > 0.0:
			continue
		var x := SimPlane.to_3d(_dir[k], 0.0).normalized()
		var z := SimPlane.to_3d(Vector2(-_dir[k].y, _dir[k].x), 0.0).normalized()
		var base := SimPlane.to_3d(_pos[k], 0.15)
		if not ViewPrefs.reduced_motion:
			_spray(layer, k, base, x, z, now)
		for j in n:
			var sd := _ids[k] * 17 + j
			var across := (VfxCore.h(sd, int(now / 9.0)) * 2.0 - 1.0) * _half[k] * 0.9
			var q := base + z * across
			if _form.kind != &"":
				HeroFx.accent(
					layer, _form.kind, _form.element, q + Vector3(0, 0.25, 0), x, sd, 0.9 * s
				)
				continue
			var u := fposmod(now + VfxCore.h(sd, 3) * 24.0, 24.0) / 24.0
			var dust := Color(0.62, 0.58, 0.52, 0.32 * sin(PI * u))
			var dq := q - x * (0.3 + 0.6 * u) + Vector3(0, 0.3 * u, 0)
			layer.sprite(&"smoke", dq, (0.45 + 0.4 * u) * s, dust, sd % 4, VfxCore.h(sd, 5) * TAU)


## Use the existing additive batch for short arcs of spray over the lip.
func _spray(layer: VfxCore, k: int, base: Vector3, x: Vector3, z: Vector3, now: float) -> void:
	var age := now - float(_born[_ids[k]])
	var lift := smoothstep(0.0, 9.0, age)
	var tint := _form.core
	for j in 10 if layer.density >= 0.7 else 5:
		var seed := _ids[k] * 37 + j
		var u := fposmod(age / (16.0 + 8.0 * VfxCore.h(seed, 4)) + VfxCore.h(seed, 1), 1.0)
		var a := (VfxCore.h(seed, 2) * 2.0 - 1.0) * 0.94
		var size := VfxCore.h(seed, 3)
		var h := 1.08 * (1.0 - 0.74 * pow(absf(a), 3.5))
		h += (1.05 + size * 0.85) * u * (1.0 - u) - 0.28 * u
		var p := base + z * (_half[k] * a) + x * (0.18 - 0.61 * a * a - 1.22 * u)
		tint.a = lift * sin(PI * u)
		if not layer.sprite(&"glow", p + Vector3.UP * h * lift, 0.085 + 0.12 * size, tint, 0, 0.0):
			break
