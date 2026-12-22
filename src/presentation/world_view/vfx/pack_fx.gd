class_name PackFx
extends Node3D
## The one way the game
## spawns a pack effect. Each effect is a pooled scene (assets/BinbunVFX/...) named by a short id in
## data/vfx/pack_fx.tres (PackFxDefinition). Cosmetic only: it reads the sim through the caller's position and
## decides nothing (EI-03, EI-07).
## - spawn(id, pos, scale, colors): an idle instance (or a new one) is moved, recoloured, restarted and shown; it goes
##   back to its pool when its animation ends or after its life.
## - Caps per family (CAPS, I5), scaled by Effects density (ViewPrefs.effects_density, I9). Past a cap the family's
##   oldest live instance is reused.
## - Lights are off on every instance: a family that should glow asks VfxCore for its merged light.
## - Colours: the table's, or the caller's (`primary`, `secondary`, `tertiary`); an alpha of 0 keeps the scene's. A
##   beam scene's glow strength is its own unless the caller asks for an `emission` (a float) in the same dictionary.
## - Pause: while the sim holds (follow() sees no tick for HOLD_S), every live instance's speed_scale is 0.
## - warm(id): the id once, in front of the camera, for WARM_FRAMES frames, so its shaders compile before the first
##   fight. v0.10.0 VX-W: once a session (PackFxSessionWarm under a first launch's title; on a later launch the
##   first floor's load), never one spawn an id on every floor load; the effect scenes are kept for the session, so a
##   later floor reuses the compiled pipelines.

const ProjectileMeshBatch := preload(
	"res://src/presentation/world_view/vfx/projectile_mesh_batch.gd"
)

## Live instances per family at Effects density High (I5; starting values).
const CAPS := {
	&"hit": 24,
	&"impact": 12,
	&"explosion": 12,
	&"area": 16,
	&"beam": 8,
	&"cloud": 4,
	&"projectile": 96,
	&"status": 32,
	&"enemy_shot": 128,  # Hostile shots have their own cap, so hero bolts never starve them
	&"bolt": 48,  # Lightning strikes, chains and forks
	&"trail": 8,  # Blade swing ribbons
	&"mark": 48,  # Lasting floor marks
}
## The pack's particles live in world
## space, and Godot does not size a world-space particle by its node's scale, so a spark scaled to 0.1 still drew its
## flares and glows full size (the white starbursts at every bolt's end, the hits' flashes). Every effect that stands
## where it was spawned now has local particles (the node's scale sizes them); only the families that fly keep world
## space, for their trails (FireballViews and the forms size those by hand).
const WORLD_SPACE: Array[StringName] = [&"projectile", &"enemy_shot", &"trail"]
## The pack's particles live in
## world space, so a held effect moved further than JUMP_M in one frame (a key handed to another shot, a pooled
## instance taken over) would draw its old trail across the screen; settle() starts its particles again.
const JUMP_M := 1.5
## ViewPrefs.effects_density -> the factor on CAPS.
const DENSITY_FACTOR := {"low": 0.25, "medium": 0.55, "high": 1.0}
const DEFS_DIR := "res://data/vfx"
const WARM_FRAMES := 2
## Real seconds without a new sim tick before the effects hold (a pause); well over a frame at 30 fps.
const HOLD_S := 0.1
## A little past an effect's own length before it returns to its pool (s).
const LIFE_MARGIN_S := 0.1
const ANIM := &"main"
const WARM_AHEAD_M := 2.0
## v0.10.5 W3-S4 (owner F10, 2026-11-04: attack particles "remain visible for several seconds after impact ...
## approximately 0.2 seconds would feel more appropriate"): a player hit's scenes (the bolt and slash hits, the heavy
## impacts, the guard / weak / deflect sparks, the forms' crit, bounce and rune hits) ran their own 0.8-1.3 s (an
## animated scene's particles re-emitted for all of it, an impact's smoke lived 1.2 s). Now each plays whole within
## [seconds] (its scene sped up) and goes back to its pool once the draw time is [ticks] sim ticks past its spawn
## (follow() reads VfxCore.now, so it pauses and replays with the sim; no Timer). Starting values.
const SHORT := {
	&"vx1_hit_ember": [0.2, 15.0],
	&"vx1_hit_frost": [0.2, 15.0],
	&"vx1_hit_storm": [0.2, 15.0],
	&"vx1_hit_venom": [0.2, 15.0],
	&"vx1_hit_bleed": [0.2, 15.0],
	&"vx1_hit_plain": [0.2, 15.0],
	&"vx1_slash": [0.2, 15.0],
	&"vx1_guard": [0.2, 15.0],
	&"vx1_weak": [0.2, 15.0],
	&"vx1_deflect": [0.2, 15.0],
	&"vx1_impact_ember": [0.25, 18.0],
	&"vx1_impact_frost": [0.25, 18.0],
	&"vx1_impact_other": [0.25, 18.0],
	&"vx2_hit_rune": [0.2, 15.0],
	&"vx2_hit_bounce": [0.2, 15.0],
	&"vx2_hit_crit": [0.2, 15.0],
	# The meteor's landing burst and the star's hit sparkle
	&"p10l_meteor_land": [0.4, 27.0],
	&"p10l_star_hit": [0.2, 15.0],
	# The Wave's spray at its foot and the sparks at its ends: quick pops, many a second
	&"vx7_wave_spray": [0.3, 18.0],
	&"vx7_wave_spark": [0.2, 12.0],
}
## Families whose animated scenes play their particles once (left looping, an explosion's 0.5 s sparks fire again and
## again through its 1.2 s and it reads as two or three blasts).
const ONCE: Array[StringName] = [&"explosion", &"impact"]

## The pack scene's child nodes an id never shows (the meteor's landing drops vfx_impact_01's white-hot Core sphere,
## its smoke and its tall streaks; the pack's files stay as they are).
const HIDE := {
	# The stock shockwaves are two billboard hoops. Retain the blast itself,
	# flying cinders and dust, leaving the full silhouette to the impact.
	&"explosion_fire_a": ["Rings"],
	&"se_blast": ["Rings"],
	&"tw_burst": ["Rings"],
	&"p10l_meteor_land": ["Core", "Smoke", "Impact_Streaks2"],
	# The Siege Engine's rail keeps the blast's core; its outer sheath's crackling noise does not fit the flat floor.
	&"bx_rail": ["BeamPivot/BeamScalor/BeamOuter"],
}

## The light pillars and pulses drawn quieter than their scenes were made, to sit with the flat-shaded floor (the
## pack's files stay as they are): "glow" scales each material's emission_strength (less bloom, less additive),
## "height" squashes the scene on Y (a shorter column), "dark" darkens the body colours (secondary, tertiary) while
## the primary, the bright edge, stays: a pulse reads as a darker floor wave with a thin bright edge.
const LOOK := {
	&"bx_pillar_light": {"glow": 0.3, "height": 0.45, "dark": 0.35},
	&"tw_portal_exit": {"glow": 0.3, "height": 0.45, "dark": 0.35},
	&"bx_pulse_light": {"glow": 0.3, "dark": 0.6},
}

## The meta set_glow keeps its factor in.
const GLOW_K := &"glow_k"

const NO_PARTS := []

## The children spawn()'s `hide` may switch off (and back on for the next user of a pooled instance).
## Also an impact's white Core puff and its Ground_Impact disc (Blood Thorns' eruptions keep the sparks), and a beam's
## ball where it strikes (BeamEndPivot: a held beam's caller hides it, BossPackHold.no_end_ball).
const HIDE_PER_SPAWN: Array[String] = ["Smoke", "Core", "Ground_Impact", "BeamEndPivot"]
## How long a released instance rests in the tree before it is parked outside it, and how many of one id may rest.
const REST_MS := 1000
const REST_PER_ID := 4
## The resting instances are looked over this often (msec), not every frame.
const REST_CHECK_MS := 100
## At most this many effect scenes are read at once (pump_requests): the loader's low-priority threads, 2 of the
## pool's 4 (project.godot low_priority_thread_ratio 0.5; at 0.3 there was one, and the reads went one by one).
const IN_FLIGHT := 2

static var batch_projectiles := true

static var _shared: PackFxDefinition
## How floor loads warm the pack (VX-W): &"menu" (PackFxSessionWarm warms under a first launch's title, or only reads
## the scenes behind a later launch's menu; a load warms what is left), &"session" (the first load warms everything,
## later loads nothing), &"load" (every load warms every id: VX0), &"none". The probes set it
## (scripts/checks/load_probe.gd --warm=).
static var warm_mode := &"menu"
static var _scenes := {}  # scene path -> PackedScene, kept for the session
static var _requested := {}  # scene path -> true, awaiting collection from the loader
static var _queued := {}  # scene path -> true, waiting for pump_requests() to ask the loader threads
static var _background_reads := false
static var _warmed := {}  # id -> true, once warm() ran it this session
## Id -> the most instances of it live at once this session (PackPrefill sizes a floor's pools by it).
static var _peak := {}

## The camera the warm-up places the effects in front of (WorldViewRoot sets it).
var camera: Camera3D = null
var spawned := 0
var reused := 0
## Family -> how many effects of it spawn() has played so far (tests count what one event plays).
var spawned_in := {}

var _def: PackFxDefinition
## id -> Array[Node3D]. v0.10.5 PC (owner PERF_PLAYLOG_2: the filled pools put ~2,300 idle nodes in the tree, paid
## for every frame): an idle instance waits outside the scene tree (kept here, freed with the pack) and joins it again
## when spawned.
var _idle := {}
## Released instances still in the tree, hidden: node -> the msec of its release. Hits and statuses spawn many times a
## second; an instance taken out of the tree at its release and put back at its next spawn paid both moves (its every
## child leaves and joins the renderer), so the last few of an id rest in the tree for REST_MS first.
var _resting := {}
var _rest_check_ms := 0
## Held projectiles and persistent status effects have no countdown.
var _timed: Array[Dictionary] = []
var _short: Array[Dictionary] = []
var _live: Array[Dictionary] = []  # oldest first: {node, id, family, left}
var _info := {}  # Node3D -> {anim, colors, speed, life, lights}
var _live_n := {}  # id -> its live instances
var _batches := {}  # effect id -> ProjectileMeshBatch

## The live instances by instance id, and how many each family has live, kept with _live, so is_live
## and has_room (every held effect asks them every frame) read one key instead of walking every live effect.
var _live_ids := {}  # instance id -> the same entry as in the ordered _live list
var _family_n := {}
var _held := false
var _first_instances := {}  # detached first-use scenes handed over by PackPrefill
var _warm_nodes: Array[Dictionary] = []  # {node, left: frames}
var _last_tick := -1
var _tick_at_ms := 0
var _now := 0.0  # the draw time (sim ticks) of the last follow()


func _init(def: PackFxDefinition = null) -> void:
	_def = def if def != null else shared_def()


## The table in data/vfx (discovered through ContentScanner), or null without it. every PackFxDefinition
## there joins one table (each VX step ships its own file, data/vfx/pack_fx_<step>.tres), in path order.
static func shared_def() -> PackFxDefinition:
	if _shared == null:
		var paths := Array(ContentScanner.scan(DEFS_DIR))
		paths.sort()
		for path: String in paths:
			var d := load(path) as PackFxDefinition
			if d == null:
				continue
			if _shared == null:
				_shared = d.duplicate(true) as PackFxDefinition
			else:
				_shared.append_rows(d)
	return _shared


## True when the table is there.
static func available() -> bool:
	return shared_def() != null


func has_id(effect_id: StringName) -> bool:
	return _def != null and _def.row(effect_id) >= 0


## The live cap of `family` at the current Effects density, at least 1.
func cap_for(family: StringName) -> int:
	var f: float = DENSITY_FACTOR.get(ViewPrefs.effects_density, 1.0)
	return maxi(1, ceili(float(CAPS.get(family, 8)) * f))


func live_count(family: StringName = &"") -> int:
	if family == &"":
		return _live.size()
	return int(_family_n.get(family, 0))


## The instances of `effect_id` the pool holds (live or idle).
func pooled(effect_id: StringName) -> int:
	var n: int = (_idle.get(effect_id, []) as Array).size()
	for e in _live:
		if e["id"] == effect_id:
			n += 1
	return n


## Plays effect `effect_id` at world position `pos`, `scale` times the table's scale; `colors` may hold `primary`,
## `secondary` and `tertiary`. Returns the instance (null for an unknown id). `life` -1 is the scene's own
## length; 0 keeps it until the caller's release() (a bolt, a zone, a status that follows something); above 0, seconds.
## `speed` plays the scene that many times faster (a Blink's flash pops in a fraction of its length).
func spawn(
	effect_id: StringName,
	pos: Vector3,
	scale := 1.0,
	colors := {},
	life := -1.0,
	speed := 1.0,
	hide: Array = NO_PARTS
) -> Node3D:
	var k := _def.row(effect_id) if _def != null else -1
	if k < 0:
		return null
	var family := _def.families[k]
	while live_count(family) >= cap_for(family):
		_release(_oldest(family)["node"])
		reused += 1
	var node := _take(effect_id, _def.scenes[k])
	if node == null:
		return null
	var info: Dictionary = _info[node]
	set_glow(node, 1.0)  # (a pooled instance a caller quietened comes back at its scene's strength)
	for hidden: String in HIDE.get(effect_id, NO_PARTS):
		var child := node.get_node_or_null(hidden) as Node3D
		if child != null:
			child.visible = false
	# A spawn's own `hide` (the Mortar Grid's shell drops the explosion's Smoke); a pooled instance shows
	# the children it is not hiding again, so one strike's choice never leaks into the next.
	for part: String in HIDE_PER_SPAWN:
		if HIDE.get(effect_id, NO_PARTS).has(part):
			continue
		var part_node: Node3D = info["parts"].get(part)
		if part_node != null:
			part_node.visible = not hide.has(part)
	node.scale = Vector3.ONE * scale * _def.scales[k]
	var look: Dictionary = LOOK.get(effect_id, {})
	node.scale.y *= float(look.get("height", 1.0))
	if look.has("glow") and not info.has("quiet"):  # once per instance: its materials are its own
		_quiet(node, float(look["glow"]))
		info["quiet"] = true
	if node.is_inside_tree():
		node.global_position = pos
	else:
		node.position = pos
	_colour(node, info, colors, k, float(look.get("dark", 0.0)))
	# v0.10.0 lead (VX2-VX5's findings): a held effect keeps emitting and looping until release(); a timed one runs
	# its scene's one pass (an animation-less scene's particles fire once).
	var short: Array = SHORT.get(effect_id, NO_PARTS) if life != 0.0 else NO_PARTS
	for p: GPUParticles3D in info["particles"]:
		p.one_shot = (
			life != 0.0 and (info["anim"] == null or not short.is_empty() or ONCE.has(family))
		)
		p.local_coords = not WORLD_SPACE.has(family)
	var left := float(info["life"]) / speed if life < 0.0 else (INF if life == 0.0 else life)
	var entry := {"node": node, "id": effect_id, "family": family, "left": left}
	if not short.is_empty():  # W3-S4: the whole scene within short[0] s, gone short[1] ticks on
		var s: float = short[0]
		speed = maxf(speed, float(info["life"]) / s)
		entry["left"] = minf(left, s + LIFE_MARGIN_S)
		entry["until"] = _now + float(short[1])
	info["mul"] = speed
	_restart(node, info, life == 0.0)
	_live.append(entry)
	if not is_inf(float(entry["left"])):
		_timed.append(entry)
	if entry.has("until"):
		_short.append(entry)
	entry["iid"] = node.get_instance_id()
	_live_ids[entry["iid"]] = entry
	_family_n[family] = int(_family_n.get(family, 0)) + 1
	var n_live := int(_live_n.get(effect_id, 0)) + 1
	_live_n[effect_id] = n_live
	if n_live > int(_peak.get(effect_id, 0)):
		_peak[effect_id] = n_live
	spawned += 1
	spawned_in[family] = int(spawned_in.get(family, 0)) + 1
	return node


## Every id in the table once (warm()), all in one call.
func warm_all() -> void:
	for id in warm_ids():
		warm(id)


## The ids warm_all() plays (a loading queue can warm them one a frame: warm(id)).
func warm_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if _def != null:
		out.append_array(_def.ids)
	return out


## The ids a floor load still has to warm (VX-W): all of them, none, or the ones this session has not warmed.
func pending_warm_ids() -> Array[StringName]:
	if warm_mode == &"none":
		return []
	var out: Array[StringName] = []
	for id in warm_ids():
		if warm_mode == &"load" or not _warmed.has(id):
			out.append(id)
	return out


## One id in front of the camera, hidden only by the loading cover (the shaders and pipelines really compile);
## WARM_FRAMES frames later it goes back to its pool.
func warm(effect_id: StringName, mark_drawn := true) -> void:
	var n := spawn(effect_id, _focus())
	if mark_drawn:
		_warmed[effect_id] = true
	if n != null:
		_warm_nodes.append({"node": n, "left": WARM_FRAMES})


## Called once a frame with the draw time in ticks (VfxLayer.begin): a tick that has not moved for HOLD_S is a pause.
func follow(now: float) -> void:
	var tick := floori(now)
	var ms := Time.get_ticks_msec()
	if tick != _last_tick:
		_last_tick = tick
		_tick_at_ms = ms
	set_held(float(ms - _tick_at_ms) / 1000.0 > HOLD_S)
	_expire(now)


## The draw time is `now` (sim ticks): the SHORT effects whose ticks are up go back to their pool.
func _expire(now: float) -> void:
	_now = now
	var done: Array[Node3D] = []
	for e in _short:
		# (a draw time far before it: a new floor's world, its ticks started again)
		if now >= float(e["until"]) or now < float(e["until"]) - 120.0:
			done.append(e["node"])
	for n in done:
		_release(n)


## Pause: live instances stop (speed_scale 0) while held and run again after.
func set_held(on: bool) -> void:
	if on == _held:
		return
	_held = on
	for batch: ProjectileMeshBatch in _batches.values():
		batch.pause(on)
	for e in _live:
		_set_speed(e["node"], 0.0 if on else _speed_of(_info[e["node"]]))


func is_held() -> bool:
	return _held


## Ends the effects whose life is over (called by _process; tests call it with a time).
func advance(delta: float) -> void:
	if _held:
		return
	var done: Array[Node3D] = []
	for e in _timed:
		e["left"] = float(e["left"]) - delta
		if float(e["left"]) <= 0.0:
			done.append(e["node"])
	for n in done:
		_release(n)


func _process(delta: float) -> void:
	var frame_start := PerfMarks.start()
	advance(delta)
	_park_rested()
	var keep: Array[Dictionary] = []
	for w in _warm_nodes:
		w["left"] = int(w["left"]) - 1
		if int(w["left"]) <= 0:
			_release(w["node"])
		else:
			keep.append(w)
	_warm_nodes = keep
	PerfMarks.add(&"process.pack", frame_start)


# --- Pools ------------------------------------------------------------------------------------------------------
func _oldest(family: StringName) -> Dictionary:
	for e in _live:
		if e["family"] == family:
			return e
	return {}


## PERF_PLAYLOG_1: a floor's first fireballs cost 47-53 ms of script, each new shot instancing its scene:
## fills `effect_id`'s pool to `n` idle instances now (a floor's load, behind the cover), so the floor's first `n`
## spawns take them instead of instancing mid-fight. Returns the instances it made (hidden, idle).
func prefill(effect_id: StringName, n: int) -> Array[Node3D]:
	var made: Array[Node3D] = []
	var k := _def.row(effect_id) if _def != null else -1
	if k < 0:
		return made
	var idle: Array = _idle.get(effect_id, [])
	_idle[effect_id] = idle
	while idle.size() < n:
		var node := _make(_def.scenes[k])
		if node == null:
			break
		_park(node)
		idle.append(node)
		made.append(node)
	return made


## The idle instances waiting outside the tree (tests, scripts/checks/pool_node_count.gd).
func idle_outside() -> int:
	return idle_detached().size()


## Those instances (WorldViewRoot.idle_pool_nodes). Not named idle_pieces: ShaderWarmup would walk them, and
## the pack's own warm-up (WorldViewRoot._queue_pack_warmup) draws them.
func idle_detached() -> Array[Node]:
	var out: Array[Node] = []
	for id: StringName in _idle:
		for node: Variant in _idle[id]:
			if is_instance_valid(node) and (node as Node).get_parent() == null:
				out.append(node)
	return out


## An idle instance leaves the tree (it was made in it: its scripts are ready, its parts built).
func _park(node: Node3D) -> void:
	if node.get_parent() == self:
		remove_child(node)


func _parked_batches() -> Array[Node]:
	var out: Array[Node] = []
	for batch: Variant in _batches.values():
		if is_instance_valid(batch) and (batch as Node).get_parent() == null:
			out.append(batch)
	return out


## Transfer detached effects to the same paced teardown as the rest of the
## old floor. Instances in the tree are already reachable through the parent.
func _release_idle() -> Array[Node]:
	var out := idle_detached()
	out.append_array(_parked_batches())
	out.append_array(_first_instances.values())
	_first_instances.clear()
	_idle.clear()
	_batches.clear()
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:  # the idle instances outside the tree go with the pack
		for node in _release_idle():
			node.free()


## An idle instance of `effect_id`, or a new one.
func _take(effect_id: StringName, scene_path: String) -> Node3D:
	var idle: Array = _idle.get(effect_id, [])
	if not idle.is_empty():
		var node: Node3D = idle.pop_back()
		_resting.erase(node)
		if node.get_parent() == null:
			add_child(node)  # Back in the tree
		return node
	return _make(scene_path)


## A new instance of the scene at `scene_path`: hidden, in the tree, its materials its own (null: no scene).
func _make(scene_path: String) -> Node3D:
	var scene := _scene(scene_path)
	if scene == null:
		return null
	var node: Node3D = _first_instances.get(scene_path)
	if node != null:
		_first_instances.erase(scene_path)
	else:
		node = scene.instantiate() as Node3D
	if node == null:
		return null
	# The controller would play and loop by itself on entering the tree; this pool plays it on spawn.
	if "autoplay" in node:
		node.set("autoplay", false)
	var info := {"anim": null, "colors": {}, "speed": 1.0, "life": 1.0, "lights": []}
	for key in [&"primary_color", &"secondary_color", &"tertiary_color"]:
		if key in node:
			(info["colors"] as Dictionary)[key] = node.get(key)
	if "emission" in node:  # a beam's own glow strength, which a caller may lower per spawn
		info["emission"] = float(node.get("emission"))
	if "speed_scale" in node:
		info["speed"] = float(node.get("speed_scale"))
	node.visible = false
	_own_materials(node)
	node.set_meta(&"pack_local", true)  # PackHold.localize need not duplicate them again.
	var anim := node.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim != null:
		anim.autoplay = ""  # (before the tree: the scene's RESET would play on entering it)
	add_child(node)
	# The scene hierarchy stays fixed across every lease.
	info["particles"] = _particles(node)
	var parts := {}
	for part in HIDE_PER_SPAWN:
		var child := node.get_node_or_null(part) as Node3D
		if child != null:
			parts[part] = child
	info["parts"] = parts
	var longest := 0.0
	if anim != null:
		anim.stop()
		anim.animation_finished.connect(_on_anim_done.bind(node))
		info["anim"] = anim
		if anim.has_animation(ANIM):
			longest = anim.get_animation(ANIM).length
			info["later"] = _started_later(anim.get_animation(ANIM))
			info["constant"] = _constant_pose(anim.get_animation(ANIM))
	for p: GPUParticles3D in info["particles"]:
		if anim == null:
			p.one_shot = true
			longest = maxf(longest, p.lifetime * 2.0)
		else:
			longest = maxf(longest, p.lifetime)
	info["life"] = maxf(longest, 0.2) + LIFE_MARGIN_S
	_unlight(node, info)
	_info[node] = info
	return node


## No light of its own, whatever the scene had.
func _unlight(node: Node3D, info: Dictionary) -> void:
	if "light_enable" in node:
		node.set("light_enable", false)
	var found: Array[Node] = node.find_children("*", "Light3D", true, false)
	for l in found:
		(l as Light3D).visible = false
	info["lights"] = found


## Sets how strongly instance `node` glows (`k` times its scene's emission_strength; a caller that wants a held effect
## quieter than it was made, as the hero's own lasting spells). Its materials are its own, so no other instance
## changes, and the next spawn() of it from the pool starts at its scene's strength again. The factor is kept on the
## node (meta GLOW_K).
static func set_glow(node: Node3D, k: float) -> void:
	if node == null or k <= 0.0:
		return
	var was := float(node.get_meta(GLOW_K, 1.0))
	if is_equal_approx(was, k):
		return
	_quiet(node, k / was)
	node.set_meta(GLOW_K, k)


## Scales the emission_strength of every material of `node`'s own (LOOK's "glow").
static func _quiet(node: Node, k: float) -> void:
	if node is GeometryInstance3D:
		var m := (node as GeometryInstance3D).material_override as ShaderMaterial
		if m != null and m.get_shader_parameter("emission_strength") != null:
			var e := float(m.get_shader_parameter("emission_strength"))
			m.set_shader_parameter("emission_strength", e * k)
	for c in node.get_children():
		_quiet(c, k)


## `dark` darkens the body colours (secondary, tertiary) by that much; the primary stays (LOOK's "dark").
func _colour(node: Node3D, info: Dictionary, colors: Dictionary, row: int, dark := 0.0) -> void:
	var from_table := {
		&"primary_color": _def.primary[row],
		&"secondary_color": _def.secondary[row],
		&"tertiary_color": _def.tertiary[row],
	}
	var asked := {
		&"primary_color": &"primary",
		&"secondary_color": &"secondary",
		&"tertiary_color": &"tertiary",
	}
	for key: StringName in from_table:
		if not key in node:
			continue
		var c: Color = (info["colors"] as Dictionary).get(key, Color.WHITE)  # the scene's own
		var t: Color = from_table[key]
		if t.a > 0.0:
			c = t
		if colors.has(asked[key]):
			c = colors[asked[key]]
		if dark > 0.0 and key != &"primary_color":
			c = Color(c.darkened(dark), c.a)
		# The controller's setter writes every material of the instance (its own copies): a pooled instance
		# spawned again in the colour it holds needs none of it
		if node.get(key) != c:
			node.set(key, c)
	if info.has("emission"):
		var em := float(colors.get(&"emission", info["emission"]))
		if float(node.get("emission")) != em:
			node.set("emission", em)


## The emitters (child name -> true) whose `emitting` the scene's animation first turns on after its start (an
## explosion's smoke a beat after its core): the animation fires them, so a spawn leaves them off until then.
static func _started_later(a: Animation) -> Dictionary:
	var out := {}
	for t in a.get_track_count():
		var path := a.track_get_path(t)
		if (
			a.track_get_type(t) != Animation.TYPE_VALUE
			or path.get_concatenated_subnames() != "emitting"
		):
			continue
		for k in a.track_get_key_count(t):
			if bool(a.track_get_key_value(t, k)):
				if a.track_get_key_time(t, k) > 0.0:
					out[String(path.get_concatenated_names())] = true
				break
	return out


## _unlight always disables the scene light, including its animated
## intensity. Keep the player for delayed emitters, moving geometry and fades.
static func _constant_pose(a: Animation) -> bool:
	if a.get_track_count() == 0:
		return false
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_VALUE:
			return false
		var path := String(a.track_get_path(i))
		if path == "Light:light_multiplier":
			continue
		if not path.ends_with(":material_override:shader_parameter/alpha_multiplier"):
			return false
		if a.track_get_key_count(i) != 1 or a.track_get_key_time(i, 0) != 0.0:
			return false
	return true


func _restart(node: Node3D, info: Dictionary, held: bool) -> void:
	node.visible = true
	_set_speed(node, 0.0 if _held else _speed_of(info))
	var later: Dictionary = info.get("later", {})
	for p: GPUParticles3D in info["particles"]:
		if later.has(String(p.name)):  # its scene starts it later; restarting it now too fired it twice
			p.emitting = false
		else:
			p.restart()
	var anim := info["anim"] as AnimationPlayer
	if anim != null and anim.has_animation(ANIM):
		anim.play(ANIM)
		if held and info["constant"]:
			# Shaders still run on TIME. The controller would write the same values every frame.
			anim.seek(0.0, true)
			anim.pause()
		else:
			anim.seek(0.0)


## The scene's own speed times the spawn's.
static func _speed_of(info: Dictionary) -> float:
	return float(info["speed"]) * float(info.get("mul", 1.0))


func _set_speed(node: Node3D, speed: float) -> void:
	if "speed_scale" in node:
		node.set("speed_scale", speed)


func _particles(node: Node3D) -> Array[GPUParticles3D]:
	var out: Array[GPUParticles3D] = []
	for c in node.get_children():
		if c is GPUParticles3D:
			out.append(c as GPUParticles3D)
	return out


func _on_anim_done(anim_name: StringName, node: Node3D) -> void:
	if anim_name != ANIM:
		return
	var entry: Dictionary = _live_ids.get(node.get_instance_id(), {})
	if is_inf(float(entry.get("left", 0.0))):
		(_info[node]["anim"] as AnimationPlayer).play(ANIM)
		return
	_release(node, true)  # (out of the tree after the player's signal, not inside it)


## v0.10.0 lead (VX3's finding): the instances of one scene share its ShaderMaterials, so a recolour of one would
## recolour them all. Each new instance takes its own copies of its pieces' material_override (the VFXController sets
## its colours there, and the AnimationPlayer animates them through the node, so the tracks still reach the copies).
func _own_materials(node: Node) -> void:
	if node is GeometryInstance3D:
		var g := node as GeometryInstance3D
		if g.material_override != null:
			g.material_override = g.material_override.duplicate()
	for c in node.get_children():
		_own_materials(c)


## A held effect moved further than JUMP_M in one frame starts its particles again (the holds call it
## after each move).
static func settle(node: Node3D, was: Vector3, now_at: Vector3) -> void:
	if was.distance_to(now_at) <= JUMP_M:
		return
	for c in node.get_children():
		if c is GPUParticles3D:
			(c as GPUParticles3D).restart()


## v0.10.0 lead: `node` is playing (not back in its pool, not taken over past a cap).
func is_live(node: Node3D) -> bool:
	return node != null and _live_ids.has(node.get_instance_id())


## Give the batch the exact pose and material it will see on first use.
## Keep the prefilled instance parked and never evict a live shot to warm one.
func _prime_projectile(id: StringName, sample: Node3D, colors: Dictionary, hide: Array) -> void:
	if _batches.has(id) or not _info[sample].get("constant", false):
		return
	if not has_room(_def.families[_def.row(id)]):
		return
	var node := spawn(id, Vector3.ZERO, 1.0, colors, 0.0)
	if node == null:
		return
	for part: String in hide:
		var child := node.get_node_or_null(part) as Node3D
		if child != null:
			child.visible = false
	group_projectile(node, colors)
	release(node)
	_resting.erase(node)
	_park(node)
	if _batches.has(id):
		_park(_batches[id])


## Called once per projectile after its look and trail length are set.
static func group_projectile(node: Node3D, colors: Dictionary) -> void:
	if not batch_projectiles:
		return
	var pack := node.get_parent() as PackFx
	if pack == null or not pack._info[node].get("constant", false):
		return
	var entry: Dictionary = pack._live_ids[node.get_instance_id()]
	var id: StringName = entry["id"]
	var batch: ProjectileMeshBatch = pack._batches.get(id)
	if batch != null and batch.get_parent() == null:
		pack.add_child(batch)
	if batch != null and batch.members.is_empty() and not batch.matches(colors):
		batch.queue_free()
		batch = null
	if batch == null:
		batch = ProjectileMeshBatch.new()
		pack.add_child(batch)
		pack._batches[id] = batch
	var capacity: int = CAPS.get(entry["family"], 8)
	if batch.attach(node, colors, capacity, _speed_of(pack._info[node])):
		entry["batch"] = batch


## The family has a free slot (a caller with a fallback look draws that instead of reusing the oldest).
func has_room(family: StringName) -> bool:
	return live_count(family) < cap_for(family)


## The caller is done with `node` (a bolt ended, a zone or a status went): back to its pool.
func release(node: Node3D) -> void:
	if node != null:
		_release(node)


## Back to the pool, hidden.
func _release(node: Node3D, later := false) -> void:
	var iid := node.get_instance_id()
	if not _live_ids.has(iid):
		return
	var entry: Dictionary = _live_ids[iid]
	if entry.has("batch"):
		(entry["batch"] as ProjectileMeshBatch).detach(node)
	var id: StringName = entry["id"]
	var fam: StringName = entry["family"]
	_live_ids.erase(iid)
	if not is_inf(float(entry["left"])):
		_timed.erase(entry)
	if entry.has("until"):
		_short.erase(entry)
	_live.erase(entry)  # Native ordered removal preserves eviction order.
	_family_n[fam] = int(_family_n.get(fam, 1)) - 1
	_live_n[id] = int(_live_n.get(id, 1)) - 1
	node.visible = false
	var anim := (_info[node] as Dictionary)["anim"] as AnimationPlayer
	if anim != null:
		anim.stop()
	for p: GPUParticles3D in _info[node]["particles"]:
		p.emitting = false
	if not _idle.has(id):
		_idle[id] = []
	(_idle[id] as Array).append(node)
	if node.get_parent() == self and _resting_of(id) < REST_PER_ID:
		_resting[node] = Time.get_ticks_msec()  # parked by _process once rested, unless spawned again
	elif later:
		_park_if_idle.call_deferred(node)
	else:
		_park(node)


## How many released instances of `id` rest in the tree.
func _resting_of(id: StringName) -> int:
	var n := 0
	for node: Variant in _idle.get(id, []):  # (a Variant: an idle instance may be freed)
		if _resting.has(node):
			n += 1
	return n


## Parks the instances that rested REST_MS (or every resting one: `all`).
func _park_rested(all := false) -> void:
	if _resting.is_empty():
		return
	var ms := Time.get_ticks_msec()
	if not all and ms < _rest_check_ms:
		return
	_rest_check_ms = ms + REST_CHECK_MS
	for node: Variant in _resting.keys():
		if all or ms - int(_resting[node]) >= REST_MS:
			_resting.erase(node)
			_park_if_idle(node)


## A deferred park, unless a spawn took the instance again meanwhile.
func _park_if_idle(node: Variant) -> void:  # (a Variant: the instance may be freed meanwhile)
	if is_instance_valid(node) and not is_live(node as Node3D):
		_park(node as Node3D)


## The ground point the camera looks at, a little toward the camera (inside the frame).
func _focus() -> Vector3:
	var cam := camera
	if cam == null and is_inside_tree():
		cam = get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():  # (a view still being built: its camera is not in the tree yet)
		return Vector3.ZERO
	var fwd := -cam.global_transform.basis.z
	var from := cam.global_position
	if fwd.y >= -0.001:
		return Vector3(from.x, 0.0, from.z)
	var hit := from + fwd * (-from.y / fwd.y)
	var back := Vector3(-fwd.x, 0.0, -fwd.z).normalized()
	return Vector3(hit.x, 0.0, hit.z) + back * WARM_AHEAD_M


## The most instances of `effect_id` that were live at once this session (0: not spawned yet).
static func peak(effect_id: StringName) -> int:
	return int(_peak.get(effect_id, 0))


## The idle instances of `effect_id` waiting in the pool (tests).
func idle_count(effect_id: StringName) -> int:
	return (_idle.get(effect_id, []) as Array).size()


## True once `effect_id` has been through warm() this session.
static func is_warmed(effect_id: StringName) -> bool:
	return _warmed.has(effect_id)


## Queues every effect scene in the table for the loader threads (once; PackFxSessionWarm calls it at the menu and
## pump_requests() each frame). Asked all at once, the requests filled the worker pool's low-priority threads, and
## any other low-priority task (a save's write) waited behind every one of them: a menu frame of 9 s with the pool
## capped (evidence STARTUP_FREEZE).
static func request_scenes(read_only := false) -> void:
	_background_reads = read_only
	var def := shared_def()
	if def == null:
		return
	for path in def.scenes:
		if not _scenes.has(path) and not _requested.has(path) and not _queued.has(path):
			_queued[path] = true


## Claim finished reads even on a repeat visit where no effects are
## shown at the menu. Otherwise Godot retains every request until play
## and the next frame polls them all again. Never wait here.
static func pump_requests() -> void:
	for path: String in _requested.keys():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_scene(path)
	var busy := _requested.size()
	for path: String in _queued.keys():
		if busy >= IN_FLIGHT:
			return
		_queued.erase(path)
		if _scenes.has(path) or _requested.has(path):
			continue
		if DisplayServer.get_name() == "headless":
			# RendererDummy does not serialize material allocation. Spreading
			# reads on the owner avoids racing _own_materials on the same RID.
			_scenes[path] = load(path) as PackedScene
		else:
			_requested[path] = true
			ResourceLoader.load_threaded_request(path)
		busy += 1


## Before the process exits, join only the reads already submitted. Queued
## paths have no loader jobs. Starting those now would delay a quick Exit.
static func finish_reads() -> void:
	_queued.clear()
	_background_reads = false
	for path: String in _requested.keys():
		_scene(path)


## Later launches read effect scenes on the two low-priority threads
## behind the menu. They are unrelated to the Hall's surface pipelines.
static func background_workers() -> int:
	return IN_FLIGHT if _background_reads and requests_queued() else 0


## Keep pumping until the last batch has been collected.
static func requests_queued() -> bool:
	return not _queued.is_empty() or not _requested.is_empty()


## True when the scene of `effect_id` is read (or its read failed, so nothing waits on it for ever).
static func scenes_ready(effect_id: StringName) -> bool:
	var def := shared_def()
	var k := def.row(effect_id) if def != null else -1
	if k < 0:
		return true
	var path: String = def.scenes[k]
	if _queued.has(path):
		return false
	if _scenes.has(path) or not _requested.has(path):
		return true
	return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


## The scene path of `effect_id` ("" for an unknown id), for a view that lays the scene's own materials
## on its own mesh (LaserPackTube).
static func scene_path_of(effect_id: StringName) -> String:
	var def := shared_def()
	var k := def.row(effect_id) if def != null else -1
	return def.scenes[k] if k >= 0 else ""


## The session's kept scene at `scene_path` (null for "").
static func scene_at(scene_path: String) -> PackedScene:
	return _scene(scene_path) if scene_path != "" else null


## The effect's scene, read once per session and kept: while it is held, its shaders and their compiled pipelines stay
## in the renderer, so a PackFx made by a later floor does not compile them again (VX-W).
static func _scene(scene_path: String) -> PackedScene:
	if not _scenes.has(scene_path):
		_queued.erase(scene_path)  # needed now: read here, not queued
		if DisplayServer.get_name() == "headless":
			_scenes[scene_path] = load(scene_path) as PackedScene
			return _scenes[scene_path]
		# Through the loader threads' own path even now (waited for): a plain load() beside their reads of the same
		# textures gave an instance with a null texture (the headless e2e, a run started while they read).
		if not _requested.has(scene_path):
			_requested[scene_path] = true
			ResourceLoader.load_threaded_request(scene_path)
		_scenes[scene_path] = ResourceLoader.load_threaded_get(scene_path) as PackedScene
		_requested.erase(scene_path)
	return _scenes[scene_path]
