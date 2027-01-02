extends GutTest
## Reproduce the Void wallet report with kills at walkable sites in distinct rooms.
## Sites and a chest are fixtures. Damage, death cleanup, payment and Continue
## all use the same path as an active run.

const KIND := ActorStore.Kind.CHARGER
const PER_ROOM := 96
const WAVES := 8


func _floor(run: RunState) -> FloorPlan:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, true)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _continue_floor(plan: FloorPlan) -> FloorPlan:
	var saver := RunSaver.new(RunSaveStore.new())
	saver.begin_floor(plan.world, plan.run, plan.stage_seed)
	saver.close()
	var back := FloorPlan.continued(plan.run_id, saver.usable(), true)
	back.repo = plan.repo
	back.build()
	assert_eq(back.err, "")
	if back.world != null:
		assert_eq(back.world.state_hash(), plan.world.state_hash())
	return back


func _sites(w: World) -> PackedVector2Array:
	var sites := PackedVector2Array()
	var f := w.floor_layout
	for room in f.rooms.size():
		if room in [f.start_room, f.boss_room]:
			continue
		var group := PackedVector2Array()
		for j in 17 * 17:
			var at := f.rooms[room].get_center() + Vector2(j % 17 - 8, j / 17 - 8)
			if f.room_of(at) == room and EnemyAi.clear_of_walls(w, at, 0.6):
				group.append(at)
				if group.size() == PER_ROOM:
					sites.append_array(group)
					break
		if sites.size() == 2 * PER_ROOM:
			break
	return sites


func _wave(w: World, sites: PackedVector2Array) -> void:
	for j in sites.size():
		var at := sites[j]
		var i := w.actors.index_of(w.add_enemy(KIND, at))
		w.actors.invuln[i] = 0
		Damage.hit(w, i, 999999, 0, 0, w.take_root(), 0, at, at)
		if (j + 1) % 16 == 0:
			w.step(InputFrame.new())


func _spend(w: World) -> int:
	# The test places a paid chest on both routes, including floors without a shop.
	var cost := w.reward_table.chest_price(0, w.floor_index)
	var id := w.add_reward(RewardStore.Kind.CHEST, w.player_pos(), cost)
	var i := w.rewards.index_of(id)
	w.rewards.set_offer(i, Offers.roll(w, i))
	w.choosing = id
	Rewards.deal(w, i)
	var answer := InputFrame.new()
	answer.pick = 1
	w.step(answer)
	return cost


func _check_sites(w: World, sites: PackedVector2Array, unit: int) -> void:
	# A body near a solid can move slightly before cleanup. Match a site
	# once and within the local merge radius, independently of death order.
	var unmatched := sites.duplicate()
	for j in w.shard_drops.size():
		var at := w.shard_drops.pos(j)
		var match_at := -1
		for i in unmatched.size():
			if at.distance_to(unmatched[i]) <= ShardDrops.MERGE_M:
				match_at = i
				break
		if match_at >= 0:
			unmatched.remove_at(match_at)
		assert_eq(w.shard_drops.amounts[j], unit * WAVES)
	assert_eq(unmatched.size(), 0, str(unmatched))


func _check_wallet(route: int) -> void:
	var plan := _floor(SaveLab.run_state(42, 2, &"blade", route))
	var w := plan.world
	w.boss_flow.arrive_left = 0
	var sites := _sites(w)
	assert_eq(sites.size(), 2 * PER_ROOM)
	if sites.size() < 2 * PER_ROOM:
		return
	var unit := Rewards.shards_for_kill(w, KIND)
	var start := w.shards
	var total := unit * sites.size() * WAVES
	var hud := Hud.new()
	add_child_autofree(hud)
	for wave in WAVES:
		if wave == 0:
			_wave(w, sites.slice(0, 16))
			assert_eq(w.shard_drops.size(), 16)
			assert_eq(w.shard_drops.total(), unit * 16)
			assert_eq(w.shards, start)
			_wave(w, sites.slice(16))
		else:
			_wave(w, sites)
		assert_eq(w.shard_drops.size(), sites.size())
		assert_eq(w.shard_drops.total(), unit * sites.size() * (wave + 1))
	assert_eq(w.kills, sites.size() * WAVES)
	assert_eq(w.shards, start)
	_check_sites(w, sites, unit)
	w.actors.set_pos(0, sites[40])
	var view := ShardViews.new()
	add_child_autofree(view)
	view.prepare()
	view.sync(WorldReader.new(w))
	assert_gte(view.drop_count(), PER_ROOM)
	ShardDrops.advance(w)
	for i in [8, 24, 64, 80]:
		w.actors.set_pos(0, sites[i])
		ShardDrops.advance(w)
	var paid := w.shards - start
	assert_gt(paid, 0)
	ShardDrops.advance(w)
	assert_eq(w.shards, start + paid)
	assert_eq(w.shard_drops.total() + paid, total)
	hud.sync(WorldReader.new(w))
	assert_eq(hud.shard_text(), str(start + paid))
	var cost := _spend(w)
	assert_gt(cost, 0)
	assert_eq(w.choosing, -1)
	var wallet := start + paid - cost
	assert_eq(w.shards, wallet)
	hud.sync(WorldReader.new(w))
	assert_eq(hud.shard_text(), str(wallet))
	var back := _continue_floor(plan)
	w = back.world
	assert_eq(w.shards, wallet)
	assert_eq(w.choosing, -1)
	assert_eq(w.shard_drops.seqs, plan.world.shard_drops.seqs)
	assert_eq(w.shard_drops.amounts, plan.world.shard_drops.amounts)
	ShardDrops.advance(w)
	assert_eq(w.shards, wallet)
	var remaining := total - paid
	var net := start + total - cost
	back.run.finish_floor(w)
	assert_eq(w.shards, net)
	assert_eq(ShardDrops.collect_all(w), 0)
	assert_eq(back.run.carry[RunCarry.GATHERED], remaining)
	assert_eq(back.run.carry[RunCarry.LEFT], net - net / 2)
	assert_eq(back.run.carry[&"shards"], net / 2)
	var next := _floor(back.run)
	var reader := WorldReader.new(next.world)
	hud.sync(reader)
	assert_eq(hud.shard_text(), str(net / 2))
	assert_eq(reader.shards_left_behind(), net - net / 2)
	hud.show_floor(
		3,
		"BIOME_RUINS",
		false,
		reader.shards_left_behind(),
		1,
		0,
		&"",
		true,
		back.run.carry[RunCarry.GATHERED],
		reader.shards()
	)
	var line := tr("HUD_SHARD_RECEIPT") % [remaining, net - net / 2, net / 2]
	assert_string_contains(hud.floor_card_text(), line)
	print(
		"route ",
		route,
		" value ",
		unit,
		" stacks ",
		sites.size(),
		" rendered ",
		view.drop_count(),
		" kills ",
		w.kills,
		" collected ",
		paid,
		" spent ",
		cost,
		" wallet ",
		wallet,
		" receipt ",
		line
	)


func test_dense_ordinary_floor_receipt() -> void:
	_check_wallet(Routes.Route.NORMAL)


func test_dense_void_floor_receipt() -> void:
	_check_wallet(Routes.Route.DEEP)


func test_large_wallet_crosses_signed_32_bit_boundary_and_splits_an_odd_total() -> void:
	var plan := _floor(SaveLab.run_state(19, 2, &"blade"))
	var w := plan.world
	w.shards = 2_147_483_645
	ShardDrops.drop(w, w.player_pos(), 4)
	ShardDrops.advance(w)
	ShardDrops.drop(w, w.player_pos() + Vector2(6, 0), 10)
	var back := _continue_floor(plan)
	assert_eq(back.world.shards, 2_147_483_649)
	back.run.finish_floor(back.world)
	assert_eq(back.run.carry[RunCarry.GATHERED], 10)
	assert_eq(back.run.carry[RunCarry.LEFT], 1_073_741_830)
	assert_eq(back.run.carry[&"shards"], 1_073_741_829)
