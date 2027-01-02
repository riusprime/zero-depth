extends GutTest

const Motion := preload("res://src/presentation/world_view/vfx/enemy_motion.gd")

var _density: String
var _calm: bool
var _w: World
var _view: ActorViews
var _layer: VfxLayer
var _fx: Motion


class Surface:
	extends RaisedGround

	func height_at(_at: Vector3) -> float:
		return 0.62


func before_each() -> void:
	_density = ViewPrefs.effects_density
	_calm = ViewPrefs.reduced_motion
	ViewPrefs.effects_density = "high"
	ViewPrefs.reduced_motion = false
	_w = CombatLab.world()
	_view = add_child_autofree(ActorViews.new())
	_layer = add_child_autofree(VfxLayer.new())
	_fx = Motion.new()
	_fx.prepare(_layer, _view, Color("#706865"))


func after_each() -> void:
	ViewPrefs.effects_density = _density
	ViewPrefs.reduced_motion = _calm


func _add(kind: int) -> int:
	var i := _w.actors.add(_w.take_id(), kind, ActorStore.TEAM_ENEMY, Vector2.ZERO, 0.43, 30, 0)
	_w.actors.state[i] = WorldReader.STATE_MOVE
	return i


func _draw(time: float) -> void:
	_layer.begin(time)
	_layer.finish()


func test_every_creature_has_a_motion_profile_and_draws_in_the_shared_pools() -> void:
	var reader := WorldReader.new(_w)
	var i := _add(WorldReader.KIND_CHARGER)
	var start_nodes := _layer.get_child_count()
	for kind: int in ActorStore.Kind.values():
		if (
			kind
			in [
				ActorStore.Kind.PLAYER,
				ActorStore.Kind.DUMMY,
				ActorStore.Kind.WIRE_POST,
				ActorStore.Kind.HEART_OF_THE_ABYSS
			]
		):
			# The stationary Heart uses its own accretion disk and floor mesh.
			assert_false(Motion.LOOKS.has(kind))
			continue
		var label: String = ActorStore.Kind.keys()[kind]
		assert_true(Motion.LOOKS.has(kind), label)
		_w.actors.kinds[i] = kind
		_w.actors.state[i] = WorldReader.STATE_MOVE
		_w.actors.set_pos(i, Vector2.ZERO)
		_w.tick += 40
		_fx.sync(reader)
		for j in 18:
			_w.tick += 1
			if kind != WorldReader.KIND_GRAVITY_NODE:
				_w.actors.pos_x[i] += 0.071
			_fx.sync(reader)
		_draw(_w.tick + 0.25)
		assert_gt(_layer.sprites_asked, 0, label + " leaves a moving accent")
		if Motion.LOOKS[kind][1] == Motion.Mark.NONE:
			continue
		_w.actors.state[i] = WorldReader.STATE_WINDUP
		_w.tick += 1
		_fx.sync(reader)
		_w.actors.state[i] = WorldReader.STATE_ACTIVE
		_w.tick += 1
		_fx.sync(reader)
		_fx.sync(reader)
		if kind not in [WorldReader.KIND_MENDER, WorldReader.KIND_CINDER_PRIEST]:
			assert_eq(_fx._releases.size(), 1, label + " only releases once")
			_draw(_w.tick + 3.25)
			assert_gt(_layer.sprites_asked, 0, label + " releases into the layer")
	assert_eq(_layer.get_child_count(), start_nodes, "no actor owns an emitter")
	assert_eq(_layer.lights_asked(), 0, "no competition with the attack lights")


func test_elite_releases_distinguish_the_attack_and_follow_the_hook_socket() -> void:
	var reader := WorldReader.new(_w)
	var i := _add(WorldReader.KIND_IRON_DUELIST)
	var cases := [
		[WorldReader.KIND_IRON_DUELIST, WorldReader.ELITE_BASIC, Motion.Mark.SWIPE],
		[WorldReader.KIND_IRON_DUELIST, WorldReader.ELITE_ABILITY, Motion.Mark.RUSH],
		[WorldReader.KIND_RAMPART, WorldReader.ELITE_ABILITY, Motion.Mark.RUSH],
		[WorldReader.KIND_STANDARD_BEARER, WorldReader.ELITE_BASIC, Motion.Mark.SLAM],
		[WorldReader.KIND_STANDARD_BEARER, WorldReader.ELITE_ABILITY, Motion.Mark.CAST],
		[WorldReader.KIND_HARPOONER, WorldReader.ELITE_ABILITY, Motion.Mark.FIRE],
	]
	for row: Array in cases:
		_w.actors.kinds[i] = row[0]
		_w.actors.pick[i] = row[1]
		_w.actors.facing[i] = 1024
		_w.actors.state[i] = WorldReader.STATE_WINDUP
		_w.tick += 40
		_fx.sync(reader)
		_w.actors.state[i] = WorldReader.STATE_ACTIVE
		_w.tick += 1
		_fx.sync(reader)
		assert_eq(_fx._releases.size(), 1)
		if _fx._releases.size() == 1:
			var beat := _fx._releases[0]
			assert_eq(beat.mark, row[2])
			if beat.kind == WorldReader.KIND_HARPOONER:
				var tip := EliteAvatar.HOOK_START.rotated(Vector3.UP, PI * 0.5)
				assert_almost_eq(beat.at, tip, Vector3.ONE * 0.001)


func test_the_native_and_node_paths_share_the_actual_muzzle_and_latched_release() -> void:
	var previous := ViewPrefs.enemy_vat
	var reader := LatchedReader.new(WorldReader.new(_w))
	var i := _add(WorldReader.KIND_NEEDLE)
	_w.actors.set_pos(i, Vector2(1.0, 3.5))
	_w.actors.facing[i] = 1024
	for vat in [true, false]:
		ViewPrefs.enemy_vat = vat
		_w.tick += 40
		_w.actors.state[i] = WorldReader.STATE_WINDUP
		reader.settle()
		_view.sync(reader)
		_fx.sync(reader)
		_w.tick += 1
		_w.actors.state[i] = WorldReader.STATE_ACTIVE
		reader.note()
		_w.tick += 1
		_w.actors.state[i] = WorldReader.STATE_RECOVER
		reader.note()
		reader.settle()
		_view.sync(reader)
		_fx.sync(reader)
		var root := _view.actor_node(_w.actors.ids[i])
		var avatar: NeedleAvatar = root.get_meta(&"enemy_avatar")
		var tip := avatar.muzzle_at()
		var at := SimPlane.to_3d(_w.actors.pos(i)) + tip.rotated(Vector3.UP, PI * 0.5)
		assert_eq(_fx._releases.size(), 1, "one active tick between frames")
		if not _fx._releases.is_empty():
			assert_almost_eq(_fx._releases[0].at, at, Vector3.ONE * 0.001)
		_draw(_w.tick + 2.5)
		assert_gt(_layer.used(&"spark"), 0)
	ViewPrefs.enemy_vat = previous


func test_cancelled_cast_stays_quiet_and_the_bell_rings_twice() -> void:
	var reader := WorldReader.new(_w)
	var glass := _add(WorldReader.KIND_GLASSBLOWER)
	var bell := _add(WorldReader.KIND_BELL_KEEPER)
	_w.actors.state[glass] = WorldReader.STATE_WINDUP
	_w.actors.state[bell] = WorldReader.STATE_WINDUP
	_fx.sync(reader)
	_w.tick += 5
	_w.actors.state[glass] = WorldReader.STATE_RECOVER
	_fx.sync(reader)
	assert_true(_fx._releases.is_empty())
	_w.tick += 1
	_w.actors.pick[bell] = 1
	_fx.sync(reader)
	_w.tick += 5
	_w.actors.state[bell] = WorldReader.STATE_ACTIVE
	_fx.sync(reader)
	_draw(_w.tick + 0.5)
	assert_eq(_fx._releases.size(), 2)
	assert_gte(_layer.used(&"ring"), 2, "one stroke per bell")
	if _fx._releases.size() == 2:
		assert_eq(_fx._releases[0].side, -_fx._releases[1].side, "opposite hands")


func test_a_heal_starts_once_and_a_priest_tracks_the_vent_beat() -> void:
	var reader := WorldReader.new(_w)
	var mender := _add(WorldReader.KIND_MENDER)
	var priest := _add(WorldReader.KIND_CINDER_PRIEST)
	_w.canyon_shore.add_vent(Vector2.ZERO, 0.7, _w.actors.ids[priest], 21, 100, 20, 10)
	_fx.sync(reader)
	_w.tick = 14
	_w.actors.pick[mender] = _w.actors.ids[priest]
	_fx.sync(reader)
	_w.tick = 20
	_fx.sync(reader)
	assert_eq(_fx._releases.size(), 1, "one onset for the held beam")
	assert_true(
		_fx._releases.any(func(b: Motion.Beat) -> bool: return b.kind == WorldReader.KIND_MENDER)
	)
	_w.tick = 21
	_w.canyon_shore.vent_next[0] += 100
	_fx.sync(reader)
	_fx.sync(reader)
	assert_eq(_fx._releases.size(), 2, "one answer as the vent erupts")
	assert_true(
		_fx._releases.any(
			func(b: Motion.Beat) -> bool: return b.kind == WorldReader.KIND_CINDER_PRIEST
		)
	)


func test_a_cut_follows_the_claw_and_an_offscreen_swing_uses_no_slot() -> void:
	var reader := WorldReader.new(_w)
	var one := _add(WorldReader.KIND_SWARMER)
	var far := _add(WorldReader.KIND_SPLITTER)
	_w.actors.pos_x[far] = 67.0
	_view.cull = ScreenCull.new()
	_view.cull.active = true
	_fx.sync(reader)
	_w.tick += 1
	_w.actors.state[one] = WorldReader.STATE_ACTIVE
	_w.actors.state[far] = WorldReader.STATE_ACTIVE
	_fx.sync(reader)
	assert_eq(_fx._releases.size(), 1)
	_draw(_w.tick + 3.0)
	assert_eq(_layer.used(Motion.CUT), 1)
	ViewPrefs.reduced_motion = true
	_draw(_w.tick + 4.5)
	assert_eq(_layer.used(Motion.CUT), 0)
	assert_eq(_layer.used(&"glow"), 1)


func test_the_guard_braces_and_the_mender_lifts_its_crystal_under_a_face_on_star() -> void:
	var guard: HordeAvatar = add_child_autofree(HordeAvatar.new())
	guard.setup(WorldReader.KIND_SHIELD_BEARER)
	var shield: Node3D = guard.parts.shield
	var torso: Node3D = guard.parts.body
	var boot: Node3D = guard.parts.leg_l
	guard._pose_parts(Vector4(1, 0, 0, 0))
	var start := shield.position
	assert_lt(shield.rotation.y, -0.3)
	var braced := torso.rotation.z
	guard._pose_parts(Vector4(0, 1, 0, 0))
	assert_gt(shield.position.x - start.x, 0.3)
	assert_lt(torso.rotation.z, braced - 0.2)
	var rest := boot.position.y
	guard._pose_parts(Vector4(0, 0, 0, 1))
	assert_gt(boot.position.y, rest + 0.07)
	var mender: HordeAvatar = add_child_autofree(HordeAvatar.new())
	mender.setup(WorldReader.KIND_MENDER)
	var halo: Node3D = mender.parts.cross
	var crystal: Node3D = mender.parts.crystal
	mender._pose_parts(Vector4.ZERO)
	var idle := halo.position
	var still := crystal.position
	mender._pose_parts(Vector4(1, 0, 0, 0))
	assert_gt(halo.position.y - idle.y, 0.05, "the star rises with the hands")
	assert_gt(crystal.position.y - still.y, 0.07, "the crystal lifts vertically")
	assert_gt(crystal.rotation.z, 0.2, "the raised cup pivots at the sleeves")
	var raised := crystal.position
	mender._pose_parts(Vector4(1, 0, 0, PI))
	assert_almost_eq(halo.position.x, idle.x, 0.001, "the star stays mounted to the hood")
	assert_gt(halo.basis.x.x, 0.95, "the star stays face-on")
	assert_lt(halo.basis.y.y, -0.95, "a half turn in the face plane")
	assert_almost_eq(crystal.position, raised, Vector3.ONE * 0.001)


func test_footfalls_require_travel_and_land_on_the_surface_not_in_midair() -> void:
	var reader := WorldReader.new(_w)
	var i := _add(WorldReader.KIND_WARDEN)
	_view.grounds.append(add_child_autofree(Surface.new()))
	_fx.sync(reader)
	_w.tick += 5
	_w.actors.pos_x[i] = 9.0
	_fx.sync(reader)
	assert_true(_fx._trails.is_empty(), "a warp has no footprints")
	_w.tick += 5
	_w.actors.pos_x[i] += 0.81
	_fx.sync(reader)
	_draw(_w.tick + 1.0)
	assert_eq(_fx._trails.size(), 1)
	assert_almost_eq(_fx._trails[0].at.y, 0.62, 0.001)
	assert_gt(_layer.used(Motion.CHIP), 0, "a 3D fragment")
	_w.tick += 20
	_fx.sync(reader)
	_draw(_w.tick + 0.5)
	assert_eq(_layer.sprites_asked, 0, "no footsteps while still")
	var id := _w.actors.ids[i]
	_view.hoisted[id] = 1.5
	_w.actors.state[i] = WorldReader.STATE_ACTIVE
	_fx.sync(reader)
	assert_false(_fx._tracks.has(id))
	_draw(_w.tick)
	assert_eq(_layer.sprites_asked, 0)


func test_a_horde_is_bounded_reduced_and_drains_on_despawn() -> void:
	var reader := WorldReader.new(_w)
	for j in 120:
		_add(WorldReader.KIND_WARDEN)
	var count_before := _layer.get_child_count()
	_fx.sync(reader)
	_w.tick = 6
	_w.actors.pos_x.fill(0.9)
	_fx.sync(reader)
	_w.tick += 1
	_w.actors.state.fill(WorldReader.STATE_ACTIVE)
	_fx.sync(reader)
	_draw(_w.tick + 3.0)
	assert_eq(_fx._tracks.size(), 120)
	assert_eq(_fx._trails.size(), Motion.TRAIL_CAP)
	assert_eq(_fx._releases.size(), Motion.RELEASE_CAP)
	assert_lte(_layer.used(Motion.CHIP), Motion.ROCK_CAP)
	assert_lte(_layer.sprites_asked, 3 * Motion.TRAIL_CAP + 7 * Motion.RELEASE_CAP)
	var full := _layer.sprites_asked
	ViewPrefs.effects_density = "low"
	_fx.sync(reader)
	_draw(_w.tick + 3.0)
	assert_lt(_layer.sprites_asked, full / 2)
	ViewPrefs.reduced_motion = true
	_fx.sync(reader)
	_draw(_w.tick + 3.0)
	assert_eq(_layer.used(Motion.CHIP), 0)
	assert_eq(_layer.sprites_asked, _layer.used(&"glow"), "only a dim release")
	assert_eq(_layer.get_child_count(), count_before)
	_w.actors.remove_sorted(PackedInt32Array(range(1, 121)))
	_w.tick += Motion.MAX_AGE
	_fx.sync(reader)
	_draw(_w.tick)
	assert_true(_fx._tracks.is_empty())
	assert_true(_fx._releases.is_empty())
	assert_eq(_layer.sprites_asked, 0)


func test_same_tick_critter_wave_has_different_gait_phases() -> void:
	var a := _add(WorldReader.KIND_DUST_MITE)
	var b := _add(WorldReader.KIND_DUST_MITE)
	_view.sync(WorldReader.new(_w))
	var crowd := _view.critters
	crowd.advance(1.0 / 60.0)
	var first: Vector4 = crowd.instance_of(_w.actors.ids[a]).custom
	var second: Vector4 = crowd.instance_of(_w.actors.ids[b]).custom
	assert_gt(absf(first.w - second.w), 0.1)
	assert_eq(first.z, second.z, "same gait strength")


func test_pool_builds_publish_one_complete_contact_texture_per_view() -> void:
	for i in 4:
		var parts := ActorParts.new()
		var first := parts.disc_material(Color.BLACK) as StandardMaterial3D
		var other := parts.disc_material(Color.DIM_GRAY) as StandardMaterial3D
		assert_true(first.albedo_texture is ImageTexture)
		assert_eq(first.albedo_texture.get_size(), Vector2(128, 128))
		assert_same(first.albedo_texture, other.albedo_texture)


func test_a_fleas_shadow_tracks_its_hop_in_both_modes() -> void:
	var before := ViewPrefs.enemy_shadows
	var kind := WorldReader.KIND_EMBER_FLEA
	for mode in ["proxy", "blob"]:
		ViewPrefs.enemy_shadows = mode
		var crowd: CritterCrowd = add_child_autofree(CritterCrowd.new())
		var k := crowd._add(99, kind, 1.0, 0.0, 0.0, false, 0.25)
		crowd._t[k] = 0.0
		crowd.advance(0.0)
		var contact: PackedFloat32Array = crowd._sets[kind].sbuf.duplicate()
		crowd._t[k] = 0.5 / CritterBodies.HOP_HZ
		crowd.advance(0.0)
		var high: PackedFloat32Array = crowd._sets[kind].sbuf
		assert_eq(crowd.shadows_drawn, 1)
		if mode == "proxy":
			assert_gt(high[7], contact[7] + CritterBodies.HOP_M * 0.75)
		else:
			assert_almost_eq(high[7], EnemyShadows.BLOB_Y, 0.001)
			assert_lt(high[0], contact[0])
	ViewPrefs.enemy_shadows = before


func test_conduit_ring_turn_is_continuous_even_on_a_late_windup() -> void:
	var a := EliteAvatar.new()
	add_child_autofree(a)
	a.setup(WorldReader.KIND_CONDUIT)
	a.apply_state({"state": WorldReader.STATE_MOVE})
	a._t = 150.0
	for k in 12:
		var previous := a._ring_turn
		a.apply_state({"state": WorldReader.STATE_WINDUP, "windup": float(k) / 11.0})
		a.advance(1.0 / 60.0)
		var turn := angle_difference(previous, (a.parts["ring"] as Node3D).rotation.y)
		assert_gt(turn, 0.0)
		assert_lt(turn, 0.12)
	a.reset_pose()
	assert_eq(a._ring_turn, 0.0)
