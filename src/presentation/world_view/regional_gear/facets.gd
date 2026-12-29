extends "res://src/presentation/world_view/biome_foes/carving.gd"
## One folded section at a time, in a moving part's own model space.
## Along the spine, drift from it, half width, and height of the raised ridge.
const Swatch := preload("swatch.gd")
const SECTIONS := {
	&"ice":
	[
		Vector4(0, 0, .56, .39),
		Vector4(.24, .04, 1, .61),
		Vector4(.74, .24, .72, .49),
		Vector4(1, .34, .028, .04)
	],
	&"cinder":
	[
		Vector4(0, 0, .72, .6),
		Vector4(.23, 0, .98, .62),
		Vector4(.68, -.07, .88, .42),
		Vector4(.75, -.09, .89, .41),
		Vector4(1, -.16, .51, .27)
	],
	&"rubble":
	[
		Vector4(0, 0, .56, .49),
		Vector4(.21, 0, .9, .51),
		Vector4(.83, -.04, .96, .54),
		Vector4(1, -.04, .74, .34)
	],
	&"shade":
	[
		Vector4(0, 0, .65, .34),
		Vector4(.32, -.18, .99, .51),
		Vector4(.66, -.12, .76, .35),
		Vector4(.9, .23, .4, .18),
		Vector4(1, .73, .03, .04)
	],
	&"orbit":
	[
		Vector4(0, 0, .1, .15),
		Vector4(.44, .02, 1, .44),
		Vector4(.58, .08, .74, .34),
		Vector4(1, .12, .025, .04)
	],
	&"briar":
	[
		Vector4(0, 0, .21, .22),
		Vector4(.39, .24, .97, .35),
		Vector4(.7, .27, .73, .24),
		Vector4(1, -.18, .016, .02)
	],
	&"toll":
	[
		Vector4(0, 0, .6, .32),
		Vector4(.47, 0, .63, .49),
		Vector4(.84, .04, .92, .46),
		Vector4(.93, .04, 1.1, .5),
		Vector4(1, .04, 1.1, .41)
	],
	&"glass":
	[
		Vector4(0, 0, .41, .32),
		Vector4(.19, -.04, .59, .29),
		Vector4(.68, -.21, 1, .41),
		Vector4(.83, -.14, .82, .22),
		Vector4(1, .47, .015, .02)
	],
}

var motif: StringName
var plate_color: Color
var seam: Color
var iron: Color
var enamel: Color
var edge: Color


func select(key: StringName, role: StringName) -> void:
	motif = key
	var p: Array = Swatch.SWATCH[key]
	plate_color = p[Swatch.ROLES[role]]
	seam = p[Swatch.TRIM]
	iron = p[Swatch.IRON]
	enamel = p[Swatch.INLAY]
	edge = p[Swatch.TIP]


func vane(a: Vector3, b: Vector3, width: float, normal := Vector3.UP, flip := 1.0) -> void:
	var axis := (b - a).normalized()
	var along := normal if absf(axis.dot(normal)) < .97 else Vector3.RIGHT
	if absf(axis.dot(along)) >= .97:
		along = Vector3.BACK
	var side := axis.cross(along).normalized() * width
	var crest := side.cross(axis)
	var profile: Array = SECTIONS[motif]
	var last: Array = []
	for i in profile.size():
		var p: Vector4 = profile[i]
		var at := a.lerp(b, p.x) + crest * (p.y * flip)
		var wide := side * p.z
		var deep := crest * p.w
		var ring := [at + deep, at + wide, at - deep * .83, at - wide]
		if i == 0:
			cap(ring, b, iron)
		else:
			var bands := finish(i)
			stitch(last, ring, bands[0], bands[1])
		last = ring
	cap(last, a, edge if motif != &"cinder" else iron)


func finish(i: int) -> Array:
	var bands: Array
	match motif:
		&"ice":
			bands = [seam, enamel] if i < 3 else [enamel, edge]
		&"cinder":
			bands = [enamel, edge] if i == 3 else [iron, seam]
		&"rubble":
			bands = [iron, enamel] if i == 2 else [seam, edge]
		&"shade":
			bands = [iron, plate_color] if i < 3 else [enamel, edge]
		&"orbit":
			bands = [edge, edge] if i == 2 else [seam, enamel]
		&"briar":
			bands = [iron, seam] if i == 1 else [seam, enamel]
		&"toll":
			bands = [iron, enamel] if i < 3 else [seam, edge]
		_:
			bands = [iron, seam] if i == 1 else [plate_color, enamel if i < 4 else edge]
	return bands


## A low, closed boss, faceted even at the edge facing the camera.
func stud(at: Vector3, normal: Vector3, r: float, scale_y := 1.0) -> void:
	var n := normal.normalized()
	var h := Vector3.UP if absf(n.y) < .96 else Vector3.RIGHT
	var u := n.cross(h).normalized() * r
	var v := n.cross(u) * scale_y
	var ring := [at + u, at + v, at - u, at - v]
	var tip := at + n * r * .75
	var end := at - n * r * .6
	for i in ring.size():
		var next := (i + 1) % ring.size()
		tri(ring[i], ring[next], tip, at, edge if i < 2 else enamel)
		tri(ring[i], ring[next], end, at, iron)


## A tubular collar with a bevel and a thin metallic lip.
func cuff(a: Vector3, b: Vector3, radius: float, dye: Color, n := 6) -> void:
	var axis := (b - a).normalized()
	var up := Vector3.UP if absf(axis.y) < .96 else Vector3.RIGHT
	var u := axis.cross(up).normalized() * radius
	var v := axis.cross(u)
	var back := []
	var rim := []
	var front := []
	for i in n:
		var theta := TAU * (i + .5) / n
		var offset := cos(theta) * u + sin(theta) * v
		back.append(a + offset * .87)
		rim.append(a.lerp(b, .72) + offset)
		front.append(b + offset * .94)
	stitch(back, rim, dye)
	stitch(rim, front, enamel)
	cap(back, b, iron)
	cap(front, a, dye.darkened(.22))


## A maker's crest, scaled and oriented to the moving weapon or animal.
## Its silhouette is readable even when the player's alternate palette is on.
func crest(at: Vector3, direction: Vector3, reach: float) -> void:
	var up := direction.normalized() * reach
	var side := up.cross(Vector3.RIGHT) if absf(up.x) < reach * .91 else up.cross(Vector3.UP)
	side = side.normalized() * reach
	var front := side.cross(up).normalized() * reach
	match motif:
		&"ice":
			# One long splinter flanked by the other two pieces of the broken ice.
			vane(at, at + up * 1.16 + side * .14, reach * .31, front.normalized())
			for z: int in [-1, 1]:
				taper(
					at,
					at + up * (.65 + z * .16) + side * z * .51,
					reach * .19,
					reach * .012,
					enamel
				)
		&"cinder":
			# A squat, blackened exhaust with the heat visible through both vents.
			cuff(at - up * .14, at + up * .57, reach * .48, iron, 5)
			for z: int in [-1, 1]:
				var foot := at + up * .54 + side * z * .2
				taper(foot, foot + up * (.42 + z * .14), reach * .22, reach * .13, enamel)
				stud(foot + up * (.42 + z * .14), up, reach * .12)
		&"rubble":
			# Masonry braces around a bronze axle.
			var axle := at + up * .48
			cuff(at - up * .2, axle, reach * .38, seam, 4)
			cuff(axle - side * .6, axle + side * .6, reach * .42, enamel, 6)
			for z: int in [-1, 1]:
				stud(axle + side * (.62 * z), side * z, reach * .24)
		&"shade":
			# Paired crescents around a pale geode.
			for z: int in [-1, 1]:
				vane(at, at + up * 1.15 + side * z * .43, reach * .25, -side.normalized() * z)
			stud(at + up * .52, front, reach * .32, 1.4)
		&"orbit":
			# A satellite star in an open, diagonally cut ring.
			var star := at + up * .69
			loop(star, side * .6 + up * .15, up * .55 - side * .14, .089 * reach, iron, 7)
			stud(star, front, .31 * reach, 1.72)
		&"briar":
			# Split shoot bearing a pale fruit.
			var bud := at + up * .52
			taper(at, bud, .22 * reach, .12 * reach, iron)
			for z: int in [-1, 1]:
				vane(bud - up * .21, bud + up * (.35 + z * .38) + side * .56 * z, reach * .29)
			stud(bud + front * .1, front, .24 * reach)
		&"toll":
			# A flared belfry mouth and recessed silver strike pin.
			taper(at - up * .22, at + up * .56, .26 * reach, .44 * reach, iron)
			cuff(at + up * .44, at + up * .7, reach * .56, enamel)
			stud(at + up * .83, up, .236 * reach)
		&"glass":
			# Three overlapping fan blades, with a sun nail through their hub.
			for z: int in [-1, 0, 1]:
				vane(
					at,
					at + up * (1.14 - absf(z) * .36) + side * .61 * z,
					reach * .3,
					front.normalized()
				)
			stud(at + front * .13 + up * .28, front, reach * .26)
