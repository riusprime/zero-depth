extends RefCounted
## District surfaces and optional room furnishings, queued on the existing stage.
const Ground := preload("stage_ground.gdshader")
const Scenery := preload("region_scenery.gd")
const Arena := preload("regional_arena.gd")
const Inlays := preload("regional_inlays.gd")
const LightShafts := preload("regional_light.gd")
const Details := preload("region_details.gd")
## One packed field replaces the dirt sample. It also lights wall caps in world space.
const STONE_FIELDS := "res://assets/textures/kit/stone_fields.png"
const STONE_STYLES := {&"night_rocks": -2, &"ruins": -3}
const GROUND_TEXTURES := {
	&"": "res://assets/textures/kit/ground_b.png",
	&"night_rocks": STONE_FIELDS,
	&"ruins": STONE_FIELDS,
	&"red_canyon": "res://assets/textures/kit/ground_b.png",
	# Frozen Shore uses the original snow for the grain in the ice.
	&"frozen_shore": "res://assets/textures/kit/ground_snow.png",
	&"wispwood": "res://assets/textures/kit/ground_wispwood.png",
	&"belfry": "res://assets/textures/kit/ground_belfry.png",
	&"hanging_market": "res://assets/textures/kit/ground_hanging_market.png",
}
const COURSES := {
	&"wispwood": "res://assets/textures/kit/moss_courses.png",
	&"belfry": "res://assets/textures/kit/abbey_courses.png",
	&"hanging_market": "res://assets/textures/kit/bazaar_courses.png",
}


## Called by the model warmup while the scene is idle. Ask for the RID
## here so the first node using each shader won't trigger its compilation.
static func warm_shaders(style: StringName) -> void:
	Ground.get_rid()
	var regional := style in COURSES
	for faded: bool in [false, true]:
		WallCalm.wall_shader(faded, regional, ProceduralWall.FADED_ALPHA).get_rid()
		BiomeBackdrop.layer_shader(faded).get_rid()
	if regional:
		Arena.warm(style)
		FxTextures.shader(preload("region_craft.gd").SHADER).get_rid()
		FxTextures.shader(Inlays.FINISH).get_rid()
		FxTextures.shader(preload("guardian_paving.gd").FINISH).get_rid()
		if style == &"wispwood":
			FxTextures.shader(Scenery.WISP_SHADER).get_rid()
		if style == &"belfry":
			FxTextures.shader(LightShafts.GLASS).get_rid()
		if style != &"wispwood":
			FxTextures.shader(preload("device_forge.gd").SHADER).get_rid()
	elif style == &"frozen_shore":
		FxTextures.shader(BiomeEdge.WATER_SHADER).get_rid()
	elif style == &"starfall" or style == &"night_rocks":
		FxTextures.shader(StarVoid.DRIFT_SHADER).get_rid()
		if style == &"starfall":
			var available := ResourceLoader.exists(StarVoid.MOTES_TEX)
			(
				FxTextures
				. shader(StarVoid.SPRITE_SHADER if available else StarVoid.STAR_SHADER)
				. get_rid()
			)


## Hold ground, edge and regional trim textures across ViewWarmup's handoff.
## Use exactly the rendering paths, including the fallback used for ruins.
static func surface_textures(style: StringName) -> Array:
	var backdrop := BiomeBackdrop.key_for(style)
	var paths: Array = [
		GROUND_TEXTURES.get(style, GROUND_TEXTURES[&""]),
		BiomeBackdrop.texture_path(backdrop, "deep"),
		BiomeBackdrop.texture_path(backdrop, "mid")
	]
	if style in COURSES:
		paths.append_array(
			[
				COURSES[style],
				"res://assets/textures/kit/region_craft.png",
				"res://assets/textures/kit/market_carpet.png"
			]
		)
	if style == &"starfall":
		paths.append_array([StarglowViews.STARS_TEX, StarglowViews.CRACKS_TEX, StarVoid.MOTES_TEX])
	var textures: Array = []
	for path: String in paths:
		if ResourceLoader.exists(path):
			textures.append(load(path))
	return textures


static func paving(style: StringName, path: String, tint: Color, metres: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Ground
	if style == &"frozen_shore":
		m.set_shader_parameter(&"region", -1)
	elif style in STONE_STYLES:
		m.set_shader_parameter(&"region", STONE_STYLES[style])
	var regional := style in COURSES
	if regional:
		metres = 9.5 if style == &"wispwood" else 7.5
	m.set_shader_parameter(&"tint", Color.WHITE if regional else tint)
	if regional and ResourceLoader.exists(COURSES[style]):
		m.set_shader_parameter(&"courses", load(COURSES[style]))
		m.set_shader_parameter(&"wind", 0.0 if ViewPrefs.reduced_motion else 1.0)
		m.set_shader_parameter(&"region", BiomeBackdrop.VISTAS.find(style) + 1)
	m.set_shader_parameter(&"ground_texture", load(path))
	m.set_shader_parameter(&"repeats_per_metre", 1.0 / metres)
	return m


static func queue(
	stage: Node3D,
	q: ViewBuildQueue,
	reader: WorldReader,
	style: StringName,
	rooms: Array,
	doors: Array
) -> void:
	var trim := {}
	var scenery := Scenery.new()
	stage.add_child(scenery)
	q.add_next("scenery", scenery.queue_build.bind(q, reader, style, rooms, doors, trim))
	var arena := Arena.new()
	stage.add_child(arena)
	q.add_next("guardian_set", arena.build.bind(reader, style, rooms, doors, q, trim))
	q.add_next("trim", Details.queue_meshes.bind(q, trim))
	var details := Inlays.new()
	stage.add_child(details)
	details.queue_rooms(q, reader, style, rooms, doors)
	if style == &"belfry" and ViewPrefs.effects_density != "low":
		var shafts := LightShafts.new()
		stage.add_child(shafts)
		shafts.queue_rooms(q, reader, rooms)
