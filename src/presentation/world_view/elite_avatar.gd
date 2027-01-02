class_name EliteAvatar
extends AvatarBase
## The three elites, drawn with the owner's models
## (assets/models/enemies/elite_*.glb, cut into parts by scripts/assets/mi2_prep.py: the owner, "enemies are not
## animated, you will have to do it manually") and posed here in frame time from the sim's state (EI-07: it reads,
## never writes). Each part turns about its own pivot (+X the front, Y up). The surfaces are `base` (as delivered) and
## `glow` (eyes, runes, crystals: the elite's accent, which carries the tells).
## - The Breaker: walks heavily (legs, a sway); its Ground Slam raises the huge right fist overhead through the windup
##   (held up, glowing hotter), slams it down at the hit, and holds it in the ground, leaning in, through the stuck
##   window (the accent dims and pulses: open to hits). Its punch draws the fist back, then snaps it out.
## - The Rift Hunter: a predatory crouch, the shards turning over its shoulders; through the Rift Step's windup it
##   crouches lower with both blades drawn back, is gone for the vanish (no body), reappears blades swept through, and
##   stands still for its pause.
## - The Conduit: floats and bobs, its ring turning round its chest; through the Charged Beam's windup it lifts the
##   staff toward you, the ring spins up and the runes brighten; on the shot the staff kicks; then it drops to the floor
##   for the overload, tilted, the ring slowed, the runes flickering. Its orb fan lifts the staff a little.
## A missing model file gives a code-made stand-in (L15: a box body and a glowing accent) so the game still runs.

const Rig := preload("elite_rig.gd")
const HEIGHTS := {
	WorldReader.KIND_BREAKER: 2.6,
	WorldReader.KIND_RIFT_HUNTER: 2.1,
	WorldReader.KIND_CONDUIT: 2.3,
}
const MODEL_IDS := {
	WorldReader.KIND_BREAKER: &"elite_breaker",
	WorldReader.KIND_RIFT_HUNTER: &"elite_rift_hunter",
	WorldReader.KIND_CONDUIT: &"elite_conduit",
}
## Each elite's accent (ELITES.md: bronze and gold, dark violet and gold, pale teal and gold): the glow's colour.
const ACCENTS := {
	WorldReader.KIND_BREAKER: Color("#F2C14E"),
	WorldReader.KIND_RIFT_HUNTER: Color("#B98CFF"),
	WorldReader.KIND_CONDUIT: Color("#7FF2E0"),
}
## The walk (as HordeAvatar's): full at WALK_FULL_MPS, WALK_HZ strides a second, the legs swing WALK_SWING.
const WALK_FULL_MPS := 1.6
const WALK_HZ := 1.6
const WALK_SWING := 0.32
## The Conduit floats this high (m) while it isn't overloaded.
const FLOAT_M := 0.3
const DEATH_SECONDS := 0.6

var kind := WorldReader.KIND_BREAKER
var height := 2.6
var body: Node3D
var model: Node3D
var parts := {}
var _charging := false
var _rest := {}
var _glow_mat: ShaderMaterial
var _glow_pieces: Array[GeometryInstance3D] = []
var _glow_e := -1.0
var _state := WorldReader.STATE_SPAWN
var _pick := WorldReader.ELITE_BASIC
var _progress := 0.0
var _vanished := false
var _vulnerable := false
var _rise := 0.0
## Frame-time poses, 0..1: the windup's raise, the strike's snap, the punish window's slump, the float.
var _raise := 0.0
var _snap := 0.0
var _slump := 0.0
var _float := 1.0
var _walk := 0.0
var _walk_t := 0.0
var _ring_turn := 0.0
var _orbit := 0.0
var _last_at := Vector3.INF
var _die_t := -1.0
var _model_scale := 1.0


static func is_elite_kind(p_kind: int) -> bool:
	return HEIGHTS.has(p_kind)


func has_model() -> bool:
	return model != null


func setup(p_kind: int) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	kind = p_kind
	height = float(HEIGHTS.get(kind, 2.4))
	body = Node3D.new()
	add_child(body)
	var owner_model := EnemyModels.get_model(MODEL_IDS.get(kind, &""))
	var accent: Color = ACCENTS.get(kind, Color.WHITE)
	_glow_mat = EnemyLooks.accent(accent, accent, 1.5)
	if owner_model.is_empty():
		_build_stand_in(accent)
	else:
		_build_model(owner_model)
	_pose()


## A retired model starts again with its original joints and materials.
func reset_pose() -> void:
	_charging = false
	_die_t = -1.0
	_last_at = Vector3.INF
	_rise = 0.0
	_raise = 0.0
	_snap = 0.0
	_slump = 0.0
	_float = 1.0
	_walk = 0.0
	_walk_t = 0.0
	_ring_turn = 0.0
	_orbit = 0.0
	_t = 0.0
	_hold = 0.0
	_flinch_t = FLINCH_SECONDS
	_flinch_s = 0.0
	_flinch_knock = 0.0
	_last_tick = -1
	_last_pos = Vector2.ZERO
	_vel = Vector2.ZERO
	_strike_s = -1.0
	_strike_end_s = -1.0
	transform = Transform3D.IDENTITY
	body.scale = Vector3.ONE
	show_hit(false)
	_fresh = true
	_apply(WorldReader.STATE_SPAWN, WorldReader.ELITE_BASIC, 0.0, false, false)
	_fresh = true
	if merged_rig != null:
		merged_rig.update_bones()


func die() -> bool:
	if body == null:
		return false
	_die_t = 0.0
	return true


func dying() -> bool:
	return _die_t >= 0.0


## The values straight to _apply (no Dictionary per elite per sync).
func sync(reader: WorldReader, i: int) -> void:
	_charging = kind == WorldReader.KIND_BREAKER and reader.breaker_charging(i)
	_apply(
		reader.actor_state(i),
		reader.elite_attack(i),
		windup_progress(reader, i),
		reader.elite_vanished(i),
		reader.elite_vulnerable(i),
	)


## The same as sync() from plain values (tests drive the avatar with this).
func apply_state(s: Dictionary) -> void:
	_charging = bool(s.get("charging", false))
	_apply(
		int(s["state"]),
		int(s.get("pick", WorldReader.ELITE_BASIC)),
		float(s.get("windup", 0.0)),
		bool(s.get("vanished", false)),
		bool(s.get("vulnerable", false)),
	)


func _apply(state: int, pick: int, windup: float, vanished: bool, vulnerable: bool) -> void:
	# A single active tick can fall between two drawn frames. Still show
	# the contact pose on the first frame of recovery in that case.
	if _state == WorldReader.STATE_WINDUP and state == WorldReader.STATE_RECOVER:
		strike_note(WorldReader.STATE_ACTIVE)
	_state = state
	_pick = pick
	_progress = clampf(windup, 0.0, 1.0)
	_vanished = vanished
	_vulnerable = vulnerable
	strike_note(_state)
	if _fresh:
		_fresh = false
		_rise = 0.0 if _state == WorldReader.STATE_SPAWN else 1.0
		_pose()


func advance(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	if dt <= 0.0 or body == null:
		return
	_t += dt
	if _die_t >= 0.0:
		_die_t += dt
	if is_inside_tree():
		var at := global_position
		var speed := (
			0.0
			if _last_at == Vector3.INF
			else Vector2(at.x - _last_at.x, at.z - _last_at.z).length() / dt
		)
		_last_at = at
		_walk = move_toward(_walk, clampf(speed / WALK_FULL_MPS, 0.0, 1.0), dt * 4.0)
		_walk_t += dt * lerpf(0.0, WALK_HZ * TAU, _walk)
	var spawning := _state == WorldReader.STATE_SPAWN
	_rise = move_toward(_rise, 0.0 if spawning else 1.0, dt * (4.0 if spawning else 1.6))
	var ability := _pick == WorldReader.ELITE_ABILITY
	var winding := _state == WorldReader.STATE_WINDUP
	strike_advance(dt)
	# Follow the warning, even under slows. Finish the downswing *on*
	# the damaging tick. Only recoil and return continue in frame time.
	var ready_by := 0.55 if kind == WorldReader.KIND_RIFT_HUNTER else 0.73
	_raise = smoothstep(0.03, ready_by, _progress) if winding else 0.0
	_snap = 0.0
	if _strike_s >= 0.0 and not winding:
		_snap = (
			1.0 if _strike_end_s < 0.0 else 1.0 - smoothstep(.075, .38, _strike_s - _strike_end_s)
		)
	var window := _state == WorldReader.STATE_RECOVER and ability and (not _charging or _vulnerable)
	_slump = move_toward(_slump, 1.0 if window else 0.0, dt * (8.0 if window else 2.5))
	var grounded := kind == WorldReader.KIND_CONDUIT and window
	_float = move_toward(_float, 0.0 if grounded else 1.0, dt * (3.4 if grounded else 1.6))
	if kind == WorldReader.KIND_CONDUIT:
		# Integrate the changing speed. Multiplying it by the elite's age
		# caused a jump of several revolutions on a late beam or overload.
		var speed := 0.7 + 6.0 * _raise - 0.6 * _slump
		_orbit = fposmod(_orbit + dt * speed * (0.32 if ViewPrefs.reduced_motion else 1.0), TAU)
		_ring_turn = .099 * sin(_orbit)
	_pose()


## 0..1 how far the windup pose is raised (tests).
func raise_pose() -> float:
	return _raise


## 0..1 how far it has slumped into its punish window (tests).
func slump_pose() -> float:
	return _slump


## The accent's glow now (tests).
func glow_energy() -> float:
	return _glow_e


func _pose() -> void:
	if body == null:
		return
	var calm := ViewPrefs.reduced_motion
	var d := clampf(_die_t / DEATH_SECONDS, 0.0, 1.0) if _die_t >= 0.0 else 0.0
	if visible == _vanished:
		visible = not _vanished
	var lift := -(1.0 - _rise) * height * 0.6
	var turn := Vector3.ZERO
	var ability := _pick == WorldReader.ELITE_ABILITY
	var energy := 1.5 + _raise * (3.0 if ability else 1.5) + _snap * 2.0
	if _vulnerable:  # the punish window: the accent dims and pulses (steady with reduced motion)
		energy = 0.6 + (0.0 if calm else 0.5 * absf(sin(_t * 6.0)))
	if model != null:
		var pose := _pose_model(ability, calm)
		lift += pose.y
		turn = Vector3(pose.x, 0, pose.z)
	else:
		turn.z = -_raise * 0.15 + _snap * 0.2 + _slump * 0.25
		if kind == WorldReader.KIND_CONDUIT:
			lift += FLOAT_M * _float
	if d > 0.0:
		turn.z += d * 1.2
		lift += d * 0.05 * height
		body.scale = Vector3.ONE * (1.0 - 0.3 * d)
	if body.position.y != lift:
		body.position.y = lift
	if body.rotation != turn:
		body.rotation = turn
	_set_glow(energy * lerpf(0.2, 1.0, _rise) * (1.0 - d))


## Secondary motion is separate from the strike silhouette. A hit stop
## freezes both through AvatarBase. Body turns pivot at the waist, leaving
## the legs free to support the monster instead of rotating it on its toes.
func _pose_model(ability: bool, calm: bool) -> Vector3:
	var walk := _walk * (1.0 - maxf(_slump, maxf(_raise, _snap)))
	var swing := sin(_walk_t) * WALK_SWING * walk
	var sway := 0.0 if calm else cos(_walk_t) * walk
	var inhale := 0.0 if calm else sin(_t * 2.25) * (1.0 - _snap) * (1.0 - _raise)
	var rebound := 0.0
	if _strike_s > 0.0 and not calm:
		rebound = sin(PI * clampf(_strike_s / .22, 0.0, 1.0))
	if kind == WorldReader.KIND_CONDUIT:
		return Vector3(0, _channel(ability, calm, inhale, rebound), 0)
	var bend := 0.0
	if kind == WorldReader.KIND_BREAKER:
		bend = _hammer(ability, swing, sway, inhale, rebound)
	else:
		bend = _pounce(swing, sway, inhale, rebound, calm)
	var stride := swing * (.75 if kind == WorldReader.KIND_BREAKER else 1.0)
	var tuck := bend * (.15 if kind == WorldReader.KIND_BREAKER else .30)
	parts["leg_l"].rotation = Vector3(tuck * .24, 0, stride + tuck)
	parts["leg_r"].rotation = Vector3(-tuck * .24, 0, -stride + tuck)
	parts["knee_l"].rotation.z = -tuck * 1.62 - maxf(0, -swing) * .66
	parts["knee_r"].rotation.z = -tuck * 1.62 - maxf(0, swing) * .66
	var step := 0.0 if calm else absf(sin(_walk_t)) * .037 * walk
	return Vector3(0, step - tuck * .12, 0)


func _hammer(ability: bool, swing: float, sway: float, inhale: float, rebound: float) -> float:
	var spine: Node3D = parts["body"]
	var arm: Node3D = parts["arm_r"]
	var elbow: Node3D = parts["elbow_r"]
	var off: Node3D = parts["arm_l"]
	var brace := 0.0
	var turn := 0.0
	var pitch := 0.0
	var wind := _raise
	var hit := _snap
	if _state == WorldReader.STATE_WINDUP:
		var down := clampf((_progress - .845) / .155, 0.0, 1.0)
		hit = down * down * down
		wind *= 1.0 - hit
	if _charging:
		# Brace behind the leading forearm. Keep the hammer down while running.
		brace = maxf(_raise, maxf(hit, _slump))
		turn = -.46 * brace
		pitch = -.26 * brace - .12 * hit
		arm.rotation = Vector3(-.2 * brace, .12 * brace, .79 * brace + .12 * swing)
		elbow.rotation.z = .92 * brace
		off.rotation.z = -.37 * brace - .42 * swing
	elif ability:
		# Sit back against the weight, load the right shoulder, then
		# transfer it past the hip. The fist stays down throughout stun.
		hit = maxf(hit, _slump)
		var dip := sin(PI * wind) * (1.0 - hit)
		brace = .65 * dip + hit
		turn = -.26 * wind + .29 * hit
		pitch = .17 * wind - .105 * dip - .345 * hit + .037 * rebound
		arm.rotation = Vector3(-.21 * wind, .08 * wind, 1.95 * wind + .24 * hit + .54 * swing)
		elbow.rotation.z = .24 * wind + .16 * dip - .08 * hit
		off.rotation.z = -.52 * swing + .68 * wind - .34 * hit
	else:
		# A short level jab has a different line of action from the slam.
		brace = .42 * wind + .33 * hit
		turn = -.34 * wind + .42 * hit
		pitch = .055 * wind - .24 * hit
		arm.rotation = Vector3(-.13 * wind, .095 * hit, -.64 * wind + 1.09 * hit + .54 * swing)
		elbow.rotation.z = .85 * wind + .12 * hit
		off.rotation.z = -.48 * swing + .53 * wind - .5 * hit
	spine.rotation = Vector3(.053 * sway - .047 * hit, turn, pitch + .015 * inhale)
	spine.position.y = (_rest["body"] as Vector3).y - .045 * brace + .012 * inhale
	parts["head"].rotation = Vector3(0, -turn * .56, -.55 * pitch - .15 * hit)
	parts["back_slab"].rotation.z = -.04 * wind + .07 * rebound
	parts["elbow_l"].rotation.z = .19 * wind + .28 * hit + .08 * swing
	return brace


func _pounce(swing: float, sway: float, inhale: float, rebound: float, calm: bool) -> float:
	# The hunter vanishes two thirds into the charge. Finish coiling while
	# visible, emerge low with the blades at different heights, uncross.
	var hold := _slump
	var coil := _raise
	var cut := _snap
	var low := minf(1, coil + .85 * cut + .50 * hold)
	var spine: Node3D = parts["body"]
	var twist := -.38 * coil + .33 * cut + .11 * hold
	spine.position.y = (_rest["body"] as Vector3).y - .135 * low + .013 * inhale
	spine.rotation = Vector3(.077 * sway + .07 * cut, twist, -.24 * coil - .32 * cut - .109 * hold)
	parts["head"].rotation = Vector3(0, -.77 * twist, .26 * coil + .12 * hold)
	parts["blade_r"].rotation = Vector3(
		-.22 * coil, -.13 * coil + .91 * cut, -.54 * coil + .97 * cut + .55 * swing
	)
	parts["blade_l"].rotation = Vector3(
		.23 * coil, .22 * coil - .93 * cut, -.77 * coil + .60 * cut - .55 * swing
	)
	parts["elbow_r"].rotation.z = .47 * coil + .18 * cut + .15 * hold
	parts["elbow_l"].rotation.z = .27 * coil + .14 * cut + .30 * hold
	var stones: Node3D = parts["shards"]
	stones.rotation.y = -.36 * coil + .23 * cut + (0.0 if calm else .14 * sin(_t * 1.49))
	stones.position.y = (
		(_rest["shards"] as Vector3).y + .24 * coil - .07 * cut + .114 * rebound + .04 * inhale
	)
	stones.scale = Vector3(1, 1, 1 + .20 * coil + .27 * rebound)
	return low


func _channel(ability: bool, calm: bool, inhale: float, rebound: float) -> float:
	var reach := _raise * (1.0 if ability else .51)
	var surge := _snap * (1.0 if ability else .63)
	var jolt := .65 * surge + .35 * rebound
	var spine: Node3D = parts["body"]
	spine.rotation = Vector3(
		.14 * _slump, -.20 * reach + .14 * surge, -.13 * reach + .16 * jolt - .27 * _slump
	)
	parts["head"].rotation = Vector3(0, .15 * reach, .09 * reach - .12 * _slump)
	parts["hem"].rotation.z = .09 * reach - .14 * jolt + .17 * _slump + .035 * inhale
	parts["staff"].rotation.z = -.27 * reach + .14 * jolt + .09 * _slump
	# The collar is forged into the garment. Bank it gently and put the
	# full accelerating orbit on the free satellites, never on the cloth.
	parts["ring"].rotation = Vector3(0, _ring_turn, .12 * reach - .08 * jolt)
	var stones: Node3D = parts["shards"]
	stones.rotation.y = -_orbit
	stones.position.y = (_rest["shards"] as Vector3).y + .14 * reach - .34 * _slump + .105 * rebound
	stones.scale = Vector3.ONE * (1.0 - .18 * reach + .24 * jolt)
	var bob := 0.0 if calm else sin(_t * 1.8) * .053
	return (FLOAT_M + bob + .17 * reach + .066 * jolt) * _float + .057 * _slump


## The hit flash and the accent glow are each written to a list of pieces (RigMerge swaps merged
## pieces in them).
func rig_spec() -> Dictionary:
	return {"keep": [], "sets": [_hit_pieces, _glow_pieces]}


func _set_glow(e: float) -> void:
	if e == _glow_e:
		return
	_glow_e = e
	for piece in _glow_pieces:
		piece.set_instance_shader_parameter(EnemyLooks.GLOW, e)


## The owner's model (EnemyModels.get_model): each part a node at its pivot, `base` on the shared body material (the
## hit flash and the biome's cast), `glow` on the accent.
func _build_model(m: Dictionary) -> void:
	var base := shared_body(kind, Color.WHITE, m["texture"])
	if ArtLayers.has(ArtLayers.ACTORS):
		base = EnemyLooks.elite_plate(base)
	model = Node3D.new()
	model.name = "Model"
	_model_scale = float(m["scale"])
	model.scale = Vector3.ONE * _model_scale
	body.add_child(model)
	Rig.make_chain(model, kind, parts, _model_scale)
	for joint: String in parts:
		_rest[joint] = parts[joint].position
	var parts_in: Dictionary = m["parts"]
	for pname: StringName in parts_in:
		var part: Dictionary = parts_in[pname]
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = part["mesh"]
		mi.extra_cull_margin = 1.0  # poses move parts past the rest bounds
		# The owner (2026-10-23): "Dont put the yellow strokes on elites, it looks ugly, show the model as is": every
		# surface, the bright accents too, keeps the model's own texture (no gold glow material over them).
		var surfaces: Array = part["surfaces"]
		for s in surfaces.size():
			mi.set_surface_override_material(s, base)
		Rig.mount(kind, parts, mi, String(pname), part["pivot"], _model_scale)
		_hit_pieces.append(mi)


## Without the model file, a box body of the elite's height and a glowing accent band.
func _build_stand_in(accent: Color) -> void:
	var w := height * 0.4
	var box := BoxMesh.new()
	box.size = Vector3(w, height, w)
	var piece := MeshInstance3D.new()
	piece.mesh = box
	piece.position = Vector3(0, height * 0.5, 0)
	piece.material_override = shared_body(kind, accent.darkened(0.6), null)
	body.add_child(piece)
	_hit_pieces.append(piece)
	var band := BoxMesh.new()
	band.size = Vector3(w * 1.05, height * 0.08, w * 1.05)
	var glow := MeshInstance3D.new()
	glow.mesh = band
	glow.position = Vector3(0, height * 0.8, 0)
	glow.material_override = _glow_mat
	body.add_child(glow)
	_glow_pieces.append(glow)
