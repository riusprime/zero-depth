extends RefCounted
## Once per kind, build each joint's body and glow in local coordinates. The avatar
## keeps the Mesh resources, with its own shared pair of flash and tell materials.
const Cut := preload("carving.gd")
const SLATE := Color("#272237")
const NIGHT := Color("#160f22")
const BRASS := Color("#d28a3b")
const LIP := Color("#ffcd70")
const BRONZE := Color("#794032")
const IVORY := Color("#fff0cc")
const Z := Vector3.ZERO

var pieces := {}
var solid: Cut
var glow: Cut


func joint(key: StringName, at := Z, lit := false) -> void:
	solid = Cut.new()
	glow = Cut.new() if lit else null
	pieces[key] = [at, solid, glow]


func finish() -> Dictionary:
	for part: Array in pieces.values():
		part[1] = part[1].mesh()
		if part[2] != null:
			part[2] = part[2].mesh()
	return pieces


## A recessed, angry pair of eyes. The recess stays black even at peak windup.
func eyes(at: Vector3, width := 0.18) -> void:
	solid.bulb(at, Vector3(0.06, width * 0.57, width), NIGHT)
	for s in [-1, 1]:
		var inner := at + Vector3(0.06, -width * 0.09, s * width * 0.17)
		var outer := at + Vector3(0.043, width * 0.13, s * width * 0.79)
		glow.taper(inner, outer, width * 0.18, width * 0.12, Color.WHITE)


## A pair of weighted boots, driven by stride phase. The boot sole rests at y=0.
func boots(hip: float, stance: float, pants: Color, shoe: Color, cuff: Color) -> void:
	for s in [-1, 1]:
		joint(&"left_leg" if s < 0 else &"right_leg", Vector3(0, hip, stance * s))
		var ankle := Vector3(0, 0.10 - hip, 0)
		solid.taper(ankle, Z, 0.069, 0.10, pants)
		solid.bulb(ankle + Vector3(0.04, -0.02, 0), Vector3(0.136, 0.08, 0.093), shoe, 8)
		solid.pin(ankle, ankle + Vector3.UP * 0.052, 0.10, cuff, 8)
