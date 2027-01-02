extends RefCounted
## Only the isolated --model-trial room uses these presets.
const Hunt := preload("hunt.gd")
const Gear := preload("workshop.gd")
const SETS := [
	["Stone Golem", 0, Hunt.Form.WARDENS, []],
	["Lunar Moth", 0, Hunt.Form.MOONWHEEL, []],
	["Shade", 0, Hunt.Form.PROCESSION, []],
	["Saber Cat", 0, Hunt.Form.AMBUSH, []],
	["White Fox", 0, Hunt.BASE, []],
	["Mortar + Bomber", 1, Gear.Form.MORTAR, [Gear.Part.BOMBER]],
	["Prism + Medic", 1, Gear.Form.PRISM, [Gear.Part.MEDIC]],
	["Astral Orb", 1, Gear.Form.SAW, []],
	["Pulse", 1, Gear.Form.PRESS, []],
	["Mine", 1, Gear.Form.MINE, []],
	["Seeker + Bolt", 1, Gear.Form.ROVER, [Gear.Part.GUN_DRONE]],
	["Wolf + Hound", 0, Hunt.Form.HUNTERS, [Hunt.Rune.SCENT]],
	["White Fox + Spider", 0, Hunt.BASE, [Hunt.Rune.BROOD]],
	["Ram", 0, Hunt.Form.STAMPEDE, []],
	["Sentry", 1, Gear.BASE, []],
]


static func start(args: PackedStringArray) -> int:
	if "--sentry" in args:
		return SETS.size() - 1
	for i in SETS.size():
		if "--model-%d" % (i + 1) in args:
			return i
	return 0
