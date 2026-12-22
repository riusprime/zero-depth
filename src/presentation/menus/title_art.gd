extends TextureRect
## The portal, sparks and crest share one clock. All positions are in the
## original painting's space, except the crest which stays with the menu.
const PORTAL := preload("res://src/presentation/menus/title_portal.gdshader")
const CREST := preload("res://src/presentation/menus/title_crest.gdshader")
const SPARKS := preload("res://src/presentation/menus/title_sparks.gdshader")
const ART := Vector2(1920, 1080)
const SPARK_COUNT := 560

static var _batch: MultiMesh

var _portal := ShaderMaterial.new()
var _crest := ShaderMaterial.new()
var _sparks := ShaderMaterial.new()
var _field := MultiMeshInstance2D.new()
var _logo: TextureRect
var _phase := 0.0
var _focus := 0.0
var _last_size := Vector2.ZERO
var _last_crest := Vector2.ZERO
var _still := false


## Request the actual drawing handles while the title still owns the screen.
## Merely preloading a shader defers part of its setup until the first draw.
static func prepare() -> void:
	AstralCardArt.noise()
	AstralMenu.theme()
	for shader: Shader in [PORTAL, CREST, SPARKS]:
		shader.get_rid()
	if _batch == null:
		_batch = _make_batch()


func _init(picture: Texture2D, logo: TextureRect) -> void:
	name = "Backdrop"
	texture = picture
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo = logo
	_portal.shader = PORTAL
	_portal.set_shader_parameter("clouds", AstralCardArt.noise())
	material = _portal
	_crest.shader = CREST
	logo.material = _crest
	_sparks.shader = SPARKS
	_field.material = _sparks
	_field.name = "Sparks"
	if _batch == null:
		_batch = _make_batch()
	_field.multimesh = _batch
	add_child(_field)


## Motion comes from INSTANCE_ID and the clock. All menu visits reuse the same immutable geometry.
static func _make_batch() -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.mesh = QuadMesh.new()
	batch.instance_count = SPARK_COUNT
	for i in SPARK_COUNT:
		batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
	batch.custom_aabb = AABB(Vector3(-500, -250, -1), Vector3(3000, 1600, 2))
	return batch


func light_focus() -> void:
	if not ViewPrefs.reduced_motion:
		_focus = 1.0


func advance(delta: float) -> void:
	var calm := ViewPrefs.reduced_motion
	var crest := _logo.get_global_rect().get_center() - global_position
	if calm and _still and _last_size == size and _last_crest == crest:
		return
	_still = calm
	_phase = 0.0 if calm else _phase + delta
	_focus = 0.0 if calm else move_toward(_focus, 0.0, delta * 1.8)
	if _last_crest != crest or _last_size != size:
		_last_crest = crest
		_last_size = size
		_portal.set_shader_parameter("canvas_size", size)
		_portal.set_shader_parameter("crest", crest)
	# Limit cropping on wide and tall displays. The sky extends beyond the artwork.
	var ratio := size / ART
	var z := minf(maxf(ratio.x, ratio.y), minf(ratio.x * 1.16, ratio.y * 1.08))
	z *= 1.0 + 0.008 * (1.0 - cos(_phase * TAU / 20.0))
	var origin := (size - ART * z) * Vector2(0.82 if ratio.x > ratio.y else 0.97, 0.55)
	_field.position = origin
	_field.scale = Vector2.ONE * z
	_portal.set_shader_parameter("art_origin", origin)
	_portal.set_shader_parameter("zoom", z)
	_portal.set_shader_parameter("phase", _phase)
	# Row focus catches the blade on the right. The logo and its halo follow only the clock.
	_portal.set_shader_parameter("blade_focus", _focus)
	_crest.set_shader_parameter("phase", _phase)
	_sparks.set_shader_parameter("phase", _phase)
