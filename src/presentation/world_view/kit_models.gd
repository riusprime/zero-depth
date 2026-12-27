class_name KitModels
extends RefCounted
## The owner's kit pieces (v0.5.9 Step 3; docs/art/KIT_REQUESTS.md): assets/models/kit/<id>.glb, made with an AI
## generator, so unscaled and arbitrarily turned. Each is read once and normalised to a unit box: its long side on
## +X, its footprint x and z in -0.5..0.5, its bottom at y = 0 and its top at y = 1. The dresser then scales a
## piece straight to a sim footprint (walls, cover) or to its natural size (props). The mesh and material are
## cached. A missing file gives {} and the caller draws its primitive (L15: missing art never blocks a step).

const DIR := "res://assets/models/kit/"
const DETAIL_PATH := "res://src/presentation/world_view/detail_kit.res"
## Per piece: the yaw (radians about Y) that turns its long side onto +X (read from renders of the raw models),
## its natural height in metres (KIT_REQUESTS), and its role for the dresser.
const SPECS := {
	&"oath_sentinel":
	{"yaw": 0.0, "height": 2.74, "role": &"landmark", "foot": Vector2(2.12, 2.05)},
	&"silk_trader":
	{"yaw": 0.0, "height": 2.85, "role": &"landmark", "foot": Vector2(3.23, 1.97), "tint": 0.0},
	&"sun_bell":
	{"yaw": 0.0, "height": 2.96, "role": &"landmark", "foot": Vector2(3.21, 1.62)},
	# Architectural silhouettes. Each is independently cut out of its four-piece
	# sheet and grounded with its front on +Z. Uses its original colour map.
	&"root_buttress":
	{"yaw": 0.0, "height": 2.1, "role": &"biome", "foot": Vector2(3.2, 1.65), "tint": 0.0},
	&"ivy_pier":
	{"yaw": 0.0, "height": 1.9, "role": &"biome", "foot": Vector2(1.35, 1.35), "tint": 0.0},
	&"saffron_stump":
	{"yaw": 0.0, "height": 1.35, "role": &"biome", "foot": Vector2(1.6, 1.5), "tint": 0.0},
	&"fallen_arch":
	{"yaw": 0.0, "height": 1.75, "role": &"biome", "foot": Vector2(3.5, 1.55), "tint": 0.0},
	&"lancet_pier":
	{"yaw": 0.0, "height": 1.8, "role": &"biome", "foot": Vector2(1.18, 1.18), "tint": 0.0},
	&"bronze_winch":
	{"yaw": 0.0, "height": 1.55, "role": &"biome", "foot": Vector2(3.25, 1.65), "tint": 0.0},
	&"belfry_yoke":
	{"yaw": 0.0, "height": 4.8, "role": &"biome", "foot": Vector2(5.7, 2.9), "tint": 0.0},
	&"clapper_cradle":
	{"yaw": 0.0, "height": 1.14, "role": &"biome", "foot": Vector2(2.85, 1.35), "tint": 0.0},
	&"rug_booth":
	{"yaw": 0.0, "height": 2.97, "role": &"biome", "foot": Vector2(3.7, 2.48), "tint": 0.0},
	&"flower_pier":
	{"yaw": 0.0, "height": 2.2, "role": &"biome", "foot": Vector2(1.46, 1.33), "tint": 0.0},
	&"spice_baskets":
	{"yaw": 0.0, "height": 1.28, "role": &"biome", "foot": Vector2(1.86, 1.43), "tint": 0.0},
	&"mosaic_font":
	{"yaw": 0.0, "height": 1.12, "role": &"biome", "foot": Vector2(2.68, 2.68), "tint": 0.0},
	&"canopy_arch":
	{"yaw": 0.0, "height": 3.35, "role": &"biome", "foot": Vector2(4.7, 2.22), "tint": 0.0},
	&"seed_lantern":
	{"yaw": 0.0, "height": 1.34, "role": &"biome", "foot": Vector2(1.15, 1.1), "tint": 0.0},
	&"moon_bloom":
	{"yaw": 0.0, "height": 1.24, "role": &"biome", "foot": Vector2(1.32, 1.3), "tint": 0.0},
	&"split_oak":
	{"yaw": 0.0, "height": 2.95, "role": &"biome", "foot": Vector2(2.71, 2.1), "tint": 0.0},
	&"sundial":
	{"yaw": 0.0, "height": 1.32, "role": &"biome", "foot": Vector2(1.8, 1.72), "tint": 0.0},
	&"broken_cogs":
	{"yaw": 0.0, "height": 1.3, "role": &"biome", "foot": Vector2(2.2, 1.4), "tint": 0.0},
	&"bell_weight":
	{"yaw": 0.0, "height": 1.8, "role": &"biome", "foot": Vector2(1.36, 1.22), "tint": 0.0},
	&"fallen_bell":
	{"yaw": 0.0, "height": 1.74, "role": &"biome", "foot": Vector2(2.32, 1.87), "tint": 0.0},
	&"mooring_crane":
	{"yaw": 0.0, "height": 3.55, "role": &"biome", "foot": Vector2(3.2, 2), "tint": 0.0},
	&"carpet_rack":
	{"yaw": 0.0, "height": 1.92, "role": &"biome", "foot": Vector2(2.6, 1.48), "tint": 0.0},
	&"rope_bollard":
	{"yaw": 0.0, "height": 1.31, "role": &"biome", "foot": Vector2(1.36, 1.26), "tint": 0.0},
	&"fruit_dome":
	{"yaw": 0.0, "height": 1.6, "role": &"biome", "foot": Vector2(2.2, 1.82), "tint": 0.0},
	&"wisp_hollow":
	{"yaw": 0.0, "height": 3.80, "role": &"biome", "foot": Vector2(4.89, 4.59), "tint": 0.0},
	&"root_masonry":
	{"yaw": 0.0, "height": 1.56, "role": &"biome", "foot": Vector2(2.18, 1.8), "tint": 0.0},
	&"shelf_log":
	{"yaw": 0.0, "height": 1.15, "role": &"biome", "foot": Vector2(1.9, 1.29), "tint": 0.0},
	&"rope_winch":
	{"yaw": 0.0, "height": 1.46, "role": &"biome", "foot": Vector2(2.61, 1.42), "tint": 0.0},
	&"belfry_pier":
	{"yaw": 0.0, "height": 1.35, "role": &"biome", "foot": Vector2(0.94, 0.94), "tint": 0.0},
	&"dry_basin":
	{"yaw": 0.0, "height": 0.65, "role": &"biome", "foot": Vector2(2.29, 2.29), "tint": 0.0},
	&"clay_urn":
	{"yaw": 0.0, "height": 1.00, "role": &"biome", "foot": Vector2(0.82, 0.75), "tint": 0.0},
	&"spice_stall":
	{"yaw": 0.0, "height": 2.70, "role": &"biome", "foot": Vector2(3.26, 2.44), "tint": 0.0},
	&"spice_cart":
	{"yaw": 0.0, "height": 1.34, "role": &"biome", "foot": Vector2(2.47, 2.01), "tint": 0.0},
	&"rug_chest":
	{"yaw": 0.0, "height": 1.18, "role": &"biome", "foot": Vector2(1.65, 1.18), "tint": 0.0},
	&"wall_1m": {"yaw": 0.0, "height": 1.0, "role": &"wall"},
	&"wall_2m": {"yaw": PI * 0.5, "height": 1.0, "role": &"wall"},
	&"wall_broken": {"yaw": 0.0, "height": 0.7, "role": &"wall"},
	&"wall_pillar": {"yaw": 0.0, "height": 1.3, "role": &"wall"},
	&"slab_concrete": {"yaw": 0.0, "height": 1.8, "role": &"cover"},
	&"slab_wide": {"yaw": 0.0, "height": 1.8, "role": &"cover"},
	&"crate_stack": {"yaw": PI * 0.5, "height": 1.2, "role": &"cover"},
	&"car_wreck": {"yaw": 0.0, "height": 1.4, "role": &"cover"},
	&"rock_large": {"yaw": 0.0, "height": 1.2, "role": &"cover", "foot": Vector2(1.5, 1.5)},
	&"dead_tree": {"yaw": 0.0, "height": 2.2, "role": &"cover", "foot": Vector2(1.0, 1.0)},
	&"fire_barrel": {"yaw": 0.0, "height": 0.9, "role": &"light"},
	&"brazier_pole": {"yaw": 0.0, "height": 2.0, "role": &"light"},
	&"chest": {"yaw": PI * 0.5, "height": 0.6, "role": &"reward"},
	&"rubble_small": {"yaw": 0.0, "height": 0.25, "role": &"decor"},
	&"grass_tuft": {"yaw": 0.0, "height": 0.4, "role": &"decor"},
	&"debris_low": {"yaw": PI * 0.5, "height": 0.2, "role": &"decor"},
	# v0.6.0 Step SR: the gamble shrine (GambleShrineView), its front (the slot window) on +Z. 1.7 m tall puts its
	# footprint at 1.58 x 1.12 m, the old obelisk's plinth width over the sim's 1 m square (Gamble.collider).
	&"gamble_shrine": {"yaw": 0.0, "height": 1.7, "role": &"shrine"},
	# The owner's v0.8.0 pieces (scripts/assets/mi_prep.py: turned long side onto +X, sized, simplified and
	# re-textured offline, so yaw 0). Role &"biome": a biome's own piece, drawn only where its BiomeLook pools name it
	# (owner O78: every piece only in the biome it fits); a missing one drops out of the pools (has_structure ignores
	# it). "foot": its footprint from the request row (W x D, m), for decoration and props placed at natural size.
	# "tint": how much of the biome's cover hue it takes (0: its own colours; the kit's pieces take all of
	# StageKit.TINT_AMOUNT). "min_foot" / "max_foot": the shorter side of a cover footprint it may fill (m; outside
	# that, the pool's other pieces draw). Role &"void": a piece of the void past the floor's edge (BiomeEdge).
	&"building_corner":
	{
		"yaw": 0.0,
		"height": 3.0,
		"role": &"biome",
		"foot": Vector2(2.0, 2.0),
		"tint": 0.0,
		"min_foot": 1.8
	},
	&"ladder_frame":
	{"yaw": 0.0, "height": 2.0, "role": &"biome", "foot": Vector2(1.0, 0.4), "tint": 0.0},
	&"column_broken":
	{
		"yaw": 0.0,
		"height": 1.6,
		"role": &"biome",
		"foot": Vector2(1.0, 1.0),
		"tint": 0.0,
		"max_foot": 1.4
	},
	&"pipe_bundle":
	{"yaw": 0.0, "height": 0.9, "role": &"biome", "foot": Vector2(2.0, 0.8), "tint": 0.0},
	&"barricade":
	{"yaw": 0.0, "height": 1.0, "role": &"biome", "foot": Vector2(2.0, 0.5), "tint": 0.0},
	&"tire_stack":
	{
		"yaw": 0.0,
		"height": 0.9,
		"role": &"biome",
		"foot": Vector2(0.9, 0.9),
		"tint": 0.0,
		"max_foot": 1.4
	},
	&"boulder_small":
	{"yaw": 0.0, "height": 0.35, "role": &"decor", "foot": Vector2(0.5, 0.5), "tint": 0.0},
	&"rock_spire":
	{
		"yaw": 0.0,
		"height": 2.2,
		"role": &"biome",
		"foot": Vector2(1.0, 1.0),
		"tint": 0.0,
		"max_foot": 1.6
	},
	&"stone_arch":
	{
		"yaw": 0.0,
		"height": 2.4,
		"role": &"biome",
		"foot": Vector2(3.0, 1.0),
		"tint": 0.0,
		"min_foot": 0.9
	},
	&"mushroom_cluster":
	{"yaw": 0.0, "height": 0.5, "role": &"decor", "foot": Vector2(0.6, 0.6), "tint": 0.0},
	&"bone_pile":
	{"yaw": 0.0, "height": 0.3, "role": &"decor", "foot": Vector2(0.8, 0.6), "tint": 0.0},
	&"floating_island_moss":
	{"yaw": 0.0, "height": 2.0, "role": &"void", "foot": Vector2(2.0, 2.0), "tint": 0.0},
	&"mesa_chunk":
	{"yaw": 0.0, "height": 1.4, "role": &"biome", "foot": Vector2(1.5, 1.5), "tint": 0.0},
	&"dry_shrub":
	{"yaw": 0.0, "height": 0.4, "role": &"decor", "foot": Vector2(0.5, 0.5), "tint": 0.0},
	&"cactus":
	{
		"yaw": 0.0,
		"height": 1.6,
		"role": &"biome",
		"foot": Vector2(0.6, 0.6),
		"tint": 0.0,
		"max_foot": 1.1
	},
	&"wagon_wreck":
	{"yaw": 0.0, "height": 1.4, "role": &"biome", "foot": Vector2(2.4, 1.4), "tint": 0.0},
	&"cattle_skull_post":
	{
		"yaw": 0.0,
		"height": 1.4,
		"role": &"biome",
		"foot": Vector2(0.4, 0.4),
		"tint": 0.0,
		"max_foot": 0.8
	},
	&"snow_drift":
	{"yaw": 0.0, "height": 0.28, "role": &"decor", "foot": Vector2(0.9, 0.6), "tint": 0.0},
	&"ice_shard":
	{"yaw": 0.0, "height": 0.4, "role": &"decor", "foot": Vector2(0.5, 0.5), "tint": 0.0},
	&"ice_rock":
	{"yaw": 0.0, "height": 1.2, "role": &"biome", "foot": Vector2(1.2, 1.2), "tint": 0.0},
	# The owner's `ice_floe` file holds a frozen boat half sunk in snow (the boat_wreck request): installed as that.
	&"boat_wreck":
	{"yaw": 0.0, "height": 1.2, "role": &"biome", "foot": Vector2(3.0, 1.4), "tint": 0.0},
	&"fish_rack":
	{"yaw": 0.0, "height": 1.6, "role": &"biome", "foot": Vector2(1.4, 0.6), "tint": 0.0},
	&"star_crystal":
	{"yaw": 0.0, "height": 0.4, "role": &"decor", "foot": Vector2(0.5, 0.5), "tint": 0.0},
	&"meteorite":
	{"yaw": 0.0, "height": 0.26, "role": &"decor", "foot": Vector2(0.6, 0.5), "tint": 0.0},
	&"star_monolith":
	{"yaw": 0.0, "height": 1.6, "role": &"biome", "foot": Vector2(1.0, 1.0), "tint": 0.0},
	&"floating_island_starfall":
	{"yaw": 0.0, "height": 2.0, "role": &"void", "foot": Vector2(2.0, 2.0), "tint": 0.0},
	&"void_spike":
	{"yaw": 0.0, "height": 2.5, "role": &"void", "foot": Vector2(1.0, 1.0), "tint": 0.0},
	# 3.9 m: half again the model's own 2.6 m (its footprint is the sim's), so a big room's ruin is not lost in it.
	&"ruined_observatory":
	{
		"yaw": 0.0,
		"height": 3.9,
		"role": &"biome",
		"foot": Vector2(2.5, 2.5),
		"tint": 0.0,
		"min_foot": 1.9
	},
	# The owner's room pieces cut out of three packed files (scripts/assets/rooms_v0120_prep.py, sized evenly to their
	# request rows' heights, so "foot" is the model's own footprint, which the rows' wishes do not always match). No
	# "tint": they take the biome's hue like the rest of the kit. Role &"room": a purpose room's piece (RoomPurposes'
	# palettes name it), drawn at the palette's height (0: its own), so the quarry's block stacks keep their steps.
	&"camp_tent": {"yaw": 0.0, "height": 1.8, "role": &"room", "foot": Vector2(2.35, 1.82)},
	&"log_seat": {"yaw": 0.0, "height": 0.4, "role": &"room", "foot": Vector2(0.99, 0.33)},
	&"cook_pot": {"yaw": 0.0, "height": 0.9, "role": &"room", "foot": Vector2(0.8, 0.8)},
	&"statue_whole": {"yaw": 0.0, "height": 3.2, "role": &"room", "foot": Vector2(1.19, 1.28)},
	&"statue_broken": {"yaw": 0.0, "height": 1.41, "role": &"room", "foot": Vector2(3.2, 1.67)},
	&"column_round": {"yaw": 0.0, "height": 3.6, "role": &"room", "foot": Vector2(1.21, 1.26)},
	&"column_drum": {"yaw": 0.0, "height": 0.8, "role": &"room", "foot": Vector2(1.46, 0.97)},
	&"quarry_crane": {"yaw": 0.0, "height": 4.0, "role": &"room", "foot": Vector2(4.34, 1.66)},
	&"mine_cart": {"yaw": 0.0, "height": 1.0, "role": &"room", "foot": Vector2(1.65, 0.66)},
	&"stone_block": {"yaw": 0.0, "height": 0.8, "role": &"room", "foot": Vector2(1.46, 1.01)},
	&"tool_rack": {"yaw": 0.0, "height": 1.6, "role": &"room", "foot": Vector2(1.46, 0.62)},
	# The collapsed hall's centrepieces (scripts/assets/focal_v0120_prep.py, at their natural size: the arch 6 m wide,
	# the monolith 6 m tall). The hall draws them on its focal blocker at the palette's height.
	&"grand_arch": {"yaw": 0.0, "height": 3.71, "role": &"room", "foot": Vector2(6.0, 2.56)},
	&"great_monolith": {"yaw": 0.0, "height": 6.0, "role": &"room", "foot": Vector2(3.23, 3.45)},
	# The Ruins' own: the post and the sign frame stand in a wall's niche (pool wall_prop), the spool is square cover
	# and the dumpster long cover.
	&"metal_post": {"yaw": 0.0, "height": 1.8, "role": &"biome", "foot": Vector2(0.89, 0.57)},
	&"sign_frame": {"yaw": 0.0, "height": 1.6, "role": &"biome", "foot": Vector2(1.85, 0.47)},
	&"cable_spool":
	{"yaw": 0.0, "height": 0.7, "role": &"biome", "foot": Vector2(1.14, 0.79), "max_foot": 1.2},
	&"dumpster":
	{
		"yaw": 0.0,
		"height": 1.2,
		"role": &"biome",
		"foot": Vector2(1.56, 1.18),
		"min_foot": 0.9,
		"max_foot": 1.4
	},
	# Frozen Shore's sea ice: the floes drifting past the floor's edge (BiomeEdge), drawn flat.
	&"ice_floe": {"yaw": 0.0, "height": 0.49, "role": &"void", "foot": Vector2(2.0, 1.89)},
}

## The chest's lid seam, as a fraction of its height (an empty band in its vertex heights at 0.55-0.575; the
## lock is on its -Z face after the yaw, so the hinge is the +Z edge of the seam).
const CHEST_LID_CUT := 0.56
## Level-of-detail generation (ImporterMesh.generate_lods): normals merge below / split above these angles.
const LOD_NORMAL_MERGE_DEG := 25.0
const LOD_NORMAL_SPLIT_DEG := 60.0
## A scattered decoration piece (grass,
## rubble, debris: 0.2-0.4 m, a few dozen pixels on screen, hundreds per floor) is drawn from its coarsest generated
## level of detail (the kit's are 9.8-12.8k triangles each: ~20 million triangles a floor in the first three biomes,
## against ~0.5 million in Frozen Shore and Starfall, whose decoration is code-made). A piece of DECOR_TRIS triangles
## or fewer is drawn as it is.
const DECOR_TRIS := 1000
## The owner's crystal pieces glint (the.glb untouched; the material
## changed at load): per piece, its roughness and metallic. Stone stays matte.
const GLOSS := {
	&"star_crystal": [0.25, 0.2],
	&"ice_shard": [0.25, 0.15],
	&"belfry_yoke": [0.54, 0.18],
	&"bronze_winch": [0.56, 0.21],
	&"clapper_cradle": [0.44, 0.29],
	&"fallen_bell": [0.46, 0.35],
	&"broken_cogs": [0.51, 0.32],
	&"sundial": [0.55, 0.28],
}

## Keep the hall's pieces separate while the model worker fills the floor cache.
const HALL_PIECES: Array[StringName] = [&"brazier_pole", &"stone_arch"]

## Where pieces are looked up (tests point it elsewhere to see the fallback).
static var dir := DIR
static var _cache := {}
static var _hall_cache := {}
static var _split_cache := {}
static var _decor_cache := {}
static var _stage_library: Resource = _detail_library()


static func _detail_library() -> Resource:
	if OS.get_cmdline_user_args().has("--original-scenery"):
		return null
	if ResourceLoader.exists(DETAIL_PATH):
		return load(DETAIL_PATH) as Resource
	return null


## The material and placement still come from the full model. Use the baked
## mesh only for the stage, keeping chests, previews and the hall unaffected.
static func _add_detail(id: StringName, out: Dictionary) -> void:
	if dir != DIR or _stage_library == null or out.is_empty() or not _stage_library.has_meta(id):
		return
	var spec: Array = _stage_library.get_meta(id)
	var mesh: ArrayMesh = out["mesh"]
	if spec.size() != 3 or not spec[2] is ArrayMesh:
		return
	if mesh.surface_get_array_len(0) != spec[0] or mesh.surface_get_array_index_len(0) != spec[1]:
		return
	if SPECS[id]["role"] == &"decor":
		if not OS.get_cmdline_user_args().has("--original-scatter"):
			_decor_cache[mesh.get_instance_id()] = spec[2]
	elif not OS.get_cmdline_user_args().has("--original-props"):
		out["stage_mesh"] = spec[2]


## {"mesh": ArrayMesh in the unit box, "material": the piece's StandardMaterial3D, "size": its natural size in
## metres (Vector3: long side x, height y, depth z)}, or {} if the file is missing.
static func get_piece(id: StringName) -> Dictionary:
	var path := dir + String(id) + ".glb"
	var cache := _hall_cache if id in HALL_PIECES else _cache
	if cache.has(path):
		return cache[path]
	var out := {}
	if SPECS.has(id) and ResourceLoader.exists(path):
		out = _normalise(ModelLibrary.first_surface(load(path) as PackedScene), SPECS[id])
		_add_detail(id, out)
		if GLOSS.has(id) and not out.is_empty():
			out["material"] = glossed(out["material"], GLOSS[id][0], GLOSS[id][1])
	cache[path] = out
	return out


## A copy of `mat` with this roughness and metallic (its roughness and metallic maps dropped, so the
## values hold); any other material is returned as it is.
static func glossed(mat: Material, roughness: float, metallic: float) -> Material:
	var base := mat as BaseMaterial3D
	if base == null:
		return mat
	var m := base.duplicate() as BaseMaterial3D
	m.roughness = roughness
	m.metallic = metallic
	if not m is ORMMaterial3D:
		m.roughness_texture = null
		m.metallic_texture = null
	return m


## True when every wall and cover piece loads (the dresser needs all of them to build a floor).
static func has_structure() -> bool:
	for id: StringName in SPECS:
		if SPECS[id]["role"] in [&"wall", &"cover"] and get_piece(id).is_empty():
			return false
	return true


static func ids_with_role(role: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in SPECS:
		if SPECS[id]["role"] == role:
			out.append(id)
	return out


static func clear_cache() -> void:
	_cache.clear()
	_hall_cache.clear()
	_split_cache.clear()
	_decor_cache.clear()


## A piece cut in two at height `cut` (a fraction of its height), at its natural size in metres, centred on x and
## z with its bottom at 0: {"body": ArrayMesh (triangles with any corner below the cut), "lid": ArrayMesh (the
## rest), "material", "size": Vector3}. {} when the piece is missing or has no index buffer.
static func split(id: StringName, cut: float) -> Dictionary:
	var key := "%s/%s" % [id, cut]
	if _split_cache.has(key):
		return _split_cache[key]
	var piece := get_piece(id)
	var out := {}
	if not piece.is_empty():
		var arrays := (piece["mesh"] as ArrayMesh).surface_get_arrays(0)
		var size: Vector3 = piece["size"]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var unit := verts.duplicate()
		for k in verts.size():
			verts[k] = verts[k] * size
		arrays[Mesh.ARRAY_VERTEX] = verts
		var idx: PackedInt32Array = (
			arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		)
		if not idx.is_empty():
			var body := PackedInt32Array()
			var lid := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var low := minf(minf(unit[idx[t]].y, unit[idx[t + 1]].y), unit[idx[t + 2]].y)
				var into := lid if low >= cut else body
				into.append(idx[t])
				into.append(idx[t + 1])
				into.append(idx[t + 2])
			out = {"material": piece["material"], "size": size}
			for part: Array in [["body", body], ["lid", lid]]:
				var m := ArrayMesh.new()
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _compact(arrays, part[1]))
				out[part[0]] = m
	_split_cache[key] = out
	return out


## The surface as a mesh with generated levels of detail (the owner's pieces are 7-14k triangles each; a level
## at about half and one at about a quarter, picked by on-screen size). Where the engine build can't simplify,
## the mesh simply has no LODs.
static func _with_lods(arrays: Array) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(LOD_NORMAL_MERGE_DEG, LOD_NORMAL_SPLIT_DEG, [])
	return im.get_mesh()


## Use a baked scatter mesh when available. Other single-surface pieces above DECOR_TRIS
## get their coarsest generated level of detail. Smaller pieces keep their original mesh.
static func decor_mesh(mesh: Mesh) -> Mesh:
	if mesh == null:
		return null
	var key := mesh.get_instance_id()
	if _decor_cache.has(key):
		return _decor_cache[key]
	var out := mesh
	if mesh.get_surface_count() == 1 and mesh is ArrayMesh:
		var arrays := mesh.surface_get_arrays(0)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() / 3 > DECOR_TRIS:
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
			im.generate_lods(LOD_NORMAL_MERGE_DEG, LOD_NORMAL_SPLIT_DEG, [])
			var n := im.get_surface_lod_count(0)
			if n > 0:
				arrays[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(0, n - 1)
				var low := ArrayMesh.new()
				low.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				out = low
	_decor_cache[key] = out
	return out


## Surface arrays keeping only the vertices `idx` uses (so each part's bounds are its own), re-indexed.
static func _compact(arrays: Array, idx: PackedInt32Array) -> Array:
	var remap := {}
	var order := PackedInt32Array()
	var new_idx := PackedInt32Array()
	for v in idx:
		if not remap.has(v):
			remap[v] = order.size()
			order.append(v)
		new_idx.append(remap[v])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for slot in [
		Mesh.ARRAY_VERTEX,
		Mesh.ARRAY_NORMAL,
		Mesh.ARRAY_TEX_UV,
		Mesh.ARRAY_TEX_UV2,
		Mesh.ARRAY_COLOR
	]:
		if arrays[slot] == null:
			continue
		var src = arrays[slot]
		var dst = src.duplicate()
		dst.resize(order.size())
		for k in order.size():
			dst[k] = src[order[k]]
		out[slot] = dst
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var ts: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var t2 := PackedFloat32Array()
		t2.resize(order.size() * 4)
		for k in order.size():
			for c in 4:
				t2[k * 4 + c] = ts[order[k] * 4 + c]
		out[Mesh.ARRAY_TANGENT] = t2
	out[Mesh.ARRAY_INDEX] = new_idx
	return out


static func _normalise(surface: Dictionary, spec: Dictionary) -> Dictionary:
	if surface.is_empty():
		return {}
	var arrays: Array = surface["arrays"]
	var turn := Basis(Vector3.UP, spec["yaw"])
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for k in verts.size():
		verts[k] = turn * verts[k]
		lo = lo.min(verts[k])
		hi = hi.max(verts[k])
	var ext := (hi - lo).max(Vector3(0.0001, 0.0001, 0.0001))
	var inv := Vector3(1.0 / ext.x, 1.0 / ext.y, 1.0 / ext.z)
	var centre := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	for k in verts.size():
		verts[k] = (verts[k] - centre) * inv
	arrays[Mesh.ARRAY_VERTEX] = verts
	# A non-uniform scale bends normals by the inverse scale (the inverse transpose of a diagonal matrix).
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for k in ns.size():
			ns[k] = ((turn * ns[k]) * ext).normalized()
		arrays[Mesh.ARRAY_NORMAL] = ns
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var ts: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for k in range(0, ts.size(), 4):
			var t := ((turn * Vector3(ts[k], ts[k + 1], ts[k + 2])) * inv).normalized()
			ts[k] = t.x
			ts[k + 1] = t.y
			ts[k + 2] = t.z
		arrays[Mesh.ARRAY_TANGENT] = ts
	var mesh := _with_lods(arrays)
	var height: float = spec["height"]
	var size := Vector3(ext.x, ext.y, ext.z) * (height / ext.y)
	return {"mesh": mesh, "material": surface["material"], "size": size}
