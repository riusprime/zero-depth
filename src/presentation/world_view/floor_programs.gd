extends RefCounted
## Keep the shared StandardMaterial3D programs used across floor changes.
## Godot releases each program when its last material dies. A floor handoff
## otherwise destroys it just before the next floor needs the same program.
##
## These are the recurring modes seen during consecutive portals and restarts.
## Only shader options matter here. Colors, uniforms and textures belong to
## the actual scene. A new combination still works without a sample.

const ArrivalStreams := preload("arrival_streams.gd")
const Stall := preload("regional_stall.gd")
const Facets := preload("attack_forms/spell_facets.gd")
const Fragments := preload("attack_forms/astral_fragments.gd")

const ADDITIVE := {&"blend_mode": BaseMaterial3D.BLEND_MODE_ADD}
const ALPHA := {&"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA}
const ALPHA_HASH := {&"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA_HASH}
const BILLBOARD := {&"billboard_mode": BaseMaterial3D.BILLBOARD_ENABLED}
const CLAMP_UV := {&"texture_repeat": false}
const EMISSIVE := {&"emission_enabled": true}
const KEEP_SCALE := {&"billboard_keep_scale": true}
const LAMBERT := {&"diffuse_mode": BaseMaterial3D.DIFFUSE_LAMBERT}
const LINEAR := {&"texture_filter": BaseMaterial3D.TEXTURE_FILTER_LINEAR}
const NO_DEPTH_TEST := {&"no_depth_test": true}
const NO_DEPTH_WRITE := {&"depth_draw_mode": BaseMaterial3D.DEPTH_DRAW_DISABLED}
const NO_FOG := {&"disable_fog": true}
const PARTICLES := {&"billboard_mode": BaseMaterial3D.BILLBOARD_PARTICLES}
const PER_VERTEX := {&"shading_mode": BaseMaterial3D.SHADING_MODE_PER_VERTEX}
const RIM := {&"rim_enabled": true}
const SRGB := {&"vertex_color_is_srgb": true}
const TWO_SIDED := {&"cull_mode": BaseMaterial3D.CULL_DISABLED}
const UNLIT := {&"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}
const VERTEX_COLOR := {&"vertex_color_use_as_albedo": true}
const WRITE_DEPTH := {&"depth_draw_mode": BaseMaterial3D.DEPTH_DRAW_ALWAYS}

## The hall, hero and roster appear before the first floor. A colour change
## or transient material on an avatar can need its own generated program.
const HALL_STYLES := [
	# Plaza, hero fittings and dye layers
	[],
	[CLAMP_UV],
	[EMISSIVE],
	[EMISSIVE, CLAMP_UV],
	[EMISSIVE, VERTEX_COLOR],
	[EMISSIVE, VERTEX_COLOR, SRGB],
	[EMISSIVE, RIM, VERTEX_COLOR],
	[TWO_SIDED, EMISSIVE],
	[TWO_SIDED, EMISSIVE, RIM],
	[TWO_SIDED, EMISSIVE, VERTEX_COLOR, SRGB],
	[VERTEX_COLOR],
	[VERTEX_COLOR, SRGB],
	# Dust, fire, embers and landing lights
	[UNLIT, ALPHA, VERTEX_COLOR],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE],
	[UNLIT, ALPHA, ADDITIVE, BILLBOARD],
	[UNLIT, ALPHA, PARTICLES, VERTEX_COLOR],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, PARTICLES, VERTEX_COLOR],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, PARTICLES, LINEAR, VERTEX_COLOR],
	# These eight styles also recur on the floors.
	[EMISSIVE, NO_FOG],
	[EMISSIVE, RIM, VERTEX_COLOR, SRGB],
	[NO_FOG],
	[TWO_SIDED, EMISSIVE, RIM, VERTEX_COLOR, SRGB],
	[UNLIT, NO_FOG, VERTEX_COLOR, SRGB],
	[UNLIT, TWO_SIDED],
	[UNLIT, TWO_SIDED, EMISSIVE],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, BILLBOARD, KEEP_SCALE],
]

## The remaining styles used across portals and restarts.
const STYLES := [
	# Opaque surfaces and cutouts
	[ALPHA_HASH],
	[EMISSIVE, NO_DEPTH_TEST],
	[LAMBERT, VERTEX_COLOR, SRGB],
	[PER_VERTEX],
	[TWO_SIDED, VERTEX_COLOR],
	[UNLIT, EMISSIVE, NO_FOG],
	# Decals, transparent surfaces and fades
	[ALPHA, EMISSIVE],
	[ALPHA, EMISSIVE, RIM],
	[ALPHA, WRITE_DEPTH, CLAMP_UV],
	[TWO_SIDED, ALPHA, WRITE_DEPTH, VERTEX_COLOR],
	[UNLIT, ALPHA],
	[UNLIT, ALPHA, CLAMP_UV],
	[UNLIT, ALPHA, NO_DEPTH_TEST],
	[UNLIT, ALPHA, NO_FOG],
	[UNLIT, TWO_SIDED, ALPHA],
	[UNLIT, TWO_SIDED, ALPHA, NO_DEPTH_TEST, VERTEX_COLOR],
	[UNLIT, TWO_SIDED, ALPHA, NO_DEPTH_WRITE, VERTEX_COLOR],
	[UNLIT, TWO_SIDED, ALPHA, NO_DEPTH_WRITE, VERTEX_COLOR, SRGB],
	[UNLIT, TWO_SIDED, ALPHA, VERTEX_COLOR],
	[UNLIT, TWO_SIDED, ALPHA, VERTEX_COLOR, SRGB],
	# Additive effects
	[UNLIT, ADDITIVE],
	[UNLIT, ALPHA, ADDITIVE],
	[UNLIT, ALPHA, ADDITIVE, RIM],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, NO_DEPTH_TEST],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, NO_DEPTH_WRITE],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, NO_DEPTH_WRITE, VERTEX_COLOR],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, NO_DEPTH_WRITE, VERTEX_COLOR, SRGB],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, NO_FOG],
	[UNLIT, TWO_SIDED, ALPHA, ADDITIVE, VERTEX_COLOR],
	# Billboards and particles
	[TWO_SIDED, ALPHA, NO_DEPTH_WRITE, BILLBOARD],
	[UNLIT, ALPHA, ADDITIVE, PARTICLES, LINEAR, VERTEX_COLOR],
	[UNLIT, ALPHA, ADDITIVE, PARTICLES, VERTEX_COLOR],
	[UNLIT, ALPHA, BILLBOARD, NO_DEPTH_TEST],
	[UNLIT, ALPHA, NO_DEPTH_WRITE, BILLBOARD, NO_DEPTH_TEST, KEEP_SCALE],
]

static var _samples: Array[StandardMaterial3D] = []


static func pending() -> bool:
	return (
		_samples.size() < STYLES.size()
		and DisplayServer.get_name() != "headless"
		and not Engine.is_editor_hint()
	)


## The first handoff registers these on the owner thread. Work in small
## groups so shader preparation does not block the cover for a whole batch.
static func queue(q: ViewBuildQueue) -> void:
	if not pending():
		return
	# Each of these constructors would otherwise request a whole group in
	# one draw. Request only the programs used by every floor's effect pools.
	for codes: Array in [
		[WardenLooks.DISC_SHADER, WardenLooks.STRIP_SHADER, ChargeBurstViews.CIRCLE_SHADER],
		[SiegeLooks.RETICLE_SHADER, SiegeLooks.HALO_SHADER, SiegeLooks.SHADOW_SHADER],
		[SiegeLooks.RUT_SHADER, SiegeLooks.RING_SHADER],
		[ForgeLooks.CRUST_SHADER, ForgeLooks.SLAB_SHADER, ForgeLooks.HEAT_SHADER],
		[Stall.FABRIC, ArrivalStreams.FLOW],
		[MinimapView.EDGE_SHADER, CardFx.HOLO_SHADER],
		[BossSignatureShaders.BEAM, BossSignatureShaders.FLOOR, BossSignatureShaders.SCORCH],
		[BossSignatureShaders.SPARK, BossSignatureViews.JAVELIN_SHADER],
		[TideViews.TIDE_SHADER, BossSignatureShaders.TOLL],
		[TideWaveViews.BAND_SHADER, TideWaveViews.LINE_SHADER],
		[TideDanceViews.STRIP_SHADER, TideDanceViews.FLOOD_SHADER, TideDanceViews.DRY_SHADER],
	]:
		q.add_next_draw("floor_effects", _effects.bind(codes))
	for codes: Array in [
		[BossStrikeMeshes.ROCK, BossStrikeMeshes.BLADE, BossStrikeMeshes.GROUND],
		[BossStrikeMeshes.GLOW % "blend_add", BossStrikeMeshes.GLOW % "blend_mix"],
		[BossStrikeMeshes.SWEEP % "blend_add", BossStrikeMeshes.SWEEP % "blend_mix"],
	]:
		q.add_next_draw("floor_strikes", _strikes.bind(codes))
	if RenderSwitches.SHADER_WARMUP:
		q.add_next_draw("floor_spell_programs", _spell_programs)
	# A shader handle queues compilation. Let the cover update until
	# workers can accept the material and mesh registrations that follow.
	q.add_next_graphics("floor_effect_programs")
	# Start up to two cheap material registrations on a healthy frame.
	# The queue holds them back while recent submissions are still late.
	for i in range(_samples.size(), STYLES.size()):
		q.add_next_paced("floor_programs", _prepare.bind(i + 1))


static func _spell_programs() -> void:
	Facets.SHADER.get_rid()
	Fragments.MATERIAL.get_rid()


static func _effects(codes: Array) -> void:
	for code: String in codes:
		FxTextures.shader(code).get_rid()


static func _strikes(codes: Array) -> void:
	for code: String in codes:
		BossStrikeMeshes.shader(code).get_rid()


static func _prepare(end: int) -> void:
	while _samples.size() < end:
		register(_samples, STYLES[_samples.size()])


static func register(samples: Array[StandardMaterial3D], style: Array) -> void:
	var material := sample(style)
	material.get_rid()
	samples.append(material)


static func sample(style: Array) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	for option: Dictionary in style:
		for key: StringName in option:
			material.set(key, option[key])
	return material
