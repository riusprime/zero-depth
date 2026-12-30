extends RefCounted
## Extra strokes on top of the original warning, plus a short contact and
## release. All edges still come from TelegraphViews and stay fully visible.
const Ink := preload("cast_ink.gd")
const Fold := preload("fold_casts.gd")
const ROOT := WorldReader.KIND_ROOTBINDER
const THORN := WorldReader.KIND_THORNBACK
const BRIAR := WorldReader.KIND_BRIAR_CHARGER
const KEEPER := WorldReader.KIND_BELL_KEEPER
const WRAITH := WorldReader.KIND_CHAIN_WRAITH
const ECHO := WorldReader.KIND_ECHO_WARDEN
const RIDER := WorldReader.KIND_CARPET_RIDER
const GLASS := WorldReader.KIND_GLASSBLOWER
const SLING := WorldReader.KIND_SLING_NEEDLE
const KINDS := {
	ROOT: true,
	THORN: true,
	BRIAR: true,
	KEEPER: true,
	WRAITH: true,
	ECHO: true,
	RIDER: true,
	GLASS: true,
	SLING: true,
	Fold.STALKER: true,
	Fold.KNIGHT: true,
	Fold.REGENT: true,
	Fold.SENTRY: true,
	Fold.RAY: true,
	Fold.BLOOM: true,
	Fold.WEAVER: true,
}
const BARK := Color("#ba5921")
const SAP := Color("#dae749")
const BRASS := Color("#ffc268")
const LILAC := Color("#c17cff")
const SILK := Color("#ef3560")
const SUN := Color("#ffe671")
const BASE := 0.083
const TAIL := 16

var accents := preload("../regional_gear/attack_cues.gd").new()
var ink := Ink.new()
var fold := Fold.new()
var _host: Node3D
var _pending := {}
var _impacts: Array[Dictionary] = []
var _tick := -1
var _few := false
var _still := false
var _crowded := false
var _few_until := -1
var _crowded_until := -1


func live() -> bool:
	return (
		not _pending.is_empty()
		or not _impacts.is_empty()
		or ink.count > 0
		or accents.batch.used > 0
	)


func prepare(host: Node3D) -> void:
	_host = host
	ink.prepare()


func begin(reader: WorldReader, warnings := 0) -> void:
	ink.count = 0
	fold.clear()
	fold.hero = reader.player_pos()
	var now := reader.tick()
	if now < _tick or now - _tick > TAIL:
		_pending.clear()
		_impacts.clear()
		_few_until = -1
		_crowded_until = -1
	_tick = now
	_still = ViewPrefs.reduced_motion
	# Save room in the shared draw for simultaneous casts. Keep every danger
	# boundary and the moving primary stroke. Hold detail until the burst clears.
	var load_count := warnings + _impacts.size()
	if load_count >= 7:
		_few_until = now + TAIL
	if load_count >= 13:
		_crowded_until = now + TAIL
	_crowded = now <= _crowded_until
	_few = _still or now <= _few_until or ViewPrefs.effects_density == "low"
	accents.begin(now, fold.hero, _few, _crowded)
	# Consume the sim's actual state transition. The first toll and first
	# echo go straight to another windup without visiting ACTIVE.
	for id: int in _pending.keys():
		var row: Dictionary = _pending[id]
		var i := reader.actor_index(id)
		if i >= 0 and reader.actor_kind(i) == row.kind:
			var state := reader.actor_state(i)
			var winding := state == WorldReader.STATE_WINDUP
			var double: bool = row.kind == KEEPER or row.kind == ECHO
			if winding and (not double or reader.actor_spell(i) == row.beat):
				continue
			# Some releases only last a tick. If a render frame skipped it,
			# recover a completed tell, never a cancelled glass shot.
			var late: bool = state == WorldReader.STATE_RECOVER and row.p >= 0.86
			# Shade can lose a cast if the hero crossed behind the attacker.
			if row.get("key", &"") == &"shade":
				late = false
			if row.kind == Fold.STALKER and state == WorldReader.STATE_ACTIVE:
				# A door can close across a leap. Contact at an unreachable mark
				# would show a false hit even though the simulation cancelled it.
				if reader.actor_pos(i).distance_squared_to(row.tg.center) > 0.35:
					_pending.erase(id)
					continue
			if state == WorldReader.STATE_ACTIVE or winding or (late and row.kind != GLASS):
				row.start = now
				_impacts.append(row)
		_pending.erase(id)
	for slot in range(_impacts.size() - 1, -1, -1):
		var row: Dictionary = _impacts[slot]
		var age := float(now - row.start) / (9.0 if _still else float(TAIL))
		if age >= 1.0:
			_impacts.remove_at(slot)
		elif row.has("key"):
			accents.draw(ink, row, age)
		else:
			_paint(row.kind, row.tg, row.origin, 1.0, age)


func note(reader: WorldReader, i: int, tg: Dictionary) -> void:
	if tg.has(&"regional_motion"):
		accents.note(reader, i, tg, _pending, ink)
		return
	var k := reader.actor_kind(i)
	if not KINDS.has(k):
		return
	var state := reader.actor_state(i)
	if state == WorldReader.STATE_ACTIVE and (k == BRIAR or k == RIDER):
		if tg.has("obb"):
			_trail(tg.obb, reader.actor_state_ticks(i), k == RIDER)
		return
	if state != WorldReader.STATE_WINDUP:
		return
	var id := reader.actor_id(i)
	var p := float(tg.progress) * 0.001
	var row: Dictionary = _pending.get(id, {})
	if row.is_empty():
		row = {"kind": k, "beat": reader.actor_spell(i), "facing": -1}
		_pending[id] = row
	if (k == SLING or k == Fold.SENTRY) and not tg.has("obbs"):
		# The Sling's body cue has no lanes. Only query them on first
		# sight and when the shooter actually changes aim.
		var facing := reader.actor_facing(i)
		if row.facing != facing:
			row.tg = reader.telegraph(i)
			row.facing = facing
	else:
		row.tg = tg
	row.p = p
	row.origin = reader.actor_pos(i)
	_paint(k, row.tg, row.origin, p, -1.0)


func finish() -> void:
	fold.finish(_host)
	accents.batch.finish(_host)
	if ink.batch == null or ink.batch.visible_instance_count == ink.count:
		return
	# Keep the shared batch ready for a cast, outside the tree when idle.
	if ink.count == 0:
		_host.remove_child(ink.batch_view)
	elif ink.batch.visible_instance_count == 0:
		_host.add_child(ink.batch_view)
	ink.batch.visible_instance_count = ink.count


func _paint(k: int, tg: Dictionary, origin: Vector2, p: float, age: float) -> void:
	match k:
		ROOT:
			for lane: Obb in tg.obbs:
				_bramble(lane, p, age)
				if not _still and not _crowded:
					_root_cast(origin, lane, p, age)
		WRAITH:
			_chain(tg.obb, p, age)
		KEEPER, ECHO:
			_toll(tg, p, age)
		RIDER, BRIAR:
			_rush(tg.obb, p, age, k == RIDER)
		GLASS, THORN, SLING:
			_fan(origin, tg.obbs, p, age, k)
		Fold.STALKER, Fold.KNIGHT, Fold.SENTRY, Fold.REGENT, Fold.RAY, Fold.BLOOM, Fold.WEAVER:
			if (k == Fold.REGENT or k == Fold.KNIGHT) and _host.is_inside_tree():
				var cam := _host.get_viewport().get_camera_3d()
				if cam != null:
					var back := cam.global_basis.z
					fold.camera_shift = SimPlane.to_sim(back) / maxf(back.y, 0.21)
			fold.draw(ink, k, tg, origin, p, age, _few)


## The caster plaits a vine along each crossing lane. Forked thorns lift
## out of the lit cuts together and shed a pair of falling leaves.
func _bramble(lane: Obb, p: float, age: float) -> void:
	var u := lane.axis_u
	var v := lane.axis_v
	var at := lane.center - u * lane.half.x
	var length := lane.half.x * 2.0
	var n := clampi(ceili(length * (1.13 if _few else 1.68)), 1, 16)
	if _crowded:
		n = mini(n, 5)
	var step := length / n
	var fade := 1.0 - maxf(age, 0.0)
	var hit := age >= 0.0
	var height := 0.0 if _still or not hit else 0.49 * fade
	for j in n:
		var side := 1 if j % 2 == 0 else -1
		var q := clampf(p * (n + 2.0) - j, 0.0, 1.0)
		if q <= 0.0:
			break
		var tip := at + u * step + v * (side * lane.half.y * 0.38)
		ink.mark(at, at.lerp(tip, q), 0.145, BASE, Color(BARK, fade))
		var fork := at.lerp(tip, 0.43)
		var leaf := fork + (u * step * 0.38 - v * (side * lane.half.y * 0.65)) * q
		ink.mark(fork, leaf, 0.15 * q, BASE, Color(SAP, q * fade), Ink.LEAF, height)
		if not _few and (hit or p > 0.65):
			ink.mark(fork, tip, 0.052, BASE + 0.01, Color(SUN, fade * q))
		at = tip


## A spectral hook pulls the interlocking links taut, then recoils.
func _chain(lane: Obb, p: float, age: float) -> void:
	var u := lane.axis_u
	var v := lane.axis_v
	var start := lane.center - u * lane.half.x
	var fade := 1.0 - maxf(age, 0.0)
	var reach := lane.half.x * 2.0 * smoothstep(0.0, 0.94, p)
	if age >= 0.0 and not _still:
		reach *= 1.0 - smoothstep(0.3, 1.0, age)
	var n := maxi(1, ceili(reach / (0.53 if _few else 0.39)))
	if _crowded:
		n = mini(n, 12)
	var y := BASE + (0.33 * fade if age >= 0.0 and not _still else 0.0)
	for j in n:
		var a := start + u * (reach * j / n)
		var b := start + u * (reach * (j + 1) / n)
		var phase := float(j) / n
		var pulse := sin((phase - p) * TAU)
		var h := 0.0 if _still else (1.0 - phase) * (0.86 + 0.34 * pulse)
		var dh := (
			0.0
			if _still
			else ((1.0 - phase - 1.0 / n) * (0.86 + 0.34 * sin((phase + 1.0 / n - p) * TAU)) - h)
		)
		if j % 2 == 0:
			ink.mark(a, b, 0.28, y + h, Color(LILAC, fade), Ink.LINK, dh)
		else:
			ink.mark(a - u * 0.08, b + u * 0.08, 0.108, y + h, Color(BRASS, fade), Ink.THREAD, dh)
		if not _few:
			ink.halo(a, 0.32, y + h, Color(LILAC, 0.29 * fade), Ink.GLOW)
	var hook := start + u * reach
	if not _few:
		ink.halo(hook, 0.48, y, Color(LILAC, 0.59 * fade), Ink.GLOW)
	for side: int in [-1, 1]:
		var barb := hook + v * (lane.half.y * side * 0.83) - u * minf(reach, 0.32)
		ink.mark(hook, barb, 0.142, y, Color(SUN, fade), Ink.LEAF)


## Concentric brass scales progress outwards on a disc, annulus or mallet
## arc. The inner echo never reaches back inside the second beat's safe eye.
func _toll(tg: Dictionary, p: float, age: float) -> void:
	var c: Vector2 = tg.center
	var arc: bool = tg.shape == &"arc"
	var r0 := float(tg.get("inner", tg.get("own_r", 0.0)))
	var r1 := r0 + float(tg.reach) if arc else float(tg.get("outer", tg.get("radius")))
	var half := float(tg.half_arc) * TAU / 4096.0 if arc else PI
	var center := float(tg.angle) * TAU / 4096.0 if arc else 0.0
	var fade := 1.0 - maxf(age, 0.0)
	var f := p if age < 0.0 or _still else 0.51 + 0.49 * (1.0 - fade * fade)
	var r := lerpf(r0 + 0.14, r1 - 0.13, f)
	var segments := 9 if arc else (20 if _few else 32)
	var y := BASE + (fade * 0.19 if age >= 0.0 and not _still else 0.0)
	if not _still and not _crowded:
		_chime(c, r, center, half, arc, p, age)
	var prev := Vector2.from_angle(center - half)
	for j in range(1, segments + 1):
		var ray := Vector2.from_angle(center - half + 2.0 * half * j / segments)
		ink.mark(c + prev * r, c + ray * r, 0.12, y, Color(LILAC, fade))
		if j % 2 == 0 and not _crowded:
			var d := (prev + ray).normalized()
			ink.mark(
				c + d * maxf(r0, r - 0.31),
				c + d * (r + 0.09),
				0.13,
				y,
				Color(BRASS, fade),
				Ink.LEAF
			)
		if not _few and age >= 0.0:
			var echo := lerpf(r0 + 0.07, r, 0.63)
			ink.mark(c + prev * echo, c + ray * echo, 0.064, y, Color(BRASS, fade))
		prev = ray


func _rush(lane: Obb, p: float, age: float, silk: bool) -> void:
	var u := lane.axis_u
	var v := lane.axis_v
	var start := lane.center - u * lane.half.x
	var len := lane.half.x * 2.0
	var n := clampi(ceili(len * 0.83), 1, 10)
	var fade := 1.0 - maxf(age, 0.0)
	var tint := BRASS if silk else SAP
	if not _still and not _crowded:
		_sails(start, u, v, len, p, age, silk)
	for j in n:
		var q := clampf(p * (n + 1) - j, 0.0, 1.0)
		if q <= 0.0:
			break
		var back := start + u * (len * j / n)
		var tip := back + u * (minf(0.58, len / n) * q)
		for side: int in [-1, 1]:
			var end := back + v * (side * 0.71 * lane.half.y)
			ink.mark(end, tip, 0.11, BASE, Color(tint, q * fade), Ink.LEAF)
			if silk and not _few and j > 0:
				ink.mark(end, back - u * minf(0.39, len / n), 0.075, BASE, Color(SILK, q * fade))


func _trail(lane: Obb, ticks: int, silk: bool) -> void:
	if _still:
		return
	var u := lane.axis_u
	var v := lane.axis_v
	var tail := lane.center - u * lane.half.x
	var step := minf(1.0, 0.16 * ticks) * (0.56 if silk else 0.36)
	for side: int in [-1, 1]:
		var a := tail + v * (side * lane.half.y * 0.84)
		var y := 0.37 if silk else 0.16
		for j in 5:
			var b := a - u * step + v * (0.127 * sin(ticks * 0.55 - j))
			var c := SILK if silk else SAP
			var h := 0.31 + 0.27 * sin(ticks * 0.27 - j) if silk else BASE
			ink.mark(a, b, 0.24 - 0.022 * j, y, Color(c, 1.0 - 0.15 * j), Ink.THREAD, h - y)
			if not _few:
				ink.mark(a, b, 0.056, y + 0.052, Color(BRASS, 1.0 - 0.15 * j), Ink.THREAD, h - y)
			a = b
			y = h


## Short muzzle cues keep the Thornback's escape gap readable without
## covering the room in aim lines. Each bud opens on the actual launch ray.
func _fan(origin: Vector2, lanes: Array, p: float, age: float, k: int) -> void:
	var fade := 1.0 - maxf(age, 0.0)
	var tint := SAP if k == THORN else (BRASS if k == GLASS else SILK)
	var lift := 0.37 if k == THORN else (0.75 if k == GLASS else 0.48)
	for lane: Obb in lanes:
		var u := lane.axis_u
		var start := lane.center - u * lane.half.x
		# Ignore distant samples appended to a ray by a gravity well.
		if lanes.size() > 9 and start.distance_squared_to(origin) > 1.35:
			continue
		var len := minf(lane.half.x * 2.0, 0.28 + 0.72 * p)
		if len < 0.05:
			continue
		var back := start + u * (len * 0.24)
		var tip := start + u * len
		var thickness := 0.115 + 0.13 * p
		if not _still and not _crowded:
			# The fragments peel away from the caster and curl up before
			# the release. The tips stay on the true initial directions.
			var drift := (0.22 + 0.48 * p) * sin(p * PI) if age < 0.0 else 0.0
			var z := u.orthogonal()
			var spark := back + z * drift
			var flare := 0.38 + 0.62 * p
			var h := lift + (0.37 + 0.21 * sin(p * TAU)) * flare
			var dye := Color(tint, flare * fade)
			ink.mark(origin + z * 0.21, spark, 0.16, h, dye, Ink.LEAF, -0.07)
			ink.mark(spark, tip, 0.102, h - 0.07, dye, Ink.THREAD, lift - h + 0.07)
			if not _few:
				ink.halo(spark, 0.245, h, Color(tint, 0.49 * flare * fade), Ink.GLOW)
		ink.mark(
			back, tip, thickness, lift, Color(tint, fade), Ink.LINK if k == GLASS else Ink.LEAF
		)
		if p >= 0.65 and not _crowded:
			ink.mark(back.lerp(tip, 0.39), tip, 0.086, lift, Color(SUN, fade))
		if not _few and age >= 0.0:
			ink.halo(back, 0.13 + 0.23 * age, lift, Color(tint, fade * 0.72), Ink.GLOW)


## Forks of the Rootbinder plant each vine from above. Its final beat
## drives a travelling ridge of uneven, upright thorns along the seam.
func _root_cast(origin: Vector2, lane: Obb, p: float, age: float) -> void:
	var u := lane.axis_u
	var v := lane.axis_v
	var start := lane.center - u * lane.half.x
	var fade := 1.0 - maxf(age, 0.0)
	var count := 6 if _few else 13
	var d := start - origin
	var side := signf(d.dot(v))
	var a := origin + d * 0.13
	var y := 1.21
	var spread := smoothstep(0.0, 0.39, p)
	for j in range(1, count + 1):
		var t := float(j) / count * spread
		var b := origin.lerp(start, t) + u * (0.21 * sin(PI * t + p * TAU))
		var h := 1.21 - 1.12 * t + sin(t * PI) * (0.59 + 0.2 * sin(p * TAU))
		ink.mark(a, b, 0.112, y, Color(SAP, spread * fade), Ink.THREAD, h - y)
		if j % 2 == 0:
			var tip := b + u * (0.22 + 0.13 * sin(p * TAU + j)) + v * (side * 0.14)
			ink.mark(b, tip, 0.185, h, Color(SAP, spread * fade), Ink.LEAF, 0.23)
		a = b
		y = h
	var n := clampi(ceili(lane.half.x * 2.21), 1, 12)
	for j in n:
		var t := (j + 0.25) / n
		var base := start + u * (lane.half.x * t * 2.0)
		var q := smoothstep(0.0, 0.12, p - t * 0.85)
		var height := q * (0.23 + 0.18 * sin(j * 7.0 - 9.0 * p))
		if age >= 0.0:
			height += 1.04 * maxf(0.0, 1.0 - absf(1.4 * age - t) * 2.7)
		var tip := base + u * 0.19 + v * (side * 0.127)
		ink.mark(base, tip, 0.195, BASE, Color(SAP, q * fade), Ink.LEAF, height)
		if age >= 0.0 and not _few:
			ink.halo(base, 0.32, BASE + height, Color(SUN, 0.48 * fade), Ink.GLOW)


## A lifted sound wave radiates out along the safe inner boundary of an
## echo, or rolls from one bell to the other along the mallet's arc.
func _chime(
	c: Vector2, r: float, center: float, half: float, arc: bool, p: float, age: float
) -> void:
	var fade := 1.0 - maxf(age, 0.0)
	var amp := fade * smoothstep(0.0, 0.39, p)
	var groups := 1 if _few or not arc else 2
	var n := (15 if _few else 24) if arc else (26 if _few else 48)
	var progress := p * TAU - maxf(age, 0.0) * 4.0
	for group in groups:
		var a := Vector2.ZERO
		var y := 0.0
		for j in range(n + 1):
			var t := float(j) / n
			var ray := Vector2.from_angle(center - half + t * half * 2.0)
			var wave := sin(t * TAU * (1.15 if arc else 3.0) - progress + group * 0.78)
			var b := c + ray * (r - 0.14 * group)
			var h := BASE + (0.43 + 0.21 * wave + 0.18 * group) * amp
			if j > 0:
				var dye := BRASS if group == 0 else LILAC
				var width := 0.139 if group == 0 else 0.098
				ink.mark(a, b, width, y, Color(dye, amp), Ink.THREAD, h - y)
			if group == 0 and j % (3 if _few else 4) == 0:
				ink.mark(b - ray * 0.084, b, 0.113, BASE, Color(LILAC, amp), Ink.LEAF, h)
				if not _few:
					ink.halo(b, 0.38, h, Color(BRASS, amp * 0.68), Ink.GLOW)
			a = b
			y = h


## Two lifted selvages split from the carpet. On the Briar Charger the
## same lane carries shorter forked tendrils from the horns.
func _sails(
	o: Vector2, u: Vector2, v: Vector2, length: float, p: float, age: float, silk: bool
) -> void:
	var reach := minf(length, 2.6 if silk else 1.84)
	var fade := 1.0 - maxf(age, 0.0)
	var strength := fade * smoothstep(0.0, 0.49, p)
	var tint := SILK if silk else SAP
	for s: int in [-1, 1]:
		var a := o + v * (s * 0.35)
		var y := 0.38 if silk else 0.59
		var steps := 7 if _few else 12
		for j in range(1, steps + 1):
			var q := float(j) / steps
			var wave := sin(q * TAU - p * 8.0)
			var b := o + u * (q * reach * p) + v * (s * (0.35 + wave * 0.12))
			var h := lerpf(0.43, BASE, q) + 0.84 * sin(q * PI) * (0.61 + 0.39 * wave)
			ink.mark(a, b, 0.192, y, Color(tint, strength), Ink.THREAD, h - y)
			if not _few:
				ink.mark(a, b, 0.069, y + 0.07, Color(BRASS, strength), Ink.THREAD, h - y)
			a = b
			y = h
