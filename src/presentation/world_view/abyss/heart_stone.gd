extends "res://src/presentation/world_view/biome_foes/carving.gd"
## Closed volumes cut in the local frame of an orbiting slab. The architecture
## keeps a plumb line while moving around the tilted shell.
const LAVENDER := Color("#DEADFF")
const PINK := Color("#EE67CF")
const LIP := Color("#AE77DA")
const MICA := Color("#9260AF")
const STONE := Color("#593A79")
const BASALT := Color("#37204E")
const SHADE := Color("#190D31")
const AMBER := Color("#FFB62E")
const SUN := Color("#FFE97D")
const X_AXIS := Vector3.RIGHT
const Y_AXIS := Vector3.UP
const Z_AXIS := Vector3.BACK


## A planar crown over a darker, fractured underside. The four rings have
## unequal heights and windings so orbiting pieces catch a changing glint.
func flint(at: Vector3, size: Vector3, seed_id: int, dye := STONE) -> void:
	var rings := [[], [], [], []]
	for j in 6:
		var bent := j * 2.71 + seed_id
		var a := TAU * j / 6.0 + 0.13 * sin(bent * 0.47)
		var d := Vector3(cos(a), 0.0, sin(a)) * (0.50 + 0.08 * cos(bent))
		var slope := -0.12 * d.x + 0.06 * d.z
		var foot := d * 0.42 + Vector3(0.13, -0.45 + 0.09 * cos(bent), -0.02)
		var lip := d * 0.95 + Y_AXIS * (0.33 + slope)
		rings[0].append(at + size * foot)
		rings[1].append(at + size * (d + Y_AXIS * (0.04 + 0.12 * sin(bent))))
		rings[2].append(at + size * lip)
		rings[3].append(at + size * (lip * 0.81 + Y_AXIS * 0.13))
	for k in 3:
		stitch(rings[k], rings[k + 1], [dye.darkened(0.25), dye, LIP][k])
	cap(rings.front(), at, SHADE)
	cap(rings.back(), at, dye.lightened(0.13))


## Cuboid stair treads in the two cut-stone colours of the room.
func slab(at: Vector3, extent: Vector3, turn := Basis.IDENTITY, dye := STONE) -> void:
	var corners := []
	var upper := []
	for d: Vector3 in [X_AXIS + Z_AXIS, X_AXIS - Z_AXIS, -X_AXIS - Z_AXIS, Z_AXIS - X_AXIS]:
		corners.append(at + turn * ((d - Y_AXIS) * extent * 0.5))
		upper.append(at + turn * ((d + Y_AXIS) * extent * 0.5))
	stitch(corners, upper, dye)
	cap(corners, at, BASALT)
	cap(upper, at, dye.lerp(LAVENDER, 0.51))


func stair(at: Vector3, steps: int, sign_x := -1.0, scale_m := 1.0) -> void:
	for j in steps:
		var turn := Basis(Y_AXIS, -sign_x * 0.11 * j)
		var size := Vector3(0.21, 0.081, 0.38) * scale_m
		var stride := Vector3(sign_x * 0.169 * j, -0.094 * j, 0.009 * j * j)
		slab(at + stride * scale_m, size, turn, MICA if j % 3 == 2 else STONE)


func arch(at: Vector3, bays: int) -> void:
	var rad := 0.216
	var h := 0.464
	for j in bays + 1:
		var p := at + X_AXIS * (j * 2 - bays) * rad
		slab(p + Y_AXIS * h * 0.50, Vector3(0.118, h, 0.19), Basis.IDENTITY, MICA)
		slab(p + Y_AXIS * 0.031, Vector3(0.155, 0.062, 0.24))
		if j == bays:
			break
		var center := p + Vector3(rad, h, 0.0)
		var sections := []
		for k in 8:
			var theta := k * PI / 7.0
			var d := Vector3(cos(theta), sin(theta), 0.0)
			var ring := []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				ring.append(center + d * (rad + q.x * 0.059) + Z_AXIS * (q.y * 0.101))
			sections.append(ring)
		for k in 7:
			stitch(sections[k], sections[k + 1], MICA, LIP)


func ruin(i: int) -> void:
	if i == 2:
		stair(Vector3(0.32, 0.22, 0.0), 6, -1.0, 0.86)
		flint(Vector3(0.26, 0.06, 0.0), Vector3(0.52, 0.41, 0.49), 16)
		return
	flint(-Y_AXIS * 0.126, Vector3(1.34, 0.653, 0.82), i, BASALT)
	slab(Vector3(0.0, 0.142, 0.0), Vector3(0.99, 0.119, 0.56))
	arch(Vector3(-0.02, 0.19, -0.068), 2 if i == 0 else 1)
	stair(Vector3(0.493, 0.131, 0.132), 5 if i == 0 else 3, 1.0, 0.84)


## A broken tile from a hollow sphere. Each side inclines towards the
## event horizon and ends in a strip of light along the exposed lip.
func shield(index: int, dye: Color, light: bool) -> void:
	var width := 0.462 + 0.096 * sin(index * 4.13)
	var points := [
		Vector2(-0.47, 0.0),
		Vector2(-0.33, -0.39),
		Vector2(0.09, -0.52),
		Vector2(0.37, -0.22),
		Vector2(0.57, 0.18),
		Vector2(0.21, 0.51),
		Vector2(-0.21, 0.42)
	]
	var rings := [[], [], []]
	for j in points.size():
		var xy: Vector2 = points[j]
		xy.x *= width * 1.98
		xy.y *= 0.55 + 0.11 * sin(3.43 * index + 0.64 * j)
		var dz := -0.81 * xy.x * xy.x - 0.29 * xy.y + 0.028 * cos(index + j * 3.17)
		var cap_point := Vector3(xy.x, xy.y, dz + 0.125)
		rings[0].append(Vector3(xy.x * 0.76, xy.y * 0.94, dz - 0.135))
		rings[1].append(cap_point)
		rings[2].append(cap_point * 0.945 + Z_AXIS * 0.031)
	if light:
		stitch(rings[1], rings[2], LIP, LAVENDER)
		return
	stitch(rings[0], rings[1], dye.darkened(0.31), SHADE)
	cap(rings.front(), Vector3.ZERO, SHADE)
	var m := middle(rings.back()) + Z_AXIS * 0.061
	for j in points.size():
		var side := dye.lerp(MICA, 0.17 * (j % 3))
		tri(rings.back()[j], rings.back()[(j + 1) % points.size()], m, Vector3.ZERO, side)


## The same four-sided diamond is exposed in the obelisks and torn loose.
func seed_crystal(at: Vector3, r: float, high: float, dye: Color) -> void:
	var rings := []
	for k in 4:
		var span: float = [0.02, 1.0, 0.91, 0.012][k]
		var y: float = [-0.53, -0.095, 0.104, 0.53][k]
		var row := []
		for j in 6:
			var a := j * TAU / 6.0 + 0.13 * k
			row.append(at + Vector3(cos(a) * r * span, y * high, sin(a) * r * span))
		rings.append(row)
	shell(rings, [dye.darkened(0.4), dye, dye.lightened(0.18)], SUN if dye == AMBER else LAVENDER)
