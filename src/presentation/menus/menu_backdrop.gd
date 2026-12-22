class_name MenuBackdrop
extends ColorRect
## The menus' backdrop (v0.8.0 MU, Ember stone): one canvas shader on a full-screen rect.
## - Over the game (pause, the run recap, the Build page, a modal): the game blurred (a lower mip of the screen) and
##   sunk into a warm near-black, darker toward the left where the list sits, a low ember glow rising from the bottom.
## - With nothing behind it (the main menu and the screens it opens: the screen behind is one flat colour, or
##   `own_scene` is set): its own scene, a dark ember-lit stone floor
##   (slow mottled slabs with carved seams and cracks), a warm glow breathing up from below, a vignette.
## - Both: a few sparks drifting up from the embers.
## The owner's textures replace the code looks where installed (EmberStone.wall, SPARKS_TEX): the main
## menu's scene is the owner's ember-lit stone wall (`tex_menu_stone_wall`, dimmed, the glow still breathing over
## it) and each spark is one of the owner's four ember sprites (`fx_ember_sparks`, 2 x 2). Still one pass on one
## rect; without the textures the code-made floor and round sparks stay.
## Reduced motion (HudStyle.reduced_motion): the clock stops, so the sparks stand still and nothing flickers or
## breathes. The clock is the screen's (a look only, never an outcome: EI-03). It takes no input. Cheap: one pass
## of value noise per pixel, only while a menu shows.

## How dark the left and right edges are over the game (0..1), and the blur's mip level (starting values).
const DARK_LEFT := 0.84
const DARK_RIGHT := 0.5
const BLUR_LOD := 2.6
## The sparks' strength (starting value).
const SPARKS := 1.0
## The owner's ember sprites, and how bright the owner's wall is drawn under the glow (starting value).
const SPARKS_TEX := "res://assets/textures/vfx/fx_ember_sparks.png"
const WALL_GAIN := 0.62

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float lod = 2.6;
uniform float dark_left = 0.84;
uniform float dark_right = 0.5;
uniform float t = 0.0;
uniform float sparks = 1.0;
uniform float scene = 0.0;
uniform sampler2D wall_tex : filter_linear, repeat_enable;
uniform float has_wall = 0.0;
uniform float wall_gain = 0.62;
uniform sampler2D spark_tex : filter_linear_mipmap;
uniform float has_spark_tex = 0.0;
uniform float astral = 0.0;
const vec3 EMBER = vec3(0.92, 0.68, 0.45);
const vec3 HOTCORE = vec3(1.0, 0.86, 0.66);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x);
	float b = mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x);
	return mix(a, b, f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}
// The ember-lit stone floor (the main menu's own scene): big slabs with seams, mottle and cracks, lit from below.
vec3 stone_scene(vec2 px, vec2 uv, vec2 screen) {
	float breathe = 0.9 + 0.1 * sin(t * 0.7) + 0.05 * sin(t * 1.9 + 1.3);
	if (has_wall > 0.5) {
		// The owner's wall: one image tall, repeated across; its own warm foot, the code glow breathing over it.
		vec3 w = texture(wall_tex, px / screen.y).rgb * wall_gain;
		float wg = pow(uv.y, 2.4) * 0.22 * breathe;
		wg += 0.2 * exp(-length((uv - vec2(0.7 + 0.03 * sin(t * 0.21), 1.05)) * vec2(1.3, 2.4)) * 2.0) * breathe;
		w *= 0.8 + 0.25 * breathe;
		w += EMBER * wg * (0.25 + 1.6 * w.r);
		float wv = length((uv - vec2(0.6, 0.62)) * vec2(1.25, 1.0));
		return w * (1.0 - smoothstep(0.3, 1.1, wv) * 0.8);
	}
	vec2 q = px / vec2(260.0, 180.0);
	q.x += floor(q.y) * 0.5;
	vec2 cell = fract(q);
	vec2 id = floor(q);
	float seam = min(min(cell.x, 1.0 - cell.x) * 260.0, min(cell.y, 1.0 - cell.y) * 180.0);
	float m = fbm(px / 140.0 + id * 3.1);
	vec3 col = vec3(0.075, 0.059, 0.05) * (0.55 + 0.8 * m) * (0.8 + 0.4 * hash(id));
	col *= mix(0.3, 1.0, smoothstep(1.0, 7.0, seam));
	col += vec3(0.05, 0.035, 0.02) * (1.0 - smoothstep(0.0, 2.5, abs(seam - 8.0))) * uv.y;
	float cr = abs(fbm(px / 90.0 + id) * 2.0 - 1.0);
	col *= 1.0 - (1.0 - smoothstep(0.006, 0.025, cr)) * 0.3 * step(0.55, hash(id + 0.5));
	float glow = pow(uv.y, 2.4) * 0.45 * breathe;
	glow += 0.35 * exp(-length((uv - vec2(0.7 + 0.03 * sin(t * 0.21), 1.05)) * vec2(1.3, 2.4)) * 2.0) * breathe;
	col += EMBER * glow * (0.3 + 0.8 * m);
	float v = length((uv - vec2(0.6, 0.62)) * vec2(1.25, 1.0));
	col *= 1.0 - smoothstep(0.3, 1.1, v) * 0.85;
	return col;
}
// v0.10.5 W3-O18: Astral's own night (the main menu's screens): the owner's wall sunk to a cool ink-lilac shadow,
// a faint veil drifting, a few small stars twinkling slowly, a vignette. No ember, no orange.
vec3 astral_scene(vec2 px, vec2 uv, vec2 screen) {
	vec3 col = vec3(0.027, 0.035, 0.075);
	if (has_wall > 0.5) {
		float l = dot(texture(wall_tex, px / screen.y).rgb, vec3(0.299, 0.587, 0.114));
		col += vec3(0.43, 0.46, 0.63) * l * 0.13;
	}
	float v = fbm(px / 460.0 + vec2(t * 0.012, t * 0.004));
	col += vec3(0.42, 0.45, 0.62) * smoothstep(0.5, 0.9, v) * 0.07;
	vec2 cell = floor(px / 56.0);
	float h = hash(cell);
	vec2 sp = (cell + 0.2 + 0.6 * vec2(hash(cell + 1.3), hash(cell + 7.1))) * 56.0;
	float d = length(px - sp);
	float tw = 0.65 + 0.35 * sin(t * (0.4 + h) + h * 6.28);
	col += vec3(0.79, 0.8, 0.9) * step(0.9, h) * smoothstep(1.5, 0.2, d) * 0.55 * tw;
	float vg = length((uv - vec2(0.55, 0.5)) * vec2(1.2, 1.0));
	return col * (1.0 - smoothstep(0.35, 1.1, vg) * 0.65);
}
// Sparks: in columns, each rising, swaying and fading; their speed and phase from the column's hash.
vec3 spark_layer(vec2 px, vec2 screen, float cellw, float speed, float k) {
	float col = floor(px.x / cellw);
	vec3 acc = vec3(0.0);
	for (int j = 0; j < 2; j++) {
		float h = hash(vec2(col, float(j) * 7.13 + k));
		float h2 = hash(vec2(col + 3.7, float(j) * 1.9 + k));
		float life = fract(t * speed * (0.6 + 0.8 * h) + h2);
		float y = screen.y * (1.05 - life * (0.55 + 0.4 * h));
		float x = (col + 0.2 + 0.6 * h2) * cellw + sin(t * (1.0 + h) + h * 6.28) * cellw * 0.18;
		float d = length(px - vec2(x, y));
		float r = 1.3 + 1.4 * h;
		float fade = (1.0 - life) * smoothstep(0.0, 0.08, life) * smoothstep(0.2, 0.75, y / screen.y);
		fade *= step(0.55, h2);
		if (has_spark_tex > 0.5) {
			// One of the owner's four sprites (its quarter from the hash), centred on the spark.
			float s = r * 7.0;
			vec2 l = (px - vec2(x, y)) / s + 0.5;
			if (l.x > 0.0 && l.x < 1.0 && l.y > 0.0 && l.y < 1.0) {
				float v = floor(fract(h * 7.31 + h2 * 3.7) * 4.0);
				vec2 cell = vec2(mod(v, 2.0), floor(v * 0.5));
				vec4 sp = texture(spark_tex, (cell + l) * 0.5);
				acc += mix(sp.rgb, mix(EMBER, HOTCORE, 0.5 + 0.5 * h), 0.35) * sp.a * fade * 1.5;
			}
		} else {
			float a = smoothstep(r + 1.2, r * 0.3, d) + 0.25 * exp(-d / (r * 2.5));
			acc += mix(EMBER, HOTCORE, 0.5 + 0.5 * h) * a * fade;
		}
	}
	return acc;
}
void fragment() {
	vec2 screen = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 px = SCREEN_UV * screen;
	vec2 uv = SCREEN_UV;
	vec3 g = textureLod(screen_tex, SCREEN_UV, lod).rgb;
	vec3 ink = mix(vec3(0.02, 0.013, 0.01), vec3(0.027, 0.035, 0.075), astral);
	vec3 over = mix(g, ink, mix(dark_left, dark_right, smoothstep(0.0, 0.85, uv.x)));
	over *= 0.78 + 0.22 * uv.y;
	over += EMBER * pow(uv.y, 3.0) * 0.16 * (1.0 - astral);
	// Nothing behind (the main menu): the screen is one flat colour. Five fixed probes, the same for every pixel.
	vec3 p0 = textureLod(screen_tex, vec2(0.5, 0.5), 4.0).rgb;
	float spread = length(textureLod(screen_tex, vec2(0.2, 0.25), 4.0).rgb - p0);
	spread = max(spread, length(textureLod(screen_tex, vec2(0.8, 0.3), 4.0).rgb - p0));
	spread = max(spread, length(textureLod(screen_tex, vec2(0.3, 0.8), 4.0).rgb - p0));
	spread = max(spread, length(textureLod(screen_tex, vec2(0.75, 0.75), 4.0).rgb - p0));
	float empty = max(scene, 1.0 - smoothstep(0.004, 0.03, spread));
	vec3 own = astral > 0.5 ? astral_scene(px, uv, screen) : stone_scene(px, uv, screen);
	vec3 col = mix(over, own, empty);
	col += sparks * spark_layer(px, screen, 46.0, 0.05, 0.0);
	col += sparks * 0.6 * spark_layer(px + vec2(23.0, 0.0), screen, 71.0, 0.035, 5.0);
	COLOR = vec4(col, 1.0);
}
"""

static var _shader: Shader
static var _sparks_tex: Texture2D
static var _sparks_tried := false

## The backdrop's clock (s): it runs unless reduced motion holds it.
var clock := 0.0
## Draws its own ember scene whatever is behind (the main menu sets it).
var own_scene := false:
	set(v):
		own_scene = v
		_mat.set_shader_parameter(&"scene", 1.0 if v else 0.0)
## The Swap in the Astral style: the game blurred and sunk into Astral's cool ink, evenly from top
## to bottom: no ember glow, no sparks, never the ember scene. the menus in Astral: with nothing
## behind, Astral's own night instead (the owner's wall sunk to a cool shadow, a faint veil, a few slow stars).
var astral := false:
	set(v):
		astral = v
		_mat.set_shader_parameter(&"astral", 1.0 if v else 0.0)
		_mat.set_shader_parameter(&"sparks", 0.0 if v else SPARKS)
var _mat := ShaderMaterial.new()


static func warm() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
		_shader.get_rid()
	EmberStone.wall()
	sparks_texture()


func _init() -> void:
	name = "MenuBackdrop"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color(0.02, 0.013, 0.01, 1.0)
	warm()
	_mat.shader = _shader
	_mat.set_shader_parameter(&"lod", BLUR_LOD)
	_mat.set_shader_parameter(&"dark_left", DARK_LEFT)
	_mat.set_shader_parameter(&"dark_right", DARK_RIGHT)
	_mat.set_shader_parameter(&"sparks", SPARKS)
	_mat.set_shader_parameter(&"t", clock)
	var w := EmberStone.wall()
	_mat.set_shader_parameter(&"has_wall", 1.0 if w != null else 0.0)
	_mat.set_shader_parameter(&"wall_gain", WALL_GAIN)
	if w != null:
		_mat.set_shader_parameter(&"wall_tex", w)
	var sp := sparks_texture()
	_mat.set_shader_parameter(&"has_spark_tex", 1.0 if sp != null else 0.0)
	if sp != null:
		_mat.set_shader_parameter(&"spark_tex", sp)
	material = _mat


func _process(delta: float) -> void:
	if HudStyle.reduced_motion or not is_visible_in_tree():
		return
	clock += minf(delta, 0.1)
	_mat.set_shader_parameter(&"t", clock)


## The owner's ember sprites (null: not installed; the code's round sparks stay).
static func sparks_texture() -> Texture2D:
	if not _sparks_tried:
		_sparks_tried = true
		if ResourceLoader.exists(SPARKS_TEX):
			_sparks_tex = load(SPARKS_TEX) as Texture2D
	return _sparks_tex


## Whether this backdrop draws the owner's wall and ember sprites: [wall, sparks].
func owner_textures() -> Array:
	return [
		float(_mat.get_shader_parameter(&"has_wall")) > 0.5,
		float(_mat.get_shader_parameter(&"has_spark_tex")) > 0.5
	]


## Sets the clock (screenshots and tests).
func seek(seconds: float) -> void:
	clock = seconds
	_mat.set_shader_parameter(&"t", clock)


## The clock the shader draws now.
func shown_clock() -> float:
	return float(_mat.get_shader_parameter(&"t"))
