class_name CardFx
extends Node2D
## A reward card's motion and light, at the card's centre: the pivot its stone face
## (StoneCard's Face) hangs from, and the light rays behind it (drawn by the pick panel under every card). The pick
## panel sets it each frame from its CardDeal and the pointer; nothing here decides an outcome (EI-07; presentation
## may animate).
## - Pose: the deal's offset and fan turn, the flip's width (scale.x to 0, the face swapped halfway by `face_up`),
##   the punch (a scale pop), the hover tilt toward the cursor (a skew and a small turn) and the focus sink.
## - Back: the face-down card, painted in its rarity's colour with a carved ember mark; a high card's back glows.
## - Light: the white flash as a high card lands, the light rays rising behind it, and a Legendary card's looping
##   holographic shine across its face (a still gloss under reduced motion).
## - Burn: a card not picked burns away from its foot (a dissolve with an ember edge, shared by every part of the
##   face through use_parent_material), and the picked one's icon flies to the HUD (CardFly). the
##   burn is a noise-texture dissolve with a glare edge, and a GlareBurst of sparkles and streaks flies off the card.

const RAYS := 14
## Rays reach this share of the card's height past its centre; turn this fast (radians a second).
const RAY_REACH := 0.85
const RAY_SPIN := 0.35
## The hover tilt's most skew and turn (radians) and the focus sink (scale, px at scale 1).
const TILT_SKEW := 0.064
const TILT_TURN := 0.028
const FOCUS_SCALE := 1.026
const SINK_PX := 9.0

## v0.10.5 W3-O15 (owner 2026-11-04: "a glare kind of particle effect more than a burn, but burn like with a noise
## texture dissolve"): the card dissolves along the owner's cloud noise (AstralCardArt.noise), a little from its foot
## first, with a thin bright silver / moon-blue glare at the edge and a soft halo just inside it. Same trigger and
## timing as N8's burn; the glare's sparkles and streaks are a GlareBurst.
const BURN_SHADER := """
shader_type canvas_item;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.86, 0.89, 1.0, 1.0);
uniform vec2 rect_pos = vec2(0.0);
uniform vec2 rect_size = vec2(300.0, 500.0);
uniform sampler2D noise_tex : filter_linear, repeat_disable;
varying vec2 local;
void vertex() { local = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec2 q = (local - rect_pos) / rect_size;
	vec2 uv = vec2(0.08, 0.04) + q * vec2(0.55, 0.9);
	uv = 1.0 - abs(1.0 - mod(uv, 2.0));  // mirrored past the card (the frame's glow): no smeared edge rows
	float n = texture(noise_tex, uv).r;
	float front = n * 0.8 + (1.0 - clamp(q.y, 0.0, 1.0)) * 0.2;
	float t = burn * 1.2 - 0.1;
	if (front < t) { discard; }
	float edge = smoothstep(t + 0.035, t, front);
	float halo = smoothstep(t + 0.14, t, front);
	vec3 glare = mix(vec3(0.62, 0.71, 0.95), edge_color.rgb, edge);
	COLOR.rgb = mix(COLOR.rgb + glare * halo * 0.45, glare * 1.35, edge);
	COLOR.a = max(COLOR.a, edge * 0.9 * step(0.02, COLOR.a));
}
"""
const COATING := """
uniform sampler2D silhouette : filter_linear, repeat_disable;
uniform vec2 card_size = vec2(275.0, 450.0);
// Project the actual nine-slice frame onto the body. The outer glow on the
// focused variant must never extend the printable surface.
float bevel(float p, float extent, float edge, float source) {
	if (p < edge) { return p; }
	if (p > extent - edge) { return source - (extent - p); }
	return edge + (p - edge) * (source - 2.0 * edge) / max(1.0, extent - edge * 2.0);
}
float coverage(vec2 uv) {
	vec2 extent = card_size * (312.0 / card_size.x) + 2.0 * vec2(44.0, 43.0);
	vec2 p = mix(vec2(44.0, 43.0), extent - vec2(44.0, 43.0), uv);
	vec2 sample_at = vec2(bevel(p.x, extent.x, 100.0, 400.0), bevel(p.y, extent.y, 104.0, 520.0));
	vec2 edge = min(uv, 1.0 - uv) * (extent - vec2(88.0, 86.0));
	float inset = min(min(edge.x, edge.y), 0.707 * (edge.x + edge.y - 39.0));
	return smoothstep(0.94, 1.0, texture(silhouette, sample_at / vec2(400.0, 520.0)).a)
		* smoothstep(2.0, 5.0, inset);
}
"""
const FLASH_SHADER := (
	"shader_type canvas_item;\n"
	+ COATING
	+ """
void fragment() {
	COLOR.a *= coverage(UV);
}
"""
)
const HOLO_SHADER := (
	"shader_type canvas_item;\n"
	+ COATING
	+ """
uniform float speed = 1.0;
uniform float strength = 0.35;
uniform float phase = 0.0;
uniform vec4 metal : source_color = vec4(0.92, 0.8, 0.57, 1.0);
void fragment() {
	float t = TIME * speed + phase;
	float band = UV.x * 0.90 + UV.y * 0.64 - fract(t * 0.27) * 2.6 + 0.46;
	float shimmer = exp(-band * band * 19.0);
	float light = exp(-pow(abs(band + 0.055), 2.0) * 290.0);
	float edge = 1.0 - smoothstep(0.0, 0.26, min(UV.x, 1.0 - UV.x));
	vec3 spectral = 0.74 + 0.26 * cos(vec3(0.0, 2.1, 4.2) + band * 11.0 + t);
	vec3 foil = mix(metal.rgb, spectral, 0.48) + vec3(0.26 * light);
	float weight = 0.12 + 0.53 * shimmer + 0.28 * light + edge * 0.24;
	COLOR = vec4(foil, COLOR.a * coverage(UV) * strength * weight);
}
"""
)

static var _burn_shader: Shader

var face: Control
## The turning, flipping, tilting part (the face, its back and the flash); the rays stay outside it.
var pivot := Node2D.new()
var back := CardBack.new()
var flash_rect := ColorRect.new()
var shine := ColorRect.new()
## The card's size (px) and its rarity's colour.
var card_size := Vector2(275, 450)
var tier_color := Color.WHITE
## The pose the panel last set (tests read them).
var offset := Vector2.ZERO
var turn := 0.0
var width := 1.0
var punch := 0.0
var tilt := Vector2.ZERO
var sink := 0.0
var rays := 0.0
var burn := 0.0
## The glare's sparkles while the card dissolves (null otherwise) and its seed (the card's id).
var glare: GlareBurst
var glare_seed := &""
var _burn_mat: ShaderMaterial
var _spin := 0.0
var _animate := true
var _pose_tilt := Vector2.ZERO
var _pose_focus := 0.0


func _init(p_face: Control) -> void:
	name = "CardFx"
	pivot.name = "Pivot"
	add_child(pivot)
	face = p_face
	pivot.add_child(face)
	back.name = "Back"
	back.visible = false
	pivot.add_child(back)
	shine.name = "Shine"
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.visible = false
	var holo := ShaderMaterial.new()
	holo.shader = FxTextures.shader(HOLO_SHADER)
	shine.material = holo
	face.add_child(shine)
	flash_rect.name = "Flash"
	var light := ShaderMaterial.new()
	light.shader = FxTextures.shader(FLASH_SHADER)
	flash_rect.material = light
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.visible = false
	pivot.add_child(flash_rect)


static func _burner() -> Shader:
	if _burn_shader == null:
		_burn_shader = Shader.new()
		_burn_shader.code = BURN_SHADER
	return _burn_shader


## Lays the card's centre for a card of `s` px; the face, back and flash hang round it.
func lay_out(s: Vector2) -> void:
	card_size = s
	_refresh_mask()
	position = s * 0.5
	for c: Control in [back, flash_rect, shine]:
		c.size = s
	face.position = -s * 0.5
	back.position = -s * 0.5
	flash_rect.position = -s * 0.5
	shine.position = Vector2.ZERO
	_compose()


## The deal's pose: the offset from the card's place (px), its fan turn (radians), its width (0..1: the flip) and
## the punch's extra scale.
func set_pose(p_offset: Vector2, p_turn: float, p_width: float, p_punch: float = 0.0) -> void:
	offset = p_offset
	turn = p_turn
	width = p_width
	punch = p_punch
	_compose()


## The hover tilt toward the cursor (-1..1 each way; zero: none) and the focus sink (0..1).
func set_hover(p_tilt: Vector2, p_sink: float) -> void:
	tilt = p_tilt.clamp(Vector2(-1, -1), Vector2(1, 1))
	sink = clampf(p_sink, 0.0, 1.0)
	_compose()


## Face up (the face shows) or down (the back shows); a high card's back glows `glow` (0..1).
func set_side(up: bool, glow: float = 0.0) -> void:
	face.visible = up
	back.visible = not up
	back.glow = glow


## The flash (0..1) and the light rays (0..1) behind the card.
func set_light(p_flash: float, p_rays: float) -> void:
	flash_rect.visible = p_flash > 0.001
	flash_rect.color = Color(1.0, 0.97, 0.88, 0.85 * p_flash)
	rays = p_rays


## Paints the back in the rarity's colour and turns the Legendary shine on or off (`animated` false: a still gloss).
func paint(p_tier: int, color: Color, legendary: bool, animated: bool) -> void:
	tier_color = color
	_refresh_mask()
	back.paint(p_tier, color)
	shine.visible = legendary
	_animate = animated
	var m := shine.material as ShaderMaterial
	m.set_shader_parameter("speed", 1.0 if animated else 0.0)
	m.set_shader_parameter("metal", color.lightened(0.3))
	m.set_shader_parameter("phase", 0.0 if animated else 1.4)
	m.set_shader_parameter("strength", 0.32 if animated else 0.2)


func _refresh_mask() -> void:
	var shape := AstralCardArt.frame(back.variant, false)
	for layer in [shine, flash_rect]:
		var mat := layer.material as ShaderMaterial
		mat.set_shader_parameter("card_size", card_size)
		mat.set_shader_parameter("silhouette", shape)


## Whether the Legendary shine is on, and whether it moves.
func shining() -> bool:
	return shine.visible


func shine_moves() -> bool:
	return (
		shine.visible
		and float((shine.material as ShaderMaterial).get_shader_parameter("speed")) > 0.0
	)


## 0..1 of the burn (0: whole; 1: gone). Every part of the face burns along one front.
func set_burn(t: float) -> void:
	burn = clampf(t, 0.0, 1.0)
	_set_glare(burn)
	if burn <= 0.0:
		if _burn_mat != null:
			face.material = null
			_share_material(false)
			_burn_mat = null
		return
	if _burn_mat == null:
		_burn_mat = burn_material()
		face.material = _burn_mat
		_share_material(true)
	_burn_mat.set_shader_parameter("burn", burn)
	_burn_mat.set_shader_parameter("edge_color", AstralCardArt.GLARE)
	_burn_mat.set_shader_parameter("rect_pos", face.get_global_transform().origin)
	_burn_mat.set_shader_parameter(
		"rect_size",
		card_size * pivot.get_global_transform().get_scale().abs().max(Vector2.ONE * 0.01)
	)


func burning() -> bool:
	return _burn_mat != null


## A fresh burn material (the same dissolve, its params at 0) for any
## other part that burns, the pick card's replaced-card chip (PickSlot.burn_replaced).
static func burn_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _burner()
	m.set_shader_parameter("noise_tex", AstralCardArt.noise())
	return m


## The glare's sparkles follow the dissolve (0 or 1: none, its node freed).
func _set_glare(t: float) -> void:
	if t <= 0.0 or t >= 1.0:
		if glare != null:
			glare.queue_free()
			glare = null
		return
	if glare == null:
		glare = GlareBurst.new(card_size, glare_seed, ViewPrefs.effects_density)
		add_child(glare)
	glare.progress = t


func _share_material(on: bool) -> void:
	for c in face.find_children("*", "CanvasItem", true, false):
		if c == shine:
			# The dissolve would replace the foil shader with an unmasked rectangle.
			shine.modulate.a = 0.0 if on else 1.0
		else:
			(c as CanvasItem).use_parent_material = on


func _process(delta: float) -> void:
	if not _pose_tilt.is_equal_approx(tilt) or not is_equal_approx(_pose_focus, sink):
		var blend := 1.0 - exp(-minf(0.1, delta) * 21.0) if _animate else 1.0
		_pose_tilt = _pose_tilt.lerp(tilt, blend)
		_pose_focus = lerpf(_pose_focus, sink, blend)
		_compose()
	if rays > 0.001 and _animate:
		_spin = fmod(_spin + delta * RAY_SPIN, TAU)


func _compose() -> void:
	var s := 1.0 + punch
	var focus := _pose_focus if _animate else 0.0
	var lean := _pose_tilt if _animate else Vector2.ZERO
	var lift := lerpf(1.0, FOCUS_SCALE, focus)
	position = card_size * 0.5 + offset
	pivot.position = Vector2(0, -SINK_PX * focus)
	pivot.rotation = turn + lean.x * TILT_TURN
	pivot.skew = -lean.x * TILT_SKEW
	pivot.scale = Vector2(maxf(width, 0.001) * s * lift, s * lift * (1.0 - absf(lean.y) * 0.02))


## The light rays rising behind the card, and a soft glow under them, drawn on `ci` round `at` (its local px) at
## `k` px per card px: the pick panel draws every card's rays on one layer under the cards, so a card's rays never
## cross its neighbour.
func draw_rays(ci: CanvasItem, at: Vector2, k: float) -> void:
	if rays <= 0.001:
		return
	var c := tier_color.lightened(0.35)
	var reach := card_size.y * RAY_REACH * k
	var w := 0.11
	for r in RAYS:
		var a := _spin + r * TAU / RAYS
		var len_k := reach * (0.75 + 0.25 * sin(r * 2.3))
		var pts := PackedVector2Array(
			[
				at,
				at + Vector2(cos(a - w), sin(a - w)) * len_k,
				at + Vector2(cos(a + w), sin(a + w)) * len_k,
			]
		)
		var cols := PackedColorArray([Color(c, 0.38 * rays), Color(c, 0.0), Color(c, 0.0)])
		ci.draw_polygon(pts, cols)
	ci.draw_circle(at, card_size.x * 0.55 * k, Color(c, 0.08 * rays))
