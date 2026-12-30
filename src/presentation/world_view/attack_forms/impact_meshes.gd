extends "fusion_meshes.gd"
## The four attack accents use the same opaque metal, emissive inlays and depth-writing
## facets as the forgings. Each retains its own shape and the colours of its card painting.

const PRESSURE := preload("impact_pressure.gdshader")
const GOLD := Color("#FFB431")
const IVORY := Color("#FFF6C1")
const BRONZE := Color("#B56229")
const TARNISH := Color("#673336")
const STEEL := Color("#96B5CE")
const CYAN := Color("#44F2FF")
const RUBY := Color("#C21D34")
const HOT := Color("#FF731B")
const DARK_ROCK := Color("#382735")

static var _pressure: ShaderMaterial


static func pressure() -> ShaderMaterial:
	if _pressure == null:
		_pressure = ShaderMaterial.new()
		_pressure.shader = PRESSURE
	return _pressure


func shape(id: StringName) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	match id:
		&"chime":
			_bell()
		&"quarrel":
			_needle()
		&"wake":
			_wake()
		&"stamp":
			_stamp()
		&"bond":
			_links()
		&"cleft":
			_cleft()
		&"tooth":
			_tooth()
		&"rupture":
			_rupture()
		&"vein":
			_vein()
		_:
			return mesh(id)
	return _bake(id)


func _quad(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3, mid: Vector3, tint: Color, uv: Vector2
) -> void:
	_tri(a, b, c, mid, tint, uv)
	_tri(a, c, d, mid, tint, uv)


## Bell mouth truncated into twelve fluted panels. The rolled bronze edge folds back
## over an amber underside. Open slots prevent a solid, unreadable disc over the pack.
func _bell() -> void:
	var hues := [TARNISH, BRONZE, GOLD, IVORY, GOLD, BRONZE, Color("#FF7831")]
	var heat := [0.07, 0.21, 0.68, 1.48, 0.48, 0.17, 0.68]
	for i in 12:
		var step := TAU / 12.0
		var left := (i + 0.032) * step
		var right := (i + 0.968) * step
		var start := _flute(left, 0.0)
		var prev := start
		for k in range(1, 5):
			var q := k / 4.0
			var angle := lerpf(left, right, q)
			var next := _flute(angle, sin(PI * q))
			var center := Vector3(0.90, 0.37, 0.0).rotated(Vector3.UP, angle - step * 0.117)
			for j in hues.size():
				var tint: Color = hues[j]
				var uv := Vector2(heat[j], 0.72 if j != 3 else 0.22)
				if k == 1 or k == 4:
					tint = tint.lightened(0.18)
					uv.x *= 1.15
				_quad(prev[j], prev[j + 1], next[j + 1], next[j], center, tint, uv)
			prev = next
		var middle := Vector3(0.87, 0.38, 0.0).rotated(Vector3.UP, left + step * 0.47)
		for edge: PackedVector3Array in [start, prev]:
			for j in range(1, edge.size() - 1):
				_tri(edge[0], edge[j], edge[j + 1], middle, GOLD, Vector2(0.52, 0.36))


func _flute(angle: float, lift: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for p: Vector2 in [
		Vector2(0.61, 0.015),
		Vector2(0.77, 0.20),
		Vector2(0.85, 0.54),
		Vector2(0.90, 0.86),
		Vector2(0.94, 0.87),
		Vector2(0.97, 0.60),
		Vector2(0.995, 0.14),
		Vector2(1.0, 0.02)
	]:
		pts.append(Vector3(p.x, p.y * (0.78 + 0.22 * lift), 0.0).rotated(Vector3.UP, angle))
	return pts


## A four-sided steel head with a raised ridge, a cyan crystal point and fins keyed
## into the ferrule. X is the flight axis. Its tip and tail stay between -0.5 and +0.5.
func _needle() -> void:
	var section := PackedVector3Array(
		[
			Vector3(-0.15, 0.46, 0),
			Vector3(-0.17, 0, 0.38),
			Vector3(-0.15, -0.46, 0),
			Vector3(-0.17, 0, -0.38)
		]
	)
	var back := Vector3(-0.50, 0, 0)
	var tip := Vector3(0.50, 0, 0)
	var shine := [Color("#EBFCFF"), STEEL, Color("#456994"), Color("#7898BE")]
	for j in 4:
		var a := section[j]
		var b := section[(j + 1) % 4]
		var c := a.lerp(tip, 0.36)
		var d := b.lerp(tip, 0.36)
		_tri(back, a, b, Vector3.ZERO, DARK, Vector2(0.04, 0.8))
		_quad(a, b, d, c, Vector3.ZERO, shine[j], Vector2(0.23, 0.74))
		_tri(c, d, tip, Vector3.ZERO, CYAN, Vector2(2.28, 0.26))
		var bezel := Vector3(1.0, 1.12, 1.12)
		var e := a.lerp(back, 0.36) * bezel
		var f := b.lerp(back, 0.36) * bezel
		var g := a.lerp(back, 0.55) * bezel
		var h := b.lerp(back, 0.55) * bezel
		_quad(e, f, h, g, Vector3.ZERO, GOLD, Vector2(0.22, 0.64))
	for s: float in [-1, 1]:
		var fin := PackedVector2Array(
			[
				Vector2(-0.49, 0.55 * s),
				Vector2(-0.37, 0.035 * s),
				Vector2(-0.02, 0.13 * s),
				Vector2(-0.18, 0.34 * s)
			]
		)
		_slab(fin, -0.08, 0.11, STEEL, Vector2(0.14, 0.68))
		_slab(_bar(-0.39, -0.28, 0.20 * s, 0.32 * s), 0.04, 0.19, CYAN, Vector2(1.97, 0.1))


## Winged tapered wake. Narrow at the tail and split into three hot flanges at the head.
func _wake() -> void:
	for i in 3:
		var a := TAU * float(i) / 3.0
		var tail := Vector3(-0.5, 0, 0)
		var ridge := Vector3(0.34, 0.49, 0.0).rotated(Vector3.RIGHT, a)
		var foot := Vector3(0.48, -0.05, 0.12).rotated(Vector3.RIGHT, a)
		var heel := Vector3(0.48, -0.05, -0.12).rotated(Vector3.RIGHT, a)
		_tri(tail, ridge, foot, Vector3.ZERO, CYAN, Vector2(1.45, 0.04))
		_tri(tail, heel, ridge, Vector3.ZERO, ICE, Vector2(1.03, 0.24))
		_tri(heel, foot, ridge, Vector3.ZERO, Color.WHITE, Vector2(2.0, 0.11))


## A polished garnet with a gold socket and the same raised, broken-hexagon mark on both
## victims. The gold inlay has its own raised facets so the crest remains legible at range.
func _stamp() -> void:
	var turn := PI / 8.0
	_slab(_round(8, 0.53, turn), -0.13, 0.025, TARNISH, Vector2(0.06, 0.71), 0.14)
	_slab(_round(8, 0.51, turn), -0.06, 0.059, GOLD, Vector2(0.45, 0.63), 0.1)
	_slab(_round(8, 0.46, turn), 0.036, 0.203, RUBY, Vector2(0.41, 0.23), 0.30)
	_slab(_round(8, 0.32, turn), 0.163, 0.215, Color("#6F0D26"), Vector2(0.29, 0.28))
	for side: float in [1, -1]:
		var cuts := [Vector2(-0.25, 0.04), Vector2(-0.10, -0.14), Vector2(0.15, -0.16)]
		for j in 2:
			var a: Vector2 = cuts[j] * side
			var b: Vector2 = cuts[j + 1] * side
			var f := (b - a).normalized()
			var n := Vector2(-f.y, f.x) * 0.041
			a -= f * 0.017
			b += f * 0.017
			_slab(
				PackedVector2Array([a - n, a + n, b + n, b - n]),
				0.21,
				0.267,
				GOLD,
				Vector2(1.7, 0.49)
			)
	_slab(_round(4, 0.086), 0.21, 0.294, IVORY, Vector2(1.58, 0.32))


## Two interlocking, hollow links. Their six-sided section catches the light as they turn.
func _links() -> void:
	for link in 2:
		var turn := -0.43 + link * PI * 0.5
		var offset := Vector3.RIGHT * (-0.17 if link == 0 else 0.17)
		var prev := PackedVector3Array()
		var old := Vector3.ZERO
		for i in 13:
			var a := TAU * float(i) / 12.0
			var axis := Vector3(0.23 * cos(a), 0.137 * sin(a), 0.0).rotated(Vector3.RIGHT, turn)
			var n := Vector3(0.137 * cos(a), 0.23 * sin(a), 0.0).normalized()
			var circle := PackedVector3Array()
			for k in 6:
				var p := TAU * float(k) / 6.0
				var wing := (n * cos(p) + Vector3.BACK * sin(p)).rotated(Vector3.RIGHT, turn)
				circle.append(offset + axis + wing * 0.047)
			if not prev.is_empty():
				var mid := offset + axis.lerp(old, 0.5)
				for k in 6:
					var v := (k + 1) % 6
					var color := IVORY if k == 1 else GOLD if k % 2 == 0 else BRONZE
					var uv := Vector2(1.15 if k == 1 else 0.42, 0.76)
					_quad(prev[k], circle[k], circle[v], prev[v], mid, color, uv)
			prev = circle
			old = axis


## Tearing foundation stone and an exposed wedge of hot strata. Alternating angular
## notches break up the contact so the terrain stays visible through a long fissure.
func _cleft() -> void:
	var fissure := PackedVector2Array(
		[
			Vector2(-0.51, 0.0),
			Vector2(-0.04, -0.22),
			Vector2(0.50, -0.12),
			Vector2(0.5, 0.13),
			Vector2(-0.12, 0.22)
		]
	)
	_slab(fissure, 0.0, 0.31, HOT, Vector2(1.25, 0.08), 0.11, Vector2(0.16, 0.0))
	var seam := [
		Vector2(-0.49, 0.0), Vector2(-0.14, 0.078), Vector2(0.18, -0.12), Vector2(0.5, 0.0)
	]
	for j in 3:
		var a: Vector2 = seam[j]
		var b: Vector2 = seam[j + 1]
		var n := Vector2(0.0, 0.064)
		var rib := PackedVector2Array([a - n, a + n, b + n * 0.92, b - n * 0.92])
		_slab(rib, 0.04, 0.43, IVORY, Vector2(2.11, 0.03), 0.17, Vector2(0.0, 0.12))
	for side: float in [-1, 1]:
		var bank := PackedVector2Array(
			[
				Vector2(-0.48 * side, 0.27 * side),
				Vector2(-0.11 * side, 0.12 * side),
				Vector2(0.39 * side, 0.23 * side),
				Vector2(0.17 * side, 0.49 * side),
				Vector2(-0.29 * side, 0.40 * side)
			]
		)
		_slab(
			bank,
			0.0,
			0.59 + side * 0.06,
			DARK_ROCK,
			Vector2(0.02, 0.14),
			0.24,
			Vector2(0.32, -0.49 * side)
		)


## The earth heaves outward from the seam. A burnt underside, broken warm rock and
## a cooler cap stack up a tilted pentagonal tooth with an uneven, chisel-cut summit.
func _tooth() -> void:
	var profile := PackedVector2Array(
		[
			Vector2(-0.48, -0.14),
			Vector2(-0.11, -0.50),
			Vector2(0.32, -0.38),
			Vector2(0.50, 0.04),
			Vector2(0.12, 0.46),
			Vector2(-0.33, 0.38),
		]
	)
	var values := [0.0, 0.34, 0.43, 0.89, 1.0]
	var sizes := [0.85, 1.0, 0.91, 0.65, 0.36]
	var colors := [Color("#8B3320"), HOT, Color("#594051"), Color("#967364")]
	var prev := PackedVector3Array()
	for band in values.size():
		var ring := PackedVector3Array()
		var y: float = values[band]
		for k in profile.size():
			var size: float = sizes[band]
			var p := profile[k] * size
			var h := y * (0.98 + profile[k].x * 0.36 - profile[k].y * 0.16)
			ring.append(Vector3(p.x + y * 0.46, h, p.y - y * 0.05))
		if band > 0:
			var mid := Vector3.RIGHT * y * 0.4 + Vector3.UP * (y - 0.05)
			for k in profile.size():
				var v := (k + 1) % profile.size()
				var inner := k == 0 or k == profile.size() - 1
				var c: Color = colors[band - 1]
				var heat := 0.07 if band > 2 else 1.12 if band == 2 else 0.23
				if inner and band == 1:
					c = HOT
					heat = 1.12
				if k % 2 == 0:
					c = c.darkened(0.17)
				_quad(prev[k], ring[k], ring[v], prev[v], mid, c, Vector2(heat, 0.13))
		prev = ring
	for k in range(1, prev.size() - 1):
		_tri(prev[0], prev[k], prev[k + 1], Vector3.ZERO, Color("#675466"), Vector2(0.03, 0.18))


## Three separate ankle-high plates, then smaller outlying fragments over the incandescent
## opening. Their tilted tops catch the directional light without hiding the struck target.
func _rupture() -> void:
	var rim := PackedVector2Array(
		[
			Vector2(-0.49, -0.07),
			Vector2(-0.27, -0.41),
			Vector2(0.13, -0.39),
			Vector2(0.44, -0.20),
			Vector2(0.49, 0.19),
			Vector2(0.22, 0.45),
			Vector2(-0.29, 0.30)
		]
	)
	_slab(rim, 0.0, 0.27, HOT, Vector2(1.42, 0.04), 0.17)
	_slab(_round(6, 0.27, 0.35), 0.23, 0.34, IVORY, Vector2(1.58, 0.05), 0.29)
	var plates := [
		PackedVector2Array(
			[
				Vector2(-0.53, -0.12),
				Vector2(-0.24, -0.45),
				Vector2(-0.12, -0.43),
				Vector2(-0.03, -0.08),
				Vector2(-0.21, 0.10)
			]
		),
		PackedVector2Array(
			[
				Vector2(-0.048, -0.45),
				Vector2(0.12, -0.51),
				Vector2(0.41, -0.29),
				Vector2(0.26, -0.08),
				Vector2(0.048, -0.08)
			]
		),
		PackedVector2Array(
			[
				Vector2(0.35, -0.13),
				Vector2(0.55, -0.05),
				Vector2(0.52, 0.17),
				Vector2(0.25, 0.34),
				Vector2(0.12, 0.14)
			]
		),
		PackedVector2Array(
			[
				Vector2(-0.37, 0.29),
				Vector2(-0.05, 0.04),
				Vector2(0.16, 0.25),
				Vector2(0.06, 0.43),
				Vector2(-0.23, 0.41)
			]
		),
		PackedVector2Array(
			[
				Vector2(-0.55, -0.04),
				Vector2(-0.27, 0.14),
				Vector2(-0.41, 0.27),
				Vector2(-0.57, 0.16)
			]
		)
	]
	for i in plates.size():
		var c := Color("#6A413A") if i % 2 == 0 else Color("#452E39")
		var slope := Vector2.from_angle(1.37 + i * 1.77) * 0.45
		_slab(plates[i], 0.08, 0.60 + 0.24 * sin(1.9 * i), c, Vector2(0.16, 0.09), 0.24, slope)


## The fault runs along a split, changing direction before it reaches each rising stone.
## Underlying magma is wider than the ridges of the hottest material above it.
func _vein() -> void:
	var line := [
		Vector2(-0.53, 0.00),
		Vector2(-0.20, -0.28),
		Vector2(0.05, -0.12),
		Vector2(0.14, 0.22),
		Vector2(0.50, 0.00)
	]
	var widths := [0.115, 0.21, 0.17, 0.12, 0.055]
	for k in 4:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var flank := Vector2(-0.15, 0.36 if k % 2 == 0 else -0.41)
		for j in 3:
			var width := 1.0 if j == 0 else 0.57 if j == 1 else 0.19
			var from := a - d * (0.03 if k > 0 else 0.0)
			var to := b + d * 0.025
			var left: Vector2 = n * width * widths[k]
			var right: Vector2 = n * width * widths[k + 1]
			var path := PackedVector2Array([from - left, from + left, to + right, to - right])
			var h := 0.31 + 0.21 * j + 0.047 * k
			var tint := DARK_ROCK if j == 0 else HOT if j == 1 else IVORY
			var heat := 0.04 if j == 0 else 1.29 if j == 1 else 1.77
			_slab(path, 0.0, h, tint, Vector2(heat, 0.11), 0.18, flank)
