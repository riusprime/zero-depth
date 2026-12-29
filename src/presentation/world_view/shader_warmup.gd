class_name ShaderWarmup
extends Node3D
## The floor's
## effect, attack and enemy shaders drawn once behind the loading cover, so the first shot, spawn or effect of a floor
## never compiles a shader or a pipeline mid-fight. ViewWarmup reads the files on a worker; this is its drawing half,
## the view build's last job (WorldViewRoot.queue_setup):
## - every effect mesh and material the built view holds but does not draw yet (a hidden pool slot on its own
##   ShaderMaterial, a MultiMesh with no instance shown: the hero's casts and swings, the effects layer's pools, the
##   attack forms), one proxy each;
## - the materials made only on first use (the hero pulse's core, glow and trail, the fireball's shaders, the boss
##   strike marks, the impact flare and the cast sigil);
## - one enemy of each horde kind and a Charger and Hatchling, built as ActorViews builds them (their shared
##   EnemyLooks materials, this floor's tint);
## - the floor's bosses (WorldReader.floor_boss_kinds), built as ActorViews builds them: a boss's skinned model drew
##   on pipelines no other piece of the floor uses, and its first frame in the boss room compiled them (60-140 ms
##   with cold caches, evidence STARTUP_FREEZE);
## - v0.10.5 (the cracked wall's 1.1 s freeze, owner PERF_PLAYLOG_1): every piece under a node marked WARM_META, on any
##   material, shown or hidden (the cracked wall's runes, cracks and rubble, the hidden room's pieces): their
##   StandardMaterial3D variants (the runes' alpha + unshaded + texture) may be drawn nowhere else on the floor.
##   The first fireballs and elite, PERF_PLAYLOG_1: with internal children and CPUParticles3D meshes too (a
##   MagicArea's parts: EliteViews' pooled sigil); FireballViews.prepare's looks are its empty MultiMeshes.
##   And a view's idle_pieces(), the pool entries kept outside the tree (the walk runs at the view's build,
##   so the proxies hold their meshes and materials; the pieces never need the tree to be drawn here).
## - a view's warm_looks(): [mesh, material] pairs no node of the view shows yet (StageKit's faded wall materials,
##   swapped in when a wall hides the hero; HeatVisuals' effect templates; the Stone Thrower's rock). A
##   StandardMaterial3D's shader is made on its first draw and freed with its last drawn copy, so a template that is
##   only duplicated compiles again on every burst unless it was drawn once itself.
## Every proxy sits in front of the camera (AT in its frame), scaled to TINY (well under a pixel): the draw is issued,
## nothing shows. A load builds the view hidden under the closed cover (Main), so the warm-up hangs beside the view
## (its parent), where it draws while the cover is still closed; without one (a tool's setup()) it hangs off the
## camera. It frees itself after FRAMES frames with its camera current (MAX_WAIT frames at most). Presentation only
## (EI-07); same pixels.

## Owners may reclaim staged actors after the last hidden draw.
signal finished

const AT := Vector3(0, 0, -1.5)
const TINY := 0.001
const FRAMES := 3
const MAX_WAIT := 600
const ActorBakes := preload("actor_bakes.gd")
const AstralFragments := preload("attack_forms/astral_fragments.gd")
const Powers := preload("attack_forms/power_warmup.gd")
const SpellCrests := preload("attack_forms/spell_crests.gd")
const RegionalShot := preload("biome_foes/regional_shot.gd")
const SCAN_US := 1600
## At most this many proxies from the view's hidden pieces (each a draw for FRAMES frames).
const MAX_PROXIES := 400
## A node with this meta has every mesh under it drawn here, whatever its material (see the list above).
const WARM_META := &"shader_warm"
## A node with this meta is left out, with everything under it: another node of the view draws the same material
## and vertex format (ShardViews' drop shapes, one batch pair a shape).
const SKIP_META := &"shader_warm_skip"
const HORDE_KINDS: Array[int] = [
	WorldReader.KIND_SWARMER,
	WorldReader.KIND_SPLITTER,
	WorldReader.KIND_SPLITLING,
	WorldReader.KIND_SHIELD_BEARER,
	WorldReader.KIND_MENDER,
	WorldReader.KIND_MINE_LAYER,
	WorldReader.KIND_ACORN_BEETLE,
	WorldReader.KIND_BRASS_TICK,
	WorldReader.KIND_CLAY_SCARAB,
	WorldReader.KIND_DUST_MITE,  # The horde critters (a surge brings dozens at once)
	WorldReader.KIND_CAVE_BAT,
	WorldReader.KIND_EMBER_FLEA,
	WorldReader.KIND_ICE_CRAB,
	WorldReader.KIND_STAR_MOTE,
	WorldReader.KIND_VOID_MOTE,
]

## Only the first set of material handles needs separate draws. Every
## floor still builds and draws its own materials with the current tint.
static var _primed_first := false

## The proxies made (tests): from the view's hidden pieces, from the first-use materials, and horde enemies.
var hidden_proxies := 0
var lazy_proxies := 0
var power_proxies := 0
## The proxies made from the views' warm_looks() (tests; counted in hidden_proxies too).
var look_proxies := 0
var enemies := 0
## How many boss bodies were drawn (tests).
var bosses := 0
## How many other enemies' merged bodies were drawn (tests).
var rigs := 0
var _frames := 0
var _waited := 0
var _camera: Camera3D
var _seen := {}
var _quad := QuadMesh.new()


static func _layer(label: StringName, camera: Camera3D) -> ShaderWarmup:
	var layer := ShaderWarmup.new()
	layer.name = label
	layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	layer._camera = camera
	layer._quad.size = Vector2.ONE
	return layer


## Builds the warm-up under `camera` for the view under `view_root` (its ActorViews `actors`, the floor's
## `boss_kinds`); null when the switch is off or there is no camera.
static func build(
	view_root: Node,
	camera: Camera3D,
	actors: ActorViews,
	boss_kinds: PackedInt32Array = PackedInt32Array(),
	queue: ViewBuildQueue = null,
	prepared: Array[BossAvatar] = []
) -> ShaderWarmup:
	if not RenderSwitches.SHADER_WARMUP or camera == null:
		return null
	var w := _layer(&"ShaderWarmup", camera)
	# The synchronous tools drain the same jobs. During a portal load each
	# group can yield back to the cover before the next kind is built.
	var q := queue if queue != null else ViewBuildQueue.new()
	if actors != null:
		for sample: Array in actors.shots.guardians.warm_looks():
			w._look_proxy(sample[0], sample[1])
	for c in view_root.get_children():
		q.add_next_surface("warm_view", w._scan.bind(q, [[c, false, false]]))
	# Building a 32px badge samples its procedural shape 4,096 times.
	# Let the cover update between first uses and retain the actual textures.
	for status in StatusBadges.ORDER:
		q.add_next_surface("warm_badge", StatusBadges.icon_texture.bind(status))
	q.add_next_surface("warm_badge_draw", w._draw_badge)
	var spells: Array[MultiMesh] = []
	q.add_next_render("warm_spells", SpellCrests.prepare_samples.bind(spells))
	var pieces: Array = []
	q.add_next_render("warm_fragments", AstralFragments.prepare_samples.bind(pieces))
	q.add_next_surface("warm_spell_draw", w._draw_spells.bind(spells, pieces))
	var first: Array[Material] = []
	q.add_next("warm_first", _first_use.bind(q, ThemePalette.color(&"player_core"), first))
	q.add_next_surface("warm_first_draw", w._draw_materials.bind(first))
	Powers.queue_samples(q, w._queue_powers.bind(view_root, q))
	w._queue_enemies(q, actors)
	if not boss_kinds.is_empty():
		q.add_next("warm_boss", queue_bosses.bind(q, boss_kinds, prepared))
	if not boss_kinds.is_empty() or not prepared.is_empty():
		q.add_next_surface("warm_boss_attach", w._attach_bosses.bind(prepared))
	q.add_next_surface("warm_attach", w._attach.bind(view_root, camera, q))
	if queue == null:
		q.run_all()
	return w


func _attach(view_root: Node, camera: Camera3D, q: ViewBuildQueue) -> void:
	# Introduce the hidden material samples over multiple renders. Attaching
	# all the newly visible variants together made the first draw a single stall.
	var samples: Array[Node3D] = []
	for n in get_children():
		if n is Node3D and n.visible:
			samples.append(n)
			n.hide()
	q.add_next_graphics("warm_surfaces")
	for start in range(0, samples.size(), 24):
		q.add_next_paced("warm_draw", _reveal.bind(samples.slice(start, start + 24)))
	q.add_next_graphics("warm_specializations")
	q.add_next("warm_complete", set_process.bind(true))
	var host := view_root.get_parent() if view_root.is_inside_tree() else null
	if host != null and camera.is_inside_tree():
		host.add_child(self)
		global_transform = (
			camera.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * TINY), AT)
		)
	else:
		position = AT
		scale = Vector3.ONE * TINY
		camera.add_child(self)
	set_process(false)


func _reveal(samples: Array[Node3D]) -> void:
	for n in samples:
		n.show()


func _process(_delta: float) -> void:
	_waited += 1
	if is_instance_valid(_camera) and get_viewport().get_camera_3d() == _camera:
		_frames += 1
	if _frames > FRAMES or _waited > MAX_WAIT or not is_instance_valid(_camera):
		if power_proxies > 0 and _frames > FRAMES:
			Powers.mark_drawn()
		finished.emit()
		queue_free()


## Resume this subtree on a fresh job, preserving depth-first order and
## the proxy limit. A single stage can hold several thousand children.
func _scan(q: ViewBuildQueue, stack: Array) -> void:
	var deadline := Time.get_ticks_usec() + SCAN_US
	while not stack.is_empty() and hidden_proxies < MAX_PROXIES:
		var row: Array = stack.pop_back()
		if row.size() == 2:
			_look_proxy(row[0], row[1])
		else:
			_from_view(row[0], row[1], row[2], stack)
		if Time.get_ticks_usec() >= deadline:
			if not stack.is_empty():
				q.add_next_surface("warm_view", _scan.bind(q, stack))
			return


## The view's pieces not drawn now (`hidden`: under a hidden node; a MultiMesh showing no instance), and every piece
## under a WARM_META node (`warm`).
func _from_view(n: Node, hidden: bool, warm: bool, stack: Array) -> void:
	if hidden_proxies >= MAX_PROXIES or n == self or n.has_meta(SKIP_META):
		return
	var off := hidden or (n is Node3D and not (n as Node3D).visible)
	var all := warm or n.has_meta(WARM_META)
	if n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm != null and mm.mesh != null and (off or _shown(mm) == 0):
			_multimesh_proxy(mm, mmi.material_override)
	elif n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null and (all or (off and _custom_shaded(mi))):
			_mesh_proxy(mi)
	elif n is CPUParticles3D and all:  # A MagicArea's sparks (EliteViews' pooled sigil)
		var cp := n as CPUParticles3D
		if cp.mesh != null:
			_particles_proxy(cp)
	# Reverse push so children, idle pieces, then material swaps are drawn
	# in their authored order, including internal children of WARM_META.
	if n.has_method(&"warm_looks"):
		var looks: Array = n.call(&"warm_looks")
		for i in range(looks.size() - 1, -1, -1):
			stack.append(looks[i])
	if n.has_method(&"idle_pieces"):
		var idle: Array = n.call(&"idle_pieces")
		for i in range(idle.size() - 1, -1, -1):
			stack.append([idle[i], true, all])
	var children := n.get_children(all)
	for i in range(children.size() - 1, -1, -1):
		stack.append([children[i], off, all])


## Whether a hidden piece draws with an effect's own shader (a ShaderMaterial: the ones made and compiled on first
## use). The models' StandardMaterial3D pieces (a boss's, the shop's) are left out: their few shader variants are
## drawn by the floor already.
static func _custom_shaded(mi: MeshInstance3D) -> bool:
	if mi.material_override != null:
		return mi.material_override is ShaderMaterial
	for k in mi.get_surface_override_material_count():
		if mi.get_surface_override_material(k) is ShaderMaterial:
			return true
	return false


static func _shown(mm: MultiMesh) -> int:
	return mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count


func _mesh_proxy(mi: MeshInstance3D) -> void:
	var key := "m/%d/%d" % [mi.mesh.get_instance_id(), _material_id(mi)]
	if _seen.has(key):
		return
	_seen[key] = true
	var p := MeshInstance3D.new()
	p.mesh = mi.mesh
	p.material_override = mi.material_override
	for k in mi.get_surface_override_material_count():
		p.set_surface_override_material(k, mi.get_surface_override_material(k))
	_add(p)
	hidden_proxies += 1


func _look_proxy(mesh: Mesh, mat: Material) -> void:
	if mesh == null or mat == null or hidden_proxies >= MAX_PROXIES:
		return
	var key := "l/%d/%d" % [mesh.get_instance_id(), mat.get_instance_id()]
	if _seen.has(key):
		return
	_seen[key] = true
	var p := MeshInstance3D.new()
	p.mesh = mesh
	p.material_override = mat
	_add(p)
	hidden_proxies += 1
	look_proxies += 1


func _particles_proxy(cp: CPUParticles3D) -> void:
	var mat := cp.material_override
	var key := "p/%d/%d" % [cp.mesh.get_instance_id(), mat.get_instance_id() if mat != null else 0]
	if _seen.has(key):
		return
	_seen[key] = true
	var p := MeshInstance3D.new()
	p.mesh = cp.mesh
	p.material_override = mat
	_add(p)
	hidden_proxies += 1


func _multimesh_proxy(src: MultiMesh, mat: Material) -> void:
	var key := (
		"mm/%d/%d/%d/%d/%d"
		% [
			src.mesh.get_instance_id(),
			mat.get_instance_id() if mat != null else 0,
			src.transform_format,
			int(src.use_colors),
			int(src.use_custom_data),
		]
	)
	if _seen.has(key):
		return
	_seen[key] = true
	var mm := MultiMesh.new()
	mm.transform_format = src.transform_format
	mm.use_colors = src.use_colors
	mm.use_custom_data = src.use_custom_data
	mm.mesh = src.mesh
	mm.instance_count = 1
	var p := MultiMeshInstance3D.new()
	p.multimesh = mm
	p.material_override = mat
	_add(p)
	hidden_proxies += 1


static func _material_id(mi: MeshInstance3D) -> int:
	if mi.material_override != null:
		return mi.material_override.get_instance_id()
	var h := 0
	for k in mi.get_surface_override_material_count():
		var m := mi.get_surface_override_material(k)
		h = hash([h, m.get_instance_id() if m != null else 0])
	return h


## The materials the views make only on first use (one each: the shader and its pipeline are what compile).
static func _first_use(q: ViewBuildQueue, hero: Color, out: Array[Material]) -> void:
	var mats: Array[Material] = [
		EliteBar.bar_material(),
		preload("heroes/combat_cloth.gd").sample(),
		# Prepare the noise texture, ribbon shader and first hostile dart before
		# play. The slot budget and the actual material tint stay per cast.
		BladePack.trail_material(),
		_bare(FxTextures.shader(BombView.RING_SHADER)),
		_bare(FxTextures.shader(RegionalShot.TRAIL)),
		HeroPulseViews.core_material(hero, 1.0),
		HeroPulseViews.glow_material(hero),
		HeroPulseViews.trail_material(hero),
		_bare(BossStrikeLooks.mark_shader()),
		_bare(FireballShaders.core(true)),
		_bare(FireballShaders.core(false)),
		_bare(FireballShaders.edge()),
		_bare(FireballShaders.trail(true)),
		_bare(FireballShaders.trail(false)),
		FxTextures.flare_material(hero, Color.WHITE, 0),
		FxTextures.sigil_material(hero, 0),
	]
	mats.append_array(HeroPulseViews.SeekerBolt.materials(false, HeroPulseViews.colors(hero), 1.0))
	out.append_array(mats)
	if _primed_first:
		_request(mats)
		return
	for start in range(0, mats.size(), 3):
		q.add_next_draw("warm_programs", _request.bind(mats.slice(start, start + 3)))
	q.add_next_graphics("warm_first_programs")


static func _request(mats: Array[Material]) -> void:
	for material in mats:
		if material != null:
			material.get_rid()


## Let first-use power surfaces reach the renderer in their own batch. The
## normal warmup still owns the hidden pools, actors and prepared bosses.
func _queue_powers(view_root: Node, q: ViewBuildQueue) -> void:
	if q.steps == 0 or not ViewBuildQueue.PipelinePace.supported():
		_draw_powers()
		return
	_draw_power_pass(view_root, q)


func _draw_power_pass(view_root: Node, q: ViewBuildQueue) -> void:
	var effects := _layer(&"PowerWarmup", _camera)
	effects._draw_powers()
	effects._attach(view_root, _camera, q)


func _draw_powers() -> void:
	for sample in Powers.samples():
		_add(sample)
		power_proxies += 1


func _draw_spells(samples: Array[MultiMesh], pieces: Array) -> void:
	for batch in samples:
		var p := MultiMeshInstance3D.new()
		p.multimesh = batch
		_add(p)
	for pair: Array in pieces:
		var p := MultiMeshInstance3D.new()
		p.multimesh = pair[0]
		p.material_override = pair[1]
		_add(p)


func _draw_materials(mats: Array[Material]) -> void:
	for m in mats:
		if m == null:  # an effect sheet not installed: that effect draws its fallback
			continue
		var p := MeshInstance3D.new()
		p.mesh = _quad
		p.material_override = m
		_add(p)
		lazy_proxies += 1
	_primed_first = true


static func _bare(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	return m


## Snapshot the floor's actual look after setup and before the first sync.
## Avatar setup and release stay on the main thread, one enemy kind per job.
## A retained batch owns the captured arrays until the last worker completes.
static func queue_actor_bakes(q: ViewBuildQueue, actors: ActorViews) -> void:
	if actors == null or not RenderSwitches.SHADER_WARMUP:
		return
	# Assemble before first_sync, which may restore an equipped build on Continue.
	Powers.queue_parts(q)
	var batch := ActorBakes.new(
		actors.enemy_tint, actors.outline_color, ActorViews.role_glow_energy
	)
	batch.queue_capture(q, HORDE_KINDS, ViewPrefs.enemy_vat)
	q.add_next("capture_surfaces", batch.read.bind(q))
	# A bound method does not retain its RefCounted target. This last job
	# owns the batch until all preceding capture jobs have handed it over.
	q.add_next("queue_actor_bakes", func() -> void: batch.queue_bake(q))


func _queue_enemies(q: ViewBuildQueue, actors: ActorViews) -> void:
	if actors == null:
		return
	for kind: int in EliteAvatar.HEIGHTS:
		q.add_next(
			"warm_elites",
			actors.elites.prepare_kind.bind(kind, actors.enemy_tint, ActorViews.role_glow_energy)
		)
	for kind in HORDE_KINDS:
		q.add_next_surface("warm_horde", _horde.bind(actors, kind))
	for kind in [WorldReader.KIND_CHARGER, WorldReader.KIND_HATCHLING]:
		q.add_next_surface("warm_charger", _charger.bind(actors, kind))
	if ViewPrefs.enemy_vat:
		for kind in VatCrowd.VARIANT_KINDS:
			if VatCrowd.supports(kind):
				q.add_next_surface("warm_variant", _variant.bind(actors, kind))
		for kind in SoloVat.KINDS:
			q.add_next_surface("warm_solo", _solo.bind(actors, kind))
	for job: Callable in [_needle, _elite, _warden, _caster, _drone, _lens]:
		q.add_next_surface("warm_rig", job)


func _horde(actors: ActorViews, kind: int) -> void:
	var h := HordeAvatar.new()
	h.enemy_tint = actors.enemy_tint
	h.role_glow = ActorViews.role_glow_energy
	h.setup(kind)
	VariantLooks.Outfit.mount(h, kind)
	h.set_process(false)
	add_child(h)
	RigMerge.merge(h, kind)  # The merged body draws on a skinned variant of its shaders
	enemies += 1
	if ViewPrefs.enemy_vat and VatCrowd.supports(kind):  # Its VAT body (and bake) too
		_solo(actors, kind)


func _charger(actors: ActorViews, kind: int) -> void:
	var c := HatchlingAvatar.avatar_of(kind)
	c.enemy_tint = actors.enemy_tint
	c.role_glow = ActorViews.role_glow_energy
	c.setup(kind)
	VariantLooks.Outfit.mount(c, kind)
	c.set_process(false)
	add_child(c)
	RigMerge.merge(c, kind)
	enemies += 1
	if ViewPrefs.enemy_vat and VatCrowd.supports(kind):  # Its VAT body (and bake) too
		_solo(actors, kind)


func _variant(actors: ActorViews, kind: int) -> void:
	actors._vat_crowd().prepare(
		kind,
		VariantLooks.cast(kind, actors.enemy_tint),
		ActorViews.role_glow_energy,
		actors.outline_color
	)


func _solo(actors: ActorViews, kind: int) -> void:
	if not CritterCrowd.takes(kind) and VatCrowd.supports(kind):
		_variant(actors, kind)
	add_child(
		VatCrowd.warm_proxy(
			kind, actors.enemy_tint, ActorViews.role_glow_energy, actors.outline_color
		)
	)


## Load the heavy model files independently. Build each detached scene on
## the main thread after its files are ready, in the floor's original order.
static func queue_bosses(
	q: ViewBuildQueue, kinds: PackedInt32Array, staged: Array[BossAvatar]
) -> void:
	for kind in kinds:
		if WorldReader.is_boss_kind(kind):
			var body := BossAvatars.of_kind(kind)
			q.add_next_render("boss_models", BossModels.get_model.bind(body.model_id()))
			q.add_next("boss_bodies", _setup_boss.bind(body, staged))


static func prepare_bosses(kinds: PackedInt32Array, staged: Array[BossAvatar]) -> void:
	for kind in kinds:
		if not WorldReader.is_boss_kind(kind):
			continue
		_setup_boss(BossAvatars.of_kind(kind), staged)


static func _setup_boss(b: BossAvatar, staged: Array[BossAvatar]) -> void:
	b.setup()
	# Loading can last many frames. Freeze the entire hierarchy, including
	# animation players, from its first entry until BossAvatars.take().
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.set_process(false)
	ShadowTrim.trim(b, ShadowTrim.BOSS_KEEP)
	staged.append(b)


func _attach_bosses(staged: Array[BossAvatar]) -> void:
	for body in staged:
		add_child(body)
		bosses += 1
	staged.clear()


## The other enemies' merged bodies (RigMerge) draw on the skinned variant of the standard material; one of
## each, built and merged as ActorViews does, so that variant is compiled behind the cover too.
func _needle() -> void:
	var needle := NeedleAvatar.new()
	needle.setup()
	_warm_rig(needle, WorldReader.KIND_NEEDLE)


func _draw_badge() -> void:
	var sample := Node3D.new()
	add_child(sample)
	# Exercise the common icon and stack label materials with the real glyphs.
	StatusBadges.new(sample, 0.0).update({&"burn": 12}, Vector3.RIGHT)


func _elite() -> void:
	# The outlined, depth-independent 3D name needs a glyph pipeline of its own.
	# Drawing the health material alone leaves that cost on the first arrival.
	var plate := EliteBar.new()
	plate.setup("Breaker")
	plate.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(plate)
	var elite := EliteAvatar.new()
	elite.setup(WorldReader.KIND_BREAKER)
	_warm_rig(elite, WorldReader.KIND_BREAKER)


func _warden() -> void:
	var warden := WardenAvatar.new()
	warden.setup()
	_warm_rig(warden, WorldReader.KIND_WARDEN)


func _caster() -> void:
	var caster := ArcCasterAvatar.new()
	caster.setup()
	_warm_rig(caster, WorldReader.KIND_ARC_CASTER)


func _drone() -> void:
	var drone := BombDroneAvatar.new()
	drone.setup()
	_warm_rig(drone, WorldReader.KIND_BOMB_DRONE)


func _lens() -> void:
	var lens := LensDroneAvatar.new()
	lens.setup()
	_warm_rig(lens, WorldReader.KIND_LENS_DRONE)


func _warm_rig(a: AvatarBase, kind: int) -> void:
	a.set_process(false)
	add_child(a)
	if not RigMerge.merge(a, kind).is_empty():
		rigs += 1


func _add(p: GeometryInstance3D) -> void:
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(p)
