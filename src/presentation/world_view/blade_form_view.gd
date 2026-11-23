class_name BladeFormView
extends Node3D
## docs/design/WAND.md, the Blade pool's "You see" column; owner W5: "the slash becomes a spell": what the
## Blade's cards do to the slash that neither the laser blade (KitView) nor the attack forms (AttackFormView) draw,
## read each sync from WorldReader.blade_forms() and the live projectiles' specs. Presentation only (EI-07): it decides
## nothing, and its timing is sim ticks.
##
## - the finisher's wave, Wave / Split Wave / Counter: each flying slash (a player bolt whose spec has an arc width) is
##   a crescent (BladeWaveLook), as wide as its arc, bowed forward along its flight with a short smear behind, in its
##   element's colour (a counter's is the big one); where one ends (its range run out, a wall) a small cut flash;
## - Afterimage, Double Slash, a trigger's slash, a back copy: a ghost slash sweeping its arc (a mirrored echo sweeps
##   the other way, so a Double Slash reads as a criss-cross);
## - Fissure: the crack line growing ahead while it waits, then its eruption;
## - Parry Edge: a white spark star where a shot was cut;
## - Counter: a ring flash round the hero; Finisher+: its big shockwave ring;
## - Orbit Blades: a blade at each orbiting blade's place, turning.
## One ImmediateMesh, rebuilt each sync; flat marks on the floor use the hero's cool core, never a hostile hue.
## The crescents and the ghost slashes are instances of one mesh
## per shape (a crescent's width and radius; a ghost's width, reach, way and age in ticks), baked once with the same
## band, colours and height, in a MultiMesh each (BakedMeshPools): a crowd of them costs a transform each, not 84
## vertices each. They look the same as before.

## VFX_PACK N3: the pack draws the Blade's forms: the baked crescents and ghost slashes wear a copy of
## rim_area_04's material, the fissure's eruption is vfx_impact_02, the parry spark vfx_hit_04 and the counter's and
## finisher's rings the pulse areas; false (or a full family): the old looks.
const PACK_BLADE := true
## The pack scenes' size per metre: an eruption's impact per metre of its width, a pulse area's 4.5 m across at 1.
const ERUPT_PER_M := 0.6
const ERUPT_SPACING := 1.6
const ERUPT_MAX := 3
const PARRY_SCALE := 0.4
## The cut flash where a flying slash ends: the pack hit per metre of the crescent's half-width, and how far ahead of
## its centre (m).
const WAVE_END_PER_M := 0.7
const WAVE_END_AHEAD := 0.25
const PULSE_M := 4.5
const ONCE_KEEP_TICKS := 90
const HEIGHT := 0.45
const FLOOR := 0.04
const GHOST_TICKS := 14
const GHOST_SWEEP := 6
const LINE_TICKS := 20
const SPARK_TICKS := 10
const RING_TICKS := 14
const ARC_SEGMENTS := 14
## A crescent's bow: its radius past the bolt's own, and the widest it is drawn (radians, half).
const CRESCENT_R := 0.45
const CRESCENT_MAX_HALF := 1.2
const SPARK := Color(1.0, 0.97, 0.85, 1.0)
## The baked shapes (BakedMeshPools keys' first value).
const SHAPE_CRESCENT := 0
const SHAPE_GHOST := 1
const SHAPE_GHOST_MIRROR := 2

## What the last sync drew, by kind (the tests read it): crescent, ghost, crack, line, spark, ring, blade.
var drawn := {}
## True once a sync with nothing to draw drew the empty mesh: later empty syncs return at once.
var quiet := false
var _mesh := ImmediateMesh.new()
var _node := MeshInstance3D.new()
var _mat := StandardMaterial3D.new()
var _core := ThemePalette.color(&"player_core")
var _looks := {}
## The build digest read once a sync (the crescents' look cache keys on it), and the baked shapes' pools.
var _digest := ""
var _baked := BakedMeshPools.new()
## The pack the view hangs under (null: none), the rim material of the baked bands, and what each effect of
## the pack chose when it began: key -> [PACK or OLD, tick].
var _pack: PackFx = null
var _rim: ShaderMaterial
var _once := {}
## The crescents in flight at the last sync: projectile id -> [position, direction, half-width, colour].
var _flying := {}
var _was_flying := {}


func _init() -> void:
	name = "BladeFormView"
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_node.mesh = _mesh
	_node.material_override = _mat
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.extra_cull_margin = 16.0
	add_child(_node)
	_baked.name = "Baked"
	add_child(_baked)


func sync(reader: WorldReader) -> void:
	var tick := reader.tick()
	_digest = reader.attack_digest()
	var b := reader.blade_forms()
	# Nothing to draw, and the last sync drew the empty mesh and pools already: rebuilding them changes nothing
	var empty: bool = (
		(b["fx"] as Array).is_empty()
		and (b["cracks"] as Array).is_empty()
		and (b["blades"] as PackedVector2Array).is_empty()
		and not _any_crescent(reader)
	)
	if empty and quiet:
		return
	quiet = empty
	_mesh.clear_surfaces()
	drawn = {}
	_pack = BladePack.pack_of(self) if PACK_BLADE else null
	if _pack != null and _rim == null:
		_rim = BladePack.rim_material(_core)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_baked.begin()
	var any := false
	any = _crescents(reader) or any
	for f: Dictionary in b["fx"]:
		any = _fx(f, tick, reader.player_pos()) or any
	for c: Dictionary in b["cracks"]:
		any = _crack(c) or any
	for p in b["blades"]:
		any = _blade(p, tick) or any
	if not any:  # an empty surface is an error: close it on a degenerate triangle
		for k in 3:
			_mesh.surface_set_color(Color(0, 0, 0, 0))
			_mesh.surface_add_vertex(Vector3.ZERO)
	_mesh.surface_end()
	_baked.finish()


func _count(kind: StringName) -> void:
	drawn[kind] = int(drawn.get(kind, 0)) + 1


## Some player projectile flies as a crescent.
func _any_crescent(reader: WorldReader) -> bool:
	for i in reader.projectile_count():
		if (
			reader.projectile_team(i) == 0
			and _crescent_of(reader, reader.projectile_spec_key(i)).x > 0.0
		):
			return true
	return false


## The arc width (1/4096 turns) a player projectile's spec gives its crescent (x; 0: not a flying slash) and its
## radius (y), cached per build digest.
func _crescent_of(reader: WorldReader, key: String) -> Vector2:
	return _look_of(reader, key)[0]


## [arc width and radius (as _crescent_of), colour: the spec's first element's, else the hero's core].
func _look_of(reader: WorldReader, key: String) -> Array:
	if key == "":
		return [Vector2.ZERO, _core]
	var sig := _digest + "|" + key
	if not _looks.has(sig):
		if _looks.size() > 64:
			_looks.clear()
		var s := reader.attack_spec_at(key)
		var bolt := int(s.get("form", -1)) == WorldReader.FORM_BOLT
		var els: Array = Array(s.get("elements", PackedStringArray()))
		_looks[sig] = [
			Vector2(float(s.get("half_arc", 0)) if bolt else 0.0, float(s.get("radius_m", 0.0))),
			AttackFormLooks.element_color(StringName(els[0])) if not els.is_empty() else _core,
		]
	return _looks[sig]


func _crescents(reader: WorldReader) -> bool:
	var swap := _was_flying
	_was_flying = _flying
	_flying = swap
	_flying.clear()
	for i in reader.projectile_count():
		if reader.projectile_team(i) != 0:
			continue
		var both := _look_of(reader, reader.projectile_spec_key(i))
		var look: Vector2 = both[0]
		if look.x <= 0.0:
			continue
		var p := reader.projectile_pos(i)
		var v := reader.projectile_vel(i)
		var yaw := v.angle() if v.length() > 0.0001 else 0.0
		var half := minf(TAU * look.x / 4096.0, CRESCENT_MAX_HALF)
		# As wide as the old band's chord: the arc's half-width round its radius
		var half_w := snappedf((CRESCENT_R + look.y) * sin(half), 0.01)
		var xf := Transform3D(Basis(Vector3.UP, yaw), SimPlane.to_3d(p))
		if _baked.add([SHAPE_CRESCENT, half_w, both[1]], xf, _bake_wave):
			_count(&"crescent")
		_flying[reader.projectile_id(i)] = [p, Vector2.from_angle(yaw), half_w, both[1]]
	if _pack != null:
		for id: int in _was_flying:
			if not _flying.has(id):
				_wave_end(_was_flying[id])
	return false  # the crescents are the pools' (the ImmediateMesh's surface doesn't hold them)


## A crescent's baked mesh: key [SHAPE_CRESCENT, half-width, colour].
func _bake_wave(key: Array) -> ArrayMesh:
	return BladeWaveLook.mesh(key[1], HEIGHT, BladeWaveLook.material(key[2]))


## A flying slash ended (its range run out, or a wall): the pack's cut flash where its front was, in its colour.
func _wave_end(last: Array) -> void:
	if not _pack.has_room(&"hit"):
		return
	var at: Vector2 = (last[0] as Vector2) + (last[1] as Vector2) * WAVE_END_AHEAD
	var scale := clampf(float(last[2]) * WAVE_END_PER_M, 0.25, 1.0)
	var colors := BladePack.colors_of(last[3])
	if _pack.spawn(&"vx8_cut", SimPlane.to_3d(at, HEIGHT), scale, colors) != null:
		_count(&"wave_end")


## Ghost slash `key` (SHAPE_GHOST or SHAPE_GHOST_MIRROR, half-width in radians, reach, age) as a mesh round the
## origin, aimed along +x, exactly the band _arc_band drew for it, swept and faded at its age.
func _bake(key: Vector4) -> ArrayMesh:
	var half := key.y
	var age := int(key.w)
	var sweep := clampf(float(age + 1) / GHOST_SWEEP, 0.0, 1.0)
	var fade := 1.0 - clampf(float(age - GHOST_SWEEP) / (GHOST_TICKS - GHOST_SWEEP), 0.0, 1.0)
	var reach := key.z
	var from := -half
	var to := -half + 2.0 * half * sweep
	if int(key.x) == SHAPE_GHOST_MIRROR:
		from = half - 2.0 * half * sweep
		to = half
	return _band_mesh(
		Vector2.ZERO, from, to, reach * 0.45, reach, _core.lerp(Color.WHITE, 0.3), 0.45 * fade
	)


## _arc_band's triangles at HEIGHT as an ArrayMesh (its vertex colours baked in).
func _band_mesh(
	centre: Vector2, a0: float, a1: float, r0: float, r1: float, c: Color, alpha: float
) -> ArrayMesh:
	var uvs := PackedVector2Array()
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var inner := Color(c, alpha * 0.25)
	var outer := Color(c.lerp(Color.WHITE, 0.25), alpha)
	for k in ARC_SEGMENTS:
		var t0 := lerpf(a0, a1, float(k) / ARC_SEGMENTS)
		var t1 := lerpf(a0, a1, float(k + 1) / ARC_SEGMENTS)
		var d0 := Vector2(cos(t0), sin(t0))
		var d1 := Vector2(cos(t1), sin(t1))
		# Clockwise seen from above for a0 < a1 (the pack rim shader culls back faces)
		for pair: Array in [
			[d0 * r0, inner],
			[d1 * r1, outer],
			[d0 * r1, outer],
			[d0 * r0, inner],
			[d1 * r0, inner],
			[d1 * r1, outer],
		]:
			verts.append(SimPlane.to_3d(centre + (pair[0] as Vector2), HEIGHT))
			# The band seen as the rim of a disc (the rim material's masks are radial), 0.5 at its centre
			uvs.append(Vector2(0.5, 0.5) + 0.5 * (pair[0] as Vector2) / maxf(r1, 0.01))
			cols.append(pair[1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, _rim if _rim != null else _mat)
	return m


## How many crescents and ghost slashes the last sync laid out as instances.
func baked_drawn() -> int:
	return _baked.used_total()


func _fx(f: Dictionary, tick: int, hero: Vector2) -> bool:
	var age := tick - int(f["tick"])
	var at: Vector2 = f["pos"]
	var yaw := TAU * float(f["angle"]) / 4096.0
	match int(f["kind"]):
		WorldReader.BLADE_FX_ARC, WorldReader.BLADE_FX_ARC_MIRROR:
			return _ghost(f, age, at, yaw)
		WorldReader.BLADE_FX_LINE:
			return _eruption(f, tick, age, at, yaw)
		WorldReader.BLADE_FX_PARRY:
			return _spark(f, tick, age, at, yaw)
		WorldReader.BLADE_FX_COUNTER, WorldReader.BLADE_FX_BURST:
			return _ring(f, tick, age, at, hero)
	return false


## A ghost slash sweeping its arc (a mirrored echo the other way: a criss-cross).
func _ghost(f: Dictionary, age: int, at: Vector2, yaw: float) -> bool:
	if age > GHOST_TICKS:
		return false
	var half := minf(TAU * float(f["a"]) / 4096.0, PI)
	var reach := 0.45 + float(f["b"])
	var way := (
		SHAPE_GHOST_MIRROR if int(f["kind"]) == WorldReader.BLADE_FX_ARC_MIRROR else SHAPE_GHOST
	)
	var xf := Transform3D(Basis(Vector3.UP, yaw), SimPlane.to_3d(at))
	if _baked.add(Vector4(way, half, reach, maxi(age, 0)), xf, _bake):  # A baked shape
		_count(&"ghost")
	return false  # the ghosts are the pools' (the ImmediateMesh's surface doesn't hold them)


## Fissure's eruption: the line lit on the floor and spikes of light rising along it.
func _eruption(f: Dictionary, tick: int, age: int, at: Vector2, yaw: float) -> bool:
	if age > LINE_TICKS:
		return false
	var fade := 1.0 - float(age) / LINE_TICKS
	var length := float(f["a"])
	var width := float(f["b"])
	var dir := Vector2(cos(yaw), sin(yaw))
	var packed := _packed(f, tick, _erupt_play.bind(at, dir, length, width))
	_quad(at, at + dir * length, width * (1.0 + 0.4 * fade), FLOOR, _core, 0.55 * fade)
	for k in 0 if packed else int(length / 0.5):
		var c := at + dir * (0.25 + 0.5 * k)
		var side := 0.25 if k % 2 == 0 else -0.25
		var tip := c + Vector2(-dir.y, dir.x) * side * width
		_spike(c, tip, 0.12, (0.4 + 0.9 * fade) * (1.0 if k % 3 else 1.3), _core, fade)
	_count(&"line")
	return true


## Parry Edge's spark: a white star where the shot was cut.
func _spark(f: Dictionary, tick: int, age: int, at: Vector2, yaw: float) -> bool:
	if age > SPARK_TICKS:
		return false
	if _packed(f, tick, _spark_play.bind(at)):
		_count(&"spark")
		return false  # the pack draws it: nothing in the surface
	var fade := 1.0 - float(age) / SPARK_TICKS
	var s := 0.2 + 0.35 * (1.0 - fade)
	for k in 4:
		var a := yaw + PI * 0.25 * k
		var d := Vector2(cos(a), sin(a)) * s
		_quad(at - d, at + d, 0.04, HEIGHT, SPARK, fade)
	_count(&"spark")
	return true


## A counter's ring flash round the hero, or Finisher+'s shockwave ring at its radius.
func _ring(f: Dictionary, tick: int, age: int, at: Vector2, hero: Vector2) -> bool:
	if age > RING_TICKS:
		return false
	var p := float(age) / RING_TICKS
	var big := int(f["kind"]) == WorldReader.BLADE_FX_BURST
	if _packed(f, tick, _ring_play.bind(float(f["a"]) if big else 1.2, at if big else hero, big)):
		_count(&"ring")
		return false  # the pack draws it: nothing in the surface
	var r := (float(f["a"]) if big else 1.2) * (0.3 + 0.7 * p)
	_arc_band(
		at if big else hero, 0.0, TAU, maxf(r - 0.15, 0.0), r, FLOOR + 0.02, _core, 0.6 * (1.0 - p)
	)
	_count(&"ring")
	return true


## A fissure waiting to erupt: a thin crack that grows ahead until it bursts.
func _crack(c: Dictionary) -> bool:
	var yaw := TAU * float(c["angle"]) / 4096.0
	var grow := 1.0 - clampf(float(c["left"]) / 18.0, 0.0, 1.0)
	var at: Vector2 = c["pos"]
	var to := at + Vector2(cos(yaw), sin(yaw)) * float(c["length"]) * (0.2 + 0.8 * grow)
	_quad(at, to, 0.05, FLOOR, _core.lerp(Color.WHITE, 0.4), 0.5 + 0.4 * grow)
	_count(&"crack")
	return true


## An orbiting blade: a slim diamond turning with the tick.
func _blade(p: Vector2, tick: int) -> bool:
	var yaw := float(tick) * 0.35
	var d := Vector2(cos(yaw), sin(yaw)) * 0.28
	_quad(p - d, p + d, 0.07, HEIGHT, _core.lerp(Color.WHITE, 0.5), 0.9)
	_count(&"blade")
	return true


# --- Mesh pieces (triangles, world space on the sim plane) ----------------------------------------------------------
func _v(p: Vector2, h: float, c: Color) -> void:
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(SimPlane.to_3d(p, h))


## A band of an arc round `centre` from angle `a0` to `a1` (radians, sim plane), between radii r0 and r1.
func _arc_band(
	centre: Vector2, a0: float, a1: float, r0: float, r1: float, h: float, c: Color, alpha: float
) -> void:
	var inner := Color(c, alpha * 0.25)
	var outer := Color(c.lerp(Color.WHITE, 0.25), alpha)
	for k in ARC_SEGMENTS:
		var t0 := lerpf(a0, a1, float(k) / ARC_SEGMENTS)
		var t1 := lerpf(a0, a1, float(k + 1) / ARC_SEGMENTS)
		var d0 := Vector2(cos(t0), sin(t0))
		var d1 := Vector2(cos(t1), sin(t1))
		_v(centre + d0 * r0, h, inner)
		_v(centre + d0 * r1, h, outer)
		_v(centre + d1 * r1, h, outer)
		_v(centre + d0 * r0, h, inner)
		_v(centre + d1 * r1, h, outer)
		_v(centre + d1 * r0, h, inner)


## A flat strip from `a` to `b`, `width` wide, at height h.
func _quad(a: Vector2, b: Vector2, width: float, h: float, c: Color, alpha: float) -> void:
	var d := b - a
	if d.length() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized() * width * 0.5
	var col := Color(c, alpha)
	_v(a - n, h, col)
	_v(a + n, h, col)
	_v(b + n, h, col)
	_v(a - n, h, col)
	_v(b + n, h, col)
	_v(b - n, h, col)


## An eruption's spike: a thin upright blade of light from `base` rising to `height`, leaning toward `tip`.
func _spike(
	base: Vector2, tip: Vector2, width: float, height: float, c: Color, alpha: float
) -> void:
	var d := (tip - base).normalized() * width
	var top := SimPlane.to_3d(base.lerp(tip, 0.3), height)
	_mesh.surface_set_color(Color(c, alpha * 0.3))
	_mesh.surface_add_vertex(SimPlane.to_3d(base - d, FLOOR))
	_mesh.surface_set_color(Color(c, alpha * 0.3))
	_mesh.surface_add_vertex(SimPlane.to_3d(base + d, FLOOR))
	_mesh.surface_set_color(Color(c.lerp(Color.WHITE, 0.4), alpha))
	_mesh.surface_add_vertex(top)


# --- v0.10.0 VX8: the pack's looks, each started once (a pack scene plays on its own) ---------------------------
## True when the pack draws effect `f` (kept per effect, so a look never swaps half way): `play` starts it on the first
## sync that sees it and says whether it could (no pack, or the family is full: the old look draws).
func _packed(f: Dictionary, tick: int, play: Callable) -> bool:
	if _pack == null:
		return false
	var at: Vector2 = f["pos"]
	var key := (
		"%d|%d|%d|%d" % [int(f["tick"]), int(f["kind"]), roundi(at.x * 100.0), roundi(at.y * 100.0)]
	)
	if not _once.has(key):
		if _once.size() > 64:
			for k: String in _once.keys():
				if tick - int((_once[k] as Array)[1]) > ONCE_KEEP_TICKS:
					_once.erase(k)
		_once[key] = [bool(play.call()), tick]
	return bool((_once[key] as Array)[0])


## Fissure's eruption: vfx_impact_02 spread along the line, one every ERUPT_SPACING m (at most ERUPT_MAX).
func _erupt_play(at: Vector2, dir: Vector2, length: float, width: float) -> bool:
	if not _pack.has_room(&"impact"):
		return false
	var n := clampi(ceili(length / ERUPT_SPACING), 1, ERUPT_MAX)
	var scale := clampf((width + 0.4) * ERUPT_PER_M, 0.4, 1.4)
	var colors := BladePack.colors_of(_core)
	var played := false
	for k in n:
		var p := at + dir * (length * (float(k) + 0.5) / n)
		played = _pack.spawn(&"vx8_erupt", SimPlane.to_3d(p, 0.0), scale, colors) != null or played
	return played


## Parry Edge's spark: vfx_hit_04 where the shot was cut.
func _spark_play(at: Vector2) -> bool:
	if not _pack.has_room(&"hit"):
		return false
	var colors := BladePack.colors_of(SPARK)
	return _pack.spawn(&"vx8_parry", SimPlane.to_3d(at, HEIGHT), PARRY_SCALE, colors) != null


## The counter's ring (radius 1.2 m, round the hero) or Finisher+'s (its radius): a pulse area on the floor.
func _ring_play(radius: float, at: Vector2, big: bool) -> bool:
	if not _pack.has_room(&"area"):
		return false
	var id := &"vx8_finisher" if big else &"vx8_counter"
	var scale := maxf(radius, 0.3) * 2.0 / PULSE_M
	return _pack.spawn(id, SimPlane.to_3d(at, FLOOR), scale, BladePack.colors_of(_core)) != null
