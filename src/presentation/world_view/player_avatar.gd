# gdlint: disable=max-public-methods
class_name PlayerAvatar
extends AvatarBase
## The player's hooded wanderer (owner, 2026-10-07; docs/art/main-character-sheet.png, the primary reference): a
## forward-tipped hood that tapers from a wide, square back to a shield-shaped front (flat top, a point at the
## chin), a recessed black face of the same shape with a centred landscape cyan visor; a diamond poncho (its hem
## corners point front, back, left and right; the front corner hangs lowest, a V-neck notch sits under the chin)
## about twice the hood's width; two chunky charcoal legs with lighter boot blocks. Presentation only (EI-07):
## sync() reads the sim through WorldReader once per tick, advance() animates in frame time, and nothing here feeds
## back into the sim. The poncho's hem points are damped springs in this node's frame (which never rotates), so
## they lag behind acceleration and turns, stream back on a dash and settle when the wanderer stops.
## +X is the front and +Z the right in every local frame; the sim (x, y) maps to 3D (x, h, -y) as in SimPlane.
## The body follows each melee combo step: the slashes twist the head and poncho one way, then the other;
## the thrust leans into the stab; the finisher spins the whole wanderer once, low and leaning into its lunge.
## The skills have their own poses,
## timed from the skill's sim ticks (WorldReader.skill_state):
## - Lunge Cleave: a low lunge (front leg reaching, back leg trailing, body pitched into the lunge, the poncho
##   streaming) with the head and poncho wound back to the arc's starting side; over the lunge's last ticks the body
##   whips through the cleave's arc (SkillVisuals.cleave_progress: the same sweep the cleave is drawn with), lands
##   on the far side on the hit tick and recovers over SKILL_RECOVER_TICKS;
## - Scatter Blast: a braced, wide, low stance square to the aim, kicked back by the recoil (lean and hood thrown
##   back, peaking on the blast's tick and easing out over the sim's recoil step-back) while the legs ride the real
##   step back.

## The body faces the movement, not the aim ("we have him running backwards most of the
## time"). It turns to the aim only while an attack needs it: the Blade during a swing or a skill, the Gun while
## shooting and for GUN_AIM_HOLD_TICKS after the last shot, then back to the movement.
const Stride := preload("heroes/stride.gd")
const Garment := preload("heroes/garment.gd")
const Field := preload("actor_light.gd")
const Collar := preload("vent_collar.gd")
const GUN_AIM_HOLD_TICKS := 30
const HIP_Y := 0.42
const LEG_LEN := 0.42
## Leg centres sit this far either side of the middle: a gap about one leg wide between them.
const LEG_GAP := 0.115
const LEG_W := 0.13
const NECK_Y := 0.91
## Hem points: the four diamond corners (front, right, back, left) and a fold point between each pair.
const CLOAK_SIDES := 8
const PlayerCloakMesh := preload("res://src/presentation/world_view/player_cloak_mesh.gd")
## Hem corner heights and reaches (front, side, back), in metres from the ground / the body axis.
const HEM_FRONT := Vector2(0.32, 0.36)
const HEM_SIDE := Vector2(0.5, 0.39)
const HEM_BACK := Vector2(0.34, 0.37)
## The hood tips forward, as in the sheet's side view.
const HOOD_TILT := 0.1
## The hood's open front and the face plate recessed behind it (hood-local x).
const HOOD_HALF_LEN := 0.25
const HOOD_FRONT_SCALE := 0.82
const HOOD_MID_Y := 0.015
const FACE_X := HOOD_HALF_LEN - 0.02
## The face's point, below the hood's bottom (hood-local y).
const CHIN_Y := -0.3
## Walking speed the gait is tuned for (the sim's 6 m/s) and the stride (metres per full two-step cycle).
const WALK_SPEED := 6.0
const STRIDE := 1.25
## Cloak springs (starting values): stiffness, damping, air drag, max offset from rest, sub-step length.
const SPRING_K := 110.0
const SPRING_C := 6.5
const AIR_DRAG := 1.0
## How much of the body's acceleration the cloak feels (1 would be a free cloth; less keeps it subtle).
const INERTIA := 0.3
const MAX_OFFSET := 0.22
const SUB_STEP := 1.0 / 120.0
## The skill poses. Ticks after the cleave's hit / the blast before the pose has fully let go; the
## cleave's wind-up and whip (head twist, radians); how far a full lunge or recoil leans the body.
const SKILL_RECOVER_TICKS := 14
const BLAST_RECOVER_TICKS := 16
const CLEAVE_WIND := -1.15
const CLEAVE_WHIP := 1.05
const LUNGE_LEAN := 0.34
const RECOIL_LEAN := 0.3
## The body's accent, a quick kick back from the aim and a flick
## of the head toward the casting side, gone in about CAST_SECONDS; reduced motion drops it (HeroCastFx keeps the
## spark). Shots faster than that keep it up instead of stacking (it is set, never added).
const CAST_SECONDS := 0.13
const CAST_LEAN := 0.07
const CAST_TWIST := 0.14
const CAST_HOOD := 0.09
## An accent
## on every combo step, timed to the sim's swing ticks (the hit on its active tick, the blade's sweep, the recovery)
## and run on in frame time between syncs: a wind-up (the hips drop, the body draws back and the head and poncho wind
## further back) up to the hit, the swing (the body drives into the aim, the hood pitches in, the visor flares) from
## the hit through the sweep, and a follow-through (the head carries on past the arc's end, then settles) over the
## recovery. The finisher's is ACCENT_FINISHER bigger. Reduced motion: no follow-through (no overshoot). Added on top
## of the existing swing pose (radians and metres at full). Starting values.
const WIND_CROUCH := 0.05
const WIND_LEAN := 0.12
const WIND_TWIST := 0.32
const WIND_HOOD := 0.12
const STRIKE_LEAN := 0.2
const STRIKE_HOOD := 0.16
const STRIKE_VISOR := 0.8
## The visor's
## resting emission (was 2.4): it still reads as lit, and blooms less over the hood and the poncho.
const VISOR_ENERGY := 1.4
## The brightest the heat blink lights the hood and the poncho (emission colour multiplier, warm orange).
const HEAT_GLOW_ENERGY := 0.79
const FOLLOW_TWIST := 0.36
const FOLLOW_LEAN := 0.06
const ACCENT_FINISHER := 1.6
## Faster than this between two ticks is a teleport (blink, a new floor), not motion: the dash is ~27 m/s.
const TELEPORT_SPEED := 40.0

const CLOAK_COLOR := Color("#EBDCCB")
const HOOD_COLOR := Color("#EBDCCB")
## The poncho's underside: the same cream in shade.
const UNDER_COLOR := Color("#C9B8A6")
## The poncho's inside at the neck, deep in the hood's shadow.
const NECK_SHADE := Color("#1E1F24")
const FACE_COLOR := Color("#15161A")
const LEG_COLOR := Color("#3A3D44")
const BOOT_COLOR := Color("#50535B")

## Parts, read by tests and by ActorViews (flash materials).
var hood: Node3D
var visor: MeshInstance3D
var face: MeshInstance3D
var cloak: MeshInstance3D
var legs: Array[Node3D] = []
## The robe worn (the Wardrobe's colour; Cream by default), the hood the same colour; the blue core (the
## visor) never changes. And the rune affinity's marks (AffinityRunes: the circle under the feet, the glyph on the
## cloak's back; none for None).
var cloak_color := CLOAK_COLOR
var under_color := UNDER_COLOR
var runes: AffinityRunes
## An epic robe's pieces (EpicRobeView: The Fallen's or the divine; null for a colour robe).
var epic: EpicRobeView
## False for a stand-in that only shows a robe (the Wardrobe's preview): its epic robe leaves the shots' colour alone.
var sets_energy := true
## The arms and gauntlets, and the Blade in their hands (HeroArms).
var arms := HeroArms.new()
var collar: Collar
var stride: Stride
var fabric: Garment
var _style := &""
var _hood_mat: StandardMaterial3D
var _cloak_mat: StandardMaterial3D
var field: Field

var _pelvis := Node3D.new()
var _head_yaw := Node3D.new()
var _leg_root := Node3D.new()
var _cloak_mesh := ClothMesh.new()
var _visor_mat := StandardMaterial3D.new()
## Overclock heat (v0.3.0 L18; HeatVisuals): how far (0..1) the visor leans toward the heat colour.
var _heat_amount := 0.0
var _glow := 0.0
# Rest cloak rings in the cloak frame (pelvis * cloak yaw): top (fixed), flare (springs), hem (springs).
var _top_rest: Array[Vector3] = []
var _spring_rest: Array[Vector3] = []
var _spring_pos: Array[Vector3] = []
var _spring_vel: Array[Vector3] = []
var _spring_target: Array[Vector3] = []
# Sim state from the last sync.
var _aim_yaw := 0.0
var _dashing := false
var _swing := 0.0
var _swing_dir := 1.0
## The swing's WorldReader.MOTION_*, its sweep progress (0..1, eased like the blade), and the spin's target turn.
var _motion := 0
var _sweep := 0.0
var _spin_target := 0.0
var _dead := false
## The Gun build (faces the aim while shooting), the last tick it shot, and whether the body faces the aim.
var _gun := false
var _last_shot_tick := -1000000
var _face_aim := false
## The skill pose targets from the last sync: the lunge (0..1), the cleave's sweep (0..1, -1 when
## not cleaving), the brace (0..1) and the recoil kick (0..1).
var _lunge_target := 0.0
var _cleave_p := -1.0
var _brace_target := 0.0
var _recoil_target := 0.0
# Smoothed animation state.
var _vel_s := Vector3.ZERO
var _body_yaw := 0.0
var _leg_yaw := 0.0
var _phase := 0.0
var _walk := 0.0
var _dash := 0.0
var _twist := 0.0
var _spin := 0.0
var _stab := 0.0
var _slump := 0.0
var _lean := Vector3.ZERO
var _lunge := 0.0
var _brace := 0.0
var _recoil := 0.0
## The cast accent (1 on a shot, easing to 0).
var _cast := 0.0
## The swing accent's clock (swing ticks, run on in frame time up to one tick past the last sync's), the
## step's hit tick, sweep and length, whether it is the finisher, and the accent now: (wind, strike, follow), 0..1.
var _acc_clock := 0.0
var _acc_tick := 0
var _acc_active := 2
var _acc_sweep := 5
var _acc_ticks := 14
var _acc_fin := false
var _accent := Vector3.ZERO


## Seams: the rig's joints are parented only by setup(); an avatar freed without it frees them too.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for n: Variant in [_leg_root, _head_yaw, _pelvis, arms]:
		AvatarBase.free_if_loose(n)


## Builds the model.
func setup() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var team := ThemePalette.color(&"player_core")
	_pelvis.position.y = HIP_Y
	add_child(_pelvis)
	_pelvis.add_child(_head_yaw)
	hood = Node3D.new()
	hood.position = Vector3(0.05, NECK_Y - HIP_Y, 0)
	_head_yaw.add_child(hood)
	var shell := _mesh_piece(hood, _hood_mesh(), cloak_color)
	_hood_mat = shell.material_override as StandardMaterial3D
	_hood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	face = MeshInstance3D.new()
	face.mesh = _face_mesh()
	var fm := StandardMaterial3D.new()
	fm.albedo_color = FACE_COLOR
	fm.roughness = 1.0
	face.material_override = fm
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hood.add_child(face)
	visor = MeshInstance3D.new()
	var vb := BoxMesh.new()
	vb.size = Vector3(0.012, 0.085, 0.13)
	visor.mesh = vb
	_visor_mat.albedo_color = team
	_visor_mat.emission_enabled = true
	_visor_mat.emission = team
	_visor_mat.emission_energy_multiplier = VISOR_ENERGY
	visor.material_override = _visor_mat
	visor.position = Vector3(FACE_X + 0.006, 0.0, 0)
	visor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hood.add_child(visor)
	_build_cloak_rest()
	# The poncho's colour comes from its vertices: cream outside, the shaded cream underneath.
	cloak = _mesh_piece(self, _cloak_mesh, Color.WHITE)
	var cm := cloak.material_override as StandardMaterial3D
	_cloak_mat = cm
	cm.vertex_color_use_as_albedo = true
	cm.emission_enabled = true  # on from the start (black) so the heat glow only changes its colour, never the shader
	cm.emission = Color.BLACK
	_hood_mat.emission_enabled = true
	_hood_mat.emission = Color.BLACK
	cm.vertex_color_is_srgb = true
	# A quiet cloth edge in the existing passes. Leave emission entirely
	# to the heat, hit and visor logic, including their recovery states.
	if ArtLayers.has(ArtLayers.ACTORS):
		for fabric_mat: StandardMaterial3D in [_hood_mat, cm]:
			fabric_mat.rim_enabled = true
			fabric_mat.rim = 0.105 if fabric_mat == _hood_mat else 0.065
			fabric_mat.metallic_specular = 0.09
			fabric_mat.rim_tint = 0.41
		_visor_mat.roughness = 0.34
	_leg_root.position.y = HIP_Y
	add_child(_leg_root)
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0, side * LEG_GAP)
		_leg_root.add_child(pivot)
		var leg := BoxMesh.new()
		leg.size = Vector3(LEG_W, LEG_LEN - 0.1, LEG_W)
		var shin := Node3D.new()
		shin.position.y = -(LEG_LEN - 0.1) * 0.5
		pivot.add_child(shin)
		_mesh_piece(shin, leg, LEG_COLOR)
		# The boot: a slightly larger, lighter block with a low toe stepping out in front.
		var boot := BoxMesh.new()
		boot.size = Vector3(LEG_W + 0.025, 0.15, LEG_W + 0.02)
		var foot := Node3D.new()
		foot.position = Vector3(0.0, -LEG_LEN + 0.075, 0)
		pivot.add_child(foot)
		_mesh_piece(foot, boot, BOOT_COLOR)
		var toe := BoxMesh.new()
		toe.size = Vector3(0.06, 0.055, LEG_W + 0.02)
		var toe_at := Node3D.new()
		toe_at.position = Vector3((LEG_W + 0.025) * 0.5 + 0.025, -LEG_LEN + 0.0275, 0)
		pivot.add_child(toe_at)
		_mesh_piece(toe_at, toe, BOOT_COLOR)
		legs.append(pivot)
	add_child(arms)
	arms.build(self)
	collar = Collar.new()
	add_child(collar)
	runes = AffinityRunes.new()
	add_child(runes)
	add_child(runes.back)
	_pose(0.0)
	_rebuild_cloak()
	_set_epic(_style)


## Robe and rune from a Wardrobe.look dictionary ({} keeps Cream and no rune): the robe's colours (the
## cloak and hood outside, the cloak's underside) and the rune affinity's marks (glyph 0: none) in its colour.
func set_look(look: Dictionary) -> void:
	if look.is_empty():
		return
	cloak_color = look["cloak"]
	under_color = look["under"]
	if _hood_mat != null:
		_dye_hood()
	if hood != null:
		_rebuild_cloak()
	if runes != null:
		runes.set_rune(int(look["glyph"]), look["rune"])
	_set_epic(StringName(look.get("style", &"")))
	if field != null:
		field.dress(self)


func _dye_hood() -> void:
	_hood_mat.albedo_color = cloak_color


## Capture the finished rig after the subclass has cut and dyed its pieces.
## Wardrobe silhouettes, character portraits and the hub keep local lights.
func light_from_stage(style: StringName) -> void:
	if not ArtLayers.has(ArtLayers.ACTORS) or style.is_empty():
		return
	field = Field.new()
	field.style = style
	field.dress(self)


## Builds (or drops) the epic robe's pieces for `style` (&"": none) once the model exists.
func _set_epic(style: StringName) -> void:
	_style = style
	if sets_energy:
		ElementLooks.set_energy(style)  # The Fallen's robe turns the plain shots violet
	if hood == null or (epic != null and epic.style == style):
		return
	if epic != null:
		epic.dispose()
		remove_child(epic)
		epic.free()
		epic = null
		cloak.visible = true  # the epic robe drew in the poncho's place
		visor.visible = true  # (The Fallen's eyes hid the blue face square)
	if EpicRobeView.STYLES.has(style):
		epic = EpicRobeView.new()
		add_child(epic)
		epic.build(self, style)
		refresh_cape_overlay()


## Trials and the hub light the cloth through obstructions. The outer
## mantle replaces the base poncho, including when a look changes in place.
func refresh_cape_overlay() -> void:
	if epic != null:
		epic.cape.material_overlay = cloak.material_overlay
		epic.trim.material_overlay = cloak.material_overlay


## What the epic robe's cloth follows: [the cloak frame, the poncho's hem springs (not a copy), the body's
## smoothed velocity, the dash and the slump].
func cloth_drive() -> Array:
	return [_cloak_frame(), _spring_pos, _vel_s, _dash, _slump]


## Reads the player's state after a sim tick.
func sync(reader: WorldReader) -> void:
	var sk := reader.skill_state()
	var step := reader.swing_step()  # One lookup for the four numbers (each read rebuilt the step)
	apply_state(
		{
			"skill_kind": int(sk.get("kind", -1)),
			"skill_running": int(sk.get("running", 0)),
			"skill_move_ticks": int(sk.get("move_ticks", 1)),
			"skill_angle": int(sk.get("angle", 0)),
			"skill_hit_tick": int(sk.get("hit_tick", -1)),
			"tick": reader.tick(),
			"pos": reader.player_pos(),
			"aim": reader.aim_angle(),
			"dashing": reader.is_dashing(),
			"swing_t": reader.swing_tick(),
			"swing_ticks": step.ticks,
			"swing_angle": reader.swing_angle(),
			"combo": reader.combo_step(),
			"motion": step.motion,
			"sweep_ticks": step.sweep_ticks,
			"dead": reader.player_dead(),
			"gun": reader.weapon_id() == &"pulse_gun",
			"shooting": reader.shooting(),
			"shot": reader.shot_fired(),  # The cast accent
			"active_tick": step.active_tick,  # The swing accent
			"finisher": reader.is_finisher(),
			"swing_form": reader.blade_swing(),  # Lunge Step drives in, Heavy braces
		}
	)
	if runes != null and runes.glyph > 0:  # A5 Guardian's ward dims and flashes the circle
		runes.set_ward(
			reader.affinity_ward_charges() > 0, reader.affinity_ward(), reader.affinity_ward_tick()
		)


## The same as sync(), from plain values (tests drive the avatar with this).
func apply_state(s: Dictionary) -> void:
	var tick: int = s["tick"]
	var pos: Vector2 = s["pos"]
	_track_motion(tick, pos, TELEPORT_SPEED)
	_aim_yaw = SimPlane.yaw_of(s["aim"])
	_dashing = s["dashing"]
	_dead = s["dead"]
	_gun = s.get("gun", false)
	if s.get("shooting", false):
		_last_shot_tick = tick
	if s.get("shot", false) and not ViewPrefs.reduced_motion:
		_cast = 1.0
	var st: int = s["swing_t"]
	_swing = 0.0
	_sweep = 0.0
	_motion = s.get("motion", int(s["combo"]) % 2)
	if st > 0:
		_swing = clampf(float(st) / maxf(1.0, float(s["swing_ticks"])), 0.0, 1.0)
		_aim_yaw = SimPlane.yaw_of(s["swing_angle"])
		_swing_dir = -1.0 if _motion == WorldReader.MOTION_SLASH_LEFT_TO_RIGHT else 1.0
		var sweep := clampf(float(st - 1) / maxf(1.0, float(s.get("sweep_ticks", 5))), 0.0, 1.0)
		_sweep = 1.0 - (1.0 - sweep) * (1.0 - sweep)
	_set_accent_clock(s, st)
	if _motion == WorldReader.MOTION_SPIN and st > 0:
		_spin_target = TAU * _sweep
	else:
		_spin_target = 0.0
		if _spin > PI:
			_spin -= TAU  # a full turn is the same pose: settle back from just under 0
	_face_aim = _apply_skill(s, tick) or st > 0
	_apply_swing_form(s.get("swing_form", {}), st)
	if _gun and tick - _last_shot_tick < GUN_AIM_HOLD_TICKS:
		_face_aim = true
	if not s.has("gun"):
		_face_aim = true  # plain-value tests that predate the rule keep the old aim-facing body
	if _fresh:
		_fresh = false
		_body_yaw = _aim_yaw
		_leg_yaw = _aim_yaw
		_pose(0.0)
		_reset_springs()


## The swing accent's timing from a sync (swing tick `st`; 0: no swing).
func _set_accent_clock(s: Dictionary, st: int) -> void:
	if st <= 0 or _dead:
		_acc_tick = 0
		_acc_clock = 0.0
		return
	if st != _acc_tick:
		_acc_clock = float(st)
	_acc_tick = st
	_acc_active = int(s.get("active_tick", 2))
	_acc_sweep = int(s.get("sweep_ticks", 5))
	_acc_ticks = int(s["swing_ticks"])
	_acc_fin = bool(s.get("finisher", false))


## The swing accent at swing time `tf` (ticks, fractional) of a step hitting on `active`, sweeping
## `sweep` ticks and `ticks` long: (wind-up, swing, follow-through), each 0..1; `calm` (reduced motion) drops the
## follow-through. Before the swing and after it: zero.
static func swing_accent(tf: float, active: int, sweep: int, ticks: int, calm: bool) -> Vector3:
	if tf <= 0.0 or tf > float(ticks) + 1.0:
		return Vector3.ZERO
	var a := float(active)
	var e := float(sweep + 1)  # the blade reaches the arc's end
	var wind := 0.0
	if tf < a:
		wind = smoothstep(0.0, maxf(a - 0.5, 0.5), tf)
	else:
		wind = clampf(1.0 - (tf - a), 0.0, 1.0)
	var strike := smoothstep(a - 1.0, a + 0.5, tf) * (1.0 - smoothstep(a + 1.0, e + 2.0, tf))
	var follow := 0.0
	if not calm:
		follow = smoothstep(e - 1.0, e + 2.0, tf) * (1.0 - smoothstep(e + 2.0, float(ticks), tf))
	return Vector3(wind, strike, follow)


## The swing accent now (wind-up, swing, follow-through), and its size (the finisher's bigger).
func swing_accent_now() -> Vector3:
	return _accent


func accent_scale() -> float:
	return ACCENT_FINISHER if _acc_fin else 1.0


## The Blade cards that change the swing itself (WorldReader.blade_swing): Lunge Step leans into the
## step it drives, Heavy braces for its slow crushing arc. Optional (tests may leave it out); never during a skill.
func _apply_swing_form(form: Dictionary, st: int) -> void:
	if st <= 0 or form.is_empty() or _cleave_p >= 0.0:
		return
	if bool(form.get("lunge", false)):
		_lunge_target = maxf(_lunge_target, 1.0 - _sweep * 0.6)
	if float(form.get("weight", 1.0)) > 1.0 or bool(form.get("knockback", false)):
		_brace_target = maxf(_brace_target, 1.0 - _sweep)


## The skill pose targets from the skill's ticks (optional keys; tests may leave them out).
## Returns true while the skill turns the body to its angle.
func _apply_skill(s: Dictionary, tick: int) -> bool:
	_lunge_target = 0.0
	_cleave_p = -1.0
	_brace_target = 0.0
	_recoil_target = 0.0
	var kind: int = s.get("skill_kind", -1)
	if kind < 0 or _dead:
		return false
	var running: int = s.get("skill_running", 0)
	var hit: int = s.get("skill_hit_tick", -1)
	var since := tick - hit if hit >= 0 else -1
	if kind == WorldReader.SKILL_LUNGE_CLEAVE:
		var after := running == 0 and since >= 0 and since < SKILL_RECOVER_TICKS
		if running > 0 or after:
			var move: int = s.get("skill_move_ticks", 1)
			var ps := SkillVisuals.cleave_progress(running, move, -1 if running > 0 else since)
			_cleave_p = ps.x
			var rec := 0.0 if running > 0 else float(since) / SKILL_RECOVER_TICKS
			_lunge_target = 1.0 - rec * rec
			_aim_yaw = SimPlane.yaw_of(s.get("skill_angle", 0))
			return true
	elif kind == WorldReader.SKILL_SCATTER_BLAST:
		if since >= 0 and since < BLAST_RECOVER_TICKS:
			var move: int = maxi(1, s.get("skill_move_ticks", 1))
			_brace_target = 1.0 - smoothstep(0.6, 1.0, float(since) / BLAST_RECOVER_TICKS)
			_recoil_target = 1.0 - clampf(float(since) / float(move + 2), 0.0, 1.0)
			_aim_yaw = SimPlane.yaw_of(s.get("skill_angle", 0))
			return true
	return false


## Advances the animation and the cloak springs by `delta` seconds of frame time.
func advance(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	if dt <= 0.0 or hood == null:
		return
	_t += dt
	var v3 := Vector3(_vel.x, 0, -_vel.y)
	var prev_vel := _vel_s
	_vel_s = _vel_s.lerp(v3, _rate(14.0, dt))
	var accel := (_vel_s - prev_vel) / dt
	accel = accel.limit_length(80.0)
	_dash = move_toward(_dash, 1.0 if _dashing else 0.0, dt * (14.0 if _dashing else 4.0))
	_slump = move_toward(_slump, 1.0 if _dead else 0.0, dt * (2.2 if _dead else 4.0))
	_cast = move_toward(_cast, 0.0, dt / CAST_SECONDS)
	if _acc_tick > 0:  # The accent runs on between syncs, at most a tick past the last one
		_acc_clock = minf(_acc_clock + dt * 60.0, float(_acc_tick) + 1.0)
	_accent = (
		swing_accent(_acc_clock, _acc_active, _acc_sweep, _acc_ticks, ViewPrefs.reduced_motion)
		if _acc_tick > 0
		else Vector3.ZERO
	)
	collar.advance(dt)
	_pose(dt)
	_fit_collar()
	if stride != null:
		stride.pose(self)
	arms.pose(dt, _cloak_frame(), _pelvis.basis, not (_gun or _dead))
	_step_springs(dt, accel)
	_rebuild_cloak()
	if epic != null:
		epic.advance(dt)
	if runes != null:
		runes.advance(dt)
		runes.circle.visible = not _dead  # the circle goes out with the hero


## Overclock heat: the visor shifts from its own cyan toward `c` (orange, then white-hot) by `amount`, and burns
## brighter. Only the kept material's colour and energy change, never emission_enabled.
func set_heat(c: Color, amount: float) -> void:
	_heat_amount = clampf(amount, 0.0, 1.0)
	var col := ThemePalette.color(&"player_core").lerp(c, _heat_amount)
	_visor_mat.albedo_color = col.darkened(0.73) if stride else col
	_visor_mat.emission = col


## The warm blink of a hero near the overheat point: `amount` 0 to 1 of the hood's and the poncho's emission.
func set_heat_glow(amount: float) -> void:
	_glow = clampf(amount, 0.0, 1.0)
	var c := HeatLooks.HOT * (_glow * HEAT_GLOW_ENERGY)
	c.a = 1.0
	_hood_mat.emission = c
	_cloak_mat.emission = c
	if field != null:
		field.set_heat(c)


## One outward gust in the same springs that carry every robe's hem.
## This is entirely separate from the strike, arm and skill clocks.
func set_pressure(s: Dictionary, release: bool) -> void:
	collar.set_state(s, release, _dead)
	_fit_collar()
	if release and collar.visible and not ViewPrefs.reduced_motion:
		for k in _spring_vel.size():
			var rest := _spring_rest[k]
			var out := Vector3(rest.x, 0, rest.z).normalized()
			_spring_vel[k] += collar.basis * (out * 1.49 + Vector3.UP * 0.82)


func _fit_collar() -> void:
	if collar.visible:
		collar.transform = _cloak_frame()
	if field != null:
		field.set_pressure(collar.transform, collar.spill)


func heat_glow() -> float:
	return _glow


## The hood's emission colour (what the heat blink lights; black at rest).
func hood_emission() -> Color:
	return _hood_mat.emission


func visor_color() -> Color:
	return _visor_mat.emission


## Largest distance of a cloak spring from its rest target (0 when the cloak has settled).
func cloak_offset() -> float:
	var worst := 0.0
	for k in _spring_pos.size():
		worst = maxf(worst, _spring_pos[k].distance_to(_spring_target[k]))
	return worst


## Mean horizontal spread of the cloak's flare ring around its centre, in metres.
func cloak_flare() -> float:
	var centre := Vector3.ZERO
	for k in CLOAK_SIDES:
		centre += _spring_pos[k]
	centre /= CLOAK_SIDES
	var sum := 0.0
	for k in CLOAK_SIDES:
		var d := _spring_pos[k] - centre
		sum += Vector2(d.x, d.z).length()
	return sum / CLOAK_SIDES


## The poncho's hem points (diamond corners and the fold points between them) in this node's frame: the front
## corner first, then round through the body's right. A copy; tests read the shape through it.
func cloak_hem() -> Array[Vector3]:
	return _spring_pos.duplicate()


## 0 standing, 1 fully collapsed.
func slump_amount() -> float:
	return _slump


## The head's current yaw (radians, SimPlane.yaw_of convention), where the visor looks.
func body_yaw() -> float:
	return _body_yaw + _twist + _spin + _cast * CAST_TWIST + _accent_twist()


## The head's extra twist from the swing accent: wound further back, then carried on past the arc's end
## (the swing's own way; a thrust winds and follows a little to its slash side, a spin the spin's way).
func _accent_twist() -> float:
	var way := _swing_dir
	if _motion == WorldReader.MOTION_SPIN:
		way = 1.0
	elif _motion == WorldReader.MOTION_THRUST:
		way = 0.5
	return way * (-_accent.x * WIND_TWIST + _accent.z * FOLLOW_TWIST) * accent_scale()


## The finisher's spin so far (radians, 0..TAU), and how far the body leans into a thrust or a lunge (0..1).
func spin_amount() -> float:
	return _spin


## How far the body is in the Lunge Cleave's lunge, the Scatter Blast's brace and its recoil
## (0..1, smoothed), and the head's twist off the aim (radians: negative wound back, positive through the cleave).
func lunge_amount() -> float:
	return _lunge


func brace_amount() -> float:
	return _brace


func recoil_amount() -> float:
	return _recoil


func twist_amount() -> float:
	return _twist


## The cast accent now (0..1).
func cast_amount() -> float:
	return _cast


func stab_amount() -> float:
	return _stab


func _turn_toward(from: float, to: float, k: float) -> float:
	return from + wrapf(to - from, -PI, PI) * k


func _pose(dt: float) -> void:
	var speed := Vector2(_vel_s.x, _vel_s.z).length()
	var walk_target := 0.0 if _dashing or _dead else clampf(speed / WALK_SPEED, 0.0, 1.0)
	_walk = lerpf(_walk, walk_target, _rate(10.0, dt))
	# Head: toward the aim, quick; a swing winds back then whips through toward the swing.
	var twist_target := 0.0
	var stab_target := 0.0
	if _swing > 0.0:
		match _motion:
			WorldReader.MOTION_THRUST:
				twist_target = lerpf(-0.25, 0.1, _sweep)
				stab_target = 1.0 - smoothstep(0.5, 1.0, _swing)
			WorldReader.MOTION_SPIN:
				stab_target = 0.6 * (1.0 - smoothstep(0.4, 1.0, _swing))
			_:
				twist_target = _swing_dir * lerpf(-0.75, 0.5, smoothstep(0.0, 0.55, _swing))
	if _cleave_p >= 0.0:
		# The cleave: wound back to the arc's starting side, then whipped through it with the sweep.
		twist_target = lerpf(CLEAVE_WIND, CLEAVE_WHIP, smoothstep(0.0, 1.0, _cleave_p))
	_lunge = lerpf(_lunge, _lunge_target, _rate(22.0, dt))
	_brace = lerpf(_brace, _brace_target, _rate(26.0, dt))
	_recoil = lerpf(_recoil, _recoil_target, _rate(40.0, dt))
	_twist = lerpf(_twist, twist_target, _rate(30.0 if _cleave_p < 0.0 else 45.0, dt))
	_stab = lerpf(_stab, stab_target, _rate(25.0, dt))
	_spin = lerpf(_spin, _spin_target, _rate(40.0, dt))
	if not _dead:
		var face_yaw := _aim_yaw
		if not _face_aim:
			# Toward the movement; standing still keeps the last facing.
			face_yaw = atan2(-_vel_s.z, _vel_s.x) if speed > 0.4 else _body_yaw
		_body_yaw = _turn_toward(_body_yaw, face_yaw, _rate(16.0, dt))
	# Legs and cloak: toward the movement; walking backwards keeps them facing the aim and backpedals.
	var back := 1.0
	var leg_target := _body_yaw
	if speed > 0.4 and not _dead:
		var move_yaw := atan2(-_vel_s.z, _vel_s.x)
		leg_target = move_yaw
		if absf(wrapf(move_yaw - _body_yaw, -PI, PI)) > deg_to_rad(110.0):
			leg_target = move_yaw + PI
			back = -1.0
	_leg_yaw = _turn_toward(_leg_yaw, leg_target, _rate(10.0, dt))
	if stride != null:
		_phase = stride.sample(self, dt)
	else:
		_phase += back * speed * dt * TAU / STRIDE * (1.0 - _dash)
	# Pelvis: bob, breath, crouch, slump.
	var s := sin(_phase)
	var bob := (1.0 - absf(s)) * 0.035 * _walk
	var breath := sin(_t * 2.1) * 0.009 * (1.0 - _walk) * (1.0 - _slump)
	var hip := (
		HIP_Y
		+ bob
		+ breath
		- _slump * 0.22
		- _stab * 0.05
		- _lunge * 0.09
		- _brace * 0.06
		- _accent.x * WIND_CROUCH * accent_scale()
		- collar.brace * 0.052
	)
	_pelvis.position = Vector3(0, hip, 0)
	# Lean: into the movement (hard on a dash), forward when collapsing, a slow idle sway.
	var face_dir := Vector3(cos(_body_yaw), 0, -sin(_body_yaw))
	var move_dir := Vector3.ZERO if speed < 0.01 else Vector3(_vel_s.x, 0, _vel_s.z) / speed
	var side := Vector3(face_dir.z, 0, -face_dir.x)
	var lean_target := (
		move_dir * (0.16 * clampf(speed / WALK_SPEED, 0.0, 1.0) * (1.0 - _dash) + 0.32 * _dash)
		+ face_dir * (_slump * 0.22 + _stab * 0.22 + _lunge * LUNGE_LEAN)
		- face_dir * (_recoil * RECOIL_LEAN + _cast * CAST_LEAN)
		+ side * sin(_t * 1.1) * 0.02 * (1.0 - _walk)
	)
	_lean = _lean.lerp(lean_target, _rate(9.0, dt))
	# The swing accent leans the body at once (it is already smooth; the lean's ease would blur it).
	var acc_k := accent_scale()
	var lean := (
		_lean
		+ face_dir * collar.lean
		+ (
			face_dir
			* ((_accent.y * STRIKE_LEAN + _accent.z * FOLLOW_LEAN - _accent.x * WIND_LEAN) * acc_k)
		)
	)
	var b := Basis.IDENTITY
	if lean.length() > 0.0001:
		b = Basis(Vector3.UP.cross(lean.normalized()), lean.length())
	_pelvis.basis = b
	_head_yaw.rotation = Vector3(0, body_yaw(), 0)
	# Dead: the hood droops forward and rolls to one side on top of the pooled cloak.
	# Skills: the lunge pitches the hood down into it, the recoil throws it back.
	hood.rotation = Vector3(
		_slump * 0.15,
		0,
		(
			-HOOD_TILT
			- _slump * 0.2
			- _lunge * 0.12
			+ _recoil * 0.3
			+ _cast * CAST_HOOD
			- collar.lean * 0.72
			+ (_accent.x * WIND_HOOD - _accent.y * STRIKE_HOOD) * acc_k
		)
	)
	_visor_mat.emission_energy_multiplier = (
		lerpf(VISOR_ENERGY, 0.35, _slump)
		* (1.0 + 0.7 * _heat_amount)
		* (1.0 + 0.5 * _cast)
		* (1.0 + STRIKE_VISOR * _accent.y * acc_k)
	)
	# Legs: alternate stride, tucked on a dash, stretched forward when sitting dead, splayed when the hips drop
	# below what the swung leg can reach.
	_leg_root.position.y = hip
	_leg_root.rotation = Vector3(0, _leg_yaw + _spin, 0)
	if stride != null:
		return
	var amp := 0.6 * _walk
	for k in legs.size():
		var sgn := -1.0 if k == 0 else 1.0
		var swing := (
			s * amp * sgn
			+ _dash * (0.35 if k == 0 else -0.75)
			+ _slump * 1.25
			+ _lunge * (0.7 if k == 0 else -0.8)
		)
		var reach := LEG_LEN * cos(swing)
		var splay := acos(clampf(hip / maxf(reach, 0.01), -1.0, 1.0)) if hip < reach else 0.0
		# The blast's brace plants the feet wide.
		legs[k].rotation = Vector3(sgn * (splay + _brace * 0.28), 0, swing)


func _build_cloak_rest() -> void:
	# Ring order: front, front-right, right, back-right, back, back-left, left, front-left (+Z is the right).
	# Neck ring (fixed to the body): the V-neck notch under the chin, then up the shoulders under the hood's rim.
	var neck := [
		Vector3(0.19, 0.57, 0.0),
		Vector3(0.12, 0.7, 0.14),
		Vector3(0.0, 0.82, 0.2),
		Vector3(-0.12, 0.83, 0.15),
		Vector3(-0.18, 0.83, 0.0),
	]
	# Hem ring (springs): the four diamond corners, each pair joined through a fold point a little inside the
	# straight edge, so every side reads as two big flat facets.
	var corners := [
		Vector3(HEM_FRONT.x, HEM_FRONT.y, 0.0),
		Vector3(0.0, HEM_SIDE.y, HEM_SIDE.x),
		Vector3(-HEM_BACK.x, HEM_BACK.y, 0.0),
	]
	var hem: Array[Vector3] = [corners[0], Vector3.ZERO, corners[1], Vector3.ZERO, corners[2]]
	for k in [1, 3]:
		var mid: Vector3 = (hem[k - 1] + hem[k + 1]) * 0.5
		hem[k] = Vector3(mid.x * 0.9, mid.y + 0.02, mid.z * 0.9)
	for j in CLOAK_SIDES:
		# Mirror the right half (0..4) onto the left (5..7).
		var m := j if j <= 4 else CLOAK_SIDES - j
		var flip := 1.0 if j <= 4 else -1.0
		var n: Vector3 = neck[m]
		var h: Vector3 = hem[m]
		_top_rest.append(Vector3(n.x, n.y - HIP_Y, n.z * flip))
		_spring_rest.append(Vector3(h.x, h.y - HIP_Y, h.z * flip))
		_spring_pos.append(Vector3.ZERO)
		_spring_vel.append(Vector3.ZERO)
		_spring_target.append(Vector3.ZERO)


func _cloak_frame() -> Transform3D:
	# The front corner and the V-neck point where the wanderer faces, under the hood; a swing twists them a little.
	var yaw := Basis(Vector3.UP, _body_yaw + _twist * 0.35 + _spin)
	return Transform3D(_pelvis.basis * yaw, _pelvis.position)


func _update_targets() -> void:
	var xf := _cloak_frame()
	var speed := Vector2(_vel_s.x, _vel_s.z).length()
	var flare := 1.0 + 0.06 * clampf(speed / WALK_SPEED, 0.0, 1.0) + 0.3 * _dash + 0.3 * _slump
	var m := flare * (1.0 + sin(_t * 2.1) * 0.012 * (1.0 - _slump))
	for k in _spring_rest.size():
		var r := _spring_rest[k]
		_spring_target[k] = arms.lifted(xf * Vector3(r.x * m, r.y - 0.1 * _slump, r.z * m))


func _reset_springs() -> void:
	_update_targets()
	if fabric != null:
		fabric.reset()
	for k in _spring_pos.size():
		_spring_pos[k] = _spring_target[k]
		_spring_vel[k] = Vector3.ZERO


func _step_springs(dt: float, accel: Vector3) -> void:
	_update_targets()
	if fabric != null:
		fabric.step(self, dt, accel)
		return
	var n := ceili(dt / SUB_STEP)
	var h := dt / n
	# In this (non-rotating) frame the body's acceleration acts on the cloak as an opposite force, and the air
	# the wanderer moves through drags the cloak back.
	var push := -accel * INERTIA - _vel_s * AIR_DRAG * (1.0 + _dash)
	for _i in n:
		for k in _spring_pos.size():
			var a := (
				(_spring_target[k] - _spring_pos[k]) * SPRING_K - _spring_vel[k] * SPRING_C + push
			)
			_spring_vel[k] += a * h
			_spring_pos[k] += _spring_vel[k] * h
			var off := _spring_pos[k] - _spring_target[k]
			if off.length() > MAX_OFFSET:
				_spring_pos[k] = _spring_target[k] + off.limit_length(MAX_OFFSET)
				_spring_vel[k] *= 0.5


func _fit(width := 0.128) -> void:
	stride = Stride.new()
	stride.build(self, width, Color("#403B42"), Color("#5D5153"))
	stride.pose(self)
	fabric = Garment.new()
	_reset_springs()
	cloak.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hood_mat.metallic_specular = 0.07


func _weave() -> void:
	pass


func _rebuild_cloak() -> void:
	if fabric != null:
		fabric.begin(self)
		_weave()
		return
	var xf := _cloak_frame()
	var top: Array[Vector3] = []
	for r in _top_rest:
		# Dead, the shoulders sink into the pooled cloak.
		top.append(xf * Vector3(r.x, r.y * (1.0 - 0.35 * _slump), r.z))
	var ring: Array[Vector3] = []
	for k in _spring_pos.size():
		var p := _spring_pos[k]
		var off := p - _spring_target[k]
		# A hanging cloth swung sideways rises: lift by the horizontal offset (a pendulum, roughly).
		p.y += Vector2(off.x, off.z).length_squared() * 1.6
		p.y = maxf(p.y, 0.03)
		ring.append(p)
	var centre := xf * Vector3(0, 0.62 - HIP_Y, 0)
	_place_back_rune(xf, top[4], ring[4])
	var arrays := PlayerCloakMesh.arrays(
		top, ring, centre, xf.basis.y.normalized(), cloak_color, under_color
	)
	_cloak_mesh.redraw(arrays)


## The rune on the robe's back, flat on the back facet between the neck's back point `top` and the hem's
## `hem` (the cloak's ring point 4), a little out from the cloth, upright along the back.
func _place_back_rune(xf: Transform3D, top: Vector3, hem: Vector3) -> void:
	if runes == null:
		return
	var down := hem - top
	if down.length_squared() < 0.0001:
		return
	down = down.normalized()
	var side := xf.basis.z.normalized()
	var n := down.cross(side).normalized()  # out of the back, a little up
	var at := top.lerp(hem, 0.42) + n * 0.014
	runes.back.transform = Transform3D(Basis.looking_at(-n, -down), at)


static func _mesh_from(tris: Array, centre: Vector3, mesh: ArrayMesh = null) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for t: Array in tris:
		_tri(verts, normals, t[0], t[1], t[2], centre)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	if mesh == null:
		mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The hood: a six-sided box, narrow at the top, widest at a belt a little below the middle and bevelled in under
## it, that tapers slightly toward the open front; under the face its bottom is cut back. Closed at the back; the
## dark face sits in the front opening. +X is the front; the node tips it forward.
static func _hood_mesh() -> ArrayMesh:
	var back := _hood_ring(-HOOD_HALF_LEN, 1.0)
	var front := _hood_ring(HOOD_HALF_LEN, HOOD_FRONT_SCALE)
	# Under the face the hood's bottom stops short of the front, so the face's point hangs clear of it.
	for k in [3, 4]:
		front[k].x -= 0.12
	var n := back.size()
	var tris := []
	for k in n:
		var k2 := (k + 1) % n
		tris.append([back[k], back[k2], front[k2]])
		tris.append([back[k], front[k2], front[k]])
	for k in range(1, n - 1):
		tris.append([back[0], back[k], back[k + 1]])
	return _mesh_from(tris, Vector3(0, 0.0, 0))


## The hood's cross-section at depth x, scaled about its middle by s. Order: top-left, top-right, belt right, bottom
## right, bottom left, belt left (+Z is the right).
static func _hood_ring(x: float, s: float) -> Array:
	var pts := [
		Vector3(x, 0.16, -0.1),
		Vector3(x, 0.16, 0.1),
		Vector3(x, -0.04, 0.22),
		Vector3(x, -0.13, 0.15),
		Vector3(x, -0.13, -0.15),
		Vector3(x, -0.04, -0.22),
	]
	var out := []
	for p: Vector3 in pts:
		out.append(Vector3(x, HOOD_MID_Y + (p.y - HOOD_MID_Y) * s, p.z * s))
	return out


## The dark face: a shield (flat top, sides down to the hood's belt, then a point at the chin) set back inside the
## hood's front opening. Its point hangs below the hood, so a small dark wedge behind it gives the chin depth.
static func _face_mesh() -> ArrayMesh:
	var ring := _hood_ring(FACE_X, HOOD_FRONT_SCALE * 0.97)
	var tl: Vector3 = ring[0]
	var tr: Vector3 = ring[1]
	var br: Vector3 = ring[2]
	var bl: Vector3 = ring[5]
	var chin := Vector3(FACE_X, CHIN_Y, 0)
	var tris := [[tl, tr, br], [tl, br, bl], [bl, br, chin]]
	var mesh := _mesh_from(tris, Vector3(-1, -0.02, 0))
	var back := Vector3(FACE_X - 0.14, -0.12, 0)
	var wedge := [[br, chin, back], [bl, back, chin]]
	# Append the second surface directly. Reading back a temporary mesh
	# forces the render thread to catch up with every actor being built.
	return _mesh_from(wedge, Vector3(FACE_X - 0.05, -0.05, 0), mesh)


func _mesh_piece(parent: Node3D, mesh: Mesh, c: Color) -> MeshInstance3D:
	return _body_piece(parent, mesh, Vector3.ZERO, c)
