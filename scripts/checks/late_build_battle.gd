extends RefCounted
## Deterministic encounter for late_build_replay. A real campaign floor,
## the normal shrine transaction and AI. Stage a dense cohort in a safe
## room instead of depending on which packs spawn in a full playthrough.
const SEED := 42
const CROWD := 32
const RAIL := FusionRecipes.Recipe.LIVE_RAIL
const ROOST := FusionRecipes.Recipe.STORM_ROOST
const KINDS := [
	ActorStore.Kind.CHARGER,
	ActorStore.Kind.NEEDLE,
	ActorStore.Kind.RUBBLE_WARDEN,
	ActorStore.Kind.SCRAP_HOUND,
	ActorStore.Kind.SNIPER,
	ActorStore.Kind.ARC_CASTER,
	ActorStore.Kind.CHARGER,
	ActorStore.Kind.DUST_MITE,
]

var w: World
var reader: WorldReader
var biome: BiomeDefinition
var center := Vector2.ZERO
var spots := PackedVector2Array()
var sequence := 0
var recipe := RAIL
var clock := 0
var twin := 0
var copies := 0
var last_button := 0
var error := ""
var config := {}


func _grant(id: StringName, level: int) -> bool:
	var code := FusionRecipes.code(w, id)
	if code < 0 or not AttackSlots.usable(w, code) or not w.add_item(code):
		error = "Cannot add " + String(id)
		return false
	CardLevels.set_level(w, code, level)
	if not w.mod_slots.has(code):
		error = "Inactive slot " + String(id)
		return false
	if id == &"gun_twin":
		twin = CardLevels.level(w, code)
	return true


func _fuse() -> bool:
	var shrine := FusionShrine.read(w)
	if shrine.is_empty():
		error = "No Fusion Altar on the rolled floor %d" % w.floor_index
		return false
	w.actors.set_pos(0, Gamble.front(shrine.pos, w.floor_layout.start_pos))
	if not _grant(FusionRecipes.primary(recipe), 4) or not _grant(&"storm_core", 4):
		return false
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, InputFrame.INTERACT, InputFrame.INTERACT))
	var confirm := InputFrame.new()
	confirm.pick = InputFrame.PICK_FUSION_BASE + recipe
	w.step(confirm)
	if w.forge.result != recipe or Fusions.active(w, recipe) != 0:
		error = "Cannot activate " + String(FusionRecipes.id(recipe))
		return false
	return true


func _complete_build() -> bool:
	if Fusions.active(w, recipe) != 0 or w.forge.entry >= 0:
		error = "Expected a carried fusion and no new altar in loop five"
		return false
	for i in 4:
		if not Fusions.upgrade(w, 0):
			error = "Fusion upgrade rejected"
			return false
	if not _grant(&"gun_twin", 99) or not _grant(&"gun_rapid_fire", 3):
		return false
	var support := &"gun_homing" if recipe == RAIL else &"gun_pierce"
	if not _grant(support, 1) or not _grant(&"ember_core", 4):
		return false
	for i in 10:
		Stats.add_card(w, Stats.Stat.ATTACK_SPEED, Offers.EPIC)
	var counts := [5, 4, 5, 3, 3]
	for k in counts.size():
		if not RunPowers.can_take(w, k):
			continue
		for i in counts[k]:
			RunPowers.take(w, k)
	Modifiers.invalidate(w)
	var spec := Modifiers.bolt(w)
	if recipe == RAIL:
		copies = GunForms.lanes(spec, Laser.LANE_RADIUS_M).size()
	else:
		copies = SeekerMods.count(w, spec, SeekerMods.mask(spec)) * (1 + spec.twin)
	config = {
		"seed": SEED,
		"biome": str(biome.id),
		"loop": w.loop,
		"floor": w.floor_index,
		"recipe": str(FusionRecipes.id(recipe)),
		"fusion_level": Fusions.level(w, 0),
		"twin": twin,
		"copies_per_fire": copies,
		"power_stacks": Array(w.power_counts),
		"speed": Stats.value(w, Stats.Stat.ATTACK_SPEED),
		"per_attack": ShotCap.per_attack(w),
		"per_second": w.slot_table.shots_per_second_max,
		"reserved": ShotCap.reserve(w),
		"shots_per_tick": w.tuning.player_shots_max,
		"launches_per_tick": Attacks.MAX_LAUNCHES_PER_TICK,
	}
	if w.loop != 5 or twin < 5 or copies < 5:
		error = "Invalid late build " + str(config)
		return false
	return true


func _stage() -> void:
	var f := w.floor_layout
	var best: Array[Vector2] = []
	for k in f.rooms.size():
		if k in [f.boss_room, f.shop_room, f.start_room]:
			continue
		var hall := f.rooms[k]
		var at := hall.get_center()
		if w.wall_entry(at - Vector2(1.7, 0), at + Vector2(1.7, 0), 0.6) >= 0.0:
			continue
		if w.wall_entry(at - Vector2(0, 1.7), at + Vector2(0, 1.7), 0.6) >= 0.0:
			continue
		var free: Array[Vector2] = []
		for ring in 3:
			var n := 17 + ring * 6
			for i in n:
				var pos := at + Kin.dir((i * 4096 / n + ring * 113) & 4095) * (3.4 + 1.35 * ring)
				if hall.grow(-0.65).has_point(pos) and w.wall_entry(at, pos, 0.56) < 0.0:
					free.append(pos)
		if free.size() > best.size():
			best = free
			center = at
	if best.size() < CROWD:
		error = "Not enough open positions " + str(best.size())
		return
	for i in best.size():
		# Interleave the ranks, keeping all initial positions distinct.
		spots.append(best[i * 17 % best.size()] if best.size() % 17 else best[i])
	w.actors.set_pos(0, center)
	w.vel = Vector2.ZERO
	# Keep the encounter live without suppressing hit reactions or damage.
	w.actors.max_hp[0] = 100000
	w.actors.hp[0] = 100000
	_refill(CROWD)
	config["room"] = f.room_of(center)
	config["center"] = str(center)
	config["crowd"] = CROWD


func setup(repo: ContentRepository, form: String) -> bool:
	recipe = RAIL if form == "rail" else ROOST
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(SEED, ContentCompiler.compile_run(def), &"gun")
	# Earn the fusion on the actual first-loop altar. Only the late encounter
	# skips ahead. The same seed, Ruins floor and loop-five loadout are retained.
	run.floor_index = FusionShrine.roll(SEED, run.table.floors)
	if run.floor_index == 0:
		error = "Seed %d no longer rolls a Fusion Altar" % SEED
		return false
	run.routes.resize(run.run_floor())
	if not _build_floor(repo, def, run) or not _fuse():
		return false
	run.carry = RunCarry.take(w, run.table.heal_permille, run.table.shard_carry_permille)
	for i in 4:
		run.loop += 1
		run.loop_floors += run.table.floors
		run._draw_loop_biomes()
	run.floor_index = 3
	run.routes.resize(run.run_floor())
	run.biome_order[run.run_floor() - 1] = def.biomes.find(&"ruins")
	if not _build_floor(repo, def, run) or not _complete_build():
		return false
	_stage()
	return error.is_empty()


func _build_floor(repo: ContentRepository, def: RunDefinition, run: RunState) -> bool:
	var floor := FloorPlan.next_floor(run, def.biomes, {}, false)
	floor.repo = repo
	floor.stage_seed = SEED
	floor.build()
	if floor.world == null or not floor.err.is_empty():
		error = floor.err
		return false
	w = floor.world
	biome = floor.biome
	reader = WorldReader.new(w)
	w.spawner = null
	w.boss_flow.arrive_left = 0
	return true


func _refill(max_new: int) -> void:
	var needed := CROWD - reader.enemies_alive()
	for i in mini(needed, max_new):
		w.add_enemy(KINDS[sequence % KINDS.size()], spots[sequence % spots.size()])
		sequence += 1


func input() -> InputFrame:
	var look := (clock * 17 + 336) & 4095
	var walk := Kin.dir((clock * 36 + 130) & 4095)
	var move := Vector2i((walk * 78.0).round())
	var firing := clock % 300 < 202
	var button := InputFrame.SHOOT if firing else 0
	if clock % 300 == 202:
		button = InputFrame.VENT
	var frame := InputFrame.make(move, look, 610, button, button & ~last_button)
	last_button = button
	return frame


func step() -> void:
	_refill(3)
	w.step(input())
	clock += 1
