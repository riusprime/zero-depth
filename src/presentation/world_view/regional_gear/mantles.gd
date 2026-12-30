extends RefCounted
## Broad structural pieces for the four long-distance silhouettes. Their
## different seats are on the mobile shell, armour or aiming assembly.
enum Seat { BEAST, TURRET, RIFLE, TANK }

const Cut := preload("facets.gd")

var c: Cut
var seat: Seat
var at: Vector3
var size: float


func build(cut: Cut, place: Seat) -> void:
	c = cut
	seat = place
	match place:
		Seat.BEAST:
			at = Vector3(-.133, .789, 0)
			size = .81
		Seat.TURRET:
			at = Vector3(.26, .252, 0)
			size = 1.0
		Seat.RIFLE:
			at = Vector3(.045, .336, 0)
			size = .91
		Seat.TANK:
			at = Vector3(-.155, 1.012, 0)
			size = 1.18
	match c.motif:
		&"ice":
			_floes()
		&"cinder":
			_furnace()
		&"rubble":
			_bastion()
		&"shade":
			_moon()
		&"orbit":
			_orrery()
		&"briar":
			_sprout()
		&"toll":
			_peal()
		&"glass":
			_awning()


func _p(x: float, y: float, z: float) -> Vector3:
	return at + size * Vector3(x, y, z)


## Several unequal ice plates growing from one fracture. On the rifle the
## largest one counters the barrel. On the turret the fan opens upward.
func _floes() -> void:
	match seat:
		Seat.BEAST:
			c.vane(_p(.23, -.05, 0), _p(-.6, .39, 0), .119)
			for z: int in [-1, 1]:
				c.vane(_p(.18, -.12, .13 * z), _p(-.21, .3, .46 * z), .091)
				c.vane(_p(.28, -.18, .09 * z), _p(.33, .09, .29 * z), .073)
		Seat.TURRET:
			for z: int in [-1, 0, 1]:
				c.vane(
					_p(-.03, -.08, z * .15),
					_p(-.15, .55 - .16 * absf(z), z * .463),
					.147,
					Vector3.RIGHT
				)
			c.vane(_p(.25, -.066, .04), _p(.203, .223, .313), .09)
		Seat.RIFLE:
			c.vane(_p(.23, -.038, 0), _p(-.72, .198, 0), .19)
			c.vane(_p(.036, -.021, .04), _p(-.341, .468, .106), .122)
			c.vane(_p(.258, -.066, -.07), _p(-.347, .146, -.216), .089)
		Seat.TANK:
			for z: int in [-1, 1]:
				c.vane(_p(0, -.063, .218 * z), _p(-.18, .294, .558 * z), .172)
				c.vane(_p(.049, -.127, .255 * z), _p(.085, .139, .459 * z), .11)
			c.stud(_p(.09, .063, 0), Vector3.UP, .11)


## Black ceramic heat shields and an open, banded smokestack. The dark
## mouth and its bright, recessed rim face the camera at gameplay pitch.
func _stack(a: Vector3, b: Vector3, r: float) -> void:
	var axis := b - a
	c.taper(a, b, r * .63, r * .88, c.iron)
	c.cuff(a + axis * .63, b, r, c.seam, 6)
	c.taper(b - axis * .04, b + axis * .012, r * .77, r * .77, c.enamel)
	c.taper(b + axis * .01, b + axis * .021, r * .48, r * .46, c.iron)


func _furnace() -> void:
	match seat:
		Seat.BEAST:
			for z: int in [-1, 1]:
				c.vane(_p(.14, -.067, .163 * z), _p(-.391, -.018, .333 * z), .131)
			_stack(_p(-.12, -.062, 0), _p(-.477, .317, 0), .141)
		Seat.TURRET:
			_stack(_p(-.119, -.05, -.135), _p(-.228, .249, -.178), .116)
			_stack(_p(-.068, -.029, .09), _p(-.139, .471, .152), .178)
		Seat.RIFLE:
			_stack(_p(.1, -.04, .02), _p(-.497, .234, .104), .151)
			for i in 3:
				c.vane(_p(.248 - .13 * i, -.041, -.086), _p(.157 - .14 * i, .179, -.172), .056)
		Seat.TANK:
			_stack(_p(-.015, -.07, .23), _p(-.068, .398, .265), .168)
			c.block(_p(.04, .023, -.243), Vector3(.32, .23, .414), .057, .025, c.iron, c.enamel)
			c.vane(_p(.1, -.123, -.24), _p(.256, .123, -.365), .119)


## Ruins use flat lintels and an inset copper fastening. The rifle sight is
## an upright slab with one stud, the prow on the Charger is much lower.
func _bastion() -> void:
	var beam := _p(0, .068, 0)
	if seat == Seat.BEAST:
		c.block(
			beam, Vector3(.322, .132, .556), .044, .021, c.iron, c.enamel, Basis(Vector3.BACK, -.24)
		)
		for z: int in [-1, 1]:
			c.vane(_p(.047, .063, .193 * z), _p(.53, -.075, .271 * z), .092)
	elif seat == Seat.TURRET:
		c.block(beam, Vector3(.345, .227, .494), .061, .027, c.seam, c.enamel)
		c.cuff(_p(.071, .144, -.062), _p(.071, .277, -.062), .145, c.iron, 8)
		c.stud(_p(.071, .283, -.062), Vector3.UP, .086)
	elif seat == Seat.RIFLE:
		c.block(
			beam, Vector3(.193, .556, .217), .037, .026, c.iron, c.enamel, Basis(Vector3.BACK, .36)
		)
		c.vane(_p(.13, .009, 0), _p(-.468, .093, 0), .127)
		c.stud(_p(-.065, .181, .122), Vector3.BACK, .089)
	else:
		for z: int in [-1, 1]:
			c.block(
				_p(.038, -.012, .302 * z), Vector3(.419, .232, .365), .063, .033, c.seam, c.enamel
			)
			c.stud(_p(.065, .102, .32 * z), Vector3.UP, .097, 1.31)


## A polished crescent, hollow between the horns. A sharp line of exposed
## blue mineral follows its inner edge. The stone is visible from both sides.
func _moon() -> void:
	var r := .321 * size
	var u := Vector3.BACK
	var v := Vector3.UP
	var low := -1.68
	var high := 1.68
	var hub := _p(-.15, .202, 0)
	match seat:
		Seat.BEAST:
			hub = _p(.073, .166, 0)
			u = Vector3(.38, -.93, 0).normalized()
			v = Vector3.BACK
			r *= 1.16
		Seat.TURRET:
			hub = _p(.125, .218, 0)
			u = Vector3.DOWN
			v = Vector3(.25, 0, .97).normalized()
			high = 2.45
			low = -2.45
		Seat.RIFLE:
			hub = _p(-.046, .137, .01)
			u = Vector3.LEFT
			high = 2.56
			low = -.94
			r *= 1.25
		Seat.TANK:
			hub = _p(-.133, .124, 0)
			u = Vector3.DOWN
			v = Vector3.BACK
			r *= 1.36
			low = -2.2
			high = 2.2
	var out := u.cross(v).normalized()
	var prev := []
	for i in 10:
		var t := i / 9.0
		var tilt := lerpf(low, high, t)
		var d := u * cos(tilt) + v * sin(tilt)
		var mid := hub + d * r
		var w := .027 + .31 * pow(maxf(0, sin(t * PI)), .72)
		var ring := [
			mid - d * r * w, mid + out * r * w * .77, mid + d * r * w * .87, mid - out * r * w * .77
		]
		if i == 0:
			c.cap(ring, at, c.seam)
		else:
			c.stitch(prev, ring, c.iron, c.enamel)
		prev = ring
	c.cap(prev, at, c.edge)
	c.stud(hub, out, .092 * size, 1.31)
	c.taper(_p(0, -.071, 0), hub, .074, .041, c.seam)
	if seat == Seat.BEAST or seat == Seat.TANK:
		for z: int in [-1, 1]:
			c.vane(_p(0, -.038, .171 * z), _p(-.288, .336, .423 * z), .081)


## Starfall frames an off-axis crystal in a bright and dark nested orbit.
func _orrery() -> void:
	var star := _p(-.016, .226, 0)
	var u := Vector3(.122, 0, .39) * size
	var v := Vector3(.14, .29, 0) * size
	match seat:
		Seat.BEAST:
			star = _p(-.136, .179, 0)
			u = Vector3(.36, -.113, 0)
			v = Vector3(0, .01, .284)
		Seat.RIFLE:
			star = _p(.034, .252, 0)
			u = Vector3(.502, .013, 0)
			v = Vector3(0, .208, .073)
		Seat.TANK:
			star = _p(-.09, .225, 0)
			u = Vector3(.007, .097, .618)
			v = Vector3(-.14, .271, .011)
	var band := c.seam if seat == Seat.TANK else c.iron
	c.loop(star, u, v, .033 * size, band, 10)
	c.stud(star, (u.cross(v)).normalized(), .133 * size, 1.48)
	c.stud(star - u, Vector3.UP, .092 * size)
	c.stud(star + u, Vector3.UP, .058 * size)
	c.vane(_p(.021, -.11, 0), star, .101 * size)
	if seat == Seat.TANK:
		for turn in [.2, .4, .8]:
			var pin := star + u * cos(turn * TAU) + v * sin(turn * TAU)
			c.stud(pin, v.normalized(), .061 * size)
	else:
		c.loop(star, u * .67 - v * .35, v * .54 + u * .44, .018 * size, c.enamel, 8)


## A shoot follows the body angle before splitting into forked side leaves.
func _sprout() -> void:
	var root := _p(.1, -.093, 0)
	var tip := _p(-.13, .418, .13)
	var boughs := 4
	match seat:
		Seat.BEAST:
			tip = _p(-.61, .268, -.035)
		Seat.RIFLE:
			tip = _p(-.537, .367, -.235)
			boughs = 4
		Seat.TANK:
			root = _p(.035, -.054, -.138)
			tip = _p(-.126, .336, .36)
			boughs = 5
	c.taper(root, tip, .097 * size, .036 * size, c.iron)
	for i in boughs:
		var branch := root.lerp(tip, .38 + .53 * i / boughs)
		var z := 1 if i % 2 == 0 else -1
		var ray := Vector3(-.2, .166, .289 * z)
		if seat == Seat.TANK:
			ray = Vector3(.142 * z, .228, .186 * z)
		elif seat == Seat.RIFLE:
			ray = Vector3(-.079 - i * .039, .121 + .036 * i, .287 * z)
		var point := branch + ray * size
		c.vane(branch, point, .097 * size)
		if i == boughs - 1:
			c.stud(branch + Vector3.UP * .028, Vector3.UP, .066 * size, 1.24)
	c.vane(tip - (tip - root) * .2, tip + (tip - root) * .34, .073 * size)


## Belfry arms are joined with bell metal. The counterweight hangs below
## the lintel with its clapper just visible. The Tank carries two.
func _peal() -> void:
	var centre := _p(-.113, .352, .014)
	var axis := Vector3.BACK * size * .342
	if seat == Seat.BEAST:
		centre = _p(-.063, .245, .023)
		axis *= 1.23
	if seat == Seat.RIFLE:
		axis = Vector3(.396, .061, 0)
	if seat == Seat.TANK:
		centre = _p(-.108, .333, 0)
		axis *= 1.41
	centre.y += .035 * size
	axis *= 1.09
	c.cuff(centre - axis, centre + axis, .069 * size, c.seam, 5)
	for z: int in [-1, 1]:
		var sill := centre + axis * z * .61
		c.vane(sill + Vector3.DOWN * size * .471, sill, .077 * size)
		if seat == Seat.TANK or seat == Seat.BEAST:
			c.crest(centre + axis * z, Vector3.DOWN, .275 * size)
	if seat == Seat.RIFLE or seat == Seat.TURRET:
		c.crest(centre, Vector3.DOWN, .278 * size)
		c.stud(centre + axis, Vector3.RIGHT, .063)


## A tailored, asymmetric sun-sail and a short knotted tassel. Trap the
## cloth between the two curves rather than filling it with solid gold.
func _awning() -> void:
	var pole := _p(-.025, .445, .023)
	var left := _p(.035, .116, -.472)
	var right := _p(.088, .09, .506)
	var hem := _p(-.54, .016, .083)
	match seat:
		Seat.BEAST:
			pole = _p(.232, .309, -.063)
			left = _p(.12, .052, -.32)
			right = _p(.071, .088, .331)
			hem = _p(-.643, .08, .113)
		Seat.RIFLE:
			pole = _p(.042, .539, .058)
			left = _p(.193, .071, -.201)
			right = _p(.274, .166, .18)
			hem = _p(-.703, .036, -.104)
		Seat.TANK:
			pole = _p(-.126, .398, -.171)
			left = _p(.161, .041, -.532)
			right = _p(.115, .116, .163)
			hem = _p(-.507, -.016, -.105)
			c.cuff(_p(.063, -.063, .284), _p(.05, .106, .284), .139, c.iron)
			c.stud(_p(.05, .115, .284), Vector3.UP, .086)
	c.taper(_p(.04, -.118, -.043), pole, .064 * size, .036 * size, c.iron)
	for corner: Vector3 in [left, right]:
		var rib := corner.lerp(pole, .5) + Vector3.DOWN * .046
		var seam := rib.lerp(hem, .24) + Vector3.DOWN * .037
		var inside := seam + Vector3.DOWN * .032
		c.tri(pole, rib, seam, inside, c.seam)
		c.tri(rib, corner, seam, inside, c.plate_color)
		c.tri(corner, hem, seam, inside, c.seam)
		c.tri(seam, hem, pole, inside, c.enamel)
		c.tri(hem, corner, pole, seam, c.plate_color)
		c.vane(corner, pole, .043 * size)
		c.taper(corner, hem, .029 * size, .018 * size, c.enamel)
	# Pleated front valance. Its ridge marks the crown even if the sail
	# turns edge-on, and the opening below it keeps the barrel clear.
	var fold := left.lerp(right, .52) + Vector3(.074, -.077, .012) * size
	var shade := fold.lerp(hem, .56)
	c.tri(left, pole, fold, shade, c.plate_color)
	c.tri(right, pole, fold, shade, c.seam)
	c.taper(pole, fold, .032 * size, .023 * size, c.enamel)
	c.stud(pole, Vector3.UP, .075 * size)
	var knot := right - Vector3.UP * .15 * size
	c.taper(right, knot, .034 * size, .013 * size, c.iron)
	c.stud(knot, Vector3.RIGHT, .063 * size, 1.52)
