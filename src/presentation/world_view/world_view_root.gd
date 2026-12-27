class_name WorldViewRoot
extends Node3D
## The 3D view of one room: stage, actors, the iso camera and occlusion. It reads the sim only through
## WorldReader (EI-07); the app calls sync() after every tick.

## Walls fade for the hero and the enemies within this distance of it, at most this many of them (with a
## crowd, testing every wall against every enemy each frame cost more than the rest of the view; the X-ray
## silhouettes still show the ones farther off).
const OCCLUSION_RADIUS_M := 10.0
const OCCLUSION_FOCUS_MAX := 24
## The camera's thud as the boss door's slab lands (starting value; none with shake off or reduced
## motion). a vibration, not a shake.
const DOOR_LAND_THUD := 0.5
## The parts a view makes when it is made (about 16 ms of the main thread
## together, 23-55 ms on a busy machine, in one frame). A load behind the cover makes them ahead, a few a frame
## (prebuild()); the next WorldViewRoot takes them (_part()). Made the same way either way, so the view is the same.
static var parts: Array[GDScript] = [
	StageView,
	ActorViews,
	KitView,
	UtilityView,
	TelegraphViews,
	InkPass,
	PickupViews,
	RewardViews,
	ShardViews,
	HealOrbViews,
	RemnantViews,  # v0.8.0 RM
	PortalTransitView,
	BossChallengeView,
	SkillVisuals,
	AbilityVisuals,
	DamageNumbers,
	ElementVisuals,
	OverrunDoorViews,
	ArenaViews,
	HordeVisuals,
	EventPedestalViews,
	CoreViews,
	AttackFormView,
	LaserView,  # v0.9.0 LZ
	BombView,  # v0.9.0 BM
	StarfallView,  # v0.10.5 W3-P10e
	VoidView,  # v0.9.0 VP
	WaveView,  # v0.9.0 AF3
	WispsView,  # v0.9.0 AF3
	LanceView,  # v0.9.0 AF1
	ScatterView,  # v0.9.0 AF1
	RuneExplosionView,  # v0.9.5 FC0
	GlaiveView,  # v0.9.0 AF2
	SeekersView,  # v0.9.0 AF2
	ModifierOverlays,
	BladeFormView,
	FireballViews,
	HeroPulseViews,
	HeroCastFx,
	BossShieldView,
	StoneSpikeViews,
	BossSignatureViews,
	HazardViews,  # v0.11.0 F8
	GreatJavelinViews,  # v0.11.0 F9
	TideViews,  # v0.9.0 NB1
	TideWaveViews,  # v0.9.5 BH4
	TideDanceViews,
	MaelstromViews,
	FallenRememberedViews,
	TwinViews,  # v0.9.0 NB2
	WardenWardViews,
	WardenBladeViews,
	ChargeBurstViews,
	SiegeFieldViews,
	SiegeCartViews,
	BossVulnerableViews,
	ForgePlateViews,
	ForgeSlagViews,
	ForgeHeroViews,
	WarBannerViews,
	DuelCageViews,
	LensFeedViews,
	LensLatticeViews,
	JudgeViews,  # v0.9.0 NB3
	JudgeTimeViews,
	JudgeRewindViews,
	ShadeViews,  # v0.9.0 NB4
	BossStrikeViews,
	FinalBossViews,
	PrismViews,
	NemesisViews,
	IsoRig,
]

## The parts prebuild() made, by script, waiting for the next view.
static var _made := {}

var reader: WorldReader
## A custom stage can supply its champions before building the pools.
## Otherwise use the floor's boss rooms or the Playground's open roster.
var encounter_bosses := PackedInt32Array()
var stage: StageView = _part(StageView)
var actors: ActorViews = _part(ActorViews)
var kit: KitView = _part(KitView)
var utility: UtilityView = _part(UtilityView)
var telegraphs: TelegraphViews = _part(TelegraphViews)
var hit_feel: HitFeel
var ink: InkPass = _part(InkPass)
var pickups: PickupViews = _part(PickupViews)
## Altars, chests and shard gems.
var rewards: RewardViews = _part(RewardViews)
var shards: ShardViews = _part(ShardViews)
var heal_orbs: HealOrbViews = _part(HealOrbViews)  # v0.4.0 TU
var item_fx: ItemVisuals
## Engine statuses and combo payoffs.
var status_fx: StatusVisuals
## Overclock heat on the hero, vent blasts, steam and embers.
var heat_fx: HeatVisuals
var gate: PortalGate
## The Deep gate beside it (null on floors without the choice).
var deep_gate: PortalGate
## The Ascension portal where the gate stands on a run's last floor of a loop (`gate` is null there).
var ascension: AscensionPortal
## The Loop device beside it (null on other floors).
var loop_device: LoopDevice
## The remnants (threads, cracks, anchors, marks, fragments, replay paths), their flashes and
## Thermal Break's shatter.
var remnants: RemnantViews = _part(RemnantViews)
## The Stress Mark's weak-side arcs on the enemies near the hero, and their break flashes.
var stress_marks: StressMarkViews = _part(StressMarkViews)
## The hero's way into the portal and the arrival on a new floor.
var transit: PortalTransitView = _part(PortalTransitView)
## The receiver the hero arrives on, in the middle of the first room (null without one).
var receiver: FloorReceiver
## Floor 1 of a run's arrival altar, there instead of the receiver (null elsewhere).
var altar: AltarStage
## The final approach's altar, pylons and walls of light (null elsewhere).
var approach_view: FinalApproachView
## Run flow: the boss door (null without a boss room).
var boss_door: BossDoorView
## The doorway signposts (null on a floor with no floor layout).
var door_runes: DoorRuneViews
## The timed door, its rune switches and the secret room's reveal (null on a floor without one).
var timed_door: TimedDoorView
## The rune puzzle's pillars, its carved slab and its hidden room's reveal (null on a floor without one).
var rune_view: RuneAlignmentView
## The purple-rune room's dais and runes (null on a floor without one).
var purple: PurpleRuneView
## The Lockdowns' bars and the Hazard Lockdowns' warnings (null on a floor without any).
var lockdowns: LockdownView
## v0.9.0 SH, HF: the Blood or Chaos shrine and the healing fountain (null on a floor with neither).
var shrines: ShrinesView
## The cracked wall, the containers and the explosive barrels (null on a floor with none), and the faint rune
## markings by every secret's doorway (null without a secret).
var breakables: BreakablesView
## The hidden room under the throne (null without it), the Runic Stone's lines it carves and speaks (Main
## sets them from the content before the build), and the City's Heart's shock ring (every world).
var heart_room: HeartRoomView
var heart_lines: RunicLinesDefinition
var relic_pulse: RelicPulseView
var markings: RuneMarkingsView
## The floor's collectibles (null on a floor that holds none).
var collectibles: CollectibleView
## A4 Astral's sense, the secrets near the hero pulsing (null without Astral or without a secret).
var astral: AstralSenseView
## The gamble shrine (v0.3.0 L19; null on a floor without one).
var gamble_shrine: GambleShrineView
## The shop's tent stall and its vendor (null on a floor without a shop).
var shop_stall: ShopStallView
## Boss challenge: the closing band, the pull's vortex, enemies dissolving on the summon.
var challenge: BossChallengeView = _part(BossChallengeView)
## The build skills' forecast, streaks, flashes and tracers.
var skill_fx: SkillVisuals = _part(SkillVisuals)
## Bombs, drones, orbit blades, the blink shock; damage numbers (crits big and yellow).
var ability_fx: AbilityVisuals = _part(AbilityVisuals)
var damage_numbers: DamageNumbers = _part(DamageNumbers)
## Arc Field, Frost Nova, the fire, the ability combos; the Overrun room's red door frames.
var element_fx: ElementVisuals = _part(ElementVisuals)
var overrun_doors: OverrunDoorViews = _part(OverrunDoorViews)
## The sealed arenas' amber frames and barriers, and the dark veil over the rest of the floor while sealed.
var arenas: ArenaViews = _part(ArenaViews)
## Mines on the floor, Menders' heal beams, Snipers' tracers.
var horde_fx: HordeVisuals = _part(HordeVisuals)
var enemy_motion := preload("vfx/enemy_motion.gd").new()
## The biome variants' trails (fire, slick), the Rubble Warden's rocks, the Split Sniper's split.
var variant_fx: VariantViews = _part(VariantViews)
## The Wire Weavers' cables, the Stone Throwers' rocks, the Lurkers' dust, the Hounds' yelps.
var ruins_rocks_fx: RuinsRocksViews = _part(RuinsRocksViews)
## The Kiln Beetles' bursts, the lava vents, the Frost Spitters' arcs, the Glacier Turtles' chunks.
var canyon_shore_fx: CanyonShoreViews = _part(CanyonShoreViews)
## The Starfall signatures' tells: the Star Warper's star, blink and stun, the Gravity Node's swirl.
var starfall_fx: StarfallViews = _part(StarfallViews)
var events: EventPedestalViews = _part(EventPedestalViews)  # Event pedestals, the drone's ring, elite crowns
var cores: CoreViews = _part(CoreViews)  # Cores on elites and bosses, the steal window, dodge and stun cues
## The elites' arrival sigil, the Rift Hunter's rift, the Conduit's beam, the Breaker's dust ring.
var elite_fx: EliteViews = _part(EliteViews)
## The attack forms drawn from their final specs (element core, heat edge, motion cues), pooled.
var attack_forms: AttackFormView = _part(AttackFormView)
## The pack effects (PackFx), made with the effects layer; none without the layer.
var pack_fx: PackFx = null
## The Laser's beams, per element.
var laser: LaserView = _part(LaserView)
## The bombs in flight and their blasts, per element.
var bombs: BombView = _part(BombView)
## Starfall's stars and Meteor (plain lines and the small blast ring).
var starfall: StarfallView = _part(StarfallView)
## The Void shots in flight, travelling lensing spheres, and the enemies leaning into them.
var voids: VoidView = _part(VoidView)
## The Wave's rolling bands; the wisps circling the hero.
var waves: WaveView = _part(WaveView)
var wisps: WispsView = _part(WispsView)
## The Lance's charge glow and aim line, its release flash; the Scatter's pellets and cone.
var lances: LanceView = _part(LanceView)
var scatter: ScatterView = _part(ScatterView)
## The Rune Explosion's violet dome and rune ring bursting from the hero.
var runes: RuneExplosionView = _part(RuneExplosionView)
## The Glaive's spinning discs out and back; the Seekers' curving darts and their trails.
var glaives: GlaiveView = _part(GlaiveView)
var seekers: SeekersView = _part(SeekersView)
## The shell, the charge, the phase, poison, queued attacks.
var modifier_marks: ModifierOverlays = _part(ModifierOverlays)
## Crescents, ghost slashes, fissures, sparks, orbiting blades.
var blade_forms: BladeFormView = _part(BladeFormView)
## The hostile fireballs (pooled per look in MultiMeshes) and the bosses' crystal shields and lobbed shells.
var fireballs: FireballViews = _part(FireballViews)
## The hero's shots as blue pulses (pooled per look in MultiMeshes) and the cast flourish.
var pulses: HeroPulseViews = _part(HeroPulseViews)
var cast_fx: HeroCastFx = _part(HeroCastFx)
## The Blade's edge spark (KitView draws the slash edge; HitFeel the cut and the hit-stop).
var swing_fx := BladeSwingFx.new(kit)
var boss_shields: BossShieldView = _part(BossShieldView)
## The Gatekeeper's shock lanes strike as rows of stone spikes.
var spikes: StoneSpikeViews = _part(StoneSpikeViews)
## The Warlord's javelins stuck in the floor and the Brood Mother's eggs.
var signatures: BossSignatureViews = _part(BossSignatureViews)
## The bosses' arena hazards (lava and venom pools, fallen rock).
var hazards: HazardViews = _part(HazardViews)
## The Warlord's great javelin (flying, planted and vibrating; its impact and pulse dust).
var great_javelin: GreatJavelinViews = _part(GreatJavelinViews)
## The Tidecaller's Pull (the moving water, the bell's toll, the push's swell).
var tides: TideViews = _part(TideViews)
## The Tidecaller's crossing waves (a foam line at the wall, then the curling water band).
var tide_waves: TideWaveViews = _part(TideWaveViews)
## Its dance: the Riptide strips and their walls of water, the High Tide's flood and dry circle; the Maelstrom.
var tide_dance: TideDanceViews = _part(TideDanceViews)
var maelstrom: MaelstromViews = _part(MaelstromViews)
## The Fallen remembering a boss the run killed: the ghost of that boss rising through the cast, the ring of its
## colour while the mechanic runs, the dash line through a quake pillar, the amber Warden's shade.
var fallen_remembered: FallenRememberedViews = _part(FallenRememberedViews)
## The Twin Wardens' Crossfire gap lanes and safe spot, the Sword Lane's slash.
var twins: TwinViews = _part(TwinViews)
## Their shields (the resting dome, the Mirror Ward, the whole ward and its break), their shadow swords, his dash
## and the rifts; any boss's charge burst (its end circle and the explosion).
var warden_wards: WardenWardViews = _part(WardenWardViews)
var warden_blades: WardenBladeViews = _part(WardenBladeViews)
var charge_bursts: ChargeBurstViews = _part(ChargeBurstViews)
## The Siege Engine's Target Lock, boulders and cover; its ammo cart, track and Doom Shell; any boss's vulnerable look.
var siege_field: SiegeFieldViews = _part(SiegeFieldViews)
var siege_cart: SiegeCartViews = _part(SiegeCartViews)
var boss_vulnerable: BossVulnerableViews = _part(BossVulnerableViews)
## The Foundry's Forged Plate, its cooling slag and Overpressure, and the hero's own scalding.
var forge_plate: ForgePlateViews = _part(ForgePlateViews)
var forge_slag: ForgeSlagViews = _part(ForgeSlagViews)
var forge_hero: ForgeHeroViews = _part(ForgeHeroViews)
## The Warlord's War Banner and its Duel's javelin cage.
var war_banner: WarBannerViews = _part(WarBannerViews)
var duel_cage: DuelCageViews = _part(DuelCageViews)
## The Hive Lens's feeding drones (their threads, its shield rings, the cut) and its Lattice and burnt glass.
var lens_feed: LensFeedViews = _part(LensFeedViews)
var lens_lattice: LensLatticeViews = _part(LensLatticeViews)
## The Clockwork Judge's echo (its recording, path and ghost trail) and its Verdict's pendulum.
var judges: JudgeViews = _part(JudgeViews)
## Its Time Wave, hour orbs, stopped gears and slow fields; the Rewind's pale copy, the Bell and the throw.
var judge_time: JudgeTimeViews = _part(JudgeTimeViews)
var judge_rewind: JudgeRewindViews = _part(JudgeRewindViews)
## The Lantern Shade's dark (a layered darkness pass), the room's lanterns and their pools, your light.
var shades: ShadeViews = _part(ShadeViews)

## v0.8.0 AV part 2: every other boss ground attack strikes as a 3D effect.
var strikes: BossStrikeViews = _part(BossStrikeViews)
## The final boss's shatter between its bodies (the burst, the shards the next rises from).
var final_views: FinalBossViews = _part(FinalBossViews)
var prism_views: PrismViews = _part(PrismViews)  # The Prism's Cross, her bolts' aim lines, the window
var nemesis_views: NemesisViews = _part(NemesisViews)  # The Nemesis's card casts and dash afterimages
var rig: IsoRig = _part(IsoRig)
## The camera's view, read once a tick before the views sync; the enemy models' animation,
## the status effects and the attack forms skip only what is wholly out of the picture (ScreenCull).
var cull := ScreenCull.new()
var occlusion_enabled := true
## The perf probe's per-view sync breakdown (view name -> total ms); filled only while
## `profile_sync` is on.
var profile_sync := false
var sync_profile := {}
## The decorative views at 30 Hz (ViewSchedule); false: every view every tick.
var half_rate_enabled := true
## Tests: how many times sync ran.
var syncs := 0
## DRAW_CALLS.md: the effect pools with nothing in them leave the renderer (EmptyDrawCull).
var empty_cull := EmptyDrawCull.new()
## The particles under the view cast no shadow (ParticleShadowOff).
var particle_shadows := ParticleShadowOff.new()
var _boss_views_live := false
var _half_synced := {}
## The sim tick of the last sync, so the hero-effects budget moves by the ticks that really passed (-1: none yet).
var _budget_tick := -1
## The floor's walls for the occlusion test, indexed once (Occlusion.build_index).
var _occlusion_index := {}
var _occ_specs: Array = []
var _wall_query: Object


## True when the wall-fade index must be rebuilt: there is none yet, the walls it was built from changed in number (a
## wall added, the cracked slab appearing or going), or the camera's pitch changed. `wall_count` is counted from the
## sources (the stage's walls plus the slab), never from the list the index was built from.
static func occlusion_stale(index: Dictionary, wall_count: int, pitch_deg: float) -> bool:
	return index.is_empty() or index["count"] != wall_count or index["pitch"] != pitch_deg


## Makes the parts not made yet for about `budget_ms` (one at least); true when every part is made.
static func prebuild(budget_ms: float) -> bool:
	var from := Time.get_ticks_usec()
	for script: GDScript in parts:
		if _made.has(script):
			continue
		if script == BossStrikeViews:
			var deadline := from + maxi(1, roundi(budget_ms * 1000))
			if not GroundSlamViews.warm_slots(BossStrikeViews.SLAM_SLOTS, deadline):
				return false
		_made[script] = script.new()
		if (Time.get_ticks_usec() - from) / 1000.0 >= budget_ms:
			return _made.size() == parts.size()
	return true


## Frees the parts prebuild() made that no view took (a load that stopped).
static func drop_prebuilt() -> void:
	for o: Object in _made.values():
		if o is Node:
			(o as Node).free()
	_made.clear()


## A part made ahead by prebuild() when there is one, else a new one.
## Seams at 026261bb: the nodes the pools keep outside the tree on a live floor, each piece with everything
## under it (the idle entries wait outside it). The orphans a live floor holds on purpose: they go with the
## view (each pool's NOTIFICATION_PREDELETE), and an orphan check counts the others (tests/e2e/test_e2e_damage_soak.gd).
func idle_pool_nodes() -> int:
	var pieces: Array[Node] = []
	if pack_fx != null:
		pieces.append_array(pack_fx.idle_detached())
		pieces.append_array(pack_fx._parked_batches())
	for pool: Node in [telegraphs, status_fx, elite_fx, fireballs]:
		if pool != null:
			pieces.append_array(pool.call(&"idle_pieces"))
	if actors != null and actors.batch != null:  # The batched enemies' roots, outside the tree on purpose
		pieces.append_array(actors.batch.roots())
	var n := 0
	for p in pieces:
		n += _subtree(p)
	return n


static func _subtree(n: Node) -> int:
	var count := 1
	for c in n.get_children(true):
		count += _subtree(c)
	return count


static func _part(script: GDScript) -> Object:
	if _made.has(script):
		var o: Object = _made[script]
		_made.erase(script)
		return o
	return script.new()


func setup(p_reader: WorldReader, palette: Dictionary, arena_half: float) -> void:
	var q := ViewBuildQueue.new()
	queue_setup(q, p_reader, palette, arena_half)
	q.run_all()


## The view's build as jobs on `q` (ViewBuildQueue), in setup()'s order: the models read on a
## worker, the views, the devices and props, the stage's parts (StageView.queue_build), the first sync. A load runs
## them over frames behind the loading cover (CoverLoads.build_view); setup() runs them at once.
func queue_setup(
	q: ViewBuildQueue, p_reader: WorldReader, palette: Dictionary, arena_half: float
) -> void:
	queue_pools(q, p_reader, palette)
	queue_stage(q, palette, arena_half)


## Pools and device meshes can be made without a live scene. A covered load
## owns a private view until the pool jobs have finished.
func queue_pools(
	q: ViewBuildQueue, p_reader: WorldReader, palette: Dictionary, build_floor := true
) -> void:
	# The views read through a LatchedReader: they sync once a frame, and it shows them what lasted one
	# tick in a tick they did not sync on (a Gun shot, an enemy's one-tick strike).
	reader = LatchedReader.new(p_reader)
	# The owner's boss models load with the stage, never on a spawn (the final boss's three
	# only where its fight is: the final arena, the Playground). with the kit's and the shop's models, on
	# a worker (ViewWarmup).
	q.add_render(
		"models",
		ViewWarmup.warm.bind(
			encounter_bosses.is_empty() and not reader.has_gate() and not reader.final_arena(),
			build_floor and stage.mood != null,
			stage.prop_style,
			reader.shop_stall()
		)
	)
	# A custom court still needs the combat sheets, but no dungeon meshes,
	# wall textures or floor shaders. Keep the hero's mood and effects intact.
	if not build_floor and stage.mood != null:
		q.add_render("combat_fx", _warm_arena_effects)
	q.add("views", _setup_views.bind(palette))
	# The shard drops' shapes, a size a job (built once a session: later loads find them built), then their batches,
	# so a fight's first drops build nothing.
	for gems in range(2, ShardViews.DROP_GEMS_MAX + 1):
		q.add("shard_shapes_%d" % gems, ShardViews.warm_shapes.bind(gems))
	q.add("shard_drops", shards.prepare)
	q.add("effects", _setup_effects)
	q.add("effect_pools", _setup_pools)
	for key: StringName in FireballViews.LOOKS:
		q.add("fireball_look", fireballs.prepare_look.bind(key))
	q.add("boss_effects", _setup_boss_effects)
	if reader.final_fight() or reader.final_arena():
		q.add("echoes", fallen_remembered.build.bind(reader))
	FloorDevices.enqueue(q, self, palette)
	q.add("devices", _setup_devices)


## A Warden can scatter these even without a dungeon floor. Read both on
## the model worker before the first hit that sheds rubble.
static func _warm_arena_effects() -> void:
	VfxCore.warm()
	KitModels.get_piece(VariantViews.ROCK_MODEL)
	KitModels.get_piece(VariantViews.CHIP_MODEL)


## Everything below needs a viewport, a live camera or the stage's draw jobs.
func queue_stage(
	q: ViewBuildQueue, palette: Dictionary, arena_half: float, build_floor := true
) -> void:
	# The Trials supplies its own circular floor and lighting, but uses the same actors and effects.
	if build_floor:
		stage.queue_build(q, reader, palette, arena_half)
	q.add("queue_actor_bakes", ShaderWarmup.queue_actor_bakes.bind(q, actors))
	actors.shared_parts.queue_batch_rings(q, reader)
	# Prepare models before sync, including when a save resumes inside a boss room.
	var bosses: Array[BossAvatar] = []
	var kinds := reader.floor_boss_kinds() if encounter_bosses.is_empty() else encounter_bosses
	if not kinds.is_empty():
		q.add("boss_plan", ShaderWarmup.queue_bosses.bind(q, kinds, bosses))
		if RenderSwitches.SHADER_WARMUP:
			q.add_render("boss_materials", BossSignatureViews.prepare_materials.bind(kinds))
			q.add_render("guardian_bolts", actors.shots.guardians.prepare.bind(kinds))
			if kinds.has(WorldReader.KIND_TWIN_WARDEN_VIOLET):
				q.add("violet_volley", fireballs.prepare_violet)  # Main thread, adds children.
			q.add("boss_shields", boss_shields.prepare.bind(kinds))
			q.add("boss_targets", signatures.prepare.bind(kinds))
	q.add("first_sync", _first_sync)
	q.add("shader_warmup", _warm_shaders.bind(q, bosses, kinds))
	q.add("pack_fx_warmup", _queue_pack_warmup.bind(q))  # v0.10.0 VX0


## The window's MSAA under RenderSwitches.MSAA_OFF (the game's root window only).
func _enter_tree() -> void:
	RenderSwitches.apply_viewport(get_viewport())


## The floor's effect, attack and enemy shaders drawn once, tiny, behind the cover (ShaderWarmup).
func _warm_shaders(q: ViewBuildQueue, bosses: Array[BossAvatar], kinds: PackedInt32Array) -> void:
	var warm := ShaderWarmup.build(self, rig.camera, actors, PackedInt32Array(), q, bosses)
	if bosses.is_empty():
		return
	# Snapshot before attach clears the array. Transfer ownership after the final hidden draw.
	if warm != null:
		warm.finished.connect(_keep_champions.bind(bosses.duplicate(), kinds), CONNECT_ONE_SHOT)
	else:
		_keep_champions(bosses, kinds)


func _keep_champions(bodies: Array[BossAvatar], kinds: PackedInt32Array) -> void:
	if not is_instance_valid(actors) or actors.is_queued_for_deletion():
		return  # A cancelled floor can lose its actor pool first. Warmup still owns the models.
	var index := 0
	for kind in kinds:
		if WorldReader.is_boss_kind(kind):
			actors.bosses.keep(actors, kind, bodies[index])
			index += 1


## VFX_PACK I2: every pack effect not warmed yet this session spawned once in front of the camera behind the cover, so
## its shaders compile before the first fight (PackFx returns them to their pools two frames later). After a launch
## that read the scenes behind the menu without drawing them (PackFxSessionWarm), that is every id, on the first floor.
## Paced jobs (ViewBuildQueue.add_next_paced): a frame draws at most a couple, and none after a slow frame.
func _queue_pack_warmup(q: ViewBuildQueue) -> void:
	if pack_fx == null:
		return
	var pending := pack_fx.pending_warm_ids()
	PackPrefill.prepare_first(q, pack_fx, pending)
	# Every other id the floor can use gets a few idle instances first (PackPrefill), so its first spawns
	# of the floor (and a warm-up below) take them.
	for id in PackPrefill.ids(pack_fx, PackPrefill.boss_floor(reader)):
		for n in range(1, PackPrefill.count(id) + 1):
			q.add_next("pack_prefill_%s" % id, pack_fx.prefill.bind(id, n))
	for id in pending:
		q.add_next_paced("pack_fx_warmup_%s" % id, pack_fx.warm.bind(id))
	# The shots' and the elite beam's
	# pools filled now, one job an id, so their first spawns of the floor instance nothing.
	for id in FireballPack.ids():
		q.add_next("pack_prefill_%s" % id, FireballPack.prefill.bind(pack_fx, id))
	for id in EliteViews.pack_ids():
		q.add_next("pack_prefill_%s" % id, pack_fx.prefill.bind(id, EliteViews.PACK_PREFILL))


func _setup_views(palette: Dictionary) -> void:
	actors.outline_color = palette["outline"]
	# The stone impacts' chunks, grit and dust are the floor's stone
	charge_bursts.slams.floor_palette(palette)
	strikes.floor_palette(palette)
	spikes.floor_palette(palette)
	great_javelin.slams.floor_palette(palette)
	siege_field.slams.floor_palette(palette)
	twins.slams.floor_palette(palette)
	judge_time.floor_palette(palette)
	signatures.chips.floor_palette(palette)
	add_child(empty_cull)  # First, so it hears every pool the views add (EmptyDrawCull)
	add_child(particle_shadows)  # First too, so it hears every particle system the views add
	add_child(stage)
	add_child(telegraphs)
	telegraphs.prepare()  # Its shapes and look materials made now, not at the first windup
	challenge.actors = actors
	add_child(challenge)
	add_child(actors)
	actors.grounds.append(forge_slag)  # The hero stands on a slab's plinth, not inside it
	add_child(BossKeyLight.new())
	add_child(kit)
	utility.dash_trail.actors = actors
	add_child(utility)
	add_child(rig)
	add_child(pickups)
	actors.hero_mood = stage.mood
	actors.biome_style = stage.prop_style
	rewards.kit_chest = stage.mood != null  # v0.5.9 Step 5: the owner's chest with the new look
	add_child(rewards)
	add_child(shards)
	add_child(heal_orbs)
	item_fx = ItemVisuals.new(kit, actors)
	add_child(item_fx)
	status_fx = StatusVisuals.new(actors)
	add_child(status_fx)
	status_fx.prepare()  # Its ring meshes and pooled rings made now, not at the first payoff
	heat_fx = HeatVisuals.new(kit, actors)
	add_child(heat_fx)
	add_child(skill_fx)  # v0.3.5 K
	add_child(ability_fx)  # v0.4.0 BS
	add_child(element_fx)  # v0.4.0 AB
	add_child(overrun_doors)
	overrun_doors.setup(reader)
	add_child(arenas)  # v0.5.5 AR
	arenas.setup(reader)
	add_child(damage_numbers)
	damage_numbers.prepare()
	add_child(horde_fx)  # v0.4.0 EN
	add_child(variant_fx)  # v0.11.0 O13a
	add_child(hazards)  # v0.11.0 F8
	add_child(ruins_rocks_fx)  # v0.11.0 O13b
	add_child(canyon_shore_fx)  # v0.11.0 O13c
	add_child(starfall_fx)  # v0.11.0 O13d
	add_child(events)  # v0.5.0 EV
	events.setup(reader)
	add_child(cores)  # v0.6.0 CU
	add_child(elite_fx)  # v0.9.0 EL
	elite_fx.impacts = strikes.slams
	elite_fx.prepare()  # Its rings and sigil made now, not at the first elite
	add_child(attack_forms)  # v0.6.0 MX3
	add_child(laser)  # v0.9.0 LZ
	add_child(bombs)  # v0.9.0 BM
	add_child(starfall)  # v0.10.5 W3-P10e
	add_child(voids)  # v0.9.0 VP
	add_child(waves)  # v0.9.0 AF3
	add_child(wisps)  # v0.9.0 AF3
	add_child(lances)  # v0.9.0 AF1
	add_child(scatter)  # v0.9.0 AF1
	add_child(runes)  # v0.9.5 FC0
	add_child(glaives)  # v0.9.0 AF2
	add_child(seekers)  # v0.9.0 AF2


## The hero's shot and form views draw their projectiles, beams, zones and rings as pack effects; the
## canvas also asks the pulses which bolts the pack already draws.
func _hand_pack_to_hero_views() -> void:
	for v: Object in [pulses, attack_forms, laser, lances, voids, runes, seekers, utility]:  # (not the wisps)
		v.set("pack_fx", pack_fx)
	attack_forms.pulse_views = pulses
	pulses.forms = attack_forms


## The effects layer (real fire, explosions, lightning) and the views drawn into it or after it.
func _setup_effects() -> void:
	if stage.mood != null and VfxLayer.available():  # v0.5.9 art: real fire, explosions and lightning
		var layer := VfxLayer.new()
		add_child(layer)
		if PackFx.available():  # The pack's effects, handed to the layer
			pack_fx = PackFx.new()
			pack_fx.camera = rig.camera
			add_child(pack_fx)
			layer.pack_fx = pack_fx
			cast_fx.pack_fx = pack_fx  # The cast spark at the hand
			element_fx.pack_fx = pack_fx  # Toxic Fumes, Frost Nova and Ember Ward
			starfall.pack_fx = pack_fx  # The meteor's fire and the star's spark
			_hand_pack_to_hero_views()
		attack_forms.vfx = layer
		status_fx.use_vfx(layer)
		layer.drawers.append(_draw_prop_fires)  # the fire props' flames (lighting pass, 2026-10-12)
		fireballs.vfx = layer  # The big fireballs' lights
		layer.drawers.append(fireballs.draw_lights)
		spikes.vfx = layer  # The spikes' debris, dust, flash and cracks
		layer.drawers.append(spikes.draw_fx)
		layer.drawers.append(great_javelin.draw_fx)  # Its impact, crack and pulse dust
		strikes.vfx = layer  # v0.8.0 AV part 2: the strikes' sprites, lights, marks and explosions
		layer.drawers.append(strikes.draw_fx)
		layer.drawers.append(final_views.draw_fx)  # The shatter's crystal burst
		variant_fx.vfx = layer  # The variants' fire and slick patches (pack zones)
		variant_fx.pack_fx = pack_fx
		ruins_rocks_fx.pack_fx = pack_fx  # The sparks, the dust
		ruins_rocks_fx.vfx = layer  # The thrown rock's crack mark
		ruins_rocks_fx.rig = rig  # Its landing's small shake
		starfall_fx.pack_fx = pack_fx  # The star, the blink, the swirl (pack areas and orbs)
		layer.drawers.append(variant_fx.draw_fx)
		hazards.vfx = layer  # The arena hazards (pack zones, rings)
		hazards.pack_fx = pack_fx
		layer.drawers.append(hazards.draw_fx)
		canyon_shore_fx.vfx = layer  # R5-R8's bursts, vents, arcs, chunks (pack zones)
		canyon_shore_fx.pack_fx = pack_fx
		layer.drawers.append(canyon_shore_fx.draw_fx)
		enemy_motion.prepare(layer, actors, spikes.slams.stone)
		# The hero's own forms draw as hero_drawers, under the hero's effect budget
		# (HeroFxBudget); the drawers above (enemy fireballs, spikes, boss strikes, props) never are.
		layer.hero_drawers.append(laser.draw_fx)
		bombs.vfx = layer  # The blasts' element bursts
		layer.hero_drawers.append(bombs.draw_fx)
		layer.hero_drawers.append(heat_fx.draw_vent)
		layer.hero_drawers.append(lances.draw_fx)  # The release's element accent and sparks
		# The forms' element accents, launches, catches and collapses (HeroFx, VFX_AUDIT.md)
		for v: Node in [voids, scatter, runes, glaives, seekers, waves, wisps]:
			layer.hero_drawers.append(Callable(v, &"draw_fx"))
		seekers.vfx_on = true  # The trail motes become the element's own sprites


func _setup_pools() -> void:
	element_fx.forms_drawn = true  # MX3 draws the spec forms (rings, spec patches, bombs)
	ability_fx.forms_drawn = true
	add_child(modifier_marks)  # v0.6.0 MX4
	add_child(blade_forms)  # v0.6.5 WN4
	actors.shots.fireballs = fireballs
	fireballs.draw_on_sync = false  # Drawn once a frame (draw_lights or _process), not in sync too
	add_child(fireballs)  # v0.7.5 BF1
	pulses.actors = actors
	pulses.draw_on_sync = false  # each frame's _process draws the pulses
	add_child(pulses)  # v0.8.0 GF1
	add_child(cast_fx)
	add_child(swing_fx)  # v0.8.0 GF3


func _setup_boss_effects() -> void:
	add_child(boss_shields)
	add_child(spikes)  # v0.8.0 AV
	add_child(signatures)  # v0.8.0 BS1
	add_child(great_javelin)  # v0.11.0 F9
	add_child(tides)  # v0.9.0 NB1
	add_child(tide_waves)  # v0.9.5 BH4
	add_child(tide_dance)
	add_child(maelstrom)
	tide_dance.pack_fx = pack_fx
	maelstrom.pack_fx = pack_fx
	add_child(fallen_remembered)
	fallen_remembered.pack_fx = pack_fx
	add_child(twins)  # v0.9.0 NB2
	for v: Node3D in [
		warden_wards,
		warden_blades,
		charge_bursts,
		siege_field,
		siege_cart,
		boss_vulnerable,
		forge_plate,
		forge_slag,
		forge_hero,
		war_banner,
		duel_cage,
		lens_feed,
		lens_lattice,
	]:
		add_child(v)
		v.set(&"pack_fx", pack_fx)
	add_child(judges)  # v0.9.0 NB3
	add_child(judge_time)
	add_child(judge_rewind)
	judge_time.pack_fx = pack_fx
	judge_rewind.pack_fx = pack_fx
	add_child(shades)  # v0.9.0 NB4 (it dims the stage's sun with the dark)
	shades.stage = stage

	add_child(strikes)  # v0.8.0 AV part 2
	add_child(final_views)  # v0.8.0 FB1
	prism_views.actors = actors  # her avatar's crystals: where a firing shard's flash is drawn
	add_child(prism_views)  # v0.8.0 FB2
	add_child(nemesis_views)  # v0.8.0 FB3
	add_child(remnants)  # v0.8.0 RM
	add_child(stress_marks)  # v0.9.5 SM


## The floor's devices (FloorDevices), then the ink and hit feel.
func _setup_devices() -> void:
	rig.camera.add_child(ink)
	ink.position = Vector3(0, 0, -1)
	hit_feel = HitFeel.new(actors, rig)
	hit_feel.hit_stop.kit = kit  # The hit-stop holds the blade and its trail too
	hit_feel.pack_fx = pack_fx  # The guard, weak-spot and death sparks
	add_child(hit_feel)
	if attack_forms.vfx != null:  # The hits' impacts, in the effects layer's pools and budget
		attack_forms.vfx.hero_drawers.append(hit_feel.impacts.draw)  # The hero's budget
		if boss_door != null:
			attack_forms.vfx.drawers.append(boss_door.draw_landing_dust)
	actors.cull = cull  # v0.8.0 HV
	status_fx.cull = cull
	attack_forms.cull = cull


func _first_sync() -> void:
	rig.snap_to(SimPlane.to_3d(reader.player_pos()))  # The view the first sync culls against
	sync()
	if reader.actor_count() > 0:
		var hero := actors.actor_node(reader.actor_id(0))
		if hero != null:
			hero.reset_physics_interpolation()
	rig.snap_to(SimPlane.to_3d(reader.player_pos()))


## One view's sync, timed into `sync_profile` while `profile_sync` is on (the
## perf probe's --horde; off in the game: a plain call).
## A broken weak side's orange sparks, through the hit impacts' pools and budget (Effects density scales
## the strength: low a third, medium two thirds).
func _stress_sparks() -> void:
	if hit_feel == null or stress_marks.bursts.is_empty():
		return
	var k := 1.0
	if ViewPrefs.effects_density == "low":
		k = 0.35
	elif ViewPrefs.effects_density == "medium":
		k = 0.7
	for b: Array in stress_marks.bursts:
		var dir: Vector2 = b[1]
		var at := SimPlane.to_3d(b[0] + dir * 0.4, 0.5)
		hit_feel.impacts.add(
			at, SimPlane.to_3d(dir), at, StressMarkViews.ORANGE, int(b[2]), 1.2 * k, ImpactFx.OTHER
		)


func _sync_view(id: StringName, view: Object) -> void:
	if half_rate_enabled and ViewSchedule.HALF_RATE.has(id):
		if not ViewSchedule.due(id, reader.tick(), _half_synced):
			return
	if not profile_sync:
		view.call(&"sync", reader)
		return
	var t0 := Time.get_ticks_usec()
	view.call(&"sync", reader)
	sync_profile[id] = float(sync_profile.get(id, 0.0)) + (Time.get_ticks_usec() - t0) / 1000.0


## Called on every sim tick (SimDriver.ticked); keeps what lasts one tick for the next sync (LatchedReader).
func note_tick() -> void:
	if reader is LatchedReader:
		(reader as LatchedReader).note()


## Once a rendered frame that ran a tick (SimDriver.frame_ticked, v0.10.5 Q5), on the latest state; also on a
## Playground edit (SimDriver.edited) and the first sync.
func sync() -> void:
	var t_all := PerfMarks.start()
	syncs += 1
	if reader is LatchedReader:
		(reader as LatchedReader).settle()
	cull.refresh(rig.camera)  # v0.8.0 HV
	_sync_view(&"telegraphs", telegraphs)
	_sync_view(&"challenge", challenge)
	_sync_view(&"actors", actors)
	_sync_view(&"kit", kit)
	_sync_view(&"swing_fx", swing_fx)  # After the blade, whose tip it rides
	_sync_view(&"utility", utility)
	_sync_view(&"hit_feel", hit_feel)
	_sync_view(&"pickups", pickups)
	_sync_view(&"rewards", rewards)
	_sync_view(&"shards", shards)
	_sync_view(&"heal_orbs", heal_orbs)
	_sync_view(&"item_fx", item_fx)
	_sync_view(&"pulses", pulses)  # After item_fx, which sets the bolt look a new shot takes
	_sync_view(&"cast_fx", cast_fx)
	_sync_view(&"status_fx", status_fx)
	_sync_view(&"heat_fx", heat_fx)
	_sync_view(&"transit", transit)  # after the actors: it poses the hero's model
	if approach_view != null:
		_sync_view(&"approach", approach_view)  # v0.9.0 FA
	_sync_view(&"skill_fx", skill_fx)  # v0.3.5 K
	_sync_view(&"ability_fx", ability_fx)  # v0.4.0 BS
	_sync_view(&"element_fx", element_fx)  # v0.4.0 AB
	_sync_view(&"overrun_doors", overrun_doors)
	_sync_view(&"arenas", arenas)  # v0.5.5 AR
	_sync_view(&"damage_numbers", damage_numbers)
	_sync_view(&"horde_fx", horde_fx)  # v0.4.0 EN
	if attack_forms.vfx != null:
		_sync_view(&"enemy_motion", enemy_motion)
	_sync_view(&"variant_fx", variant_fx)  # v0.11.0 O13a
	_sync_view(&"hazards", hazards)  # v0.11.0 F8
	_sync_view(&"ruins_rocks_fx", ruins_rocks_fx)  # v0.11.0 O13b
	_sync_view(&"canyon_shore_fx", canyon_shore_fx)  # v0.11.0 O13c
	_sync_view(&"starfall_fx", starfall_fx)  # v0.11.0 O13d
	_sync_view(&"events", events)  # v0.5.0 EV
	_sync_view(&"cores", cores)  # v0.6.0 CU
	_sync_view(&"elite_fx", elite_fx)  # v0.9.0 EL
	if elite_fx.take_thud():  # The Breaker's slam near the hero (none with reduced motion)
		rig.thud(EliteViews.THUD)
	# The hostile threats on screen dim the hero's effects (HeroFxBudget) by the ticks since the last sync: a sync runs
	# once per rendered frame, so at 30 fps one sync covers two ticks and must move the opacity twice as far
	var now := reader.tick()
	var dt := HeroFxBudget.seconds_since(_budget_tick, now)
	_budget_tick = now
	attack_forms.budget.settle(HeroFxBudget.threats_of(telegraphs.threats, reader, cull), dt)
	_sync_view(&"attack_forms", attack_forms)  # v0.6.0 MX3
	_sync_view(&"laser", laser)  # v0.9.0 LZ
	_sync_view(&"bombs", bombs)  # v0.9.0 BM
	_sync_view(&"starfall", starfall)  # v0.10.5 W3-P10e
	_sync_view(&"voids", voids)  # v0.9.0 VP
	_sync_view(&"waves", waves)  # v0.9.0 AF3
	_sync_view(&"wisps", wisps)  # v0.9.0 AF3
	_sync_view(&"lances", lances)  # v0.9.0 AF1
	_sync_view(&"scatter", scatter)  # v0.9.0 AF1
	_sync_view(&"runes", runes)  # v0.9.5 FC0
	_sync_view(&"glaives", glaives)  # v0.9.0 AF2
	_sync_view(&"seekers", seekers)  # v0.9.0 AF2
	_sync_view(&"modifier_marks", modifier_marks)  # v0.6.0 MX4
	_sync_view(&"blade_forms", blade_forms)  # v0.6.5 WN4
	_sync_view(&"fireballs", fireballs)  # v0.7.5 BF1
	_sync_view(&"boss_shields", boss_shields)
	_sync_view(&"spikes", spikes)  # v0.8.0 AV
	_sync_view(&"signatures", signatures)  # v0.8.0 BS1
	# Prime once, then wait for the first boss. Stay awake through despawn
	# so delayed hits, hazards, fades and final-arena echoes can finish.
	if not _boss_views_live:
		_boss_views_live = reader.final_fight() or reader.any_boss()
	if syncs == 1 or _boss_views_live:
		_sync_view(&"great_javelin", great_javelin)  # v0.11.0 F9
		_sync_view(&"tides", tides)  # v0.9.0 NB1
		_sync_view(&"tide_waves", tide_waves)  # v0.9.5 BH4
		_sync_view(&"tide_dance", tide_dance)
		_sync_view(&"maelstrom", maelstrom)
		_sync_view(&"fallen_remembered", fallen_remembered)
		_sync_view(&"twins", twins)  # v0.9.0 NB2
		_sync_view(&"warden_wards", warden_wards)
		_sync_view(&"warden_blades", warden_blades)
		_sync_view(&"charge_bursts", charge_bursts)
		_sync_view(&"siege_field", siege_field)
		_sync_view(&"siege_cart", siege_cart)
		_sync_view(&"boss_vulnerable", boss_vulnerable)
		_sync_view(&"forge_plate", forge_plate)
		_sync_view(&"forge_slag", forge_slag)
		_sync_view(&"forge_hero", forge_hero)
		_sync_view(&"war_banner", war_banner)
		_sync_view(&"duel_cage", duel_cage)
		_sync_view(&"lens_feed", lens_feed)
		_sync_view(&"lens_lattice", lens_lattice)
		_sync_view(&"judges", judges)  # v0.9.0 NB3
		_sync_view(&"judge_time", judge_time)
		_sync_view(&"judge_rewind", judge_rewind)
		_sync_view(&"shades", shades)  # v0.9.0 NB4

	_sync_view(&"strikes", strikes)  # v0.8.0 AV part 2
	_sync_view(&"final_views", final_views)  # v0.8.0 FB1
	_sync_view(&"prism_views", prism_views)  # v0.8.0 FB2
	_sync_view(&"nemesis_views", nemesis_views)  # v0.8.0 FB3
	_sync_view(&"remnants", remnants)  # v0.8.0 RM
	_sync_view(&"stress_marks", stress_marks)  # v0.9.5 SM
	_stress_sparks()
	if rune_view != null:  # v0.9.0 RA
		rune_view.sync(reader)
	if purple != null:  # The runes' vibration builds, then lands in a thud
		purple.sync(reader)
		if purple.vibration > 0.0:
			rig.vibrate_to(purple.vibration)
		if purple.take_thud():
			rig.thud(PurpleRuneView.THUD)
	if shrines != null:  # v0.9.0 SH, HF
		shrines.sync(reader)
	if collectibles != null:  # v0.9.0 CL
		collectibles.sync(reader)
	if astral != null:  # A4 Astral
		astral.sync(reader)
	if lockdowns != null:  # The bars land with a thud
		lockdowns.sync(reader)
		if lockdowns.take_thud():
			rig.thud(LockdownView.THUD)
	if breakables != null:  # v0.9.0 DX
		breakables.sync(reader)
		if breakables.blasted:
			rig.thud(DOOR_LAND_THUD)
	if heart_room != null:  # v0.11.0 O14b
		heart_room.sync(reader)
	if relic_pulse != null:
		relic_pulse.sync(reader)
	if timed_door != null:  # v0.9.0 TD
		timed_door.sync(reader)
		if timed_door.slammed:
			rig.thud(DOOR_LAND_THUD)
	if boss_door != null:
		boss_door.sync(reader, actors)
		if boss_door.landed:  # The slab lands with a thud (a vibration)
			rig.thud(DOOR_LAND_THUD)
	if gamble_shrine != null:
		gamble_shrine.sync(reader)
	if shop_stall != null:
		shop_stall.sync(reader)
	# Each gate closes when the other one is taken. nothing stands before the boss
	# dies; then each grows from a point as the sim forms it (portal_form_progress), and the one not taken collapses.
	var open := reader.gate_open(WorldReader.ROUTE_NORMAL)
	if gate != null and reader.has_boss_room() and gate.is_sealed() == open:
		gate.set_sealed(not open)
	if gate != null and open:
		gate.set_growth(reader.portal_form_progress(WorldReader.ROUTE_NORMAL))
	if ascension != null and ascension.is_sealed() == open:  # The column rises
		ascension.set_sealed(not open)
	if loop_device != null and loop_device.is_sealed() == open:  # And the Loop device lights
		loop_device.set_sealed(not open)
	var deep_open := reader.gate_open(WorldReader.ROUTE_DEEP)
	if deep_gate != null and deep_gate.is_sealed() == deep_open:
		deep_gate.set_sealed(not deep_open)
	if deep_gate != null and deep_open:
		deep_gate.set_growth(reader.portal_form_progress(WorldReader.ROUTE_DEEP))
	var t_occ := PerfMarks.start()
	rig.target = SimPlane.to_3d(reader.player_pos())
	if occlusion_enabled:
		# The floor's walls indexed once (Occlusion.build_index), not all tested every tick.
		var slab := breakables != null and not breakables.slab_spec.is_empty()
		if occlusion_stale(_occlusion_index, stage.wall_specs.size() + int(slab), rig.pitch_deg):
			_occ_specs = stage.wall_specs.duplicate()
			if slab:  # The cracked slab joins the walls
				breakables.slab_index = _occ_specs.size()
				_occ_specs.append(breakables.slab_spec)
			_occlusion_index = Occlusion.build_index(rig.pitch_deg, _occ_specs)
			if _wall_query == null and ClassDB.class_exists(&"ZdVisibility"):
				_wall_query = ClassDB.instantiate(&"ZdVisibility") as Object
			if (
				_wall_query != null
				and not _wall_query.prepare(
					_occ_specs, _occlusion_index.reach, _occlusion_index.near
				)
			):
				_wall_query = null
		var faded := _faded_walls()
		stage.apply_occlusion(faded)
		if breakables != null:  # The cracked slab fades with the walls
			breakables.fade_slab(faded)
	else:
		stage.apply_occlusion(PackedInt32Array())
		if breakables != null:
			breakables.fade_slab(PackedInt32Array())
	PerfMarks.add(&"sync.occlusion", t_occ)
	PerfMarks.add(&"sync_all", t_all)


func _faded_walls() -> PackedInt32Array:
	var camera := rig.toward_camera_on_plane()
	var hero := reader.player_pos()
	var xs := reader.actor_pos_x_column()
	var ys := reader.actor_pos_y_column()
	if _wall_query != null:
		return _wall_query.faded(camera, hero, xs, ys, OCCLUSION_RADIUS_M, OCCLUSION_FOCUS_MAX)
	var focus: Array[Vector2] = []
	for i in xs.size():
		var p := Vector2(xs[i], ys[i])
		if i == 0 or (p - hero).length() <= OCCLUSION_RADIUS_M:
			focus.append(p)
			if focus.size() > OCCLUSION_FOCUS_MAX:
				break
	return Occlusion.select_in(camera, _occlusion_index, focus, _occ_specs)


## Draws a real flame on each fire prop into the effects layer (inside its frame): the props' own lights stay in
## StageKit. a prop whose light StageKit hid (out of the view's reach) draws no flame either, nor one wholly out of the
## picture (ScreenCull; its embers rise 1.6 m): laying out every flame of the floor each frame cost the most in play.
func _draw_prop_fires(layer: VfxCore) -> void:
	if stage == null or stage.kit == null:
		return
	var fx := layer as VfxLayer
	for k in stage.kit.lights.size():
		var l := stage.kit.lights[k]
		if is_instance_valid(l) and l.visible and l.is_inside_tree():
			var at := l.global_position - Vector3(0, 0.36, 0)
			if not cull.active or cull.shows(at, 2.0):
				fx.prop_fire(at, k * 7919 + 13)
