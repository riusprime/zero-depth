extends RefCounted
## Choose from the offline library once as each piece is mounted. Preserve
## placement order, the exact transform, owner and existing occlusion slot.
## No random stream and no material or model clones per instance.
const PATH := "res://src/presentation/world_view/cover_sets.res"
const STYLES := [&"ruins", &"red_canyon", &"starfall", &"frozen_shore", &"night_rocks"]
const CONCRETE := [&"slab_concrete", &"slab_wide", &"crate_stack", &"wall_pillar"]

var _choices := {}
var _next := {}


static func for_style(style: StringName) -> Resource:
	if not ArtLayers.has(ArtLayers.SCENERY) or not style in STYLES:
		return null
	if KitModels.dir != KitModels.DIR or OS.get_cmdline_user_args().has("--original-props"):
		return null
	return load(PATH) if ResourceLoader.exists(PATH) else null


func setup(style: StringName, library: Resource) -> void:
	if library == null:
		return
	for id: StringName in library.get_meta_list():
		if id in CONCRETE and style != &"ruins":
			continue
		if id == &"ice_rock" and style != &"frozen_shore":
			continue
		if id == &"star_monolith" and style != &"starfall":
			continue
		if id == &"mesa_chunk" and style != &"red_canyon":
			continue
		if id in [&"rock_large", &"rock_spire"] and style != &"night_rocks":
			continue
		_choices[id] = library.get_meta(id)


func apply(node: MeshInstance3D, id: StringName, placement: Transform3D) -> bool:
	if not _choices.has(id):
		return false
	var models: Array = _choices[id]
	if models.is_empty():
		return false
	if not _next.has(id):
		var p := placement.origin
		_next[id] = posmod(roundi(p.x * 17.0 + p.z * 31.0), models.size())
	var choice: int = _next[id]
	_next[id] = (choice + 1) % models.size()
	node.mesh = models[choice]
	node.set_meta(&"art_variant", choice)
	return true
