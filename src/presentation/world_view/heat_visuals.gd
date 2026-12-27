class_name HeatVisuals
extends Node3D
## Overclock heat on the hero and in the world (v0.3.0 PLAN L18). Reads WorldReader.heat_state() only (EI-07):
## - the visor leans from its own cyan toward amber, red-orange and white-hot as heat rises (HeatLooks; kept
##   materials, colour and energy only, never emission_enabled); the blade, the bolts and the skills take the heat
##   tier's colour themselves (KitView, ActorViews, SkillVisuals via HeatLooks.attack_color);
## - a pressure collar that opens at Overclock and lifts at the HUD's final warning. A vent throws
##   two steam jets off the shoulders and sends a low scalloped front out to the blast's real radius.
## - overheat: a burst of steam, then steam venting from the hero for the whole stall.
## - Overclock: embers fly off every Overclock hit, and the hero sheds an ember trail while moving.

const Collar := preload("vent_collar.gd")
const Pressure := preload("vent_pressure.gd")
const FX_FRAMES := 24
const STEAM_EVERY := 3
const TRAIL_EVERY := 4
## The hero's blink above 90 % heat: it lights for BLINK_TICKS (0.25 s) out of every BLINK_EVERY_TICKS (1.2 s).
const BLINK_TICKS := 15
const BLINK_EVERY_TICKS := 72
## With reduced motion the hero holds this steady light instead of blinking.
const BLINK_STEADY := 0.4

var kit: KitView
var actors: ActorViews
## Kept for the view's life so the effects compile their shader once (the v0.2.0 H rule, as ItemVisuals).
var _fx_template := _make_fx_template()
## A3 VFX audit: steam is vapour, not light: shaded by the scene's light (the glowing effects stay
## unshaded). Unshaded, its pale puffs read as flat white stickers, brightest in the darkest scene.
var _steam_template := _make_steam_template()
var _glow_template := make_glow_template()
var _mist := QuadMesh.new()
var _spark := RewardViews.bipyramid(4, 0.036, 0.061, 0.039)
var _wake := Pressure.wake()
var _ring := Pressure.crest()
var _collar: Collar
var _pool := {&"blast": [], &"ring": [], &"steam": []}
var _side := 0
var _rng := RandomNumberGenerator.new()
var _last_vent := -1
var _last_overheat := -1
var _last_ember := -1
var _last_tick := -1
var _last_pos := Vector2.ZERO
## Live effects: [node, material, frames left, frames, kind, velocity, base alpha, grow to, tint].
var _fx: Array = []
## Every build can shed a burst of five embers per tick plus vent and movement
## trails. Keep the shader warm and reuse the instance buffer between bursts.
var _ember_mesh := MultiMesh.new()
var _embers: Array[Ember] = []


class Ember:
	var at: Vector3
	var velocity: Vector3
	var tint: Color
	var frames := float(FX_FRAMES)
	var vent := false


func _init(p_kit: KitView, p_actors: ActorViews) -> void:
	kit = p_kit
	actors = p_actors
	name = "HeatVisuals"
	_rng.seed = 18
	_mist.size = Vector2(0.44, 0.49)
	for template: StandardMaterial3D in [_fx_template, _glow_template]:
		template.vertex_color_use_as_albedo = true
		template.vertex_color_is_srgb = true
		template.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ember_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_ember_mesh.use_colors = true
	_ember_mesh.mesh = _spark
	_ember_mesh.instance_count = 128
	_ember_mesh.visible_instance_count = 0
	var sparks := MultiMeshInstance3D.new()
	sparks.multimesh = _ember_mesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var material := _make_fx_template()
	material.vertex_color_use_as_albedo = true
	sparks.material_override = material
	add_child(sparks)


func _ready() -> void:
	set_process(fx_count() > 0)


func sync(reader: WorldReader) -> void:
	var s := reader.heat_state()
	var look := HeatLooks.from_state(s)
	# The blade takes its heat tier's colour itself (KitView.sync, HeatLooks.attack_color).
	var avatar := _avatar(reader)
	var tick := reader.tick()
	var vent := int(s.get("vent_tick", -1))
	var blown := vent != _last_vent and _recent(vent, tick)
	var melt := bool(s.get("meltdown", false)) and vent == int(s.get("overheat_tick", -1))
	if avatar != null:
		avatar.set_heat(look[0], look[1])
		var glow := HeatLooks.glow_share(s) if s.get("can_stall", false) else 0.0
		avatar.set_heat_glow(glow_level(glow, tick, ViewPrefs.reduced_motion))
		avatar.set_pressure(s, blown and not melt)
		_collar = avatar.collar
	else:
		_collar = null
	_last_vent = vent
	if s.is_empty():
		return
	var fresh := tick != _last_tick
	var pos := reader.player_pos()
	if blown:
		_blast(s)
	if int(s["overheat_tick"]) != _last_overheat:
		_last_overheat = s["overheat_tick"]
		if _recent(_last_overheat, tick):
			for k in 6 if ViewPrefs.reduced_motion else 10:
				_steam(pos, 1.6)
	if int(s["ember_tick"]) != _last_ember:
		_last_ember = s["ember_tick"]
		if _recent(_last_ember, tick):
			for k in 5:
				_ember(s["ember_pos"], 3.5)
	if fresh:
		var tier: int = s["tier"]
		if tier == HeatLooks.TIER_OVERHEAT and tick % STEAM_EVERY == 0:
			_steam(pos, 1.0)
		if tier == HeatLooks.TIER_OVERCLOCK and tick % TRAIL_EVERY == 0 and pos != _last_pos:
			_ember(pos, 1.2)
	_last_tick = tick
	_last_pos = pos


## A saved heat state remembers the last event even after the room changes.
## Never play that old explosion on a new hero.
func _recent(event: int, tick: int) -> bool:
	return event >= 0 and event <= tick and tick - event <= (1 if _last_tick < 0 else 8)


## The hero's light for heat share `share` (0 to 1 above 90 % heat) at `tick`: a short blink every so often (a swell
## and fade over BLINK_TICKS), nothing between blinks, a steady light with reduced motion, and 0 at or below 90 %.
static func glow_level(share: float, tick: int, reduced: bool) -> float:
	if share <= 0.0:
		return 0.0
	if reduced:
		return BLINK_STEADY
	var phase := tick % BLINK_EVERY_TICKS
	if phase >= BLINK_TICKS:
		return 0.0
	return sin(PI * float(phase) / float(BLINK_TICKS))


func _avatar(reader: WorldReader) -> PlayerAvatar:
	var node := (
		actors.actor_node(reader.actor_id(0)) if actors and reader.actor_count() > 0 else null
	)
	if node == null or not node.has_meta(&"avatar"):
		return null
	return node.get_meta(&"avatar") as PlayerAvatar


func fx_count() -> int:
	return _fx.size() + _embers.size()


## How many live effects of a kind (&"blast", &"ring", &"steam", &"ember").
func fx_count_of(kind: StringName) -> int:
	if kind == &"ember":
		return _embers.size()
	return _fx.filter(func(f: Array) -> bool: return f[4] == kind).size()


## The radius the newest ring grows to (the vent's sim radius), or 0.
func ring_radius() -> float:
	for k in range(_fx.size() - 1, -1, -1):
		if _fx[k][4] == &"ring":
			return _fx[k][7]
	return 0.0


func _blast(s: Dictionary) -> void:
	var at: Vector2 = s["vent_pos"]
	var r: float = s["vent_radius"]
	var share := clampf(float(s["vent_heat"]) / float(s["max"]), 0.0, 1.0)
	var melt: bool = s["meltdown"] and s.get("vent_tick") == s.get("overheat_tick")
	var c := (
		HeatLooks.WHITE_HOT
		if melt
		else HeatLooks.color(s["vent_heat"], s["max"], s["hot"], s["overclock"])
	)
	var wake := _take(&"blast", _wake, _glow_template)
	wake.position = SimPlane.to_3d(at, 0.043)
	var reflected := c if melt else c.lerp(Color("#FF832F"), 0.53)
	_add(wake, reflected, 0.32 + 0.26 * share, &"blast", Vector3.ZERO, r)
	var ring := _take(&"ring", _ring, _fx_template)
	ring.position = SimPlane.to_3d(at, 0.057)
	_add(ring, c.lerp(Color("#FFE9C7"), 0.46), 0.81, &"ring", Vector3.ZERO, r)
	var few := ViewPrefs.effects_density == "low" or ViewPrefs.reduced_motion
	for k in 4 if few else 6 + int(10 * share):
		_ember(at, 1.0 if ViewPrefs.reduced_motion else 5.0, true)


func _steam(at: Vector2, spread: float) -> void:
	var n := _take(&"steam", _mist, _steam_template)
	var side := -1.0 if _side == 0 else 1.0
	var jet := Vector3(0.0, 0.0, side)
	var p := SimPlane.to_3d(at, 0.82) + jet * 0.31
	if is_instance_valid(_collar) and _collar.visible and _collar.is_inside_tree():
		jet = _collar.exhaust(_side)
		p = _collar.nozzle(_side)
	_side = 1 - _side
	n.position = p + jet * _rng.randf_range(0.0, 0.14)
	var vel := (
		jet * spread * _rng.randf_range(0.28, 0.82) + Vector3.UP * _rng.randf_range(0.65, 1.39)
	)
	if ViewPrefs.reduced_motion:
		vel *= 0.29
	_add(n, HeatLooks.STEAM, 0.32, &"steam", vel, 1.47)


## Optional texture detail, drawn inside the same capped hero budget as the blade.
func draw_vent(layer: VfxCore) -> void:
	if is_instance_valid(_collar) and _collar.is_inside_tree():
		Pressure.draw_ports(layer, _collar, _last_tick)
	for fx: Array in _fx:
		if fx[4] == &"ring":
			var n: Node3D = fx[0]
			Pressure.draw_froth(layer, n.position, n.scale.x, 1.0 - float(fx[2]) / fx[3])


func _ember(at: Vector2, speed: float, vent := false) -> void:
	var e := Ember.new()
	e.vent = vent
	e.at = SimPlane.to_3d(at, 0.25 if vent else 0.5)
	var a := _rng.randf_range(0.0, TAU)
	e.velocity = (
		Vector3(cos(a), _rng.randf_range(0.6, 1.4), sin(a)) * speed * _rng.randf_range(0.4, 1.0)
	)
	if vent:
		e.at += Vector3(cos(a), 0, sin(a)) * 0.38
		e.velocity.y *= 0.55
	var c := HeatLooks.OVERCLOCK.lerp(HeatLooks.WHITE_HOT, _rng.randf_range(0.0, 0.6))
	# MultiMesh colors are linear, whereas StandardMaterial3D takes sRGB.
	e.tint = c.srgb_to_linear()
	_embers.append(e)
	if _embers.size() > _ember_mesh.instance_count:
		_ember_mesh.instance_count *= 2
		for k in _embers.size() - 1:
			_write_ember(k, _embers[k])
	_write_ember(_embers.size() - 1, e)
	_ember_mesh.visible_instance_count = _embers.size()
	set_process(true)


func _write_ember(k: int, e: Ember) -> void:
	var b := Basis.IDENTITY
	if e.vent:
		var y := e.velocity.normalized()
		var x := Vector3.UP.cross(y).normalized()
		b = Basis(x, y * (0.53 + e.tint.a * 1.31), x.cross(y))
	_ember_mesh.set_instance_transform(k, Transform3D(b, e.at))
	_ember_mesh.set_instance_color(k, e.tint)


func _step_embers(dt: float) -> void:
	var count := 0
	for e in _embers:
		e.frames -= dt * 60.0 if e.vent else 1.0
		if e.frames <= 0:
			continue
		e.at += e.velocity * dt
		e.velocity.y -= 9.0 * dt
		e.tint.a = float(e.frames) / FX_FRAMES
		_embers[count] = e
		_write_ember(count, e)
		count += 1
	if count != _embers.size():
		_embers.resize(count)
		_ember_mesh.visible_instance_count = count


func _take(kind: StringName, mesh: Mesh, template: StandardMaterial3D) -> MeshInstance3D:
	if not _pool[kind].is_empty():
		var old: MeshInstance3D = _pool[kind].pop_back()
		old.visible = true
		return old
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = template.duplicate()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n


func _add(
	n: MeshInstance3D, c: Color, alpha: float, kind: StringName, vel: Vector3, grow: float
) -> void:
	var m := n.material_override as StandardMaterial3D
	var fx := [n, m, float(FX_FRAMES), FX_FRAMES, kind, vel, alpha, grow, c]
	_shape(fx, 0.0)
	_fx.append(fx)
	set_process(true)


## The effects' templates on their meshes, for ShaderWarmup: drawn once behind the loading cover, each template keeps
## its shader made, so a vent, an overheat or an ember burst never compiles one mid-fight (the copies alone freed it
## with the burst's last effect, and the next burst compiled it again: a 40-100 ms frame each time).
func warm_looks() -> Array:
	return [
		[_mist, _steam_template],
		[_spark, _fx_template],
		[_ring, _fx_template],
		[_wake, _glow_template],
	]


func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	if not _embers.is_empty():
		_step_embers(dt)
	for k in range(_fx.size() - 1, -1, -1):
		var fx: Array = _fx[k]
		fx[2] -= 60.0 * dt
		if fx[2] <= 0.0:
			fx[0].visible = false
			_pool[fx[4]].append(fx[0])
			_fx.remove_at(k)
			continue
		_shape(fx, dt)
	if _fx.is_empty() and _embers.is_empty():
		set_process(false)


static func _shape(fx: Array, dt: float) -> void:
	var u := 1.0 - float(fx[2]) / float(fx[3])
	var n: Node3D = fx[0]
	var c: Color = fx[8]
	var alpha: float = fx[6]
	if fx[4] == &"steam":
		n.position += fx[5] * dt
		n.scale = Vector3.ONE * lerpf(0.52, fx[7], u)
		alpha *= 1.0 - u
	else:
		# The front reaches its full extent in the first eight ticks of
		# pressure, then dissipates in place. No rush with reduced motion.
		var tail := maxf(0.0, 1.0 - 3.0 * u) if not ViewPrefs.reduced_motion else 0.0
		var r := lerpf(fx[7], 0.43, tail * tail)
		n.scale = Vector3(r, 0.57 + 0.86 * sin(u * PI), r)
		if fx[4] == &"ring":
			c = c.lerp(Pressure.HISS, smoothstep(0.06, 0.68, u))
			alpha *= 1.0 - smoothstep(0.20, 1.0, u)
		else:
			alpha *= 1.0 - smoothstep(0.07, 0.71, u)
	(fx[1] as StandardMaterial3D).albedo_color = Color(c, alpha)


static func _make_fx_template() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _make_steam_template() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	m.albedo_texture = FxTextures.soft_dot()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## An additive, unshaded effect material for flashes of light (a vent wake, a skill flash), kept
## as a template; SkillVisuals uses it too.
static func make_glow_template() -> StandardMaterial3D:
	var m := _make_fx_template()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m
