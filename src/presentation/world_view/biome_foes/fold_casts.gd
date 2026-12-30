extends RefCounted
## Model-space punctuation for the locked ground disc(s) and the true volley
## rays. No second cast clock. The regional cast queue feeds us actual windup
## progress and impact age on the same frames as other melee telegraphs.
const Ink := preload("cast_ink.gd")
const Relief := preload("void_relief.gd")
const Stone := preload("carving.gd")
const STALKER := WorldReader.KIND_VOID_STALKER
const KNIGHT := WorldReader.KIND_VOID_KNIGHT
const REGENT := WorldReader.KIND_FAULT_REGENT
const Regent := preload("regent_cast.gd")
const SENTRY := WorldReader.KIND_VOID_SENTRY
const RAY := WorldReader.KIND_VOID_RAY
const BLOOM := WorldReader.KIND_VOID_BLOOM
const WEAVER := WorldReader.KIND_VOID_WEAVER
const GOLD := Color("#FFB041")
const HOT := Color("#FFDDA3")
const AMETHYST := Color("#AC59FF")
const MATERIAL := """
shader_type spatial;
render_mode diffuse_lambert;
varying float heat;
// HERO_SPACE
void vertex() {
	heat = INSTANCE_CUSTOM.x;
	// TO_HERO
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.45;
	METALLIC = 0.29;
	vec3 rim = mix(vec3(0.42, 0.08, 0.91), vec3(1.0, 0.29, 0.052), heat);
	EMISSION = COLOR.rgb * (0.25 + 0.95 * heat) + rim * (edge * 1.24 + 0.027);
	// CLEAR_EDGE
}
"""

## Only the fist crossing the hero's silhouette needs a transparent pass.
## Leave its side facets, the other fist and the ground contact fully solid.
const CLEAR_EDGE := """
	float height = max(0.0, abs(delta.y) - 0.21);
	float body = 1.0 - smoothstep(0.19, 0.41, length(vec2(delta.x, height)));
	ALPHA = 1.0 - body * 0.91 * smoothstep(-0.15, 0.045, delta.z);
"""
const HERO_SPACE := """
	uniform vec3 hero;
	varying vec3 delta;
"""
const TO_HERO := """
	delta = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) - VIEW_MATRIX * vec4(hero, 1.0)).xyz;
"""

var hero := Vector2.INF
var camera_shift := Vector2.ZERO
var hands := Batch.new()
var veil := Batch.new()
var chips := Batch.new()
var _glass: ShaderMaterial


## At most two solid draws plus the shared clearance pass. Kept off the
## scene tree between uses, including after a cancelled windup.
class Batch:
	var used := 0
	var node: MultiMeshInstance3D
	var meshes: MultiMesh

	func prepare(label: String, mesh: Mesh, amount: int, mat: Material) -> void:
		meshes = MultiMesh.new()
		meshes.mesh = mesh
		meshes.transform_format = MultiMesh.TRANSFORM_3D
		meshes.use_custom_data = true
		meshes.instance_count = amount
		meshes.visible_instance_count = 0
		node = MultiMeshInstance3D.new()
		node.name = label
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.multimesh = meshes
		node.material_override = mat

	func place(at: Vector3, basis: Basis, heat: float) -> void:
		if used >= meshes.instance_count:
			return
		meshes.set_instance_transform(used, Transform3D(basis, at))
		meshes.set_instance_custom_data(used, Color(heat, 0, 0, 1))
		used += 1

	func finish(host: Node3D) -> void:
		if meshes == null or meshes.visible_instance_count == used:
			return
		if used == 0:
			host.remove_child(node)
		elif meshes.visible_instance_count == 0:
			host.add_child(node)
		meshes.visible_instance_count = used


func prepare() -> void:
	if hands.node != null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(MATERIAL)
	hands.prepare("DetachedFists", Relief.fist(), 48, mat)
	_glass = ShaderMaterial.new()
	var code := MATERIAL.replace("// HERO_SPACE", HERO_SPACE).replace("// TO_HERO", TO_HERO)
	_glass.shader = FxTextures.shader(code.replace("// CLEAR_EDGE", CLEAR_EDGE))
	veil.prepare("FistClearance", Relief.fist(), 48, _glass)
	var cut := Stone.new()
	(
		cut
		. turn(
			[
				Vector4(-0.49, 0.013, 0.023, 0.1),
				Vector4(-0.11, 0.37, 0.42, 0.0),
				Vector4(0.46, 0.14, 0.13, -0.07),
				Vector4(0.5, 0.1, 0.1, -0.08),
			],
			[Relief.ABYSS, Relief.RIDGE, Relief.PORCELAIN],
			5
		)
	)
	chips.prepare("Lodestones", cut.mesh(), 384, mat)


func idle_pieces() -> Array[Node]:
	var out: Array[Node] = []
	for n: Variant in [hands.node, veil.node, chips.node]:
		if is_instance_valid(n) and n.get_parent() == null:
			out.append(n)
	return out


func clear() -> void:
	hands.used = 0
	veil.used = 0
	chips.used = 0


func finish(host: Node3D) -> void:
	hands.finish(host)
	veil.finish(host)
	chips.finish(host)


func draw(
	ink: Ink, kind: int, tg: Dictionary, origin: Vector2, p: float, age: float, few: bool
) -> void:
	prepare()
	if kind == REGENT:
		if tg.has("obbs"):
			Regent.cast(self, ink, origin, tg.obbs, p, age, few)
		return
	if kind == BLOOM:
		_corolla(ink, tg, p, age, few)
		return
	if kind == RAY:
		_dive(ink, tg.obb, p, age, few)
		return
	if kind == WEAVER:
		_nocks(ink, tg.obbs, p, age, few)
		return
	if kind == SENTRY:
		_volley(ink, origin, tg.obbs, p, age)
		return
	if kind == STALKER:
		_crust(ink, tg.center, tg.radius, p, age, few, false)
		return
	var targets: PackedVector2Array = tg.centers
	var forward := origin.direction_to(targets[0])
	if forward.length_squared() < 0.5:
		forward = Vector2.RIGHT
	var left := forward.orthogonal()
	if targets.size() == 2 and left.dot(targets[1] - targets[0]) > 0.0:
		left = -left
	for n in targets.size():
		var at := targets[n]
		var launch := origin + forward * 0.47 + left * (0.73 if n == 0 else -0.73)
		_fist(ink, launch, at, forward.angle(), p, age)
		_crust(ink, at, tg.radius, p, age, few, true)


## The arm VAT folds the fists between 39% and 55%. They re-form as detached
## stones, reach their fixed marks early, hold, then drop on the contact tick.
func _fist(ink: Ink, start: Vector2, at: Vector2, facing: float, p: float, age: float) -> void:
	if p <= 0.39:
		return
	var calm := ViewPrefs.reduced_motion
	var takeoff := smoothstep(0.4, 0.56, p)
	var travel := smoothstep(0.49, 0.8, p)
	var slam := smoothstep(0.85, 1.0, p)
	var impact := maxf(0.0, age)
	var fade := 1.0 - smoothstep(0.24, 1.0, impact)
	var flight := start.lerp(at, 1.0 if calm else travel)
	var arc := 4.0 * travel * (1.0 - travel)
	var lift := (1.65 + arc * 0.63 + travel * 0.42) if not calm else 0.88
	var scale := (0.85 + travel * 0.89) * takeoff * fade
	if scale < 0.04:
		return
	var y := lerpf(lift, 0.36, slam) + 0.18 * impact
	var sweep := (1.0 - travel) * 0.36 + arc * 0.82 if not calm else 0.0
	var turn := Basis(Vector3.UP, facing) * Basis(Vector3.BACK, sweep)
	var heat := 0.12 + 0.72 * sin(slam * PI) + 0.15 * impact
	var center := SimPlane.to_3d(flight, y)
	var spun := turn.scaled(Vector3.ONE * scale)
	var offset := flight - hero - camera_shift * (y - 0.52)
	var crossing := offset.length_squared() < 1.42 * 1.42
	if crossing:
		if veil.used == 0:
			_glass.set_shader_parameter(&"hero", SimPlane.to_3d(hero, 0.52))
		veil.place(center, spun, heat)
	else:
		hands.place(center, spun, heat)
	var corona := 0.24 if crossing else 0.67
	ink.halo(flight, 0.6 * scale, y, Color(AMETHYST, corona * fade), Ink.GLOW)
	ink.halo(at, 0.37 * scale, 0.081, Color(GOLD, 0.51 * fade), Ink.GLOW)


## The escaping lane between the Knight's two discs remains empty throughout.
## All flying chips settle inside the threatened radius, including on low FX.
func _crust(
	ink: Ink, at: Vector2, radius: float, p: float, age: float, few: bool, heavy: bool
) -> void:
	var calm := ViewPrefs.reduced_motion
	var impact := maxf(0.0, age)
	var fade := (1.0 - impact) * smoothstep(0.0, 0.21, p)
	var reach := radius * (0.82 - 0.37 * p + 0.38 * impact)
	var count := 5 if few else (12 if heavy else 8)
	var burst := sin(PI * impact)
	for i in count:
		var seed_value := fposmod(float(i) * 0.741, 1.0)
		var theta := TAU * i / count + (0.0 if calm else p * p * 1.4)
		var contact := at + Vector2.from_angle(theta) * reach
		var h := 0.09 + 0.05 * p
		if not calm:
			h += p * (0.13 + 0.17 * seed_value) + burst * (0.31 + seed_value * 0.48)
		var size := (0.119 + 0.13 * seed_value + burst * 0.17) * fade
		if size < 0.01:
			continue
		var turn := Basis(Vector3.UP, theta) * Basis(Vector3.BACK, 0.45 - burst * 1.07)
		var scale := Vector3(0.61, 1.12, 0.61) * size
		chips.place(SimPlane.to_3d(contact, h), turn * Basis.from_scale(scale), 0.41 + 0.55 * p)
		if not few and age >= 0.0:
			ink.halo(contact, 0.31, h, Color(HOT, 0.81 * fade), Ink.GLOW)
	if age >= 0.0:
		ink.halo(at, radius * 1.12, 0.11, Color(GOLD, fade), Ink.GLOW)


func _volley(ink: Ink, origin: Vector2, lanes: Array, p: float, age: float) -> void:
	var fade := (1.0 - maxf(0.0, age)) * smoothstep(0.0, 0.24, p)
	if fade < 0.05:
		return
	for lane: Obb in lanes:
		var dir := lane.axis_u
		var start := lane.center - dir * lane.half.x
		if origin.distance_squared_to(start) > 1.42:
			continue
		var length := minf(0.38 + 0.65 * p, 2.0 * lane.half.x)
		var at := start + dir * length
		var height := 1.07 - 0.43 * p
		var turn := Basis(Vector3.UP, dir.angle()) * Basis(Vector3.BACK, -PI * 0.5)
		var scale := Vector3(0.14, 0.26 + 0.15 * p, 0.14) * fade
		chips.place(SimPlane.to_3d(at, height), turn * Basis.from_scale(scale), 0.84)
		ink.halo(at, 0.32, height, Color(GOLD, 0.82 * fade), Ink.GLOW)


## A rising perimeter of real obsidian petals. Keep its entire footprint
## inside the annulus, including the last frame before it shatters.
func _corolla(ink: Ink, tg: Dictionary, p: float, age: float, few: bool) -> void:
	var count := 8 if few else 16
	var impact := maxf(0, age)
	var fade := smoothstep(0.0, 0.28, p) * (1.0 - impact)
	if fade <= 0.01:
		return
	var inner: float = tg.inner
	var outer: float = tg.outer
	var band := outer - inner
	var calm := ViewPrefs.reduced_motion
	var hit := 0.0 if calm else sin(PI * impact)
	for k in count:
		var alt := k % 2 == 0
		var turn := k * TAU / count
		if not calm:
			turn += (1.0 if alt else -1.0) * (p * 0.53 + impact * 0.21)
		var radius := inner + band * (0.25 if alt else 0.75)
		var at: Vector2 = tg.center + Vector2.from_angle(turn) * radius
		var height := 0.1 + (0.09 if calm else (0.21 * p + 0.33 * hit))
		var length := (0.144 + 0.39 * p + 0.13 * hit) * fade
		var basis := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.43 if alt else -0.215)
		var size := Vector3(0.241 * fade, length, 0.251 * fade)
		chips.place(SimPlane.to_3d(at, height), basis * Basis.from_scale(size), 0.12 + p * 0.67)
		ink.halo(
			at, 0.28 + 0.17 * p, 0.082, Color(GOLD if alt else AMETHYST, fade * 0.87), Ink.GLOW
		)
		if not few:
			var offset := Vector2.from_angle(turn) * minf(band * 0.18, 0.32)
			ink.mark(
				at - offset, at + offset, 0.37 * fade, 0.095, Color(HOT, fade * 0.73), Ink.LEAF
			)


func _dive(ink: Ink, lane: Obb, p: float, age: float, few: bool) -> void:
	var from := lane.center - lane.axis_u * lane.half.x
	var fade := smoothstep(0.0, 0.17, p) * (1.0 - maxf(0.0, age))
	if fade < 0.025:
		return
	var steps := clampi(ceili(lane.half.x * (0.83 if few else 1.75)), 1, 8)
	var progress := 0.5 if ViewPrefs.reduced_motion else p * 0.87
	for k in steps:
		var t := (k + 0.12 + progress) / steps
		var mid := from + lane.axis_u * (lane.half.x * t * 2.0)
		for side: float in [-1, 1]:
			var at := mid + lane.axis_v * side * lane.half.y * 0.58
			var scale := Vector3(0.125, 0.32, 0.137) * fade
			var turn := Basis(Vector3.UP, lane.axis_u.angle() - side * 0.66)
			var tip := turn * Basis(Vector3.BACK, -1.19)
			chips.place(SimPlane.to_3d(at, 0.143), tip * Basis.from_scale(scale), 0.32 + 0.64 * p)
			if not few:
				ink.halo(at, 0.216, 0.107, Color(AMETHYST, fade * 0.63), Ink.GLOW)


## The two bows keep separate nocks. A blocked socket has neither a glint
## nor a dart. A short faceted release folds into the projectile mesh.
func _nocks(ink: Ink, lanes: Array, p: float, age: float, few: bool) -> void:
	var pulse := maxf(0, age)
	var fade := smoothstep(0.0, 0.22, p) * (1.0 - pulse)
	if fade < 0.01:
		return
	for lane: Obb in lanes:
		var from := lane.center - lane.axis_u * lane.half.x
		var spin := 0.0 if ViewPrefs.reduced_motion else 1.65 * p + 0.43 * pulse
		var aim := Basis(Vector3.UP, lane.axis_u.angle())
		var turn := aim * Basis(Vector3.RIGHT, spin) * Basis(Vector3.BACK, -PI * 0.5)
		var at := from + lane.axis_u * (0.27 * (1.0 - p) + 0.81 * pulse)
		var center := SimPlane.to_3d(at, 0.61 + 0.08 * (1.0 - p))
		var reach := 0.222 + 0.263 * p
		var taper := Vector3(0.182, reach, 0.193) * fade
		chips.place(center, turn * Basis.from_scale(taper), 0.76 + 0.24 * p)
		if not few:
			for k in 3:
				var angle := k * TAU / 3.0 + spin
				var orbit := Vector3(0.0, sin(angle), cos(angle)) * (0.082 + (1.0 - p) * 0.207)
				var size := Vector3.ONE * 0.101 * fade
				chips.place(center + aim * orbit, turn * Basis.from_scale(size), 0.26)
		ink.halo(at, 0.4, center.y, Color(HOT, fade * 0.86), Ink.GLOW)
