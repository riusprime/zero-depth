class_name ArtLayers
extends RefCounted
## Presentation-only review switches. Choose once, before the loader warms
## any meshes. A fresh process keeps cached materials and worker jobs consistent.
const GRADE := 1
const SURFACES := 2
const LIGHT := 4
const ACTORS := 8
const EFFECTS := 16
const SCENERY := 32
const WATER := 64
const ALL := GRADE | SURFACES | LIGHT | ACTORS | EFFECTS | SCENERY | WATER
const NAMES := {
	"grade": GRADE,
	"surfaces": SURFACES,
	"light": LIGHT,
	"actors": ACTORS,
	"effects": EFFECTS,
	"scenery": SCENERY,
	"water": WATER,
}

## These multiply the custom terrain fields only. Other users of the palette
## (map legends, the fallback floor and readability checks) keep the base ink.
const GROUND := {
	&"night_rocks": Color(0.483, 0.467, 0.59),
	&"ruins": Color(0.485, 0.525, 0.584),
	&"red_canyon": Color(0.708, 0.423, 0.341),
	&"starfall": Color(0.45, 0.437, 0.636),
}

## Only values changed since Boost v0.14.1. The authoritative art is still in
## data/biomes. Never edit a BiomeDefinition or resource shared with the sim.
const ORIGINAL := {
	&"belfry":
	{
		GRADE:
		{
			"sun_color": Color(1, 0.852, 0.658, 1),
			"ambient_color": Color(0.61, 0.691, 0.985, 1),
			"ambient_energy": 0.476,
			"vignette": 0.22,
			"contrast": 1.01,
			"saturation": 1.01,
		},
	},
	&"frozen_shore":
	{
		GRADE:
		{
			"sun_color": Color(0.78, 0.87, 1, 1),
			"ambient_color": Color(0.36, 0.45, 0.62, 1),
			"ambient_energy": 0.2,
			"exposure": 1.05,
			"warm_light_color": Color(1.0, 0.62, 0.32, 1),
			"warm_light_range": 9.0,
			"vignette": 0.5,
			"grade_shadows": Color(0.22, 0.42, 0.68, 1),
			"grade_highlights": Color(0.86, 0.93, 1, 1),
			"grade_strength": 0.55,
			"contrast": 1.12,
			"saturation": 0.94,
		},
		SURFACES:
		{
			"contact_strength": 0.6,
		},
		LIGHT:
		{
			"fog_density": 0.006,
			"fog_color": Color(0.42, 0.52, 0.66, 1),
		},
	},
	&"hanging_market":
	{
		GRADE:
		{
			"sun_color": Color(1, 0.92, 0.772, 1),
			"ambient_color": Color(0.751, 0.835, 1, 1),
			"ambient_energy": 0.49,
			"vignette": 0.21,
			"contrast": 1.01,
			"saturation": 1.01,
		},
	},
	&"night_rocks":
	{
		SURFACES:
		{
			"wall_detail": 0.44,
			"wall_face_contrast": 0.56,
			"wall_top_contrast": 0.6,
		},
		GRADE:
		{
			"sun_color": Color(0.55, 0.68, 1, 1),
			"ambient_color": Color(0.25, 0.32, 0.55, 1),
			"ambient_energy": 0.17,
			"warm_light_color": Color(1.0, 0.6, 0.3, 1),
			"warm_light_range": 7.5,
			"vignette": 0.55,
			"hero_light_range": 5.0,
			"grade_shadows": Color(0.18, 0.35, 0.65, 1),
			"grade_strength": 0.7,
			"contrast": 1.18,
			"saturation": 1.08,
		},
	},
	&"red_canyon":
	{
		GRADE:
		{
			"sun_color": Color(1, 0.6, 0.38, 1),
			"ambient_color": Color(0.38, 0.32, 0.42, 1),
			"ambient_energy": 0.2,
			"exposure": 1.1,
			"warm_light_color": Color(1.0, 0.6, 0.3, 1),
			"warm_light_range": 7.5,
			"vignette": 0.5,
			"grade_shadows": Color(0.3, 0.35, 0.55, 1),
			"grade_highlights": Color(1, 0.6, 0.3, 1),
			"grade_strength": 0.55,
			"contrast": 1.15,
			"saturation": 1.06,
		},
		SURFACES:
		{
			"contact_strength": 0.6,
		},
		LIGHT:
		{
			"fog_color": Color(0.3, 0.15, 0.1, 1),
		},
	},
	&"ruins":
	{
		GRADE:
		{
			"sun_color": Color(0.94, 0.845, 0.777, 1),
			"ambient_color": Color(0.45, 0.39, 0.42, 1),
			"ambient_energy": 0.38,
			"warm_light_range": 7.5,
			"hero_light_energy": 2.36,
			"grade_shadows": Color(0.42, 0.3, 0.3, 1),
			"grade_highlights": Color(1, 0.7, 0.48, 1),
			"grade_strength": 0.35,
			"contrast": 1.06,
			"saturation": 0.85,
		},
		LIGHT:
		{
			"fog_color": Color(0.24, 0.15, 0.1, 1),
			"volumetric_light_energy": 1.5,
		},
	},
	&"starfall":
	{
		GRADE:
		{
			"sun_color": Color(0.84, 0.8, 1, 1),
			"sun_energy": 0.7,
			"ambient_color": Color(0.4, 0.34, 0.64, 1),
			"ambient_energy": 0.24,
			"exposure": 1.05,
			"warm_light_color": Color(0.9, 0.52, 1, 1),
			"warm_light_range": 9.0,
			"vignette": 0.55,
			"grade_shadows": Color(0.16, 0.32, 0.5, 1),
			"grade_highlights": Color(1, 0.88, 0.98, 1),
			"grade_strength": 0.5,
			"contrast": 1.1,
			"saturation": 1.05,
		},
		SURFACES:
		{
			"contact_strength": 0.6,
		},
	},
	&"wispwood":
	{
		GRADE:
		{
			"ambient_color": Color(0.43, 0.706, 0.794, 1),
			"contrast": 1.01,
			"saturation": 1.01,
		},
	},
}

static var active := parse(OS.get_cmdline_user_args())


static func parse(args: PackedStringArray) -> int:
	var result := ALL
	for arg: String in args:
		var off := arg.begins_with("--art-off=")
		if not off and not arg.begins_with("--art-only="):
			continue
		var selected := 0
		for label: String in arg.get_slice("=", 1).split(",", false):
			match label:
				"boost":
					pass
				"all":
					selected |= ALL
				_:
					if not NAMES.has(label):
						push_warning("Ignoring unknown art preset " + label)
						return ALL
					selected |= int(NAMES[label])
		result = result & ~selected if off else selected
	return result


static func has(layer: int) -> bool:
	return (active & layer) != 0


static func mood_for(id: StringName, source: BiomeMood) -> BiomeMood:
	if source == null or active == ALL or not ORIGINAL.has(id):
		return source
	var result := source
	for layer: int in ORIGINAL[id]:
		if has(layer):
			continue
		if result == source:
			result = source.duplicate() as BiomeMood
		var settings: Dictionary = ORIGINAL[id][layer]
		for key: String in settings:
			result.set(key, settings[key])
	return result


static func palette_for(id: StringName, source: Dictionary) -> Dictionary:
	if has(GRADE) and has(SURFACES | LIGHT) and GROUND.has(id):
		var copy := source.duplicate()
		copy["ground"] = GROUND[id]
		return copy
	return source
