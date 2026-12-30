class_name LoadingCover
extends Control
## v0.8.0 N3 (owner O45: "we have to add loading screens so the game does not freeze when you start the game and take a
## portal, these could be fades into black and a little loading symbol on a corner, and the load between floors in
## portal an animation that covers the screen with the color and animation style of the portal you cross and then
## unveils it back at the new floor"; docs/roadmap/v0.8.0/evidence/N3_RING_AND_LOADING.md).
## A full-screen cover on the UI layer that hides a load:
## - BLACK (a new run, Continue, Restart, any load from a menu): the screen goes black at once with a small spinning
##   loading mark in the bottom-right corner; Main builds the floor behind it a frame later and then the cover fades out
##   (unveil) over the new floor's first moments;
## - GATE / DEEP / ASCENSION / LOOP (walking into a portal): an iris closes over the screen in that portal's colours
##   and motion (the gate's blue vortex, the Void gate's violet with its bright rim torn jagged, the Ascension portal's
##   gold rays on lavender, the Loop device's green ripples) as the hero goes in, the next floor loads under the
##   closed cover, and the iris opens on the new floor.
## Reduced motion (ViewPrefs): a plain fade in the cover's colour, and the mark breathes instead of spinning.
## Presentation only: it reads the sim's portal progress (Main passes it) and its own screen clock; no outcome waits
## on it (EI-03), and it never takes the mouse, the focus or input. No text: the mark is a symbol.
## The menus in Astral: the plain cover is Astral's ink, not black, and the mark is drawn in Astral:
## a hairline ring, a thin arc turning round it and a small four-point star at its heart.

## HIDDEN: nothing drawn; COVERING: a portal's iris closing (set_closing); COVERED: the screen is covered (a load may
## run); UNVEILING: opening on what was loaded.
enum Phase { HIDDEN, COVERING, COVERED, UNVEILING }
enum Style { BLACK, GATE, DEEP, ASCENSION, LOOP }

## The loading mark: its radius and line width (px), its gap to the screen's corner, and its turn (turns a second).
const MARK_R := 13.0
const MARK_W := 3.0
const MARK_MARGIN := 34.0
const MARK_SPIN := 1.1
## The unveil waits this many drawn frames on the loaded screen before it opens (the first frame is the new one).
const HOLD_FRAMES := 1

const SHADER := """
shader_type canvas_item;
uniform vec4 c_dark : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 c_main : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 c_light : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float cover = 0.0;
uniform int style = 0;
uniform float calm = 0.0;
uniform float aspect = 1.7778;
uniform float spin = 0.0;

// A pinprick sky behind the iris. The flecks sit on separate, slowly turning shells.
float dust(vec2 uv, float t) {
	vec2 cell = floor(uv);
	vec3 h = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yxz + 33.33);
	vec3 seed = fract((h.xxy + h.yzz) * h.zyx);
	vec2 d = fract(uv) - 0.1 - seed.xy * 0.8;
	float a = smoothstep(0.84, 1.0, seed.z);
	return a * exp(-dot(d,d)*620.0) * (0.66 + 0.34*sin(t + seed.y*27.0));
}

float line(float d, float k) {
	return 1.0 / (1.0 + d*d*k*k);
}

void fragment() {
	if (calm > 0.5) {
		COLOR = vec4(c_dark.rgb, cover);
	} else {
		vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
		float r = length(p);
		float a = atan(p.y,p.x+0.000001);
		float t = spin;
		float f = smoothstep(0.0,1.0,cover);
		float hole = mix(length(vec2(aspect,1.0))*0.5 + 0.10, -0.10, f);
		float fold = a*4.0 + r*13.0 - t*1.6;
		float strand = sin(fold + 0.6*sin(a*7.0 - r*10.0 + t));
		float edge = 0.018*strand + 0.007*sin(a*9.0 + r*18.0 - t*2.7);
		if (style == 2) {
			edge += 0.023*sin(13.0*a+t) + 0.007*sin(39.0*a-t*1.5);
		} else if (style == 3) {
			edge += 0.038*pow(abs(sin(6.0*a+t*0.4)), 8.0);
		} else if (style == 4) {
			edge = 0.02*sin(6.0*a+t) + 0.018*sin(r*34.0-t*2.5);
		}
		float d = r - hole + edge;
		vec3 hue = style == 0 ? vec3(0.19,0.28,0.65) : c_main.rgb;
		vec3 pearl = mix(c_light.rgb, vec3(1.0,0.92,0.78),0.48);
		vec3 sky = vec3(0.014,0.019,0.052) + c_dark.rgb*0.23;
		float cloud = 0.5 + 0.5*strand;
		float hair = sin(fold*3.0 - strand*2.0 + r*39.0 + t);
		float sheet = line(r-0.31+0.14*strand + 0.027*hair, 12.0);
		float ray = pow(abs(sin(a*11.0+sin(fold)*0.4 + t*0.2)), 18.0);
		sky += hue*(0.16*cloud*cloud + 0.16*sheet + 0.055*ray)*smoothstep(0.06,0.34,r);
		sky += hue*(line(r-0.146,26.0)*0.14 + line(r,8.0)*0.26);
		sky += mix(hue,pearl,0.35)*line(r-0.23+strand*0.085 + 0.013*hair,180.0)*0.08;
		sky *= 1.0 - 0.79*smoothstep(0.35,1.1,r);
		float c = cos(t*0.028);
		float s = sin(t*0.028);
		vec2 q = mat2(vec2(c,s),vec2(-s,c))*p;
		sky += (vec3(0.74,0.81,1.0)*dust(q*24.0,t*1.2) + pearl*dust(p*48.0,-t)*0.64)*smoothstep(0.1,0.24,r);
		float glow = line(d,35.0);
		float ring = line(d,390.0) + 0.4*line(d-0.014-0.004*strand,600.0);
		float alpha = clamp(smoothstep(-0.006,0.003,d) + 0.85*glow,0.0,1.0);
		vec3 col = sky + hue*glow*0.85 + pearl*ring;
		if (style == 0) {
			col = sky;
			alpha = cover;
		}
		COLOR = vec4(col,alpha);
	}
}
"""

var phase := Phase.HIDDEN
var style := Style.BLACK
## 0 = open .. 1 = closed.
var amount := 0.0
## Reduced motion, read when a cover starts.
var calm := false
## Frames drawn while fully closed (the load runs only after at least one).
var frames_covered := 0
var fill := ColorRect.new()
var mark := Control.new()
var mark_seal := Control.new()
var _mat := ShaderMaterial.new()
var _spin := 0.0
var _unveil_s := 0.45
var _hold := 0


func _init() -> void:
	name = "LoadingCover"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_mat.shader = Shader.new()
	_mat.shader.code = SHADER
	fill.name = "Fill"
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.color = Color.WHITE
	fill.material = _mat
	add_child(fill)
	mark_seal.name = "Astrolabe"
	mark_seal.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark_seal.draw.connect(_draw_seal)
	add_child(mark_seal)
	mark.name = "Mark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mark.custom_minimum_size = Vector2(MARK_R, MARK_R) * 2.0
	mark.offset_left = -MARK_MARGIN - MARK_R * 2.0
	mark.offset_top = -MARK_MARGIN - MARK_R * 2.0
	mark.offset_right = -MARK_MARGIN
	mark.offset_bottom = -MARK_MARGIN
	mark.visible = false
	mark.draw.connect(_draw_mark)
	add_child(mark)


## The screen is covered now (black or `p_style`), the loading mark showing: a load may start after the next frame.
func cover_now(p_style: int = Style.BLACK) -> void:
	_start(p_style)
	amount = 1.0
	phase = Phase.COVERED
	_apply()


## A portal's iris closing as `t` (0..1, the hero's way in) rises; it never opens again on its own (only unveil does).
func set_closing(p_style: int, t: float) -> void:
	if phase == Phase.HIDDEN or phase == Phase.UNVEILING or style != p_style:
		_start(p_style)
		amount = 0.0
		phase = Phase.COVERING
	amount = maxf(amount, clampf(t, 0.0, 1.0))
	if amount >= 1.0:
		phase = Phase.COVERED
	_apply()


## Opens the cover over `seconds` (after HOLD_FRAMES drawn frames of what was loaded). A hidden cover stays hidden.
func unveil(seconds: float) -> void:
	if phase == Phase.HIDDEN:
		return
	phase = Phase.UNVEILING
	_unveil_s = maxf(0.05, seconds)
	_hold = HOLD_FRAMES
	_apply()


## The cover's own clock (s), which turns the mark and moves the iris: it advances every drawn frame.
func clock() -> float:
	return _spin


## The screen is fully covered.
func is_covered() -> bool:
	return phase == Phase.COVERED


## Anything of the cover is on screen.
func showing() -> bool:
	return phase != Phase.HIDDEN


## The cover hides the screen (closing or closed; while it fades out, what is under it shows).
func shut() -> bool:
	return phase == Phase.COVERING or phase == Phase.COVERED


## The cover's colours for `p_style`, dark to light (the portal's palette; black for BLACK).
static func palette(p_style: int) -> Array[Color]:
	match p_style:
		Style.GATE:
			return PortalGate.swirl_colors()
		Style.DEEP:
			return [
				PortalGate.DEEP_VIOLET.darkened(0.8), PortalGate.DEEP_VIOLET, PortalGate.DEEP_RIM
			]
		Style.ASCENSION:
			return [
				AscensionPortal.LAVENDER.darkened(0.7), AscensionPortal.GOLD, AscensionPortal.CORE
			]
		Style.LOOP:
			return [
				LoopDevice.GREEN_DEEP.darkened(0.6),
				LoopDevice.GREEN,
				LoopDevice.GREEN.lightened(0.6)
			]
	return [AstralChrome.INK, AstralChrome.INK, AstralCardArt.METAL]  # v0.10.5 W3-O18


## The style of the portal the hero is going into on this floor (the Loop device, the Ascension portal, the Deep gate,
## or the gate).
static func portal_style(reader: WorldReader) -> int:
	if reader.ascension_choice() == WorldReader.ASCEND_LOOP:
		return Style.LOOP
	if reader.ascension_floor():
		return Style.ASCENSION
	if reader.route_taken() == WorldReader.ROUTE_DEEP:
		return Style.DEEP
	return Style.GATE


func _start(p_style: int) -> void:
	style = p_style
	calm = ViewPrefs.reduced_motion
	frames_covered = 0
	var c := palette(p_style)
	_mat.set_shader_parameter("c_dark", c[0])
	_mat.set_shader_parameter("c_main", c[1])
	_mat.set_shader_parameter("c_light", c[2])
	_mat.set_shader_parameter("style", p_style)
	_mat.set_shader_parameter("calm", 1.0 if calm else 0.0)


func _apply() -> void:
	visible = phase != Phase.HIDDEN
	_mat.set_shader_parameter("cover", amount)
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(16, 9)
	_mat.set_shader_parameter("aspect", vp.x / maxf(1.0, vp.y))
	mark.visible = phase == Phase.COVERED
	mark.queue_redraw()
	mark_seal.queue_redraw()


func _process(delta: float) -> void:
	if phase == Phase.HIDDEN:
		return
	_spin += delta
	_mat.set_shader_parameter("spin", 0.0 if calm else _spin)
	if phase == Phase.COVERED:
		frames_covered += 1
	if phase == Phase.UNVEILING:
		if _hold > 0:
			_hold -= 1
		else:
			amount = maxf(0.0, amount - delta / _unveil_s)
			if amount <= 0.0:
				phase = Phase.HIDDEN
	_apply()


## The loading mark: a three-quarter ring turning (reduced motion: a still ring that breathes).
func _draw_mark() -> void:
	var c := palette(style)[2]
	var centre := (mark.size * 0.5).floor() + Vector2(0.5, 0.5)
	if calm:
		var a := 0.55 + 0.35 * sin(_spin * TAU * 0.5)
		mark.draw_arc(centre, MARK_R, 0.0, TAU, 48, Color(c, a * 0.6), 1.0, true)
		AstralChrome.star4(mark, centre, 6.0, Color(c, a), 0.2)
		return
	var start := _spin * TAU * MARK_SPIN
	mark.draw_arc(centre, MARK_R, 0.0, TAU, 48, Color(c, 0.3), 1.0, true)
	mark.draw_arc(centre, MARK_R, start, start + TAU * 0.3, 24, Color(c, 0.95), 2.0, true)
	AstralChrome.star4(mark, centre, 6.0, Color(c, 0.9), 0.2)


## The four-point Astral star sits inside a turning instrument. All sizes
## follow the short edge of the viewport, including the fine engraved ticks.
func _draw_seal() -> void:
	if calm or not visible:
		return
	var alpha := smoothstep(0.82, 0.995, amount)
	if alpha <= 0.0:
		return
	var unit := minf(size.x, size.y)
	var origin := size * 0.5
	var radius := unit * (0.134 + 0.015 * (1.0 - alpha))
	var glint := 0.5 + 0.5 * sin(_spin * 2.4)
	var metal := Color("#ebc892") if style != Style.BLACK else AstralCardArt.METAL
	var tone := palette(style)[2].lerp(Color.WHITE, 0.35)
	var edge := maxf(1.25, unit / 800.0)
	var gold := Color(metal, alpha * 0.86)
	var dim := Color(metal, alpha * 0.38)
	var light := Color(tone, alpha * 0.95)
	for scale_r: float in [0.61, 0.94, 1.0, 1.32]:
		mark_seal.draw_arc(origin, radius * scale_r, 0, TAU, 144, dim, edge, true)
	for i in 72:
		var angle := TAU * i / 72.0 + _spin * 0.085
		var axis := Vector2.from_angle(angle)
		var long := i % 6 == 0
		var start := origin + axis * radius * 1.04
		var reach := 1.20 if long else (1.12 if i % 3 == 0 else 1.085)
		mark_seal.draw_line(
			start, origin + axis * radius * reach, gold if long else dim, edge, true
		)
	for i in 8:
		var a := i * TAU / 8.0 - _spin * 0.19
		var axis := Vector2.from_angle(a)
		var tangent := axis.orthogonal()
		var p := origin + axis * radius * 0.79
		var half := radius * 0.076
		var loop := PackedVector2Array(
			[
				p - axis * half * 1.6,
				p + tangent * half,
				p + axis * half * 1.6,
				p - tangent * half,
				p - axis * half * 1.6
			]
		)
		mark_seal.draw_polyline(loop, gold, edge, true)
		mark_seal.draw_arc(
			origin, radius * 0.79, a + 0.16, a + PI / 4.0 - 0.16, 20, dim, edge, true
		)
		if i % 2 == 0:
			mark_seal.draw_circle(p, edge * 1.65, light, true, -1.0, true)
	for i in 4:
		var a := PI * 0.5 * i
		var axis := Vector2.from_angle(a)
		var p := origin + axis * radius * 1.32
		mark_seal.draw_line(
			origin + axis * radius * 1.18, origin + axis * radius * 1.56, dim, edge, true
		)
		AstralChrome.star4(mark_seal, p, radius * 0.095, gold, 0.27)
		var trail := a + _spin * 0.62
		mark_seal.draw_arc(origin, radius, trail, trail + 0.58, 32, light, edge * 1.4, true)
		var spark := origin + Vector2.from_angle(trail + 0.58) * radius
		AstralChrome.star4(mark_seal, spark, radius * 0.047, light, 0.25)
		var tip := origin + axis * radius * (0.5 + 0.05 * glint)
		var shoulder := radius * 0.103
		for side: int in [-1, 1]:
			var corner := origin + (axis + axis.orthogonal() * side) * shoulder
			var facet := PackedVector2Array([origin, tip, corner])
			mark_seal.draw_colored_polygon(facet, gold if side > 0 else Color(tone, alpha * 0.53))
	AstralChrome.star4(
		mark_seal, origin, radius * (0.25 + glint * 0.1), Color(Color.WHITE, alpha), 0.18
	)
