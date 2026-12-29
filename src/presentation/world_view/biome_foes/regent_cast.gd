extends RefCounted
## Two five-part obelisks appear beside the crown, orbit for half a turn
## and spread out over the immovable warning. They strike on tick 96.
const Ink := preload("cast_ink.gd")
const GOLD := Color("#FFB451")
const WHITE := Color("#FFDFC2")
const PURPLE := Color("#B556FF")
const UP := Vector3.UP
const BLOCK_M := 0.43


static func cast(
	batch, ink: Ink, origin: Vector2, lanes: Array, p: float, age: float, few: bool
) -> void:
	var calm := ViewPrefs.reduced_motion
	var land := smoothstep(0.82, 1.0, p)
	var travel := 1.0 if calm else smoothstep(0.36, 0.73, p)
	var spread := smoothstep(0.44, 0.78, p)
	var impact := maxf(0.0, age)
	var fade := smoothstep(0.001, 0.09, p) * (1.0 - smoothstep(0.14, 0.84, impact))
	var angle := smoothstep(0.0, 0.53, p) * PI * 1.19
	var half := smoothstep(0.29, 0.61, p)
	var flutter := sin(PI * travel) * 0.68
	var sink := 0.0 if calm else 1.14 + 0.25 * half + flutter
	var y := (1.0 - land) * (0.32 + sink) + 0.204
	for n in lanes.size():
		var lane: Obb = lanes[n]
		var signum := 1.0 if n == 1 else -1.0
		var orbit := lane.axis_v.rotated(angle - PI * 1.19) * signum
		var from := origin + orbit * (1.47 + 0.58 * half)
		# In the isometric view a floating point projects toward the back
		# of the room. Keep its silhouette inside the danger strip while
		# it waits above the ground. It ends on the true target at contact.
		var shift: Vector2 = batch.camera_shift
		var slide := shift * (y - 0.204)
		var center := from.lerp(lane.center + slide, travel)
		var yaw := lerp_angle(orbit.angle() - PI * 0.5, lane.axis_u.angle(), travel)
		var basis := Basis(UP, yaw)
		var wide := lane.half.y * (0.68 + 0.72 * land)
		var length := lane.half.x * (0.121 + 0.246 * spread)
		var interval := length * 1.035
		if fade > 0.01:
			for k in range(-2, 3):
				var crest := 1.0 - absf(k) * 0.074
				var lift := (0.45 * k if not calm else 0.0) * (1.0 - half)
				var piece := Vector2.from_angle(yaw) * k * interval * half
				var here := SimPlane.to_3d(center + piece, y + lift)
				var size := Vector3(length, 0.38, wide * crest) * (fade / BLOCK_M)
				var heat := 0.16 + 0.44 * spread + 0.39 * land
				batch.hands.place(here, basis * Basis.from_scale(size), heat)
				if not few:
					var tint := Color(GOLD.lerp(WHITE, land), 0.69 * fade)
					ink.halo(center + piece, 0.36, y + lift + 0.206, tint, Ink.GLOW)
			var tone := Color(PURPLE.lerp(GOLD, p), 0.68 * fade)
			ink.halo(center, 0.83, y, tone, Ink.GLOW)
		_fragments(batch, ink, lane, p, impact, few)


## Pieces rise from cracks inside each footprint, then erupt and settle.
static func _fragments(batch, ink: Ink, lane: Obb, p: float, impact: float, few: bool) -> void:
	var fade := smoothstep(0.0, 0.26, p) * (1.0 - impact)
	var count := 8 if few else 18
	var burst := sin(PI * impact)
	for i in count:
		var seed_value := fposmod(float(i) * 0.617, 1.0)
		var x := lane.half.x * (float(i) / float(count - 1) - 0.5) * 1.84
		var z := lane.half.y * (0.78 if i % 2 == 0 else -0.78)
		var at := lane.center + lane.axis_u * x + lane.axis_v * z
		var height := 0.09
		if not ViewPrefs.reduced_motion:
			height += 0.21 * p * seed_value + burst * (0.44 + 0.61 * seed_value)
		var turn := Basis(UP, lane.axis_u.angle()) * Basis(Vector3.BACK, seed_value - 0.47)
		var size := fade * (0.088 + 0.093 * seed_value + 0.24 * burst)
		if size < 0.01:
			continue
		var dims := Vector3(0.75, 1.82, 0.75) * size
		batch.chips.place(
			SimPlane.to_3d(at, height), turn * Basis.from_scale(dims), 0.49 + 0.51 * p
		)
		if not few:
			ink.halo(at, 0.26 + size, height, Color(GOLD, 0.81 * fade), Ink.GLOW)
