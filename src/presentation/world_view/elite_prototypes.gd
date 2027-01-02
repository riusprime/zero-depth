extends RefCounted
## Temporary articulated silhouettes. +X faces the attack, -Z is the
## shield side. Materials use the normal flash, light and rig-merge paths.
const POLE_Y := 1.21
const CLOTH_YAW := -1.08
const HEIGHTS := {
	WorldReader.KIND_IRON_DUELIST: 2.45,
	WorldReader.KIND_RAMPART: 1.65,
	WorldReader.KIND_STANDARD_BEARER: 3.15,
	WorldReader.KIND_HARPOONER: 2.15,
}
const COLORS := {
	WorldReader.KIND_IRON_DUELIST: Color("#FC8052"),
	WorldReader.KIND_RAMPART: Color("#FDB447"),
	WorldReader.KIND_STANDARD_BEARER: Color("#58E7B8"),
	WorldReader.KIND_HARPOONER: Color("#60D6FF"),
}
const ENAMEL := {
	WorldReader.KIND_IRON_DUELIST: Color("#AE4035"),
	WorldReader.KIND_RAMPART: Color("#9E512E"),
	WorldReader.KIND_STANDARD_BEARER: Color("#217258"),
	WorldReader.KIND_HARPOONER: Color("#19608D"),
}
const DARK := Color("#1C2739")
const PLATE := Color("#526280")
const EDGE := Color("#DBE3D8")
const GOLD := Color("#C39356")

var _a: EliteAvatar
var _cloth: Color


func build(avatar: EliteAvatar) -> void:
	_a = avatar
	_cloth = COLORS[_a.kind]
	if _a.kind == WorldReader.KIND_RAMPART:
		_beast()
	else:
		_knight()
		match _a.kind:
			WorldReader.KIND_IRON_DUELIST:
				_duelist()
			WorldReader.KIND_STANDARD_BEARER:
				_bearer()
			WorldReader.KIND_HARPOONER:
				_hook()
	_a = null


func _joint(parent: Node3D, key: String, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = key
	parent.add_child(pivot)
	pivot.position = at
	_a.parts[key] = pivot
	_a._rest[key] = at
	return pivot


## Use tapered polygon sections for armour and plain slabs for blades.
func _piece(
	parent: Node3D, at: Vector3, size: Vector3, color: Color, taper := 0.0, tilt := 0.0
) -> void:
	var n := MeshInstance3D.new()
	if taper > 0:
		var mesh := CylinderMesh.new()
		mesh.radial_segments = 8
		mesh.rings = 0
		mesh.top_radius = taper * .5
		mesh.bottom_radius = .5
		mesh.height = 1.0
		n.mesh = mesh
		n.scale = size
	else:
		var box := BoxMesh.new()
		box.size = size
		n.mesh = box
	n.position = at
	n.rotation.z = tilt
	if color == _cloth:
		n.material_override = _a._glow_mat
		_a._glow_pieces.append(n)
	else:
		var finish: Color = ENAMEL[_a.kind] if color == PLATE else color
		n.material_override = _a.shared_body(_a.kind, finish, null)
		_a._hit_pieces.append(n)
	parent.add_child(n)


func _knight() -> void:
	var body := _joint(_a.body, "chest", Vector3(0, .88, 0))
	_piece(body, Vector3(0, .24, 0), Vector3(.54, .58, .69), DARK, .8)
	_piece(body, Vector3(0, .57, 0), Vector3(.5, .47, .66), PLATE, 1.44)
	_piece(body, Vector3(0, .79, 0), Vector3(.68, .09, .91), GOLD, 1.1)
	_piece(body, Vector3(0, .06, 0), Vector3(.65, .11, .77), GOLD, .94)
	_piece(body, Vector3(.03, 1.01, 0), Vector3(.52, .47, .51), DARK, .82)
	_piece(body, Vector3(.02, 1.14, 0), Vector3(.61, .26, .55), PLATE, .74)
	_piece(body, Vector3(.263, .983, 0), Vector3(.04, .065, .32), _cloth)
	_piece(body, Vector3(.306, .99, 0), Vector3(.055, .24, .061), GOLD)
	for side in [-1, 1]:
		var leg := _joint(_a.body, "foot%d" % side, Vector3(0, .84, side * .235))
		_piece(leg, Vector3(0, -.33, 0), Vector3(.24, .64, .25), DARK, 1.1)
		_piece(leg, Vector3(.03, -.51, 0), Vector3(.3, .48, .29), PLATE, 1.18)
		_piece(leg, Vector3(.09, -.73, 0), Vector3(.47, .22, .31), DARK, .86)
		_piece(body, Vector3(0, .72, .5 * side), Vector3(.51, .33, .42), PLATE, .72)
		_piece(body, Vector3(.03, .44, .54 * side), Vector3(.25, .48, .25), DARK, 1.25)
		_piece(body, Vector3(.22, .33, .54 * side), Vector3(.49, .24, .24), GOLD, 1.0, .24)


func _duelist() -> void:
	var chest: Node3D = _a.parts.chest
	_piece(chest, Vector3(-.12, 1.37, 0), Vector3(.5, .38, .13), _cloth, .5, .41)
	_piece(chest, Vector3(-.41, 1.36, 0), Vector3(.47, .28, .12), PLATE, .56, -.38)
	var shield := _joint(chest, "shield", Vector3(.42, .41, -.59))
	for side in [-1, 1]:
		var half := _joint(shield, "half%d" % side, Vector3(0, 0, side * .21))
		_piece(half, Vector3.ZERO, Vector3(.14, 1.31, .39), DARK)
		_piece(half, Vector3(.08, .08, 0), Vector3(.16, 1.05, .34), PLATE)
		_piece(half, Vector3(.17, 0, -.136 * side), Vector3(.04, 1.22, .042), _cloth)
		_piece(half, Vector3(.17, .49, 0), Vector3(.05, .085, .4), GOLD)
	var blade := _joint(chest, "blade", Vector3(.39, .29, .55))
	_piece(blade, Vector3.ZERO, Vector3(.11, .4, .11), DARK)
	_piece(blade, Vector3(0, .18, 0), Vector3(.11, .07, .42), GOLD)
	_piece(blade, Vector3(0, .68, 0), Vector3(.11, .98, .21), EDGE, .13)
	_piece(blade, Vector3(.045, .41, 0), Vector3(.03, .39, .055), _cloth)


## Distance along a mouse ray to the planted flag. It faces the same way
## as the animated cloth and shrinks with guard HP. The small thickness
## allows the pennants to sway. A lowered staff has no elevated target.
static func flag_distance(r: WorldReader, i: int, origin: Vector3, direction: Vector3) -> float:
	var integrity := r.elite_special(i)
	if integrity <= 0.0:
		return INF
	var facing := Basis(Vector3.UP, SimPlane.yaw_of(r.actor_facing(i)))
	var joint := SimPlane.to_3d(r.actor_pos(i), POLE_Y) + facing.x * EliteAvatar.POLE_FORWARD
	var local := (facing * Basis(Vector3.UP, CLOTH_YAW)).transposed()
	var height := maxf(.12, integrity) * .96
	var bounds := AABB(Vector3(-.15, 1.57 - height, -.53), Vector3(.3, height + .21, 1.06))
	var eye := local * (origin - joint)
	var hit: Variant = bounds.intersects_ray(eye, local * direction)
	return eye.distance_to(hit) if hit != null else INF


func _bearer() -> void:
	var chest: Node3D = _a.parts.chest
	_piece(chest, Vector3(-.33, .15, 0), Vector3(.12, 1.31, .93), Color("#1D6A64"), 1.0, -.17)
	_piece(chest, Vector3(0, 1.29, 0), Vector3(.4, .13, .45), GOLD, 1.12)
	var staff := _joint(_a.body, "staff", Vector3(EliteAvatar.POLE_FORWARD, POLE_Y, .53))
	staff.rotation.y = CLOTH_YAW
	_piece(staff, Vector3(0, .25, 0), Vector3(.088, 2.92, .088), GOLD, 1.0)
	_piece(staff, Vector3(0, 1.62, 0), Vector3(.11, .1, 1.19), EDGE)
	_piece(staff, Vector3(0, 1.78, 0), Vector3(.24, .31, .24), _cloth, .05)
	for side in [-1, 1]:
		var flag := _joint(staff, "flag%d" % side, Vector3(0, 1.57, side * .27))
		_piece(flag, Vector3(0, -.47, 0), Vector3(.048, .94, .42), Color("#1D6A64"))
		_piece(flag, Vector3(.03, -.45, 0), Vector3(.03, .82, .061), _cloth)
		_piece(flag, Vector3(0, -.91, 0), Vector3(.06, .08, .43), GOLD)


func _hook() -> void:
	var chest: Node3D = _a.parts.chest
	for j in 3:
		_piece(chest, Vector3(-.39, .78, (j - 1) * .24), Vector3(.24, .9, .18), GOLD, .25, .56)
	var hook := _joint(chest, "hook", Vector3(.29, .32, .55))
	_piece(hook, Vector3(.39, 0, 0), Vector3(.45, 1.04, .44), PLATE, .61, -PI / 2)
	_piece(hook, Vector3(.68, 0, 0), Vector3(.36, .12, .36), _cloth, 1.0, -PI / 2)
	var head := _joint(hook, "barb", Vector3(.97, 0, 0))
	_piece(head, Vector3(.14, 0, 0), Vector3(.25, .6, .23), EDGE, .03, -PI / 2)
	for side in [-1, 1]:
		_piece(
			head, Vector3(-.03, .12 * side, 0), Vector3(.13, .48, .12), GOLD, .16, 1.57 - .64 * side
		)


func _beast() -> void:
	var body := _joint(_a.body, "chest", Vector3(0, .83, 0))
	_piece(body, Vector3.ZERO, Vector3(1.95, .84, 1.29), DARK, .76)
	for j in 4:
		_piece(body, Vector3(-.72 + j * .37, .31, 0), Vector3(.61, .44, 1.58), PLATE, .74, .23)
		_piece(body, Vector3(-.84 + j * .37, .5, 0), Vector3(.084, .12, .95), GOLD, .9, .23)
		var x := .59 if j < 2 else -.65
		var side := 1 if j % 2 else -1
		var leg := _joint(_a.body, "paw%d" % j, Vector3(x, .92, .57 * side))
		_piece(leg, Vector3(0, -.13, 0), Vector3(.48, .72, .47), PLATE, 1.2)
		_piece(leg, Vector3(.05, -.57, 0), Vector3(.39, .5, .38), GOLD, 1.1, .2)
		_piece(leg, Vector3(.11, -.8, 0), Vector3(.58, .24, .49), DARK, .81)
	var skull := _joint(body, "plate", Vector3(.71, .12, 0))
	_piece(skull, Vector3(.2, -.06, 0), Vector3(.86, .76, 1.39), GOLD, 1.1, .27)
	_piece(skull, Vector3(.48, 0, 0), Vector3(.45, .8, 1.27), PLATE, 1.03, .27)
	_piece(skull, Vector3(.67, -.15, 0), Vector3(.13, .095, 1.06), _cloth, 0, .27)
	for side in [-1, 1]:
		_piece(skull, Vector3(.38, .27, .61 * side), Vector3(.33, .94, .32), EDGE, .09, -.51)


static func pose(a: EliteAvatar, ability: bool, calm: bool) -> void:
	var st := a._state
	var active := st == WorldReader.STATE_ACTIVE
	var winding := st == WorldReader.STATE_WINDUP
	var wind := a._raise if winding else 0.0
	var strike := a._snap
	if winding:
		strike = smoothstep(.83, 1.0, a._progress)
		wind *= 1.0 - strike
	var p := a.parts
	var chest: Node3D = p.chest
	var slump := a._slump if a._vulnerable else 0.0
	var stride := a._walk * (1.0 - maxf(wind, slump)) * (.16 if calm else .43)
	var swing := sin(a._walk_t) * stride
	chest.position = Vector3(0, .88 - .13 * slump + .09 * absf(swing), 0)
	chest.rotation = Vector3(0, 0, -.54 * slump)
	if a.kind == WorldReader.KIND_RAMPART:
		chest.position.y -= .05 + .15 * wind
		chest.rotation.z -= .13 * wind + .24 * strike
		p.plate.rotation.z = -.37 * wind + .21 * strike
		for j in 4:
			var paw: Node3D = p["paw%d" % j]
			var gait := -1.0 if j == 1 or j == 2 else 1.0
			paw.rotation.z = swing * gait
			paw.position.y = .92 + .12 * absf(swing)
			if j == 1 and winding:
				var scrape := sin(a._progress * TAU * 2)
				paw.rotation.z = .24 + scrape * .36
				paw.position.y += .18 * maxf(0, scrape)
		return
	if a.kind == WorldReader.KIND_IRON_DUELIST and ability and winding:
		swing = .37 * sin(TAU * clampf(a._progress * 2.8, 0, 1))
	for side in [-1, 1]:
		var foot: Node3D = p["foot%d" % side]
		foot.rotation.z = side * (swing + .29 * strike)
		foot.position.y = .84 + .12 * maxf(0, swing * side)
	match a.kind:
		WorldReader.KIND_IRON_DUELIST:
			var guard := (
				smoothstep(.32, .56, a._progress) * (1.0 - strike) if winding and ability else 0.0
			)
			p.shield.position = Vector3(.42 + .33 * guard, .41 + .18 * guard, -.59 + .54 * guard)
			p["half1"].rotation.y = .21 * guard
			p["half-1"].rotation.y = -.21 * guard
			_blade_arc(a, ability, wind, strike)
		WorldReader.KIND_STANDARD_BEARER:
			var plant := 1.0 if active and ability else 0.0
			if ability:
				p.staff.position = Vector3(
					EliteAvatar.POLE_FORWARD, POLE_Y + .45 * wind, .53 * (1 - plant)
				)
				p.staff.rotation = Vector3(0, CLOTH_YAW, -.27 * (1 - plant) - .81 * slump)
			else:
				_pole_arc(a, wind, strike)
			for side in [-1, 1]:
				var flag: Node3D = p["flag%d" % side]
				flag.rotation.z = .15 * sin(a._t * 5 + side) if not calm else .0
				flag.scale.y = maxf(.12, a._special) if plant > 0 else 1.0
		WorldReader.KIND_HARPOONER:
			var slack := a._special if active else .0
			if slump > 0:
				chest.rotation.z += .77 * slump
			chest.rotation.z += .27 * wind - .19 * strike + .48 * slack
			var reeling := a._vulnerable and st == WorldReader.STATE_RECOVER
			# Draw the firing arm across the chest. Keep the gold wrist on
			# the locked centreline as the shoulders heave against the line.
			var align := 1.0 if active or reeling else maxf(wind, strike)
			var wrist := EliteAvatar.HOOK_START - Vector3(.68, 0, 0)
			var hook: Node3D = p.hook
			hook.position = (a._rest.hook as Vector3).lerp(
				chest.transform.affine_inverse() * wrist, align
			)
			hook.rotation.z = -1.07 * (1 - align) - chest.rotation.z
			p.barb.scale = Vector3.ONE * (.015 if active or reeling else 1.0)


## While the warning runs, wind up on the sword side. Drive the tip
## through the center of the marked arc at contact, then finish the turn
## over the shield. The first six recovery ticks carry the blade onward.
static func _blade_arc(a: EliteAvatar, ability: bool, wind: float, strike: float) -> void:
	var chest: Node3D = a.parts.chest
	var blade: Node3D = a.parts.blade
	var turn := 0.0 if ability else SimPlane.yaw_of(WorldReader.DUEL_SWEEP_TURN)
	var carry := 0.0
	var lunge := 0.0
	if not ability:
		if a._state == WorldReader.STATE_WINDUP:
			lunge = 1.0 - smoothstep(.0, .32, a._progress)
		elif a._state == WorldReader.STATE_RECOVER:
			carry = smoothstep(0.0, 6.0, a._pose_age)
			strike = 1.0 - smoothstep(7.0, 23.0, a._pose_age)
		elif a._state == WorldReader.STATE_ACTIVE:
			strike = 1.0
	var drive := strike + lunge
	blade.rotation.z = -.28 - 1.28 * drive - .78 * wind
	chest.rotation.z -= .24 * drive
	# Account for the weapon hand being 55 cm to the side of the chest.
	var sweep := turn + .74 * carry
	chest.rotation.y = (-.53 if ability else -.94) * wind + .33 * drive + sweep * strike
	if not ability:
		var step := Vector3.RIGHT.rotated(Vector3.UP, sweep)
		chest.position += step * (.31 * strike)


## Slide the pole through the grip as the bearer turns. The head reaches
## the outside of its disc on the hit, then the butt follows through.
static func _pole_arc(a: EliteAvatar, wind: float, strike: float) -> void:
	var pole: Node3D = a.parts.staff
	var chest: Node3D = a.parts.chest
	var carry := 0.0
	if a._state == WorldReader.STATE_RECOVER:
		carry = smoothstep(0.0, 8.0, a._pose_age)
		strike = 1.0 - smoothstep(9.0, 24.0, a._pose_age)
	elif a._state == WorldReader.STATE_ACTIVE:
		strike = 1.0
	var yaw := -1.73 * wind + 1.83 * carry * strike
	var swing := wind + strike
	var hand := Vector3(EliteAvatar.POLE_FORWARD, POLE_Y, .53)
	var reach := Vector3(1.13 + .08 * strike, 1.32 - .21 * strike, 0)
	pole.position = hand.lerp(reach.rotated(Vector3.UP, yaw), swing)
	pole.rotation = Vector3(0, CLOTH_YAW * (1.0 - swing) + yaw, -.27 - 1.38 * swing)
	chest.rotation.y = .81 * yaw + .42 * swing
	chest.rotation.z -= .17 * strike
