extends Node3D
## A hollow echo of the Summoner. The moon stays with the lure after the swap,
## but its floating waystone and the tether both disappear.
const Cut := preload("facet_mesh.gd")
const INK := Color("#211B45")
const CLOTH := Color("#54419C")
const SILK := Color("#9982D7")
const PEARL := Color("#DDD1FF")
const BRASS := Color("#E6A660")
const LIGHT := Color("#80F3FF")

var moon: MeshInstance3D
var waystone: MeshInstance3D


func _init() -> void:
	name = "Decoy"
	rotation.y = -PI / 4.0
	scale = Vector3.ONE * 0.86
	var body := Cut.new()
	_robe(body)
	_hood(body)
	body.finish(self, "Mantle")
	moon = _crescent()
	var crystal := Cut.new()
	crystal.gem(Vector3.ZERO, Vector3(0.071, 0.116, 0.071), LIGHT, 1.65, 4)
	waystone = crystal.finish(self, "Waystone")


func pose(tick: int, spent: bool, ground_y := 0.0) -> void:
	var phase := 0.0 if ViewPrefs.reduced_motion else float(tick) * 0.081
	position.y = ground_y + 0.134 + 0.037 * sin(phase)
	moon.position.y = 0.024 * sin(phase - 1.1)
	moon.rotation.x = 0.063 * sin(phase * 0.7)
	waystone.visible = not spent
	waystone.position = Vector3(-0.18, 1.568 + 0.032 * sin(phase + 1.4), 0)
	waystone.rotation.y = phase * 0.65


func _robe(cut: Cut) -> void:
	# A flared skirt with six trailing points. The trim follows the scalloped hem.
	var strips: Array[PackedVector3Array] = []
	for i in 36:
		var a := TAU * i / 36
		var fold := 0.5 + 0.5 * cos(a * 6)
		var d := Vector3(cos(a) * 0.83, 0, sin(a))
		var tip := Vector3.UP * (0.25 - 0.155 * fold) + d * (0.32 + 0.043 * fold)
		strips.append(
			PackedVector3Array(
				[
					tip,
					tip + Vector3.UP * 0.028,
					tip + Vector3.UP * 0.058,
					Vector3.UP * 0.51 + d * (0.22 + 0.023 * fold),
					Vector3.UP * 0.78 + d * 0.21
				]
			)
		)
	var dye := [PEARL, SILK, CLOTH, INK]
	for i in strips.size():
		var a := strips[i]
		var b := strips[(i + 1) % strips.size()]
		for j in dye.size():
			cut.face(a[j], a[j + 1], b[j], dye[j], 0.32)
			cut.face(b[j], a[j + 1], b[j + 1], dye[j], 0.32)
	for s: float in [-1, 1]:
		var shoulder := Vector3(0, 0.78, s * 0.155)
		var elbow := Vector3(0, 0.59, s * 0.287)
		var cuff := Vector3(0.047, 0.45, s * 0.377)
		cut.sweep([shoulder, elbow, cuff], [0.105, 0.11, 0.143], SILK, 0.24, 10, Vector3.RIGHT)
		cut.sweep([elbow.lerp(cuff, 0.83), cuff], [0.142, 0.147], BRASS, 0.4, 10, Vector3.RIGHT)
		cut.gem(cuff + Vector3(0.03, -0.07, s * 0.048), Vector3(0.05, 0.099, 0.048), LIGHT, 0.9)
	cut.sweep(
		[Vector3.UP * 0.61, Vector3.UP * 0.737, Vector3.UP * 0.815],
		[0.197, 0.306, 0.241],
		PEARL,
		0.22,
		16,
		Vector3.RIGHT
	)
	cut.band(0.787, 0.277, 0.057, CLOTH, 0.26, 16)
	cut.gem(Vector3(0.317, 0.684, 0), Vector3(0.05, 0.141, 0.12), INK, 0.09, 4)
	cut.gem(Vector3(0.337, 0.68, 0), Vector3(0.061, 0.118, 0.094), BRASS, 0.5, 4)
	cut.gem(Vector3(0.365, 0.68, 0), Vector3(0.048, 0.08, 0.058), LIGHT, 1.4, 4)


func _hood(cut: Cut) -> void:
	# Arch back to front, then turn the lip inward and recess the visor.
	# Each section sets depth, half-height, half-width and the rise of the peak.
	var sections := [
		Vector4(-0.25, 0.001, 0.001, 0.0),
		Vector4(-0.214, 0.158, 0.146, 0.044),
		Vector4(-0.09, 0.25, 0.242, 0.107),
		Vector4(0.056, 0.241, 0.262, 0.085),
		Vector4(0.184, 0.192, 0.226, 0.049),
		Vector4(0.229, 0.173, 0.207, 0.038),
		Vector4(0.236, 0.156, 0.192, 0.031),
		Vector4(0.212, 0.147, 0.179, 0.023),
		Vector4(0.209, 0, 0, 0)
	]
	var fabric := [CLOTH, SILK, SILK, PEARL, CLOTH, BRASS, INK, INK]
	var last := PackedVector3Array()
	for i in sections.size():
		var dim: Vector4 = sections[i]
		var ring := PackedVector3Array()
		for j in 20:
			var a := TAU * j / 20
			var arch := dim.y * cos(a) + dim.w * pow(maxf(0, cos(a)), 6)
			ring.append(Vector3(dim.x - 0.25 * arch, 1.016 + arch, dim.z * sin(a)))
		if i > 0:
			for j in ring.size():
				var k := (j + 1) % ring.size()
				cut.face(last[j], last[k], ring[k], fabric[i - 1], 0.32)
				cut.face(last[j], ring[k], ring[j], fabric[i - 1], 0.32)
		last = ring
	cut.sweep(
		[
			Vector3(0.228, 1.016, -0.094),
			Vector3(0.228, 1.016, -0.073),
			Vector3(0.228, 1.016, 0.073),
			Vector3(0.228, 1.016, 0.094)
		],
		[0.023, 0.043, 0.043, 0.023],
		LIGHT,
		1.45,
		8
	)
	cut.gem(Vector3(0.186, 1.204, 0), Vector3(0.037, 0.062, 0.042), LIGHT, 1.0, 4)


func _crescent() -> MeshInstance3D:
	var arc := Cut.new()
	for side: float in [-1, 1]:
		var points: Array[Vector3] = []
		var widths: Array[Vector2] = []
		for i in 19:
			var t := float(i) / 18
			var a := lerpf(-PI * 0.5, 1.13, t)
			var r := 0.004 + 0.079 * pow(1.0 - t, 0.62)
			points.append(Vector3(-0.141, 1.059 + 0.433 * sin(a), side * 0.528 * cos(a)))
			widths.append(Vector2(r * 0.69, r))
		arc.sweep(points, widths, PEARL, 0.65, 8, Vector3.RIGHT)
		arc.sweep(points.slice(8, 10), [0.07, 0.07], BRASS, 0.48, 10, Vector3.RIGHT)
		arc.gem(points[9] + Vector3.RIGHT * 0.06, Vector3(0.035, 0.076, 0.05), LIGHT, 1.25, 4)
	return arc.finish(self, "Crescent")
