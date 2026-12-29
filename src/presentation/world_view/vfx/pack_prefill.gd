class_name PackPrefill
extends RefCounted
## Every floor makes a new PackFx, so
## each pack id's pool starts empty and a floor's first hit, zone, bolt or status of each kind instanced its scene
## mid-fight. The floor's load (WorldViewRoot, behind the cover, one job an id) now fills the pools of the ids the
## floor can use with a few idle instances. The scenes and their pipelines are the session's (PackFxSessionWarm warms
## each id once at the menu), so the idle instances need no draw of their own. Looks only (EI-07).
## - The ids: every row but the hostile shots' and the elite beam's (FireballPack, EliteViews fill those), and the
##   bosses' rows (bx_*) only on a floor with a boss (its room, the final fight, or one alive).
## - How many: PER_ID, or as many as were live at once earlier this session (the hero's build: what the last floors
##   used most), up to PEAK_MAX. Reserve a larger opening volley for common multi-target effects.

## Idle instances per id at least (a starting value: a first hit on two foes).
const PER_ID := 2
## Default limit for the history-based prefill.
const PEAK_MAX := 6
## The bx_* rows the hero's views use too (BlinkFlash, ModifierOverlays), on any floor.
const HERO_BX: Array[StringName] = [&"bx_flash", &"bx_shell"]


## The ids a floor fills (`boss_floor`: the floor has a boss).
static func ids(pack: PackFx, boss_floor: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	if pack == null:
		return out
	var own := {}
	for id in FireballPack.ids():
		own[id] = true
	for id in EliteViews.pack_ids():
		own[id] = true
	for id in pack.warm_ids():
		if own.has(id):
			continue
		if not boss_floor and String(id).begins_with("bx_") and not HERO_BX.has(id):
			continue
		out.append(id)
	return out


## Play can arrive before the last menu read. Yield between polls so
## prefill and first sync never need to join an active file read.
static func wait_for_reads(q: ViewBuildQueue) -> void:
	if q.steps == 0 or not PackFx.requests_queued():
		return
	PackFx.pump_requests()
	if PackFx.requests_queued():
		q.add_next_draw("pack_reads", wait_for_reads.bind(q))


## On later launches the menu reads each scene but leaves its first
## instance for the floor. Even a resident scene can spend tens of ms
## instantiating the first time. Give each scene a main-thread job. Only
## the normal pool code enters the detached instance into the tree.
static func prepare_first(q: ViewBuildQueue, pack: PackFx, pending: Array[StringName]) -> void:
	if q.steps == 0 or pending.is_empty() or DisplayServer.get_name() == "headless":
		return
	var sources := {}
	for id in pending:
		if not PackFx.scenes_ready(id):
			continue
		var path := PackFx.scene_path_of(id)
		if PackFx._requested.has(path) or PackFx._scenes.has(path):
			var scene := PackFx.scene_at(path)
			if scene != null:
				sources[path] = scene
	if sources.is_empty():
		return
	var staged := {}
	for path: String in sources:
		q.add_next_surface("pack_first_instances", _instantiate.bind(path, sources[path], staged))
	q.add_next("pack_handoff", func() -> void: pack._first_instances.merge(staged))


static func _instantiate(path: String, scene: PackedScene, staged: Dictionary) -> void:
	var instance := scene.instantiate() as Node3D
	if instance != null:
		staged[path] = instance


## How many idle instances of `effect_id` a floor's load makes.
static func count(effect_id: StringName) -> int:
	# Prepare a full sweep before its first contact. The live caps and emitter counts stay unchanged.
	if effect_id == HitPack.SLASH:
		return 12
	if effect_id == HitPack.HIT_PLAIN or effect_id == HitPack.IMPACT_PLAIN:
		return PEAK_MAX
	return clampi(PackFx.peak(effect_id), PER_ID, PEAK_MAX)


## True when the floor has a boss to fight (its room, the final arena, or a boss alive).
static func boss_floor(reader: WorldReader) -> bool:
	return reader != null and (reader.has_boss_room() or reader.final_fight() or reader.any_boss())


## Fills `effect_id`'s pool in `pack` (a load job).
static func fill(pack: PackFx, effect_id: StringName) -> void:
	if pack != null:
		pack.prefill(effect_id, count(effect_id))
