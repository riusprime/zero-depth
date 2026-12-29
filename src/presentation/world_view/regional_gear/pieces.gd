extends RefCounted
## Model-space sockets on the existing moving parts. One colored surface per
## occupied socket. Pivots, rotations, VAT drives, weapon tips and aim belong
## to the original rig. The blade profiles and crest anatomy live in facets.gd.

const Facets := preload("facets.gd")
const Mantles := preload("mantles.gd")

var _district: StringName
var _role: StringName
var _pieces := {}


func fit(id: StringName, district: StringName, role: StringName) -> Dictionary:
	_district = district
	_role = role
	match id:
		&"charger":
			_charger()
		&"hatchling":
			_hatchling()
		&"swarmer":
			_swarmer()
		&"splitter", &"splitling":
			_splitter(id == &"splitling")
		&"needle", &"sniper":
			_rifles(id == &"sniper")
		&"arc_caster":
			_arc_caster()
		&"lens_drone":
			_lens_drone()
		&"bomb_drone":
			_bomb_drone()
		&"mine_layer":
			_mine_layer()
		&"mender":
			_mender()
		&"warden":
			_warden()
		&"shield_bearer":
			_shield_bearer()
	return _pieces


func _at(slot: StringName) -> Facets:
	var piece := Facets.new()
	piece.select(_district, _role)
	_pieces[slot] = piece
	return piece


## Back scutes sweep away from the visor. The two knee spurs follow the
## Charger's actual front femurs as they raise for the first stride.
func _charger() -> void:
	var hood := _at(&"body")
	for z: int in [-1, 1]:
		var side := Vector3.BACK * z
		hood.vane(Vector3(.01, .62, .175 * z), Vector3(.4, .45, .26 * z), .088, side)
		hood.stud(Vector3(.067, .628, .192 * z), side, .072)
		var knee := _at(&"femur_r" if z == 1 else &"femur_l")
		knee.vane(Vector3(.071, .024, 0), Vector3(.27, .096, 0), .057)
	Mantles.new().build(hood, Mantles.Seat.BEAST)


## The upper plates bristle independently of the face on a charge.
func _hatchling() -> void:
	var shell := _at(&"breath")
	for z: int in [-1, 1]:
		shell.vane(Vector3(.123, .07, .083 * z), Vector3(-.21, .207, .173 * z), .084)
	shell.crest(Vector3(-.092, .137, 0), Vector3(-.31, .75, 0), .123)
	var jaw := _at(&"lean")
	for z: int in [-1, 1]:
		jaw.vane(Vector3(.12, .159, .086 * z), Vector3(.264, .157, .154 * z), .042)


## Left and right wing cases flare apart on the pounce.
func _swarmer() -> void:
	for z: int in [-1, 1]:
		var wing := _at(&"shell_r" if z == 1 else &"shell_l")
		wing.vane(Vector3(-.012, .015, .048 * z), Vector3(-.39, .114, .22 * z), .089)
		wing.stud(Vector3(-.094, .061, .082 * z), Vector3.UP, .047, 1.53)
		var jaw := _at(&"mand_r" if z == 1 else &"mand_l")
		jaw.vane(Vector3(.014, .012, .018 * z), Vector3(.129, .035, .061 * z), .038)
		if z == 1:
			wing.crest(Vector3(-.153, .026, .085), Vector3(-.5, .93, 0), .097)


## Splitter's rider carries the upper knife. The offspring inherits the
## carrier's lower blade and wears its crest on the shorter, closed helmet.
func _splitter(solo: bool) -> void:
	var cap := _at(&"carrier" if solo else &"rider")
	var top := .434 if solo else .397
	for z: int in [-1, 1]:
		var outer := Vector3.BACK * z
		cap.vane(
			Vector3(.14, top - .095, .176 * z), Vector3(-.277, top + .111, .258 * z), .106, outer
		)
		cap.stud(Vector3(.08, top - .11, .216 * z), outer, .063)
	cap.crest(Vector3(-.035, top - .048, 0), Vector3(-.41, 1, 0), .218 if solo else .245)
	var knife := _at(&"blade")
	knife.vane(Vector3(.092, -.017, -.087), Vector3(.21, -.238, -.236), .084, Vector3.FORWARD)
	knife.stud(Vector3(.099, -.031, -.171), Vector3.FORWARD, .059)
	if not solo:
		var high := _at(&"high_blade")
		high.vane(Vector3(.031, .025, -.087), Vector3(.294, .081, -.25), .083)
		high.stud(Vector3(.089, -.016, -.19), Vector3.FORWARD, .053)
		var harness := _at(&"carrier")
		for z: int in [-1, 1]:
			harness.vane(Vector3(.131, .312, .201 * z), Vector3(-.191, .246, .342 * z), .119)


## Needle vents around a broad, short muzzle. Sniper gets a long sighting
## rail and a rear counterpoise. Neither crosses the firing aperture.
func _rifles(long: bool) -> void:
	var barrel := _at(&"barrel")
	var shell := _at(&"shell")
	if long:
		barrel.cuff(Vector3(.348, 0, 0), Vector3(.478, 0, 0), .082, barrel.iron)
		barrel.vane(Vector3(.06, .04, 0), Vector3(.564, .113, 0), .063)
		barrel.stud(Vector3(.421, .112, 0), Vector3.UP, .047)
		Mantles.new().build(shell, Mantles.Seat.RIFLE)
	else:
		barrel.cuff(Vector3(.07, 0, 0), Vector3(.191, 0, 0), .131, barrel.iron)
		for z: int in [-1, 1]:
			barrel.vane(
				Vector3(.113, 0, .107 * z), Vector3(.413, .012, .16 * z), .077, Vector3.BACK * z
			)
			shell.stud(Vector3(.26, .24, .302 * z), Vector3.BACK * z, .074)
		Mantles.new().build(shell, Mantles.Seat.TURRET)


## The staff head cradles the existing casting stone and follows the staff
## as it tips. Hood quills leave the eye slit and the three shards clear.
func _arc_caster() -> void:
	var hood := _at(&"hood")
	var staff := _at(&"staff")
	for z: int in [-1, 1]:
		hood.vane(
			Vector3(.015, .261, .129 * z), Vector3(-.403, .623, .257 * z), .127, Vector3.BACK * z
		)
		hood.stud(Vector3(-.025, .276, .203 * z), Vector3.BACK * z, .074)
		staff.vane(Vector3(0, .36, .019 * z), Vector3(0, .736, .193 * z), .098)
	staff.cuff(Vector3(0, .273, 0), Vector3(0, .413, 0), .087, staff.iron)
	staff.crest(Vector3(0, .621, .024), Vector3.UP, .226)


## The lens banks within an open-crowned flight frame. A pair of weighted
## vanes rotates with the spinning outer assembly underneath.
func _lens_drone() -> void:
	var body := _at(&"pod_body")
	var ring := _at(&"ring")
	for z: int in [-1, 1]:
		body.vane(Vector3(.147, .327, .22 * z), Vector3(-.213, .663, .464 * z), .133)
		body.stud(Vector3(.082, .409, .275 * z), Vector3.BACK * z, .074)
		ring.vane(Vector3(.041, .005, .125 * z), Vector3(-.096 * z, -.055, .338 * z), .081)
	body.crest(Vector3(-.162, .467, 0), Vector3(-.76, 1, 0), .202)


## Fin roots clear all four rotor discs. The skids attach to the moving
## cradle, so dropping the bomb does not leave a second bomb silhouette.
func _bomb_drone() -> void:
	var rig := _at(&"rig")
	var cradle := _at(&"cradle")
	for z: int in [-1, 1]:
		rig.vane(
			Vector3(.124, .445, .141 * z), Vector3(-.25, .713, .181 * z), .109, Vector3.BACK * z
		)
		cradle.vane(Vector3(0, -.024, .106 * z), Vector3(-.021, -.19, .228 * z), .063)
	rig.crest(Vector3(-.076, .528, -.029), Vector3(-.46, 1, 0), .205)


## Paired cheeks and rear hopper forks. Nothing is attached to the live
## mine or hatch. Both can disappear cleanly at the release frame.
func _mine_layer() -> void:
	var box := _at(&"hopper")
	var snout := _at(&"head")
	for z: int in [-1, 1]:
		box.vane(
			Vector3(-.03, .074, .146 * z + .032),
			Vector3(-.334, .251, .197 * z + .032),
			.103,
			Vector3.BACK * z
		)
		box.stud(Vector3(-.121, .106, .19 * z + .032), Vector3.BACK * z, .05)
		snout.vane(Vector3(.023, .044, .079 * z), Vector3(.117, .174, .149 * z), .047)
	box.crest(Vector3(-.231, .129, .032), Vector3(-.57, .81, 0), .146)


## Twin curved sockets hold the moving crystal. The crown rotates on the
## cross, clear of the cyan lens and the healing link.
func _mender() -> void:
	var cradle := _at(&"crystal")
	for z: int in [-1, 1]:
		var root := Vector3(.083, -.272, .184 * z)
		cradle.vane(root, Vector3(.168, .17, .359 * z), .104, Vector3.BACK * z)
		cradle.stud(Vector3(.177, -.092, .27 * z), Vector3.BACK * z, .074, 1.46)
	var crown := _at(&"cross")
	for z: int in [-1, 1]:
		crown.vane(Vector3(0, .012, .04 * z), Vector3(-.045, .081, .273 * z), .066)
	crown.crest(Vector3(0, .063, 0), Vector3.UP, .187)


## Each forearm carries its own fist plate and striking tooth. Pauldrons
## hang from the upper body, leaving the raised-fist slam pose intact.
func _warden() -> void:
	var shoulders := _at(&"rig")
	for z: int in [-1, 1]:
		var normal := Vector3.BACK * z
		var fist := _at(&"knuckle_r" if z == 1 else &"knuckle_l")
		fist.vane(Vector3(-.036, -.04, .135 * z), Vector3(.382, -.241, .191 * z), .163, normal)
		fist.vane(Vector3(.197, -.17, 0), Vector3(.488, -.304, .044 * z), .155)
		fist.stud(Vector3(.12, -.125, .202 * z), normal, .091)
	Mantles.new().build(shoulders, Mantles.Seat.TANK)


## Raised edge shoes form a reinforcing chevron around the original guard
## face. The centre boss travels with the shield through the bash.
func _shield_bearer() -> void:
	var plate := _at(&"shield")
	for z: int in [-1, 1]:
		var shift := z * .234 + .034
		var seat := Vector3(.165, .023, .034 + z * .067)
		plate.vane(seat, Vector3(.102, .725, shift), .126, Vector3.RIGHT)
		plate.vane(seat, Vector3(.065, -.356, shift), .108, Vector3.RIGHT)
	plate.cuff(Vector3(.143, .095, .03), Vector3(.246, .095, .03), .164, plate.iron)
	plate.stud(Vector3(.25, .095, .03), Vector3.RIGHT, .115, 1.17)
	plate.crest(Vector3(.052, .555, .031), Vector3(.061, 1, 0), .193)
	var mantle := _at(&"body")
	for z: int in [-1, 1]:
		mantle.vane(Vector3(-.017, .833, .246 * z), Vector3(-.438, 1.04, .448 * z), .157)
