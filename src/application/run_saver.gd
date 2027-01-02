class_name RunSaver
extends RefCounted
## v0.4.0 SV (PLAN "Saves (SV)", ROADMAP R3): when the run saves and what a save holds. A save is taken at each
## first entry into a room of the floor (the start hall at the floor's first tick, then every room the player walks
## into for the first time), right after the tick of the entry, and written on a worker thread. On close (pause ->
## Main menu, the window's close request) the last room-entry save is made sure to be on disk: quitting mid-room
## resumes at that room's entry or the last completed milestone, including a Pact
## or a Heart altar pick. A sealed Heart fight also saves the exact closing
## tick, preserving detached crystals, deadlines and its victory. Death or victory
## at the end of a run clears the run save.
##
## The payload: the run (RunState's fields and the stage seed; its RunTable is compiled again from content), the
## rooms entered on this floor (the minimap's discovery) and the world's canonical snapshot (WorldSnapshot).

## The payload has one version. A payload of any other version, one without every part, or a file that can't be read
## is refused (EI-09): Continue doesn't offer it, the file is set aside on disk under run.bad.<time>.save
## (RunSaveStore.reject: kept, never deleted or written over), and the main menu says so once (`take_refused`).
## 6: the native core is the only sim (its snapshot holds no flood build in progress, and the dead World fields went).
const PAYLOAD_VERSION := 6
## The run's keys every payload holds (payload_of writes each one).
const RUN_KEYS: Array[String] = [
	"run_seed",
	"stage_seed",
	"build_id",
	"floor_index",
	"biome_order",
	"carry",
	"ticks_done",
	"kills_done",
	"routes",
	"threat_by_floor",
	"loop",
	"loop_floors",
	"final",
	"purple_floors",
	"run_id",
	"affinity",
	"fragments",
	"locked",
	"collected",
	"collected_run",
	"marked",
	"loop_rules",
	"loop_rule_loop",
	"heart_room",
	"beaten"
]
## Today's run (Main).
const RUN_ID := &"five_floors"
## The main menu's notices for a refused save: written by an older version, or unreadable.
const REFUSED_OLDER := "UI_SAVE_REFUSED_OLDER"
const REFUSED_UNREADABLE := "UI_SAVE_REFUSED_UNREADABLE"

var store: RunSaveStore
## Rooms of the current floor entered so far, one byte per room.
var rooms := PackedByteArray()
## Room-entry saves taken this session (the save unit and e2e tests read it).
var entries := 0
## The last room-entry payload: what Continue resumes from, and what close makes sure is on disk.
var last := {}
## The notice for the save refused last (REFUSED_*), "" when none; take_refused hands it out once.
var refused := ""
var _active := false
## The final fight's body whose start was saved last (-1 none).
var _final_saved := -1
var _revealing := false
var _floor_world: World
var _floor_run: RunState
var _floor_seed := 0


func _init(p_store: RunSaveStore = null) -> void:
	store = p_store if p_store != null else RunSaveStore.shared()


## A floor starts (a new floor, or a resumed one): `p_rooms` are the rooms already entered (a resumed save's), else
## the start hall is entered now and saved.
func begin_floor(
	w: World, run: RunState, stage_seed: int, p_rooms: PackedByteArray = PackedByteArray()
) -> void:
	_active = true
	_floor_world = (
		w if w.boss_fight.abyss != null or w.ev.size() > 0 or w.forgotten != null else null
	)
	_floor_run = run if _floor_world != null else null
	_floor_seed = stage_seed
	_revealing = w.boss_flow != null and w.boss_flow.reveal_tick >= 0
	_final_saved = w.final_fight.phase if w.final_fight != null else -1
	rooms = PackedByteArray()
	rooms.resize(w.floor_layout.room_count() if w.floor_layout != null else 0)
	if p_rooms.size() == rooms.size() and not p_rooms.is_empty():
		rooms = p_rooms.duplicate()
		return
	var start := w.floor_layout.start_room if w.floor_layout != null else -1
	if start >= 0:
		rooms[start] = 1
	_save(w, run, stage_seed)


## After each tick: a first entry into a room saves. True when it did.
func after_tick(w: World, run: RunState, stage_seed: int) -> bool:
	if not _active or w.floor_layout == null or w.player_dead():
		return false
	var flow := w.boss_flow
	if flow != null and flow.ascension and flow.state == BossFlow.State.OPEN:
		# Preserve the single rolled reward and both sides of a skipped reveal.
		var completed := _revealing and flow.reveal_tick < 0
		_revealing = flow.reveal_tick >= 0
		if (
			completed
			or flow.opened_tick == w.tick - 1
			or flow.reveal_tick in [Ascension.PORTAL_AT, Ascension.LOOP_AT]
		):
			_save(w, run, stage_seed)
			return true
	var f := w.final_fight
	if f != null and not f.won and f.phase > _final_saved:
		_final_saved = f.phase  # The next body's start (the tick it rose)
		_save(w, run, stage_seed)
		return true
	var room := w.floor_layout.room_of(w.player_pos())
	var z := w.boss_fight.abyss
	# Persist device use together with its payout, including simultaneous room entry.
	var previous := w.tick - 1
	var milestone := (
		previous >= 0
		and (
			(z != null and z.checkpoint_tick == previous)
			or (w.forgotten != null and w.forgotten.checkpoint_tick == previous)
			or (flow != null and flow.pillar_lit_tick == previous)
			or (w.purple != null and w.purple.lit_tick == previous)
			or w.ev.done_tick == previous
			or (w.ev.result_tick == previous and Events.is_curse_altar(w, w.ev.result_pedestal))
			or w.forge.used_tick == previous
			or (
				w.soul != null
				and previous in [w.soul.bound_tick, w.soul.sacrifice_tick, w.soul.devour_tick]
			)
		)
	)
	if room >= 0 and room < rooms.size() and rooms[room] == 0:
		rooms[room] = 1
	elif not milestone:
		return false
	_save(w, run, stage_seed)
	return true


## The run is being left (Main menu, window close): the last room-entry save is on disk when this returns.
func close() -> void:
	if not _active:
		return
	if _floor_world != null and not _floor_world.player_dead():
		var z := _floor_world.boss_fight.abyss
		var flow := _floor_world.boss_flow
		var charging: bool = (
			flow != null
			and flow.state == BossFlow.State.WAITING
			and flow.pillar_ticks.count(0) < flow.pillar_ticks.size()
		)
		if (
			_floor_world.ev.defend >= 0
			or charging
			or (_floor_world.forgotten != null and _floor_world.forgotten.sealed())
			or (z != null and (z.sealed() or z.state == AbyssState.Mode.VICTORY))
		):
			_save(_floor_world, _floor_run, _floor_seed)
	_floor_world = null
	_floor_run = null
	_active = false
	if not store.flush() and not last.is_empty():  # the async write failed: once more, now
		store.write(last)


## The run ended (a death or a win): no save to continue from.
func discard() -> void:
	_floor_world = null
	_floor_run = null
	_active = false
	last = {}
	store.delete()


## The saved run Continue resumes, or {}: none, or one this build refuses (set aside on disk, and `refused` names the
## notice: a save from another save_version or an earlier payload version reads as older, anything else as
## unreadable).
func usable() -> Dictionary:
	var save := store.read()
	if store.last_error != "":
		var older := store.last_error.begins_with("save_version")
		refused = REFUSED_OLDER if older else REFUSED_UNREADABLE
		return {}
	if save.is_empty() or is_usable(save):
		return save
	var version := int(save["version"]) if save.get("version") is int else -1
	refuse(
		"payload version %d, this game reads %d" % [version, PAYLOAD_VERSION],
		version >= 0 and version < PAYLOAD_VERSION
	)
	return {}


## Sets the save aside on disk (kept, never deleted: `why` it can't be resumed), and the menu says so once.
func refuse(why: String, older := false) -> void:
	store.reject(why)
	refused = REFUSED_OLDER if older else REFUSED_UNREADABLE


## The notice for the save refused last ("" when none), handed out once.
func take_refused() -> String:
	var out := refused
	refused = ""
	return out


## The floor tables a run's floor is built with, compiled from `repo`: the map (FloorParams, with the designed room
## layouts, data/room_layouts), the arenas, the shop (with the biomes' shop rooms, data/shop_rooms), the Overrun room,
## the Lockdowns marked first (`lockdown_first`: null for a world built without a run) and the large rooms' purposes.
static func floor_tables(
	run: RunState, repo: ContentRepository, biome: StringName = &""
) -> Dictionary:
	var map := RunContentCompiler.compile_map(repo.get_def(&"map", &"floor"))
	if RegionalRooms.LANDMARKS.has(biome):
		map.district = biome
	else:
		map.room_layouts = RunContentCompiler.compile_room_layouts(repo)
	var arena := RunContentCompiler.compile_arena(repo.get_def(&"arena", &"arena"))
	var shop := ContentCompiler.compile_shop(repo.get_def(&"shop", &"terminal"))
	var overrun := ContentCompiler.compile_overrun(repo.get_def(&"overrun", &"overrun"))
	if shop != null:
		shop.rooms = RunContentCompiler.compile_shop_rooms(repo)
	return {
		&"map": map,
		&"arena": arena,
		&"shop": shop,
		&"overrun": overrun,
		&"lockdown_first": lockdown_table(repo) if run != null else null,
		&"purposes": RunContentCompiler.compile_room_purposes(repo)
	}


## The Lockdowns' table a floor is built with. Null without the data.
static func lockdown_table(repo: ContentRepository) -> LockdownTable:
	return RunContentCompiler.compile_lockdown(repo.get_def(&"lockdown", &"lockdown"))


## The boss room built for boss `boss` (an index into `bosses`; -1 = none): its 4 x 4 arena (Main and the labs).
static func boss_arena(bosses: Array[BossTable], boss: int, legacy_heart := false) -> BossArenaSpec:
	if boss < 0:
		return null
	var t := bosses[boss]
	var spec := BossArenaSpec.make(t.arena_cells, t.arena_template, boss)
	spec.heart_court = t.kind == ActorStore.Kind.HEART_OF_THE_ABYSS and not legacy_heart
	return spec


## The RunDefinition id a payload's run was started with. Compile it for run_from.
static func saved_run_id(payload: Dictionary) -> StringName:
	return StringName(String((payload["run"] as Dictionary)["run_id"]))


## Payload -> its run. `run_table` is the run's compiled RunTable (from content, like a new run's; the
## definition saved_run_id names). The payload is one is_usable accepts.
static func run_from(payload: Dictionary, run_table: RunTable) -> RunState:
	var r: Dictionary = payload["run"]
	var run := RunState.start(int(r["run_seed"]), run_table, StringName(r["build_id"]))
	run.challenge_id = StringName(String(r.get("challenge_id", "")))
	run.floor_index = int(r["floor_index"])
	run.biome_order = r["biome_order"]
	run.carry = (r["carry"] as Dictionary).duplicate(true)
	run.ticks_done = int(r["ticks_done"])
	run.kills_done = int(r["kills_done"])
	run.routes = PackedInt32Array(r["routes"])
	run.threat_by_floor = PackedInt32Array(r["threat_by_floor"])
	run.loop = int(r["loop"])
	run.loop_floors = int(r["loop_floors"])
	run.void_from_floor = clampi(
		int(r.get("void_from_floor", run.run_floor() + 1)), 1, run.run_floor() + 1
	)
	run.final_fight = bool(r["final"])
	run.purple_floors = PackedInt32Array(r["purple_floors"])
	run.layout_variant = clampi(int(r.get("layout_variant", 0)), 0, PurpleRooms.MAX_LAYOUTS - 1)
	run.exploration_from = int(r.get("exploration_from", run.run_floor() + 1))
	run.forgotten_from = int(r.get("forgotten_from", run.run_floor() + 1))
	run.pact_floors = PackedInt32Array(r.get("pact_floors", []))
	# Never change the current legacy layout. A run still before the old
	# fixed altar gets the same single roll on the remaining eligible floors.
	var before_forge := run.loop == 1 and run.run_floor() < FusionShrine.LEGACY_FLOOR
	run.fusion_floor = int(r.get("fusion_floor", -1 if before_forge else 0))
	run.fusion_site = r.get("fusion_site", Vector2.ZERO)
	run.fusion_room = int(r.get("fusion_room", -1))
	run.affinity = StringName(String(r["affinity"]))
	run.fragments_done = int(r["fragments"])
	run.locked_cards = _names(r["locked"])
	run.collected = _names(r["collected"])
	run.collected_run = _names(r["collected_run"])
	run.marked_done = int(r["marked"])
	run.loop_rules = _names(r["loop_rules"])
	run.loop_rule_loop = int(r["loop_rule_loop"])
	run.heart_room = bool(r["heart_room"])
	run.bosses_beaten = _names(r["beaten"])
	return run


## A payload Continue can use: this build's version and every part present.
static func is_usable(payload: Dictionary) -> bool:
	if not (payload.get("version") is int and int(payload["version"]) == PAYLOAD_VERSION):
		return false
	if (
		typeof(payload.get("world")) != TYPE_DICTIONARY
		or typeof(payload.get("rooms")) != TYPE_PACKED_BYTE_ARRAY
		or typeof(payload.get("run")) != TYPE_DICTIONARY
	):
		return false
	var r: Dictionary = payload["run"]
	var challenge: Variant = r.get("challenge_id", "")
	if typeof(challenge) != TYPE_STRING:
		return false
	if challenge != "" and not ChallengeRules.IDS.has(StringName(challenge)):
		return false
	if challenge != "" and (r.get("loop") != 1 or r.get("loop_floors") != 0):
		return false
	return RUN_KEYS.all(func(k: String) -> bool: return r.has(k))


static func payload_of(
	w: World, run: RunState, stage_seed: int, p_rooms: PackedByteArray
) -> Dictionary:
	# FloorLayout is regenerated when restoring a world snapshot. Preserve the active
	# floor's layout revision when a legacy room is entered and saved a second time.
	var regional := w.floor_layout != null and w.floor_layout.district != &""
	return {
		"version": PAYLOAD_VERSION,
		"room_revision": RegionalRooms.REVISION if regional else 0,
		"attack_revision": RegionalAttacks.revision(w),
		"run":
		{
			"run_seed": run.run_seed,
			"stage_seed": stage_seed,
			"build_id": String(run.build_id),
			"challenge_id": String(run.challenge_id),
			"floor_index": run.floor_index,
			"biome_order": run.biome_order.duplicate(),
			"carry": run.carry.duplicate(true),
			"ticks_done": run.ticks_done,
			"kills_done": run.kills_done,
			"routes": run.routes.duplicate(),  # Each floor's route
			"void_from_floor": run.void_from_floor,
			"threat_by_floor": run.threat_by_floor.duplicate(),
			"loop": run.loop,  # The Ascension loop
			"loop_floors": run.loop_floors,
			"final": run.final_fight,  # The final arena
			"exploration_from": run.exploration_from,
			"forgotten_from": run.forgotten_from,
			"pact_floors": run.pact_floors.duplicate(),
			"fusion_floor": run.fusion_floor,
			"fusion_site": run.fusion_site,
			"fusion_room": run.fusion_room,
			"layout_variant": run.layout_variant,
			"purple_floors": run.purple_floors.duplicate(),  # The floors that held purple runes
			"run_id": String(run.table.id),  # The run's shape (saved_run_id)
			"affinity": String(run.affinity) if Wardrobe.has_affinity(run.affinity) else "",  # "": None
			"fragments": run.fragments_done,  # The run's Rune Fragments so far
			"locked": _ids(run.locked_cards),  # The cards still locked for the run
			"collected": _ids(run.collected),  # The collectibles no floor arms again
			"collected_run": _ids(run.collected_run),  # Those taken in this run
			"marked": run.marked_done,  # The marked secrets the finished floors found
			"loop_rules": _ids(run.loop_rules),
			"loop_rule_loop": run.loop_rule_loop,
			"heart_room": run.heart_room,  # The final approach holds the heart room
			"beaten": _ids(run.bosses_beaten),  # The bosses killed: The Fallen remembers them
		},
		"rooms": p_rooms.duplicate(),
		"tick": w.tick,
		"world": w.to_snapshot(),
	}


static func _names(ids: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in ids:
		out.append(StringName(String(id)))
	return out


static func _ids(ids: Array[StringName]) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		out.append(String(id))
	return out


func _save(w: World, run: RunState, stage_seed: int) -> void:
	last = payload_of(w, run, stage_seed, rooms)
	entries += 1
	store.write_async(last)
