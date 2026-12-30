extends RefCounted
## Low, solid bolts of the same enamel as the actor's gear. These occupy
## one shared MultiMesh alongside the existing authoritative telegraphs.
## No projectile, warning boundary, contact disc or release timing changes.
const Fold := preload("../biome_foes/fold_casts.gd")
const Ink := preload("../biome_foes/cast_ink.gd")
const Facets := preload("facets.gd")
const Swatch := preload("swatch.gd")
const LIMIT := 192
const CHIPS := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
varying float heat;
void vertex() {
	heat = INSTANCE_CUSTOM.x;
}
void fragment() {
	float rim = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	vec3 edge = mix(COLOR.rgb, vec3(1.0, 0.49, 0.18), 0.19 * heat);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.44;
	METALLIC = 0.24;
	EMISSION = edge * (0.32 + heat * 1.08 + rim * rim * 1.19);
}
"""

## Never retain another floor's mesh in a global table. A support beam
## uses the very same small faceted shell and shader as the cast batch.
static var _look: StringName
static var _mesh: Mesh
static var _material: ShaderMaterial

var batch := Fold.Batch.new()
var district: StringName
var tick := 0
var few := false
var calm := false
var crowded := false
var hero := Vector2.INF
var _shine := Color.WHITE


func prepare(key: StringName) -> void:
	if district == key or not Swatch.SWATCH.has(key):
		return
	district = key
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = FxTextures.shader(CHIPS)
	if _look != key:
		_look = key
		var shell := Facets.new()
		shell.select(key, &"ranged")
		shell.vane(Vector3(-.5, 0, 0), Vector3(.5, 0, 0), .32)
		shell.stud(Vector3(.096, .112, 0), Vector3.UP, .139, 1.36)
		_mesh = shell.mesh()
	if batch.node == null:
		batch.prepare("DistrictEnamel", _mesh, LIMIT, _material)
	else:
		batch.meshes.mesh = _mesh
	_shine = Swatch.SWATCH[key][Swatch.INLAY]


func idle_pieces() -> Array[Node]:
	var spare: Array[Node] = []
	if is_instance_valid(batch.node) and batch.node.get_parent() == null:
		spare.append(batch.node)
	return spare


func begin(now: int, player: Vector2, light: bool, packed: bool) -> void:
	batch.used = 0
	tick = now
	hero = player
	calm = ViewPrefs.reduced_motion
	few = light or calm or ViewPrefs.effects_density == "low"
	crowded = packed


## A body-led windup needs no hidden ray cast. Track the facing and retain
## only the most recent visible warning for its release accent.
func note(reader: WorldReader, i: int, tg: Dictionary, pending: Dictionary, ink: Ink) -> void:
	var key: StringName = tg[&"regional_motion"]
	prepare(key)
	if district != key:
		return
	var k := reader.actor_kind(i)
	var p := clampf(float(tg.progress) * .001, 0.0, 1.0)
	var pos := reader.actor_pos(i)
	var d := Kin.dir(reader.actor_facing(i))
	if tg.shape == &"discs":
		# Armed mines, including ones whose owner is already placing the
		# next load. Use their real in-world centres and visible fuse.
		for center: Vector2 in tg.centers:
			_ring(ink, center, tg.radius, d, p, -1.0)
		return
	if reader.actor_state(i) == WorldReader.STATE_ACTIVE:
		if tg.shape == &"lane" and tg.has("obb"):
			_runner(tg.obb, p)
		elif tg.shape == &"lob":
			_lob(tg, p)
		return
	if reader.actor_state(i) != WorldReader.STATE_WINDUP:
		return
	var id := reader.actor_id(i)
	var row: Dictionary = pending.get(id, {})
	if row.is_empty():
		row = {"kind": k, "key": key, "beat": -1}
		pending[id] = row
	row.tg = tg
	row.origin = pos
	row.dir = d
	row.p = p
	row.radius = reader.actor_radius(i)
	draw(ink, row, -1.0)


func draw(ink: Ink, row: Dictionary, age: float) -> void:
	var tg: Dictionary = row.tg
	if tg.shape == &"disc":
		_ring(ink, tg.center, tg.radius, row.dir, row.p, age)
	elif tg.has("obb"):
		_lane(ink, tg.obb, row.origin, row.p, age)
	else:
		_muzzle(ink, row, age)


## Direction and distance scale independently. Collapse secondary pieces in
## a crowd and give the hero's feet priority over the decorative fragments.
func _chip(
	p: Vector2, dir: Vector2, y: float, length: float, rise: float, width: float, heat: float
) -> void:
	if batch.used >= LIMIT or length < .007 or width < .008:
		return
	var distance := p.distance_squared_to(hero)
	if distance < .093:
		return
	var lift := .12 if distance < .34 else y
	var forward := SimPlane.to_3d(dir, rise).normalized()
	var side := forward.cross(Vector3.UP).normalized()
	var above := side.cross(forward)
	var axes := Basis(forward * length, above * width, side * width)
	batch.place(SimPlane.to_3d(p, lift), axes, heat)


func _pool(ink: Ink, at: Vector2, radius: float, charge: float) -> void:
	if few or crowded or ink.count > 384:
		return
	ink.halo(at, radius, .073, Color(_shine, .22 + .38 * charge), Ink.GLOW)


## Every region has a characteristic motion. The late, overlapping sweeps
## of a crescent contrast with the metered clapper or the forward thorn.
func _sweep(p: float) -> float:
	if calm:
		return 0.0
	match district:
		&"shade":
			return .58 * sin(p * PI) * (1.0 - smoothstep(.5, .82, p))
		&"orbit", &"glass":
			return (1.0 - p) * (1.06 if district == &"orbit" else -.42)
		&"briar":
			return -.23 * sin(PI * p)
		&"toll":
			return .12 * sin(TAU * (tick % 15) / 15.0)
	return 0.0


func _charge(p: float) -> float:
	if calm:
		return p
	match district:
		&"toll":
			return maxf(p, .68 * smoothstep(8.0, 14.0, tick % 15))
		&"shade":
			return maxf(p * .44, smoothstep(.57, .98, p))
		&"briar":
			return sqrt(p)
		&"cinder":
			return maxf(p, .45 * sin(PI * p * 3))
	return p


## A ring's enamel rides just inside its authoritative edge. Winds close
## inwards. Release sends the pieces back out without covering the boundary.
func _ring(ink: Ink, center: Vector2, radius: float, d: Vector2, p: float, age: float) -> void:
	var release := age >= 0.0
	var charge := 1.0 if release else _charge(p)
	var power := 1.0 - age if release else .53 + charge * .47
	var t := 0.0 if calm else maxf(age, 0.0)
	var spin := _sweep(p) + t * .47
	var count := 1 if crowded else (2 if few else 4)
	var reach := minf(.32, radius * .31)
	var dist := radius * (.39 + .32 * t if release else .748 - .15 * charge)
	for j in count:
		var ray := d.rotated(spin + TAU * j / count)
		var aim := ray if release else -ray
		var point := center + ray * dist
		var height := .102 + (.155 * sin(PI * t) if release else charge * .047)
		_chip(
			point, aim, height, reach * power, .56 if release else .16, reach * .72 * power, charge
		)
		if j == 0:
			_pool(ink, point, reach, charge)


## A charge or shield tells from the leading shoulder, inside the actual
## clipped lane. Do not extend decorative geometry down the target line.
func _lane(ink: Ink, lane: Obb, origin: Vector2, p: float, age: float) -> void:
	var d := lane.axis_u
	var side := lane.axis_v
	var charge := 1.0 if age >= 0 else _charge(p)
	var t := 0.0 if calm else maxf(age, 0)
	var weight := (1.0 - age) if age >= 0 else .58 + charge * .42
	var front := .51 + .19 * charge + t * .45
	var length := minf(.33, lane.half.x * .5)
	var along := (origin - lane.center).dot(d) + front
	var x := clampf(along, -lane.half.x + length * .55, lane.half.x - length * .55)
	var center := lane.center + d * x
	var w := minf(.23, lane.half.y * .57)
	for z in 1 if crowded else 2:
		var sign_z := 1 if z == 0 else -1
		var at := center + side * lane.half.y * .57 * sign_z
		_chip(at, d.rotated(_sweep(p) * sign_z), .134, length * weight, .28, w * weight, charge)
		if not few:
			_chip(at - d * .19, d, .099, length * .53 * weight, .14, w * .57 * weight, charge * .58)
	_pool(ink, center, .35, charge)


func _runner(lane: Obb, p: float) -> void:
	if crowded or lane.half.x < .16:
		return
	var edge := lane.center - lane.axis_u * (lane.half.x - .14)
	for z: int in [-1, 1]:
		var at := edge + lane.axis_v * (z * lane.half.y * .67)
		_chip(at, lane.axis_u, .096, .212, .12, .113, p)


## A body-led shot has no lane to disclose. Use only its visible facing.
## Two lights approach the aperture then split as the muzzle fires.
func _muzzle(ink: Ink, row: Dictionary, age: float) -> void:
	var h := .57
	var reach := float(row.radius) + .114
	match row.kind:
		WorldReader.KIND_ARC_CASTER:
			h = 1.24
		WorldReader.KIND_BOMB_DRONE, WorldReader.KIND_LENS_DRONE:
			h = 1.23
		WorldReader.KIND_SNIPER:
			h = .75
			reach = .81
		WorldReader.KIND_NEEDLE:
			reach = .64
	var release := age >= 0
	var t := 0.0 if calm else maxf(age, 0)
	var power := (1.0 - age) if release else .5 + .5 * _charge(row.p)
	var charge := 1.0 if release else _charge(row.p)
	var d: Vector2 = row.dir
	var side := d.orthogonal()
	var center: Vector2 = row.origin + d * (reach + .154 * t)
	var gap := .146 + (.196 * t if release else .174 * (1.0 - charge))
	for j in 1 if crowded else 2:
		var z := 1 if j == 0 else -1
		var point := center + side * z * gap
		var twist := (.65 * t if release else -.27) + _sweep(row.p)
		_chip(point, d.rotated(twist * z), h, .297 * power, .21 + .36 * t, .18 * power, charge)
		if not few:
			_chip(
				point - d * .19,
				d.rotated(-twist * z),
				h - .042,
				.143 * power,
				.29,
				.098 * power,
				charge
			)
	_pool(ink, center, .344, charge)


## Follow an actual airborne bomb. The in-flight altitude matches the
## lob in the existing telegraph view. Never paint a speculative impact.
func _lob(tg: Dictionary, p: float) -> void:
	var d: Vector2 = (tg.to as Vector2) - (tg.from as Vector2)
	if d.is_zero_approx() or crowded:
		return
	var at: Vector2 = tg.from + d * p
	var altitude := BombDroneAvatar.HOVER_Y * (1.0 - p) + 2.4 * p * (1.0 - p) + .12
	var axis := d.normalized()
	_chip(at - axis * .166, axis, altitude, .245, .37, .189, .97)


## The two existing beam endpoints also own its moving lens. This is
## called only for a valid healing target and needs no additional scan.
func mend(key: StringName, from: Vector2, to: Vector2) -> void:
	prepare(key)
	if district == &"" or key != district or from.is_equal_approx(to):
		return
	var d := (to - from).normalized()
	var period := 15.0 if key == &"toll" else 24.0
	var t := .64 if calm else fmod(tick, period) / period
	var current := from.lerp(to, t)
	var height := lerpf(1.55, .60, t)
	var side := d.orthogonal() * (.112 + .067 * (1.0 - t))
	for z: int in [-1, 1]:
		_chip(current + side * z, d.rotated(z * _sweep(t)), height, .247, -.24, .148, .87)
	if not few:
		_chip(to + d * .21, -d, .61, .22, -.27, .187, .74 + .21 * t)
