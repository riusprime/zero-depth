extends RefCounted
## District surfaces and optional room furnishings, queued on the existing stage.
const Ground := preload("stage_ground.gdshader")
const Scenery := preload("region_scenery.gd")
const Arena := preload("regional_arena.gd")
const Inlays := preload("regional_inlays.gd")
const LightShafts := preload("regional_light.gd")
const Details := preload("region_details.gd")
const Fold := preload("fold_backdrop.gd")
## One packed field replaces the dirt sample. It also lights wall caps in world space.
const STONE_FIELDS := "res://assets/textures/kit/stone_fields.png"
const FRONTIER_FIELDS := "res://assets/textures/kit/frontier_fields.png"
const STONE_STYLES := {
	&"night_rocks": -2, &"ruins": -3, &"red_canyon": -4, &"starfall": -5, &"void": -6
}
const GROUND_TEXTURES := {
	&"": "res://assets/textures/kit/ground_b.png",
	&"night_rocks": STONE_FIELDS,
	&"ruins": STONE_FIELDS,
	&"red_canyon": FRONTIER_FIELDS,
	&"starfall": FRONTIER_FIELDS,
	&"void": FRONTIER_FIELDS,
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


## On completely rough paving the glossy lobe contributes very little.
## Select the cheaper program before warm-up and keep the original for ice.
static func ground_program(style: StringName) -> Shader:
	if style == &"void":
		return preload("fold_floor.gdshader")
	if ArtLayers.has(ArtLayers.SURFACES) and (style in STONE_STYLES or style in COURSES):
		return FxTextures.shader(
			Ground.code.replace(
				"diffuse_burley, specular_schlick_ggx", "diffuse_lambert, specular_disabled"
			)
		)
	return Ground


## Called by the model warmup while the scene is idle. Ask for the RID
## here so the first node using each shader won't trigger its compilation.
static func warm_shaders(style: StringName) -> void:
	ground_program(style).get_rid()
	if style in [&"ruins", &"night_rocks"] and ArtLayers.has(ArtLayers.LIGHT):
		FxTextures.shader(preload("roof_light.gd").SHADER).get_rid()
	if ArtLayers.has(ArtLayers.SCENERY):
		FxTextures.shader(preload("scatter_contact.gd").SHADE).get_rid()
		for double_sided: bool in [true, false]:
			preload("stage_foliage.gd").program(double_sided).get_rid()
	var regional := style in COURSES
	for faded: bool in [false, true]:
		(
			WallCalm
			. wall_shader(faded, regional, ProceduralWall.FADED_ALPHA, style in STONE_STYLES)
			. get_rid()
		)
		if style != &"void":
			BiomeBackdrop.layer_shader(faded).get_rid()
	if style == &"void":
		Fold.warm()
	if regional or has_outposts(style):
		FxTextures.shader(Scenery.Craft.SHADER).get_rid()
	if regional:
		Arena.warm(style)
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


static func ground_path(style: StringName) -> String:
	if style in STONE_STYLES and not ArtLayers.has(ArtLayers.SURFACES | ArtLayers.LIGHT):
		return GROUND_TEXTURES[&""]
	return GROUND_TEXTURES.get(style, GROUND_TEXTURES[&""])


static func has_outposts(style: StringName) -> bool:
	return (
		style != &"void"
		and (style in STONE_STYLES or style == &"frozen_shore")
		and ArtLayers.has(ArtLayers.SCENERY)
		and ViewPrefs.effects_density != "low"
	)


## Hold ground, edge and regional trim textures across ViewWarmup's handoff.
## Use exactly the rendering paths, including the fallback used for ruins.
static func surface_textures(style: StringName) -> Array:
	var backdrop := BiomeBackdrop.key_for(style)
	var paths: Array = [
		ground_path(style),
		BiomeBackdrop.texture_path(backdrop, "deep"),
		BiomeBackdrop.texture_path(backdrop, "mid")
	]
	if style == &"void":
		paths = [ground_path(style), Fold.CLOUDS]
	if style in COURSES:
		paths.append(COURSES[style])
	# Stone and ice use the same trim as the districts. Hold both textures
	# through setup so RegionScenery never has to read them on the owner.
	if style in COURSES or has_outposts(style):
		paths.append_array([Scenery.Craft.CRAFT_TEXTURE, Scenery.Craft.TEXTILE_TEXTURE])
	if style == &"starfall":
		paths.append_array([StarglowViews.STARS_TEX, StarglowViews.CRACKS_TEX, StarVoid.MOTES_TEX])
	var textures: Array = []
	for path: String in paths:
		if ResourceLoader.exists(path):
			textures.append(load(path))
	return textures


static func paving(style: StringName, path: String, tint: Color, metres: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ground_program(style)
	m.set_shader_parameter(&"art_light", ArtLayers.has(ArtLayers.LIGHT))
	m.set_shader_parameter(&"art_stone", ArtLayers.has(ArtLayers.SURFACES))
	if style == &"frozen_shore":
		m.set_shader_parameter(&"region", -1)
		m.set_shader_parameter(&"art_water", ArtLayers.has(ArtLayers.WATER))
	elif style in STONE_STYLES and path == GROUND_TEXTURES[style]:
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
