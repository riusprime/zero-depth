extends GutTest
## Effects never hide what they hit (owner playtest: the fire "covers the whole enemies and turns them red", and the
## Gun's, the Wisps' and the Siege Engine's fireball trails "occupy most of the field of view"): a burning or frozen
## enemy wears a capped, light tint; its flames and their light stop growing past a few stacks; the hero's shots, the
## Wisps' orbit trail and the Siege Engine's cannon embers trail about half as far as before.

const BASIC_SHOT := "res://assets/BinbunVFX/magic_projectiles/effects/mprojectile_basic/mprojectile_basic_vfx_02.tscn"
const FIRE_SHOT := "res://assets/BinbunVFX/fire_effects/effects/Fire/fire_ball_03.tscn"
## The hit flash's energy (ActorViews): a status glow stays well under it.
const HIT_FLASH := 1.6


func test_the_burn_tint_is_light_and_capped_however_many_stacks() -> void:
	var last := 0.0
	for stacks in range(1, 40):
		var e := ItemVisuals.burn_tint_energy(stacks)
		assert_gte(e, last, "more stacks never dimmer")
		assert_lte(e, ItemVisuals.BURN_TINT_MAX, "%d stacks: capped" % stacks)
		last = e
	assert_almost_eq(ItemVisuals.burn_tint_energy(40), ItemVisuals.BURN_TINT_MAX, 1e-6)
	assert_lte(ItemVisuals.BURN_TINT_MAX, 0.3, "a light tint, not a coat")
	assert_lte(ItemVisuals.FROZEN_TINT, 0.35, "frost toned down the same way")
	assert_lt(ItemVisuals.BURN_TINT_MAX * 4.0, HIT_FLASH, "far under a hit's flash")
	assert_lte(ItemVisuals.boss_tint(ItemVisuals.FROZEN_TINT, true), ItemVisuals.BOSS_TINT_ENERGY)


func test_the_burn_flames_and_light_stop_growing_past_a_few_stacks() -> void:
	for top: float in [0.6, 0.9, 1.6, 2.4]:
		var shown := VfxPackViews.burn_size(top, VfxLayer.BURN_STACKS_SHOWN)
		assert_eq(VfxPackViews.burn_size(top, 30), shown, "%.1f m: 30 stacks look as 3" % top)
		assert_lte(shown, VfxPackViews.FLAME_MAX, "%.1f m: the flame held" % top)
	assert_lte(VfxPackViews.FLAME_MAX, 1.1)
	assert_lte(VfxLayer.BURN_STACKS_SHOWN, 3)
	var light := VfxLayer.BURN_LIGHT + VfxLayer.BURN_LIGHT_PER_STACK * VfxLayer.BURN_STACKS_SHOWN
	assert_lte(light, 0.6 + 1e-6, "the burn's light no longer washes the body")


func test_the_hero_shots_and_the_wisps_trail_about_half_as_far() -> void:
	assert_lte(HeroPulseViews.TRAIL_M, 0.3, "the pulse's trail (was 0.55 m)")
	assert_almost_eq(HeroPulseViews.PACK_TRAIL_SHARE, 0.5, 1e-6, "the pack shot's own trail")
	assert_eq(WispsView.TRAIL_N, 2, "the wisps' orbit ghosts (was 4)")


func test_a_pack_shot_trail_is_cut_once_and_still_starts_at_the_head() -> void:
	var node: Node3D = autofree((load(BASIC_SHOT) as PackedScene).instantiate())
	var trail := node.get_node("Trail") as MeshInstance3D
	var was := trail.transform * trail.mesh.get_aabb()
	FireballPack.shorten_trail(node, 0.5)
	var now := trail.transform * trail.mesh.get_aabb()
	assert_almost_eq(now.size.x, was.size.x * 0.5, 1e-4, "half as long along the flight")
	assert_almost_eq(now.end.x, was.end.x, 1e-4, "its front end stays at the head")
	assert_almost_eq(now.size.y, was.size.y, 1e-4, "as thick")
	FireballPack.shorten_trail(node, 0.5)  # A pooled node handed out again
	assert_almost_eq(
		(trail.transform * trail.mesh.get_aabb()).size.x, was.size.x * 0.5, 1e-4, "cut once"
	)
	var fire: Node3D = autofree((load(FIRE_SHOT) as PackedScene).instantiate())
	var flame := fire.get_node("Flame") as GPUParticles3D
	var life := flame.lifetime
	FireballPack.shorten_trail(fire, 0.5)
	assert_almost_eq(flame.lifetime, life * 0.5, 1e-6, "a particle trail: half its lifetime")


func test_the_siege_cannon_embers_trail_half_as_far() -> void:
	assert_almost_eq(float(FireballPack.TRAIL_LIFE[&"cannon_ember"]), 0.5, 1e-6)
	var whole: Node3D = autofree((load(FIRE_SHOT) as PackedScene).instantiate())
	var cut: Node3D = autofree((load(FIRE_SHOT) as PackedScene).instantiate())
	FireballPack.keep_playing(whole, 1.0)
	FireballPack.keep_playing(cut, 1.0, FireballPack.TRAIL_LIFE[&"cannon_ember"])
	var a := (whole.get_node("Flame") as GPUParticles3D).lifetime
	var b := (cut.get_node("Flame") as GPUParticles3D).lifetime
	assert_almost_eq(b, a * 0.5, 1e-6, "the ember's flame lives half as long: half the trail")
