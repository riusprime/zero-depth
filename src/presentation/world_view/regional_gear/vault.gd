extends RefCounted
## Vault armor uses one tintable shell, a separate seam and rigid socket pieces.
const Cut := preload("facets.gd")
const COLORS := {
	&"ice": ["89d7ff", "a4faff"],
	&"cinder": ["ee5025", "ffb32a"],
	&"rubble": ["e8ac56", "ffe792"],
	&"shade": ["508bce", "63ecff"],
	&"orbit": ["bc66e8", "ff94ec"],
	&"briar": ["8bc64e", "daff69"],
	&"toll": ["9984d2", "f4dcff"],
	&"glass": ["28c6ae", "ffb440"],
	&"void": ["483872", "d892ff"],
	&"crust": ["9cb9d6", "ffe2a2"],
	&"echo": ["eb8849", "dfb3ff"],
}


static func style(kind: int, tint: Color) -> StringName:
	match kind:
		WorldReader.KIND_RUBBLE_WARDEN:
			return &"crust"
		WorldReader.KIND_ECHO_WARDEN:
			return &"echo"
	if tint == Color(.52, .39, .79, .42):
		return &"void"
	return EnemyPalettes.Swatch.region(tint)


static func pieces(key: StringName) -> Dictionary:
	var motif: StringName = {&"crust": &"rubble", &"echo": &"toll", &"void": &"shade"}.get(key, key)
	var crown := Cut.new()
	crown.select(motif, &"tank")
	var out := {}
	if key == &"void":
		crown.enamel = Color("b14eff")
		crown.iron = Color("201833")
	for side: int in [-1, 1]:
		var anchor := Vector3(-.26, 1.027, side * .26)
		var direction := Vector3(-.48, .8, .42 * side)
		match key:
			&"crust":
				pass  # WardenCrust owns the seven plates and their fall.
			&"echo":
				crown.crest(anchor, Vector3(-.48, .4, .96 * side), .31)
				crown.cuff(anchor, anchor + direction * .125, .114, Color("d99a46"))
			&"void":
				for i in 3:
					var d := Vector3(-.22 - .08 * i, .44 - .12 * i, side * (.06 + i * .095))
					var at := anchor + Vector3(.06 * i, -.028 * i, 0)
					crown.taper(at, at + d, .105, .004, crown.iron)
					crown.stud(at + d * .75, Vector3.UP, .045)
			&"orbit":
				if side == 1:
					crown.crest(Vector3(-.32, 1.06, 0), Vector3(-.6, .88, 0), .385)
				crown.stud(anchor + direction * .08, Vector3.UP, .084)
			&"rubble":
				crown.crest(anchor, direction, .26)
			&"briar", &"ice":
				crown.crest(anchor, direction, .35)
				crown.vane(anchor, anchor + Vector3(.04, .11, side * .326), .11)
			_:
				crown.crest(anchor, direction, .315)
		var wheel := Cut.new()
		wheel.select(motif, &"tank")
		var normal := Vector3(.69, 0, side * .73).normalized()
		if key == &"void":
			wheel.enamel = Color("ba6aff")
			wheel.edge = Color("f1caff")
		var center := Vector3(.12, -.191, side * .069)
		wheel.cuff(center - normal * .076, center + normal * .012, .082, wheel.iron, 8)
		wheel.stud(center + normal * .012, normal, .057)
		out[&"knuckle_r" if side == 1 else &"knuckle_l"] = wheel
	if key != &"crust":
		out[&"rig"] = crown
	return out
