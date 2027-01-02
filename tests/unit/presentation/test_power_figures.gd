extends GutTest

const Warm := preload("res://src/presentation/world_view/attack_forms/power_warmup.gd")
const Figures := preload("res://src/presentation/world_view/attack_forms/power_figures.gd")
const KINDS := Figures.Kind
const PropRig := preload("res://src/presentation/world_view/prop_vat.gd")
const K := RunPowers.Kind

var _quiet := false
var _density := ""


func before_each() -> void:
	_quiet = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ViewPrefs.reduced_motion = _quiet
	ViewPrefs.effects_density = _density


func _world() -> World:
	var w := FusionLab.world(&"gun", [], [[Vector2(3, 0), 90000], [Vector2(4, 2), 90000]])
	w.reward_table = ContentCompiler.compile_rewards(Mx4World.repo().get_def(&"rewards", &"floor"))
	w.actors.kinds[2] = ActorStore.Kind.BREAKER
	return w


func _hit(w: World, i: int) -> void:
	var pid := w.actors.ids[0]
	Damage.hit(
		w, i, 50, pid, pid, w.take_root(), SimEvent.TAG_PROJECTILE, w.player_pos(), w.actors.pos(i)
	)


func _advance(w: World, ticks: int) -> void:
	for n in ticks:
		PowerCombat.advance(w)
		w.tick += 1


func _mm(view: AttackFormView, kind: int) -> MultiMesh:
	return (view.power_fx.figures.models.batches[kind] as MultiMeshInstance3D).multimesh


func _live(view: AttackFormView, kind: int) -> int:
	return _mm(view, kind).visible_instance_count


func _draw(view: AttackFormView, r: WorldReader, part := 0.0) -> void:
	view.sync(r)
	view.draw_at(r.tick() + part)


func test_the_first_cover_prepares_six_rigs_and_the_real_shaders_then_reuses_them() -> void:
	PropRig.clear_cache()
	assert_false(Warm.ready())
	var q := ViewBuildQueue.new()
	Warm.queue_parts(q)
	q.run_all()
	assert_true(Warm.ready())
	assert_true(q.ms.has("power_pieces"))
	var second := ViewBuildQueue.new()
	Warm.queue_parts(second)
	second.run_all()
	assert_false(second.ms.has("power_pieces"), "No rebuild on the next floor")
	var shaders := []
	var samples := Warm.samples()
	assert_eq(samples.size(), 10)
	var wake_samples := 0
	for node in samples:
		assert_not_null(node.multimesh.mesh)
		if node.multimesh.mesh == Warm.Forge.MESH.wake():
			wake_samples += 1
		assert_not_null(node.material_override)
		assert_true(node.multimesh.use_colors)
		if node.material_override is ShaderMaterial:
			var program := (node.material_override as ShaderMaterial).shader
			assert_false(program.code.is_empty())
			shaders.append(program)
		node.free()
	assert_eq(wake_samples, 1, "the moving wave edge has its own warmed geometry")
	assert_has(shaders, Warm.Guard.Sheet)
	assert_has(shaders, Warm.Forge.MESH.SHADER)
	assert_has(shaders, Warm.Impacts.Meshes.PRESSURE)
	assert_has(shaders, Warm.FigureMesh.FLAME)
	for k in Figures.RIGS.size():
		var a := Figures.make(k)
		var b := Figures.make(k)
		assert_eq(a.multimesh.mesh, b.multimesh.mesh)
		assert_ne(a.multimesh, b.multimesh)
		assert_ne(a.material_override, b.material_override)
		assert_has(shaders, (a.material_override as ShaderMaterial).shader)
		assert_eq(a.multimesh.instance_count, Figures.LIMIT[k])
		assert_eq(a.multimesh.visible_instance_count, 0)
		a.free()
		b.free()


func test_all_five_powers_fit_together_then_clear_on_culling_and_floor_change() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	_draw(view, r)
	assert_true(view.power_fx.figures.models.batches.is_empty())
	for k in 6:
		RunPowers.take(w, K.CROSS)
	RunPowers.take(w, K.CHARM)
	for k in 10:
		RunPowers.take(w, K.FLEET)
	Spells.take(w, Spells.RUNE_BEETLE)
	Spells.take(w, Spells.SECOND_HAND)
	_draw(view, r)
	assert_eq(view.power_fx.figures.models.batches.size(), 6)
	var nodes := view.get_child_count()
	PowerMagic.cast(w, Spells.table(w, Spells.SECOND_HAND), 1)
	_hit(w, 1)
	_advance(w, w.powers.record_until - w.powers.clock - 12)
	PowerMagic.cast(w, Spells.table(w, Spells.RUNE_BEETLE), 1)
	for i in 8:
		PowerCombat.primary(w, 0, false)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 30)
	RunPowers.deposit(w, RunPowers.DIE_BANK, 1)
	_hit(w, 2)
	_advance(w, 5)
	var before := w.state_hash()
	for quiet in [false, true]:
		ViewPrefs.effects_density = "low" if quiet else "high"
		ViewPrefs.reduced_motion = quiet
		_draw(view, r)
		for k in Figures.RIGS.size():
			var mm := _mm(view, k)
			assert_between(mm.visible_instance_count, 1, Figures.LIMIT[k], Figures.RIGS[k].KEY)
			assert_true(mm.custom_aabb.has_volume())
			assert_true(mm.custom_aabb.is_finite())
		assert_eq(_live(view, KINDS.GUN), 6)
		assert_eq(_live(view, KINDS.BOLT), 2)
		assert_eq(view.get_child_count(), nodes)
		assert_gt(view.meshes_drawn(), 0)
		assert_lt(view.meshes_drawn(), view.mesh_cap() * 3 / 4)
		var steam := view.get_node("Power_smoke") as AttackFormPool
		if quiet:
			assert_eq(steam.used, 0)
		else:
			assert_gt(steam.used, 0)
		for j in 4:
			view.draw_at(w.tick + j * 0.25)
		var count := view.meshes_drawn()
		view.draw_at(w.tick + 0.75)
		assert_eq(view.meshes_drawn(), count, "A repeated paused frame is stable")
		assert_eq(w.state_hash(), before, "Presentation cannot advance a task")
	var rig := IsoRig.new()
	add_child_autofree(rig)
	rig.snap_to(Vector3(1000, 0, 1000))
	view.cull = ScreenCull.new()
	view.cull.refresh(rig.camera)
	view.draw_at(w.tick)
	for k in Figures.RIGS.size():
		assert_eq(_live(view, k), 0)
	view.cull = null
	view.draw_at(w.tick)
	assert_eq(_live(view, KINDS.GUN), 6)
	view.clear()
	for k in Figures.RIGS.size():
		assert_eq(_live(view, k), 0)
	assert_eq(w.state_hash(), before)


func test_rocket_flights_remain_visible_to_the_last_of_thirty_on_low_and_high() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	for j in 10:
		RunPowers.take(w, K.FLEET)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 30)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	_draw(view, r)
	var batches := view.get_child_count()
	_hit(w, 1)
	var rockets := {}
	var hits := {}
	for tick in 162:
		_advance(w, 1)
		var airborne := 0
		for m in r.power_effects():
			if m.phase == &"rocket":
				airborne += 1
				rockets[m.uid] = true
			elif m.phase == &"impact":
				hits[m.uid] = true
		for density in ["low", "high"]:
			ViewPrefs.effects_density = density
			_draw(view, r, 0.6)
			assert_eq(_live(view, KINDS.BOLT), airborne)
			assert_eq(view.get_child_count(), batches)
	assert_eq(rockets.size(), 30)
	assert_eq(hits.size(), 30)
	assert_eq(_live(view, KINDS.CHEST), 0)
	assert_eq(_live(view, KINDS.BOLT), 0)
	assert_eq(view.meshes_drawn(), 0)


func test_repeated_hand_marks_merge_and_the_clock_hits_on_the_damage_tick() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	Spells.take(w, Spells.SECOND_HAND)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	PowerMagic.cast(w, Spells.table(w, Spells.SECOND_HAND), 1)
	_hit(w, 1)
	_hit(w, 1)
	_advance(w, w.powers.record_until - w.powers.clock - 14)
	assert_eq(w.powers.hands.size(), 1)
	_draw(view, r)
	assert_eq(_live(view, KINDS.HAND), 0)
	var dial := view.get_node("Power_time_dial") as AttackFormPool
	var flash := view.get_node("Power_time_spur") as AttackFormPool
	assert_eq(dial.used, 1)
	_advance(w, 7)
	_draw(view, r)
	assert_eq(_live(view, KINDS.HAND), 1)
	assert_eq(flash.used, 0)
	var hp := w.actors.hp[1]
	_advance(w, 6)
	assert_eq(w.actors.hp[1], hp)
	_advance(w, 1)
	_draw(view, r)
	assert_lt(w.actors.hp[1], hp)
	assert_eq(flash.used, 1)
	assert_eq(_live(view, KINDS.HAND), 1)
	_advance(w, 24)
	_draw(view, r)
	assert_eq(_live(view, KINDS.HAND), 0)
	assert_eq(flash.used, 0)
	assert_eq(dial.used, 0)
