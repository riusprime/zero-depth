class_name PortalTransitView
extends Node3D
## The portal's way in and the arrival on a new floor, in the visor's light blue.
## Way in (~1.0 s): the hero is drawn to the portal's centre, spins, and shrinks into light-blue motes with a flash.
## Arrival (~0.8 s): a light-blue column stands on the hero's spot and the hero materialises from the same motes.
## Reduced motion (ViewPrefs): no pull, spin or motes; the screen fades out on the way in and in on the arrival.
## Presentation only (EI-07): the sim owns both lengths in ticks (BossFlow: the world holds still, input is ignored,
## EI-03); sync() reads the progress through WorldReader and only poses the hero's model and these effects.
## Two small one-shot CPU particle bursts, one light, a column, a flash and one draw for the step-out trails.
## Every material is built once here and only
## its colour or a uniform changes afterwards (never a feature flag: the damage-lag rule).
## v0.8.0 N11 (owner O69: "the screen shakes a little bit and wobbles, and then zoom, the main character pops, and …
## you feel it"): on a floor with a receiver (FloorReceiver) the arrival plays on it instead of the column, after the
## loading cover has opened (Main holds the sim until then):
## - floor 1 of a run: v0.9.0 SA (owner C §2, Q16: 4.0 s) plays it on the arrival altar (AltarStage) instead, below;
## - a later floor (~0.8 s, after the portal's iris opened): the receiver flares and the hero rises out of it with a
##   small burst and kick;
## - reduced motion: no shake, wobble, zoom or rise: the receiver's light flares and fades and the hero appears in it.
## The view's roll and zoom are IsoRig's flourish (off with shake off, like the shake and the kick).
## v0.9.0 SA (owner C §2: "1. Idle … 2. Activation … 3. Rotation … 4. Energy buildup … 5. Spawn … 6. Release"; "The
## shaking should increase slightly during the buildup and peak at the spawn, then fade out naturally"): floor 1 of a
## run lands on the altar (AltarStage.arrival's timeline, over the 4.0 s arrival): the empty altar; its runes and jewels
## light one after another; the runes orbit, faster and faster; the buildup (particles, the centre swirl, the glow, the
## hum: AudioEvents' arrival cue) with the vibration climbing and a slow zoom in; the existing pop (the overshoot, the
## flash, the burst ring, dust) on the sound's peak with a thud; then the release (the runes slow, the energy fades, the
## view settles). No roll wobble (it read as a sideways pull). Reduced motion: the runes just light and the hero
## appears (no orbit, vibration or zoom).
## v0.9.0 PT (owner Q15, Q16: "the rest of the floor spawn the same portal that you take at the end of the floor,
## character comes out of it and then it vanishes"): the way in collapses the portal taken into a point at its end
## (PortalGate.set_collapse). A later floor has no receiver: its arrival portal (`arrival_gate`, the portal taken:
## blue, or the Deep gate's violet) grows from a point just behind the hero's spot, the hero steps out of it toward the
## view with a thud, and it collapses into a point. Reduced motion: it fades in and out and the hero appears in front.

## The phase showing (tests read it): none, the way in, the arrival.
enum Phase { NONE, ENTER, ARRIVE }

const ArrivalStreams := preload("arrival_streams.gd")
## Way in (fractions of the progress): the pull ends, the shrink runs, the motes burst, the flash peaks.
const PULL_END := 0.55
const SHRINK_FROM := 0.45
const SHRINK_TO := 0.85
const BURST_AT := 0.6
const FLASH_AT := 0.82
const FLASH_WIDTH := 0.18
## Turns the hero spins on the way in, and on the arrival (unwinding).
const SPINS_IN := 3.0
const SPINS_OUT := 1.5
## How far in front of the gate's centre line (m) the hero is drawn to, and how high it rises.
const PULL_DEPTH := 0.3
const LIFT := 0.45
## Floor 1's timeline is the altar's (AltarStage.Look: the pop at pop_at); the zoom climbs ZOOM_IN through
## its buildup and eases out over the release.
const ZOOM_IN := 0.14
const POP_OVERSHOOT := 1.8
const TREMBLE := 0.08
const TREMBLE_PEAK := 0.32
## The arrival vibrates instead of shaking and kicking: the build-up's level climbs from
## TREMBLE to TREMBLE_PEAK, the pop and a later floor's step-out each land a thud.
const POP_THUD := 0.9
const STEP_THUD := 0.4
## Fractions of a later floor's arrival; starting values: the portal grows until STEP_GROW_TO, the hero
## steps out over STEP_FROM..STEP_TO from STEP_BACK m behind its spot (the portal's plane), the portal collapses from
## STEP_COLLAPSE_FROM; the way in collapses the portal taken over COLLAPSE_FROM..COLLAPSE_TO of its progress.
const STEP_GROW_TO := 0.3
const STEP_FROM := 0.26
const STEP_TO := 0.66
const CALM_LANDING_AT := 0.3
const STEP_BACK := 0.9
const STEP_COLLAPSE_FROM := 0.66
const COLLAPSE_FROM := 0.62
const COLLAPSE_TO := 0.95
## The Ascension portal's pull vibrates up to this level (the final-boss travel).
const ASCENSION_VIBRATE := 0.5
## Arrival: the hero grows over this part of the progress; the column fades out after COLUMN_FADE.
const GROW_FROM := 0.2
const GROW_TO := 0.8
const COLUMN_FADE := 0.7
const COLUMN_HEIGHT := 5.0
const COLUMN_RADIUS := 0.6
const MOTES := 28
const LIGHT_ENERGY := 6.0
## The screen flash at its peak (alpha), and the reduced-motion fade colour.
const SCREEN_FLASH := 0.35
const FADE_COLOR := Color(0.0, 0.0, 0.0)
## The coloured screen tints (flash, arrival wash) are drawn at this share of their strength (18 % softer), so the
## whole map is not drowned in violet. The black reduced-motion fade is not a tint and keeps its full alpha.
const TINT_SCALE := 0.82

const COLUMN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.17, 0.77, 0.89, 1.0);
uniform float strength = 0.0;
uniform float wind = 0.0;

void vertex() {
	// Draw the foot in towards the point where the socket trails meet.
	float up = 1.0 - UV.y;
	float waist = 0.31 + 0.69 * (1.0 - smoothstep(0.0, 0.34, up));
	float flutter = 0.12 * sin(TAU * UV.x * 3.0 + up * 8.0 - wind);
	VERTEX.xz *= waist + flutter * up;
}

void fragment() {
	float up = 1.0 - UV.y;
	float fall = 1.0 - smoothstep(0.18, 1.0, up);
	float a = TAU * UV.x + up * 1.35 - wind * 0.15;
	float strand = pow(0.5 + 0.5 * cos(7.0 * a), 9.0);
	float glint = pow(0.5 + 0.5 * sin(a * 3.0 - up * 15.0 + wind), 5.0);
	vec3 color = mix(tint.rgb, vec3(0.92, 0.99, 1.0), glint * strand);
	ALBEDO = color * strength * fall * (0.06 + strand * (0.64 + 0.85 * glint));
}
"""

var phase := Phase.NONE
## The progress last read from the sim (0..1).
var progress := 0.0
var calm := false
var motes_out := CPUParticles3D.new()
var motes_in := CPUParticles3D.new()
var column := MeshInstance3D.new()
var flash_ball := MeshInstance3D.new()
var light := OmniLight3D.new()
var overlay := ColorRect.new()
## The Deep gate (null without one); the way in flares and draws the hero to the gate taken.
var deep_gate: PortalGate
## The Ascension portal (null on other floors); the way in flares it and flashes in its gold.
var ascension: AscensionPortal
## The Loop device (null on other floors); stepping onto it flares it and flashes in its green.
var loop_device: LoopDevice
## The floor's receiver (null without one: the final arena, the Playground) and the view's rig.
var receiver: FloorReceiver
## Floor 1's arrival altar (null on other floors).
var altar: AltarStage
var rig: IsoRig
## A later floor's arrival portal (null on floor 1 of a run and where there is no arrival).
var arrival_gate: PortalGate:
	set(gate):
		arrival_gate = gate
		if gate != null and _step_trails == null:
			_step_trails = ArrivalStreams.new(gate.portal_color())
			_step_trails.scale = Vector3.ONE * 0.8
			add_child(_step_trails)
## This arrival is floor 1's (the big landing), and whether the hero has popped in (tests read both).
var first := false
var landed := false

var _actors: ActorViews
var _step_trails: ArrivalStreams
var _gate: PortalGate
## The gate the way in collapses (the gate or the Deep gate; null for the Ascension floor's devices).
var _taken: PortalGate
var _blue := PortalGate.visor_blue()
## The way in's flash colour (the visor blue; the Ascension portal's gold through it).
var _flash := PortalGate.visor_blue()
var _column_mat := ShaderMaterial.new()
var _flash_mat := StandardMaterial3D.new()
var _mote_mat := StandardMaterial3D.new()
var _layer := CanvasLayer.new()
var _burst_done := false
var _hidden: Array[Node3D] = []


func _init() -> void:
	name = "PortalTransit"
	_build()


func setup(p_actors: ActorViews, p_gate: PortalGate) -> void:
	_actors = p_actors
	_gate = p_gate


## The share of the arrival at which the hero reaches the platform.
static func arrival_landing_at(on_altar: bool, reduced_motion: bool) -> float:
	if on_altar:
		return CALM_LANDING_AT if reduced_motion else AltarStage.arrival().pop_at
	return STEP_FROM if reduced_motion else STEP_TO


## Reads the transit after a tick and poses the hero and the effects for it.
func sync(reader: WorldReader) -> void:
	var enter := reader.portal_enter_progress()
	var arrive := reader.arrival_progress()
	var was := phase
	calm = ViewPrefs.reduced_motion
	if enter >= 0.0:
		phase = Phase.ENTER
		progress = enter
	elif arrive >= 0.0:
		phase = Phase.ARRIVE
		progress = arrive
	else:
		phase = Phase.NONE
		progress = 0.0
	if phase != was:
		_burst_done = false
		landed = false
		first = reader.arrival_first()
		var deep := reader.route_taken() == WorldReader.ROUTE_DEEP and deep_gate != null
		var taken := deep_gate if deep else _gate
		_taken = taken if phase == Phase.ENTER else null
		if phase == Phase.ENTER and taken != null:
			taken.flare()
		_flash = PortalGate.visor_blue()
		var looped := reader.ascension_choice() == WorldReader.ASCEND_LOOP
		if phase == Phase.ENTER and looped and loop_device != null:  # v0.8.0 P2
			loop_device.flare()
			_flash = LoopDevice.flash_color()
		elif phase == Phase.ENTER and ascension != null:  # v0.7.5 AP
			ascension.flare()
			_flash = AscensionPortal.flash_color()
	var node := _player_node(reader)
	var avatar := (
		node.get_meta(&"avatar") as Node3D if node != null and node.has_meta(&"avatar") else null
	)
	match phase:
		Phase.ENTER:
			_hide_extras(node, avatar)
			_enter(reader, node, avatar)
		Phase.ARRIVE:
			_hide_extras(node, avatar)
			if arrival_gate != null and not first:  # A later floor's portal
				_step_out(avatar, progress, node.position if node != null else Vector3.ZERO)
			elif receiver != null or altar != null:
				_land(avatar)
			else:
				_arrive(node, avatar)
		_:
			if was != Phase.NONE:
				_rest(avatar)


## Release the Summoner's spirits and Engineer's cells from the hero's feet.
## Keep the equipment out of the empty altar and the opening of a later gate.
func pose_companions(fixtures: Node3D, at: Vector2) -> void:
	if phase != Phase.ARRIVE:
		fixtures.show()
		fixtures.transform = Transform3D.IDENTITY
		return
	var start := lerpf(STEP_FROM, STEP_TO, 0.4)
	var centre := SimPlane.to_3d(at)
	if altar != null:
		start = altar.look.pop_at + altar.look.pop_span * 0.6
		centre.y = altar.height_at(centre)
	var amount := 1.0 if calm else smoothstep(start, 0.95, progress)
	fixtures.visible = landed and amount > 0.001
	if fixtures.visible:
		fixtures.transform = Transform3D(
			Basis.from_scale(Vector3.ONE * amount), centre * (1.0 - amount)
		)


## The hero model's root (ActorViews), or null.
func _player_node(reader: WorldReader) -> Node3D:
	if _actors == null or reader.actor_count() == 0:
		return null
	return _actors.actor_node(reader.actor_id(0))


func _enter(reader: WorldReader, node: Node3D, avatar: Node3D) -> void:
	var p := progress
	column.visible = false
	if _taken != null:  # The portal collapses into a point at the end of the way in
		_taken.set_collapse(smoothstep(COLLAPSE_FROM, COLLAPSE_TO, p))
	if calm:
		_set_overlay(FADE_COLOR, smoothstep(0.0, 1.0, p))
		_set_light(0.0)
		flash_ball.visible = false
		if avatar != null:
			avatar.visible = p < 1.0
		return
	if rig != null and ascension != null and reader.ascension_choice() != WorldReader.ASCEND_LOOP:
		rig.vibrate_to(ASCENSION_VIBRATE * smoothstep(0.0, FLASH_AT, p))  # The final-boss travel
	var centre := SimPlane.to_3d(
		reader.entered_portal_pos() + Kin.dir(reader.entered_portal_angle()) * PULL_DEPTH
	)
	var start := node.position if node != null else centre
	if avatar != null:
		var pull := smoothstep(0.0, PULL_END, p)
		avatar.position = (centre - start) * pull
		avatar.position.y = LIFT * smoothstep(0.2, 0.7, p)
		avatar.rotation = Vector3(0, TAU * SPINS_IN * p * p, 0)
		var size := 1.0 - smoothstep(SHRINK_FROM, SHRINK_TO, p)
		avatar.scale = Vector3.ONE * maxf(size, 0.001)
		avatar.visible = size > 0.01
	var at := centre + Vector3(0, 1.0, 0)
	if p >= BURST_AT and not _burst_done:
		_burst_done = true
		motes_out.position = at
		motes_out.restart()
	var f := maxf(0.0, 1.0 - absf(p - FLASH_AT) / FLASH_WIDTH)
	flash_ball.visible = f > 0.0
	flash_ball.position = at
	flash_ball.scale = Vector3.ONE * (0.2 + 1.1 * f)
	_flash_mat.albedo_color = Color(_flash.lightened(0.6), 0.85 * f)
	light.position = at
	light.light_color = _flash
	_set_light(LIGHT_ENERGY * f)
	_set_tint(_flash.lightened(0.5), SCREEN_FLASH * f * f)


func _arrive(node: Node3D, avatar: Node3D) -> void:
	var q := progress
	var foot := node.position if node != null else Vector3.ZERO
	flash_ball.visible = false
	if calm:
		column.visible = false
		_set_light(0.0)
		_set_overlay(FADE_COLOR, 1.0 - smoothstep(0.0, 1.0, q))
		if avatar != null:
			avatar.visible = true
		return
	_set_overlay(FADE_COLOR, 0.0)
	var c := smoothstep(0.0, 0.15, q) * (1.0 - smoothstep(COLUMN_FADE, 1.0, q))
	column.visible = c > 0.0
	column.position = foot + Vector3(0, COLUMN_HEIGHT * 0.5, 0)
	_column_mat.set_shader_parameter("strength", 1.4 * c)
	_column_mat.set_shader_parameter("wind", q * 9.0)
	light.position = foot + Vector3(0, 1.2, 0)
	_set_light(LIGHT_ENERGY * 0.6 * c)
	if not _burst_done:
		_burst_done = true
		motes_in.position = foot + Vector3(0, 0.9, 0)
		motes_in.restart()
	if avatar != null:
		var grow := smoothstep(GROW_FROM, GROW_TO, q)
		avatar.position = Vector3(0, 0.6 * (1.0 - grow), 0)
		avatar.rotation = Vector3(0, TAU * SPINS_OUT * (1.0 - grow) * (1.0 - grow), 0)
		avatar.scale = Vector3.ONE * maxf(grow, 0.001)
		avatar.visible = grow > 0.01


## The arrival on the floor's receiver (see the header): floor 1's landing, a later floor's step-out, or
## reduced motion's flare.
func _land(avatar: Node3D) -> void:
	var q := progress
	if altar != null:  # Floor 1
		_land_first(avatar, q)
		return
	column.visible = false
	var foot := receiver.position
	if calm:
		receiver.set_charge(1.0 - q)
		receiver.set_burst(-1.0)
		flash_ball.visible = false
		_set_light(0.0)
		_set_tint(FloorReceiver.CORE, 0.22 * (1.0 - q))
		if avatar != null:
			_pose(avatar, Vector3.ZERO, 1.0, q >= CALM_LANDING_AT)
		landed = q >= CALM_LANDING_AT
		return
	_step_out(avatar, q, foot)


## Floor 1 on the altar (see the header): the altar's own timeline, the vibration climbing through its
## buildup, the zoom, the pop with its thud, the release. Reduced motion: the runes light (AltarStage.calm) and the
## hero appears.
func _land_first(avatar: Node3D, q: float) -> void:
	var l := altar.look
	var pop := l.pop_at
	var foot := altar.position + Vector3.UP * altar.height_at(altar.position)
	altar.calm = calm
	altar.pose(q)
	if calm:
		column.visible = false
		altar.set_burst(-1.0)
		flash_ball.visible = false
		_set_light(0.0)
		_set_tint(l.core, 0.18 * (1.0 - q))
		if avatar != null:
			_pose(avatar, Vector3.ZERO, 1.0, q >= CALM_LANDING_AT)
		landed = q >= CALM_LANDING_AT
		return
	var u := clampf((q - pop) / l.pop_span, 0.0, 1.0)
	var beam := altar.energy * (1.0 - smoothstep(0.0, 0.46, u))
	column.visible = beam > 0.005
	if column.visible:
		column.position = foot + Vector3.UP * COLUMN_HEIGHT * 0.5
		_column_mat.set_shader_parameter("strength", beam)
		_column_mat.set_shader_parameter("wind", q * 23.0)
	if rig != null:
		var zoom := (
			1.0 + ZOOM_IN * smoothstep(l.buildup_from, pop, q) * (1.0 - smoothstep(pop, 1.0, q))
		)
		rig.set_flourish(0.0, zoom)
		if q < pop:
			var b := smoothstep(l.buildup_from, pop, q)
			rig.vibrate_to(
				(
					TREMBLE * smoothstep(l.orbit_from, l.buildup_from, q)
					+ (TREMBLE_PEAK - TREMBLE) * b * b
				)
			)
	if q < pop:
		altar.set_burst(-1.0)
		flash_ball.visible = false
		_set_light(0.0)
		_set_overlay(FADE_COLOR, 0.0)
		if avatar != null:
			_pose(avatar, Vector3.ZERO, 0.001, false)
		return
	if not landed:
		landed = true
		altar.puff()
		if rig != null:
			rig.thud(POP_THUD)  # the peak: it eases out by itself
	altar.set_burst((q - pop) / l.burst_span)
	var f := 1.0 - smoothstep(0.0, 0.29, u)
	_flash_at(foot + Vector3(0, 0.68, 0), 0.8 * f, l.color.lerp(l.core, 0.38), 0.12)
	if avatar != null:
		var rise := 0.37 * (1.0 - u * u)
		var size := lerpf(0.22, 1.0, _overshoot(u, POP_OVERSHOOT))
		_pose(avatar, Vector3.UP * rise, size, true)


## A later floor: the portal taken grows from a point behind the hero's spot `foot`, the hero steps
## out of it toward the view (a thud as it comes through), and it collapses into a point. Reduced motion: it fades in
## and out and the hero appears at its spot.
func _step_out(avatar: Node3D, q: float, foot: Vector3) -> void:
	if rig != null:
		rig.set_flourish(0.0, 1.0)
	if arrival_gate == null:
		if avatar != null:
			_pose(avatar, Vector3.ZERO, 1.0, true)
		return
	var yaw := deg_to_rad(IsoRig.YAW_DEG)
	var out := Vector3(sin(yaw), 0.0, cos(yaw))  # toward the camera on the floor
	arrival_gate.position = foot - out * STEP_BACK
	arrival_gate.rotation = Vector3(0.0, atan2(-out.z, out.x), 0.0)
	arrival_gate.set_sealed(false)
	arrival_gate.set_growth(smoothstep(0.0, STEP_GROW_TO, q))
	arrival_gate.set_collapse(smoothstep(STEP_COLLAPSE_FROM, 1.0, q))
	var c := arrival_gate.portal_color()
	if calm:
		_step_trails.hide()
		flash_ball.visible = false
		_set_light(0.0)
		_set_overlay(FADE_COLOR, 0.0)
		landed = q >= STEP_FROM
		if avatar != null:
			_pose(avatar, Vector3.ZERO, 1.0, landed)
		return
	var step := smoothstep(STEP_FROM, STEP_TO, q)
	_step_trails.position = foot - out * STEP_BACK * 0.45
	_step_trails.pose(0.0, (q - STEP_FROM) / (1.0 - STEP_FROM))
	if q >= STEP_FROM and not landed:
		landed = true
		if rig != null:
			rig.thud(STEP_THUD)  # The vibration as the hero comes through
	var f := 1.0 - smoothstep(STEP_FROM, STEP_FROM + 0.2, q) if landed else 0.0
	_flash_at(arrival_gate.position + Vector3(0, PortalGate.OVAL_Y * 0.6, 0), f, c, 0.15)
	if avatar != null:
		var hop := Vector3.UP * 0.16 * 4.0 * step * (1.0 - step)
		_pose(avatar, hop - out * STEP_BACK * (1.0 - step), 0.85 + 0.15 * step, landed)


## The hero model's pose for the landing: offset, uniform size, shown.
func _pose(avatar: Node3D, at: Vector3, size: float, shown: bool) -> void:
	avatar.position = at
	avatar.rotation = Vector3.ZERO
	avatar.scale = Vector3.ONE * maxf(size, 0.001)
	avatar.visible = shown


## The flash ball, the light and the screen flash at `f` (0..1) in colour `c`, the screen's at `screen` alpha at most.
func _flash_at(at: Vector3, f: float, c: Color, screen: float) -> void:
	flash_ball.visible = f > 0.0
	flash_ball.position = at
	flash_ball.scale = Vector3.ONE * (0.3 + 1.6 * (1.0 - f))
	_flash_mat.albedo_color = Color(c, 0.8 * f)
	light.position = at
	light.light_color = c
	_set_light(LIGHT_ENERGY * f)
	_set_tint(c, screen * f * f)


## An overshooting ease (0..1 → 0..1, past 1 on the way): the pop's punch.
static func _overshoot(u: float, k: float) -> float:
	var v := u - 1.0
	return 1.0 + (k + 1.0) * v * v * v + k * v * v


## Back to normal: the hero's model and its ring and bar as ActorViews leaves them, the effects off.
func _rest(avatar: Node3D) -> void:
	if avatar != null:
		avatar.position = Vector3.ZERO
		avatar.rotation = Vector3.ZERO
		avatar.scale = Vector3.ONE
		avatar.visible = true
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	column.visible = false
	flash_ball.visible = false
	_set_light(0.0)
	_set_overlay(FADE_COLOR, 0.0)
	if receiver != null:  # The receiver back at rest, the view settled
		receiver.set_charge(0.0)
		receiver.set_burst(-1.0)
	if arrival_gate != null:  # The arrival portal gone
		arrival_gate.set_collapse(1.0)
		_step_trails.hide()
	if altar != null:  # The altar at rest, its runes dimly lit
		altar.pose(-1.0)
		altar.set_burst(-1.0)
	if rig != null:
		rig.set_flourish(0.0, 1.0)


## The contact disc, team ring and HP bar stay off while the hero is not all there.
func _hide_extras(node: Node3D, avatar: Node3D) -> void:
	if node == null:
		return
	for child in node.get_children():
		if child is Node3D and child != avatar:
			(child as Node3D).visible = false
			if not _hidden.has(child):
				_hidden.append(child)


func _set_light(energy: float) -> void:
	light.light_energy = energy
	light.visible = energy > 0.0


## A coloured screen tint at TINT_SCALE of `alpha`.
func _set_tint(c: Color, alpha: float) -> void:
	_set_overlay(c, alpha * TINT_SCALE)


func _set_overlay(c: Color, alpha: float) -> void:
	overlay.color = Color(c, clampf(alpha, 0.0, 1.0))
	overlay.visible = alpha > 0.001


func _build() -> void:
	_column_mat.shader = FxTextures.shader(COLUMN_SHADER)
	_column_mat.set_shader_parameter("tint", _blue)
	var cyl := CylinderMesh.new()
	cyl.top_radius = COLUMN_RADIUS * 0.7
	cyl.bottom_radius = COLUMN_RADIUS
	cyl.height = COLUMN_HEIGHT
	cyl.rings = 15
	cyl.cap_top = false
	cyl.cap_bottom = false
	column.mesh = cyl
	column.material_override = _column_mat
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.visible = false
	add_child(column)
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = Color(_blue.lightened(0.6), 0.0)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	flash_ball.mesh = ball
	flash_ball.material_override = _flash_mat
	flash_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash_ball.visible = false
	add_child(flash_ball)
	light.light_color = _blue
	light.omni_range = 6.0
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mote_mat.vertex_color_use_as_albedo = true
	_mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mote_mat.albedo_texture = FxTextures.soft_dot()
	_mote_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	quad.material = _mote_mat
	var fade := Gradient.new()
	fade.set_color(0, Color(_blue.lightened(0.7), 1.0))
	fade.set_color(1, Color(_blue, 0.0))
	# Out: a burst from the hero's last spot, rising and spreading. In: a ring of motes pulled to the hero's spot.
	for m: CPUParticles3D in [motes_out, motes_in]:
		m.mesh = quad
		m.amount = MOTES
		m.one_shot = true
		m.emitting = false
		m.explosiveness = 0.85
		m.lifetime = 0.7
		m.local_coords = false
		m.color_ramp = fade
		m.scale_amount_min = 0.6
		m.scale_amount_max = 1.4
		add_child(m)
	motes_out.direction = Vector3.UP
	motes_out.spread = 180.0
	motes_out.initial_velocity_min = 1.2
	motes_out.initial_velocity_max = 3.0
	motes_out.gravity = Vector3(0, 1.5, 0)
	motes_out.damping_min = 1.5
	motes_out.damping_max = 2.5
	motes_in.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	motes_in.emission_sphere_radius = 1.3
	motes_in.radial_accel_min = -9.0
	motes_in.radial_accel_max = -6.0
	motes_in.gravity = Vector3.ZERO
	motes_in.lifetime = 0.6
	_layer.layer = 0
	add_child(_layer)
	overlay.name = "TransitOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.visible = false
	_layer.add_child(overlay)
