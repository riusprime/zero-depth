class_name HeroPulseViews
extends Node3D
## Plain hero projectiles have a pale core, a soft additive glow and a short tapered trail.
## The Seeker's bolt has a curved glint and a comet silhouette. Rapid Fire narrows the core
## and forks the trail. Secondary projectiles and element fallbacks retain the original pulse.
## Three MultiMeshes per look keep the draw count fixed even for hundreds of shots. Positions
## blend between the last two ticks each frame because MultiMesh instances aren't nodes.
## - Colour: the hero's attack family only. A shot takes the bolt colour of the moment it is fired
##   (ActorViews.bolt_color: the player's core cyan, a card's tint such as Cinder Shot's orange or Splinter's green,
##   the heat tier's orange or red from Hot up) and keeps it while it flies, as the darts did. Never a hostile colour
##   (a test pins the distance to every hostile look's core and trail).
## - Size: what you see is what hits. The core's radius is the shot's own hit radius (WorldReader.
##   projectile_radius: Big Shot, Rapid Fire, Charge and the splits all scale it) times CORE_SCALE; the glow reaches
##   GLOW_SCALE of it and fades out. A faster-firing look (ActorViews.bolt_look "size": Rapid Coil's long dart) is
##   drawn a little drawn-out along the flight and with a longer trail.
## - Effects density Low thins the trails (every other shot, narrower), as for the hostile fireballs; the shots stay.
## - Reduced motion stills the swirl and the glow's swell (the shots and their trails stay).
## AttackFormView still adds the element and card layers (element darts, particles, cues) over these.
## - v0.10.0 VX2 (VFX_PACK R1, R5): with the pack on (PACK_BOLTS and a PackFx), each shot is one pack projectile that
##   follows it (held, facing its flight, the element's scene and colours: PackLooks; the Lance's ball is the pack's
##   big orb) and the three MultiMesh rows above are not written for it; a shot born while the pack's projectile family
##   is full keeps the pulse for its whole flight (FormPackHold).
## Presentation only (EI-07): it reads WorldReader and never writes.

const SeekerBolt := preload("seeker_bolt.gd")

## The core's radius over the shot's hit radius, and the glow's.
const CORE_SCALE := 0.9
const GLOW_SCALE := 1.6
## The core is a little longer than wide along the flight (a pulse, not a bead).
const TIP := 1.2
## The trail behind (metres at the plain dart's look) and its strip's width over the core's.
const TRAIL_M := 0.3
## The share of a pack shot's own trail kept (FireballPack.shorten_trail): the Gun's and the Wisps' shots trailed far
## enough to hide the enemies in a crowded fight (owner). Starting values: both about half what they were.
const PACK_TRAIL_SHARE := 0.5
const TRAIL_WIDTH_SCALE := 1.5
const HEIGHT := SimPlane.CORE_HEIGHT
## How far the look's core is pulled toward white (the pale centre), and the glow's strength.
const CORE_WHITE := 0.5
const GLOW_STRENGTH := 0.5
const ENERGY := 1.7
## The plain shot's body leans this far from the hero's cyan toward BLUE (owner O19: "it will be blue"; the normal
## colour mode only: the colour-blind modes keep their own core colour). Never as far as the Arc Caster's periwinkle
## plasma (#6E9CFF): a test pins the distance.
const BLUE := Color("#2F6BFF")
const BLUE_LEAN := 0.35
## The plain dart's length (AttackView.PLAIN_BOLT_SIZE.x): a look's "size" over it stretches the pulse.
const PLAIN_LENGTH := 0.38
## The pack draws the hero's shots in flight (false: the pulses of GF1, for before/after shots).
const PACK_BOLTS := true
## A shot with no element is drawn by the pulse (GF1's look, as before VX2); the
## element shots keep the pack's projectiles. Starting value: true.
const PLAIN_BOLT_IS_PULSE := true
## The Lance's ball (the pack's big orb) per metre of its radius.
const BIG_PER_RADIUS := 1.7
const TRAIL_SCALE := {"low": 0.45, "medium": 0.75, "high": 1.0}
const TRAIL_WIDTH := {"low": 0.55, "medium": 0.8, "high": 1.0}

## The soft glow round the core: additive, brightest where it faces the camera, its size swelling and settling on
## each shot's own seed (the pulse). `motion` 0 (reduced motion) holds it still.
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(0.2, 0.8, 0.9, 1.0);
uniform float strength = 0.85;
uniform float swell = 0.16;
uniform float rate = 11.0;
uniform float motion = 1.0;

void vertex() {
	float seed = fract(float(INSTANCE_ID) * 0.618034);
	float t = (TIME + seed * 40.0) * motion;
	VERTEX *= 1.0 + swell * motion * (0.5 + 0.5 * sin(t * rate));
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = glow_color.rgb;
	ALPHA = clamp(pow(facing, 1.8) * strength, 0.0, 1.0);
}
"""

static var _glow_shader: Shader

## The bolt view the shots' colour and stretch come from (WorldViewRoot sets it).
var actors: ActorViews
## The attack-form view (the look of a shot's spec gives its elements) and the pack the shots draw with.
var forms: AttackFormView = null
var pack_fx: PackFx = null:
	set(v):
		pack_fx = v
		hold.pack = v if PACK_BOLTS else null
		hold.trail_share = PACK_TRAIL_SHARE
		hold.batch_projectiles = true
		hold.frame_driven = true
## The shots the pack draws (by projectile id); AttackFormView skips its trail and rim for those.
var hold := FormPackHold.new()
## Draw on every sync too (tests and tools that never run a frame); the game view turns it off, since each frame's
## _process draws (blended between ticks) and drawing at the sync as well doubled the cost (the PF probe).
var draw_on_sync := true
## Per look key: {"core", "glow", "trail": MultiMeshInstance3D}.
var native_min := 8
var _sets := {}
## Per look key: [colour, energy, stretch, Seeker shot] it was built from.
var _look_of := {}
## By projectile id: this tick's and the last tick's positions, velocity, radius and the look key it was fired with.
var _now := {}
var _before := {}
var _vel := {}
var _radius := {}
var _trail_scales := {}
var _key := {}
## By projectile id, [table id, colours, drawn size per metre of radius] the pack draws it with.
var _pk := {}
## The ids drawn per look this tick.
var _drawn := {}
var _packed := {}
var _writer: Object
## Shots and trails drawn per look in the last draw (a headless renderer keeps no MultiMesh state).
var _balls := {}
var _trails := {}
var _motion := -1.0
var _trail_width := 1.0
## Shots drawn in the last draw (all looks).
var _shown := 0
## P-6 (as ActorViews): the look a new shot takes is formatted once while it doesn't change.
var _new_key := ""
var _new_of: Array = []


func sync(reader: WorldReader) -> void:
	_before = _now
	var latched := reader as LatchedReader  # The places a tick before (a frame of several ticks)
	_now = {}
	_drawn = {}
	_packed.clear()
	_trail_scales.clear()
	var lance := reader.lance_active()
	var forged := AttackFormView.forged_shots(reader) if forms != null else PackedInt32Array()
	for i in LatchedReader.shots(reader, 0):
		if reader.projectile_look(i) != "":
			continue
		var id := reader.projectile_id(i)
		if not forged.is_empty() and forged.has(id):
			continue  # The forged copper shell already draws the shot at its collision radius
		var p := reader.projectile_pos(i)
		_now[id] = p
		_vel[id] = reader.projectile_vel(i)
		_radius[id] = reader.projectile_radius(i)
		if not lance:
			var lane := reader.keeper_lane(i)
			if not lane.is_empty():
				# Short tails on fresh pellets, longer streaks at speed. Width
				# and the lit head still come from the collision radius alone.
				_trail_scales[id] = clampf(sqrt(lane.size) * lane.speed, 0.35, 3.0)
		var was: Variant = latched.projectile_pos_before(id) if latched != null else null
		if was != null:
			_before[id] = was  # Drawn between the last two ticks, not from the last sync
		elif not _before.has(id):
			_before[id] = p  # a new shot appears where it was fired
		if not _key.has(id):
			# Classify even without PackFx, so element fallbacks keep the original pulse.
			var pk := _pack_of(reader, i, lance)
			_pk[id] = pk
			var spec := reader.projectile_spec_key(i)
			var seeker := (
				(spec.is_empty() or spec == WorldReader.ATTACK_BOLT)
				and not lance
				and not reader.projectile_is_wisp(i)
				and pk.is_empty()
			)
			_key[id] = _fresh_key(seeker)
		var key: String = _key[id]
		if not _drawn.has(key):
			_drawn[key] = PackedInt32Array()
		_drawn[key].append(id)
	for d: Dictionary in [_vel, _radius, _key, _pk]:
		for id in d.keys():
			if not _now.has(id):
				d.erase(id)
	for key in _sets.keys():
		if not _drawn.has(key):
			_drawn[key] = PackedInt32Array()
	for key in _drawn:
		if not _sets.has(key):
			_sets[key] = _make_set(key)
		var group: PackedInt32Array = _drawn[key]
		if group.size() >= native_min:
			_pack_group(key, group)
	if draw_on_sync:
		_draw(1.0)


## Pack once per sync. A mixed group stays on the reference path so pack admission
## and fallback keep the same order as the shots.
func _pack_group(key: String, ids: PackedInt32Array) -> void:
	if _writer == null and ClassDB.class_exists(EnemyBatch.NATIVE_CLASS):
		_writer = ClassDB.instantiate(EnemyBatch.NATIVE_CLASS)
	if _writer == null or not _writer.has_method(&"write_pulses"):
		return
	var data := PackedFloat32Array()
	data.resize(ids.size() * 7)
	var o := 0
	for id in ids:
		if hold.active() and _pk.has(id) and not (_pk[id] as Array).is_empty():
			return
		var prev: Vector2 = _before[id]
		var pos: Vector2 = _now[id]
		var vel: Vector2 = _vel[id]
		data[o] = prev.x
		data[o + 1] = prev.y
		data[o + 2] = pos.x
		data[o + 3] = pos.y
		data[o + 4] = vel.x
		data[o + 5] = vel.y
		data[o + 6] = _radius[id]
		o += 7
	_packed[key] = data


func _process(_delta: float) -> void:
	if not _now.is_empty() or _shown > 0:  # the frame after the last shot goes clears them
		_draw(Engine.get_physics_interpolation_fraction())


## The body, rim, particles and first segment all use the same shot's prior position.
func position_at(id: int, pos: Vector2, fraction: float) -> Vector2:
	return (_before.get(id, pos) as Vector2).lerp(pos, fraction)


## How many hero shots are drawn now (tests and the tour).
func count() -> int:
	return _now.size()


## Shots drawn in look `key` in the last draw (tests); the keys in use (looks()).
func ball_count(key: String) -> int:
	return _balls.get(key, 0)


func trail_count(key: String) -> int:
	return _trails.get(key, 0)


func looks() -> Array:
	return _sets.keys()


## The look key shot `id` was fired with ("" when it isn't drawn here), and that look's [colour, energy, stretch].
func key_of(id: int) -> String:
	return _key.get(id, "")


func has_seeker_bolt(id: int) -> bool:
	return _key.has(id) and _look_of[_key[id]][3]


func look(key: String) -> Array:
	return _look_of.get(key, [])


## The MultiMesh instance of look `key`'s `part` (&"core", &"glow" or &"trail"; tests: one draw per look and part).
func part(key: String, p: StringName) -> MultiMeshInstance3D:
	return (_sets[key] as Dictionary)[p] if _sets.has(key) else null


## The core's drawn radius of shot `id`: its hit radius x CORE_SCALE (0 when it isn't drawn here; tests).
func drawn_radius(id: int) -> float:
	return float(_radius.get(id, 0.0)) * CORE_SCALE


func trail_width() -> float:
	return _trail_width


## The colours of the pulse made from bolt colour `c`: [the pale core, the body (the rim the core falls off to), the
## glow, the trail].
static func colors(c: Color) -> Array[Color]:
	var body := c
	if ThemePalette.mode == &"off" and c == ThemePalette.color(&"player_core"):
		body = c.lerp(BLUE, BLUE_LEAN)
	return [c.lerp(Color.WHITE, CORE_WHITE), body, body.lerp(c, 0.5), body]


## Shot `i`'s pack effect: [table id, colours, drawn size per metre of radius]. The Lance's ball is the big
## orb; every other shot is the element's projectile (PackLooks).
func _pack_of(reader: WorldReader, i: int, lance: bool) -> Array:
	var elements := PackedStringArray()
	if forms != null:
		var look := forms.look_of_projectile(reader, i)
		if not look.is_empty():
			elements = PackedStringArray(look["elements"])
	var first := ElementLooks.first(elements)
	if lance and not reader.projectile_is_wisp(i):
		return CandidateLooks.lance_pack(first, PackLooks.colors(elements), BIG_PER_RADIUS)  # v0.10.5 W3-O7
	if first == &"" and PLAIN_BOLT_IS_PULSE:
		return []  # The plain Pulse bolt keeps its pulse look (no pack effect)
	var k: float = PackLooks.BOLT_PER_RADIUS[PackLooks.shaped(first)]
	return [PackLooks.id_of("bolt", first), PackLooks.colors(elements), k]


## Whether the pack draws shot `id` now (at `p` on the plane, flying along `d`, core radius `r`): its pack
## projectile is kept on it, facing its flight. False: the pulse draws it (no pack, or the family was full).
func _pack_draws(id: int, p: Vector2, d: Vector2, r: float) -> bool:
	if not hold.active() or not _pk.has(id) or (_pk[id] as Array).is_empty():
		return false
	var pk: Array = _pk[id]
	var xf := Transform3D(
		PackLooks.facing(Vector3(d.x, 0.0, -d.y), r * float(pk[2])), Vector3(p.x, HEIGHT, -p.y)
	)
	return hold.put(id, pk[0], &"projectile", xf, pk[1]) != null


## The look a shot fired now takes: the bolt's colour and energy (ActorViews), and its stretch along the flight.
func _fresh_key(seeker: bool) -> String:
	var c := ThemePalette.color(&"player_core")
	var energy := ENERGY
	var stretch := 1.0
	if actors != null:
		c = actors.bolt_color()
		energy = (
			ENERGY
			* float(actors.bolt_look.get("energy", AttackView.BOLT_ENERGY))
			/ AttackView.BOLT_ENERGY
		)
		var size: Vector3 = actors.bolt_look.get("size", AttackView.PLAIN_BOLT_SIZE)
		stretch = clampf(size.x / PLAIN_LENGTH, 0.6, 2.0)
	var of := [c, energy, stretch, seeker]
	if of != _new_of:
		_new_of = of
		_new_key = "%s|%.2f|%.2f|%s" % [c.to_html(), energy, stretch, seeker]
		_look_of[_new_key] = of
	return _new_key


## The PF budget: the buffers are written in place, one 12-float row per shot and part, with the basis
## worked out by hand (the flight's x along the plane, y up, z across), so a crowd of shots costs no Transform3D, Basis
## or temporary array each.
func _draw(f: float) -> void:
	var trail_scale: float = TRAIL_SCALE.get(ViewPrefs.effects_density, 1.0)
	var width: float = TRAIL_WIDTH.get(ViewPrefs.effects_density, 1.0)
	var thin := ViewPrefs.effects_density == "low"
	_trail_width = width
	_update_motion()
	var shown := 0
	hold.begin()
	for key in _drawn:
		var ids: PackedInt32Array = _drawn[key]
		var n := ids.size()
		var stretch: float = (_look_of[key] as Array)[2]
		var tip := TIP * (1.0 + 0.35 * (stretch - 1.0))
		var len := TRAIL_M * stretch * trail_scale
		var parts: Dictionary = _sets[key]
		if _packed.has(key):
			var cap := _capacity(parts["core"], n)
			_capacity(parts["glow"], n)
			_capacity(parts["trail"], n)
			var buffers: Array = _writer.call(
				&"write_pulses",
				_packed[key],
				cap,
				f,
				HEIGHT,
				tip,
				CORE_SCALE,
				GLOW_SCALE,
				len,
				TRAIL_WIDTH_SCALE * width,
				thin
			)
			if not buffers.is_empty():
				if not _trail_scales.is_empty():
					_scale_trails(buffers[2], ids, thin)
				_show(parts["core"], buffers[0], n)
				_show(parts["glow"], buffers[1], n)
				_show(parts["trail"], buffers[2], buffers[3])
				_balls[key] = n
				_trails[key] = buffers[3]
				shown += n
				continue
		var cores := _buffer(parts["core"], n)
		var glows := _buffer(parts["glow"], n)
		var trails := _buffer(parts["trail"], n)
		var t := 0
		var rows := 0
		for k in n:
			var id := ids[k]
			var now: Vector2 = _now[id]
			var p := position_at(id, now, f)
			var r: float = float(_radius.get(id, 0.2)) * CORE_SCALE
			var v: Vector2 = _vel.get(id, Vector2.RIGHT)
			var d := v.normalized() if v.length() > 0.00001 else Vector2.RIGHT
			if _pack_draws(id, p, d, r):
				continue  # The pack's projectile draws this shot
			_put(cores, rows, d, r * tip, r, p.x, -p.y)
			var g := r * GLOW_SCALE / CORE_SCALE
			_put(glows, rows, d, g * tip, g, p.x, -p.y)
			rows += 1
			if thin and k % 2 == 1:
				continue
			var length := len * float(_trail_scales.get(id, 1.0))
			var back := p - d * (length * 0.5 + r * 0.5)
			_put(trails, t, d, length, r * TRAIL_WIDTH_SCALE * width, back.x, -back.y)
			t += 1
		_balls[key] = n
		_trails[key] = t
		_show(parts["core"], cores, rows)
		_show(parts["glow"], glows, rows)
		_show(parts["trail"], trails, t)
		shown += n
	hold.end()
	_shown = shown


## Native pulse batches use one length. Stretch their longitudinal axis and
## shift the midpoint back by half the extra length so the head stays anchored.
func _scale_trails(buf: PackedFloat32Array, ids: PackedInt32Array, thin: bool) -> void:
	var o := 0
	for k in range(0, ids.size(), 2 if thin else 1):
		var factor := float(_trail_scales.get(ids[k], 1.0))
		buf[o + 3] -= buf[o] * (factor - 1.0) * 0.5
		buf[o + 11] -= buf[o + 8] * (factor - 1.0) * 0.5
		buf[o] *= factor
		buf[o + 8] *= factor
		o += 12


## A buffer for `n` rows of `mi`'s MultiMesh (grown, doubling, when it holds fewer; the hidden tail is zeros).
static func _capacity(mi: MultiMeshInstance3D, n: int) -> int:
	var mm := mi.multimesh
	if mm.instance_count < n:
		mm.instance_count = maxi(n, mm.instance_count * 2)
	return mm.instance_count


static func _buffer(mi: MultiMeshInstance3D, n: int) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(_capacity(mi, n) * 12)
	return buf


static func _show(mi: MultiMeshInstance3D, buf: PackedFloat32Array, n: int) -> void:
	if n > 0:
		mi.multimesh.buffer = buf
	mi.multimesh.visible_instance_count = n


## Row `k`: x along the flight `d` (scaled `along`), y up and z across (scaled `side`), at (x, HEIGHT, z) in 3D.
static func _put(
	buf: PackedFloat32Array, k: int, d: Vector2, along: float, side: float, x: float, z: float
) -> void:
	var o := k * 12
	# The flight on the plane is (d.x, 0, -d.y) in 3D; across it (x cross up) is (d.y, 0, d.x).
	buf[o] = d.x * along
	buf[o + 1] = 0.0
	buf[o + 2] = d.y * side
	buf[o + 3] = x
	buf[o + 4] = 0.0
	buf[o + 5] = side
	buf[o + 6] = 0.0
	buf[o + 7] = HEIGHT
	buf[o + 8] = -d.y * along
	buf[o + 9] = 0.0
	buf[o + 10] = d.x * side
	buf[o + 11] = z


## Reduced motion stills the swirl and the swell (set on every look when it changes).
func _update_motion() -> void:
	var m := 0.0 if ViewPrefs.reduced_motion else 1.0
	if m == _motion:
		return
	_motion = m
	for key in _sets:
		for p in ["core", "glow", "trail"]:
			var mat := (_sets[key][p] as MultiMeshInstance3D).material_override as ShaderMaterial
			mat.set_shader_parameter("motion", m)


func _make_set(key: String) -> Dictionary:
	var of: Array = _look_of[key]
	var materials: Array[Material]
	if of[3]:
		materials = SeekerBolt.materials(of[2] > 1.0, colors(of[0]), of[1])
	else:
		materials = [core_material(of[0], of[1]), glow_material(of[0]), trail_material(of[0])]
	var specs := [
		["core", ProjectileMeshes.get_mesh(&"orb"), materials[0]],
		["glow", ProjectileMeshes.get_mesh(&"ribbon" if of[3] else &"glob"), materials[1]],
		["trail", ProjectileMeshes.get_mesh(&"ribbon"), materials[2]],
	]
	var out := {}
	for s: Array in specs:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = s[1]
		mm.instance_count = 32
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "pulse_%d_%s" % [_sets.size(), s[0]]
		mi.multimesh = mm
		mi.material_override = s[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.extra_cull_margin = 2.0
		add_child(mi)
		out[s[0]] = mi
	_motion = -1.0  # the new set takes the current motion on the next draw
	return out


## The lit core (FireballShaders.core): the pale centre falling off to the bolt colour at the rim, no veins, a fast
## swirl and flicker inside.
static func core_material(c: Color, energy: float) -> ShaderMaterial:
	var cols := colors(c)
	var m := ShaderMaterial.new()
	m.shader = FireballShaders.core(false)
	m.set_shader_parameter("core_color", cols[0])
	m.set_shader_parameter("edge_color", cols[1])
	m.set_shader_parameter("body_color", cols[1])
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("crack", 0.0)
	m.set_shader_parameter("swirl", 2.6)
	m.set_shader_parameter("spin", 0.0)
	m.set_shader_parameter("tumble", 0.0)
	m.set_shader_parameter("wobble", 0.05)
	m.set_shader_parameter("facets", 0.0)
	m.set_shader_parameter("opacity", 1.0)
	m.set_shader_parameter("noise_tex", ProjectileMeshes.noise())
	return m


static func glow_material(c: Color) -> ShaderMaterial:
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = GLOW
	var m := ShaderMaterial.new()
	m.shader = _glow_shader
	m.set_shader_parameter("glow_color", colors(c)[2])
	m.set_shader_parameter("strength", GLOW_STRENGTH)
	return m


## The short tapered trail (FireballShaders.trail, additive): the bolt colour, paler toward the head.
static func trail_material(c: Color) -> ShaderMaterial:
	var cols := colors(c)
	var m := ShaderMaterial.new()
	m.shader = FireballShaders.trail(true)
	m.set_shader_parameter("tint", cols[3])
	m.set_shader_parameter("head", cols[0].lerp(cols[3], 0.4))
	m.set_shader_parameter("glow", 1.6)
	m.set_shader_parameter("tail_width", 0.18)
	m.set_shader_parameter("bright_spine", ArtLayers.has(ArtLayers.EFFECTS))
	m.set_shader_parameter("drips", 0.0)
	m.set_shader_parameter("scroll", 2.6)
	m.set_shader_parameter("opacity", 1.0)
	m.set_shader_parameter("noise_tex", ProjectileMeshes.noise())
	return m
