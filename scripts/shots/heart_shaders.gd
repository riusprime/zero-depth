extends RefCounted
## A disposable walk through the complete Heart material set for the Windows
## shader recorder. Render the real encounter after fold_detail, inside its
## existing stage and camera. Never grant a profile reward or change a save.
const M := AbyssState.Move
const S := AbyssState.Mode
const Encounter := preload("res://src/presentation/world_view/abyss/abyss_encounter.gd")
const AIM := Vector2(6.7, -3.1)
var _host: SceneTree
var _w: World
var _view: Encounter
var _center := Vector2.ZERO
var _z: AbyssState
var _actor := -1
var _samples := 0


static func record(host: SceneTree) -> bool:
	var observer = new()
	var calm := ViewPrefs.reduced_motion
	var density := ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"
	var ok: bool = await observer._run(host)
	ViewPrefs.reduced_motion = calm
	ViewPrefs.effects_density = density
	if ok:
		print("HEART shaders ", observer._samples, " samples")
	else:
		push_error("Incomplete Heart stage at shader sample " + str(observer._samples))
	return ok


func _run(host: SceneTree) -> bool:
	_host = host
	_w = host.get("_world") as World
	var main := host.get("_main") as Main
	_view = main.view.abyss as Encounter
	_z = _w.boss_fight.abyss
	if _z == null or _view == null:
		return false
	_center = _z.center
	_w.actors.invuln[0] = 10000000
	_host.call("_put", _center + AIM)
	await _pose(7, "rise")
	if _z.state != S.RISE:
		return false
	_actor = _w.actors.index_of(_z.actor_id)
	await _pose(_z.length - _z.age + 3, "circle")
	if (
		_actor < 1
		or _view.island.rim.multimesh.visible_instance_count < 1
		or _view.island.pavers.loose < 1
		or _view.island.arcades.feet.multimesh.visible_instance_count < 4
	):
		return false
	# Sample each cast in isolation before advancing the wave clock.
	_z.trial = AbyssState.Trial.PATTERNS
	if not await _groups():
		return false
	if not await _beam():
		return false
	return await _ritual()


func _groups() -> bool:
	if not await _cast(M.PULSE, "pulse"):
		return false
	if not await _cast(M.SPIRAL, "spiral"):
		return false
	if not await _cast(M.BARRAGE, "barrage"):
		return false
	_prepare(M.WELLS)
	await _pose(51, "fissures")
	if _view.wells.pool.multimesh.visible_instance_count != 3:
		return false
	await _pose(64, "wells")
	return _view.wells.dust.multimesh.visible_instance_count > 0


func _beam() -> bool:
	_prepare(M.RAY)
	var ray := _z.data(_w).attacks[M.RAY]
	await _pose(ray.windup_ticks - 8, "charge")
	await _pose(ray.track_ticks + 10, "lock")
	if _z.state != S.LOCK or not _view.ray.path.visible:
		return false
	await _pose(ray.lock_ticks + 8, "fire")
	if _z.state != S.FIRE or not _view.ray.belt.visible:
		return false
	ViewPrefs.reduced_motion = true
	ViewPrefs.effects_density = "low"
	await _pose(2, "calm")
	if _view.ray.belt.visible or _view.ray.shafts.multimesh.visible_instance_count < 1:
		return false
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"
	await _pose(ray.active_ticks, "scar")
	return _z.state == S.RECOVER and _view.ray.path.visible


func _pose(steps: int, name: String) -> void:
	_host.call("_step", steps)
	_host.call("_focus", _center, _z.arena_radius * 1.48)
	await _host.call("_save", "heart-" + name, 3)
	_samples += 1


func _prepare(move: int) -> void:
	AbyssGuard.clear_danger(_w)
	_z.quiet()
	_z.phase = 2
	_host.call("_put", _center + AIM)
	AbyssAttacks.propose(_w, _z, move)
	_z.shift(S.CHARGE, _z.data(_w).attacks[move].windup_ticks)
	_z.cue(_w, &"abyss_charge", _center, move)


func _cast(move: int, label: String) -> bool:
	_prepare(move)
	await _pose(_z.length - 17, label + "-charge")
	if _view.shots.tell.multimesh.visible_instance_count < 1:
		return false
	await _pose(35, label + "-fire")
	return _view.shots.tail.multimesh.visible_instance_count > 0


func _defense() -> bool:
	AbyssGuard.clear_danger(_w)
	_z.phase = 0
	AbyssWaves.begin(_w, _z)
	await _pose(51, "rifts")
	if _view.rifts.mouths.multimesh.visible_instance_count != 2:
		return false
	await _pose(50, "lift")
	if AbyssWaves.lift(_z) <= 0.0 or AbyssWaves.force(_z) > 0.0:
		return false
	await _pose(64, "pull")
	return AbyssWaves.force(_z) > 0.0 and _view.rifts.shards.multimesh.visible_instance_count > 0


func _ritual() -> bool:
	if not await _defense():
		return false
	for k in 2:
		if k > 0:
			AbyssSiege.reset(_w, _z)
		# Skip repeated waves. Let the actual deadline clear the cast, withdraw
		# extra hunters and start the two- or three-crystal traversal.
		_z.defense_ticks = AbyssWaves.DURATION - 1
		await _pose(27, "consume-" + str(k))
		if not _z.traversing() or _view.anchors.glints.multimesh.visible_instance_count != 4:
			return false
		AbyssGuard.blocked(_w, _actor, _center + Vector2.RIGHT)
		await _pose(5, "absorb-" + str(k))
		if _view.bursts.tails.multimesh.visible_instance_count < 1:
			return false
		for i in 2 + k:
			var at := _z.anchor(_w, i)
			AbyssAnchors.touch(_w, at + Vector2(1.7, 1.3), at)
			await _pose(11, "flight-%d-%d" % [k, i])
			if _view.anchors.keys.multimesh.visible_instance_count < 1:
				return false
			await _pose(_z.rules(_w).active_ticks - 8, "erupt-%d-%d" % [k, i])
		if _z.state != S.RUPTURE:
			return false
		await _pose(65, "rupture-" + str(k))
	return await _victory()


func _victory() -> bool:
	_w.actors.hp[_actor] = 0
	AbyssGuard.landed(_w, _actor)
	await _pose(_z.burst_tick() / 2, "collapse")
	await _pose(_z.burst_tick() - _z.age + 3, "burst")
	if _view.bursts.blasts.multimesh.visible_instance_count < 1:
		return false
	await _pose((_z.gift_tick() - _z.burst_tick()) / 3 - 3, "shatter")
	if _view.bursts.drift.multimesh.visible_instance_count < 1:
		return false
	await _pose(_z.gift_tick() - _z.age + 2, "gift")
	return (
		_z.state == S.VICTORY
		and _view.island.scar == 1.0
		and _view.bursts.blasts.multimesh.visible_instance_count > 0
	)
