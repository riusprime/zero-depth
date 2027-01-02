extends GutTest
## Compare every uploaded component across packed and batched shots, with interpolation, stalled
## velocities, extra Needle cores and density changes. No GPU readback needed for the row comparison.


func _expected(fb: FireballViews, ids: Array, params: PackedFloat64Array) -> Array:
	var cores := PackedFloat32Array()
	var edges := PackedFloat32Array()
	var trails := PackedFloat32Array()
	for i in ids.size():
		var id: int = ids[i]
		var p: Vector2 = (fb._before.get(id, fb._now[id]) as Vector2).lerp(fb._now[id], params[0])
		var r: float = fb._radius.get(id, params[8]) * params[1]
		var v: Vector2 = fb._vel.get(id, Vector2.RIGHT)
		var dir := v.normalized() if v.length() > 0.00001 else Vector2.RIGHT
		var basis := fb._along(dir)
		var at := SimPlane.to_3d(p, params[7])
		var packed := fb._packed_seen.has(id)
		var bounds := Vector3(r * params[2], r, r)
		if not packed or fb.needle_ids.has(id):
			cores.append_array(fb._row(Transform3D(fb._scaled(basis, bounds), at)))
		edges.append_array(fb._row(Transform3D(fb._scaled(basis, bounds * params[3]), at)))
		if packed or (params[6] != 0.0 and i % 2 == 1):
			continue
		var back := SimPlane.to_3d(p - dir * (params[4] * 0.5 + r * 0.6), params[7])
		var span := r * 1.7 * params[5]
		var stretch := fb._scaled(basis, Vector3(params[4], span, span))
		trails.append_array(fb._row(Transform3D(stretch, back)))
	return [cores, edges, trails]


func test_all_layers_follow_original_poses_and_density_rules() -> void:
	var fb := FireballViews.new()
	add_child_autofree(fb)
	if fb._row_writer == null:
		pending("requires the native projectile view")
		return
	var ids: Array = []
	for n in 143:
		var id := 31 + 2 * n
		ids.append(id)
		fb._now[id] = Vector2(17.3 * sin(n * 0.17), n * 0.073)
		if n % 15 != 0:
			fb._before[id] = fb._now[id] - Vector2(0.06, -0.13)
		fb._vel[id] = Vector2.from_angle(0.439 * n) * (n % 13)
		if n % 21 != 0:
			fb._radius[id] = 0.11 + 0.07 * (n % 5)
		if n % 3 == 0:
			fb._packed_seen[id] = true
		if n % 7 == 0:
			fb.needle_ids[id] = true
	for f in [0.0, 0.307, 0.9, 1.0]:
		for thin in [false, true]:
			var params := PackedFloat64Array(
				[
					f,
					1.53,
					2.4,
					1.15,
					1.6,
					0.55 if thin else 1.0,
					float(thin),
					FireballViews.HEIGHT,
					FireballViews.PACK_REF_RADIUS
				]
			)
			var result: Array = fb._row_writer.projectile_rows(
				ids,
				fb._before,
				fb._now,
				fb._vel,
				fb._radius,
				fb._packed_seen,
				fb.needle_ids,
				params
			)
			var reference := _expected(fb, ids, params)
			assert_eq(result.size(), 3)
			for k in 3:
				var a: PackedFloat32Array = result[k]
				var b: PackedFloat32Array = reference[k]
				assert_eq(a.size(), b.size())
				var worst := 0.0
				for i in mini(a.size(), b.size()):
					worst = maxf(worst, absf(a[i] - b[i]))
				assert_lt(worst, 0.00001, "fraction %f layer %d" % [f, k])


func test_dense_draw_and_last_empty_frame_keep_all_danger_markers_in_both_paths() -> void:
	for fallback in [false, true]:
		var fb := FireballViews.new()
		add_child_autofree(fb)
		if fallback:
			fb._row_writer = null
		var key := &"arc_plasma"
		var ids: Array = []
		for i in 145:
			ids.append(i)
			fb._now[i] = Vector2(i * 0.1, -2)
			fb._vel[i] = Vector2.ONE
		fb._drawn[key] = ids
		fb._sets[key] = fb._make_set(key)
		fb._signature = key
		fb._draw(0.5)
		assert_eq(fb.ball_count(key), 145)
		assert_eq(fb.core_count(key), 145)
		assert_eq(fb.edge_count(key), 145)
		assert_eq(fb.light_requests(), 3)
		fb._drawn[key] = []
		fb._draw(1.0)
		assert_eq(fb.edge_count(key), 0)
		assert_eq(fb.core_count(key), 0)
		assert_eq(fb.trail_count(key), 0)
		assert_eq(fb.light_requests(), 0)


func test_violet_volley_reuses_card_materials_and_keeps_all_outlines() -> void:
	var fb := FireballViews.new()
	add_child_autofree(fb)
	if fb._row_writer == null:
		pending("requires the native projectile view")
		return
	var pack := PackFx.new()
	add_child_autofree(pack)
	fb.pack_fx = pack
	var old := ViewPrefs.effects_density
	ViewPrefs.effects_density = "high"
	var previous := fb.get_child_count()
	fb.prepare_violet()
	assert_eq(fb.get_child_count(), previous + 3)
	fb.prepare_violet()
	assert_eq(fb.get_child_count(), previous + 3)
	assert_not_null(fb._volley)
	if fb._volley == null:
		ViewPrefs.effects_density = old
		return
	var key := &"warden_violet_ember"
	var ids: Array = []
	for i in 138:
		ids.append(5550 + i)
		fb._before[5550 + i] = Vector2(i * 0.1, -3.0)
		fb._now[5550 + i] = Vector2(i * 0.1, -2.0)
		fb._vel[5550 + i] = Vector2.UP
		fb._radius[5550 + i] = 0.18
	fb._drawn[key] = ids
	fb._sets[key] = fb._make_set(key)
	fb._signature = key
	fb._draw(0.5)
	assert_eq(fb.edge_count(key), 138)
	assert_eq(fb._volley.visible, 138)
	assert_eq(fb._volley._body.visible_instance_count, 138)
	assert_eq(fb.core_count(key), 0)
	assert_eq(fb.trail_count(key), 0)
	assert_eq(fb.light_requests(), 3)
	assert_eq(pack.live_count(FireballViews.PACK_FAMILY), 0)
	var raw := PackedFloat32Array(
		[0.0, 0.0, 0.24, 1.5, 0.0, 0.24, 0.0, 0.57, -0.264, 0.0, 0.0, 0.33]
	)
	var data: Array
	for i in 11:
		data = fb._row_writer.ember_rows([173], raw, 1, 1.1, 1.3, 0.1)
	var head: PackedFloat32Array = data[0]
	assert_eq(head.size(), 12)
	assert_eq(Vector3(head[3], head[7], head[11]), Vector3(1.5, 0.57, 0.33))
	assert_almost_eq(head[5], 0.312, 0.00001)
	assert_almost_eq(head[8], -0.312, 0.00001)
	var cards: PackedFloat32Array = data[1]
	assert_eq(cards.size(), 32 * 16)
	var points: PackedFloat32Array = data[2]
	assert_true(points.size() > 0 and points.size() <= 20 * 12)
	fb._drawn[key] = []
	fb._draw(1.0)
	assert_eq(fb._volley.visible, 0)
	assert_eq(fb._volley._flame.visible_instance_count, 0)
	assert_eq(fb._volley._spark.visible_instance_count, 0)
	assert_eq(fb._volley._body.visible_instance_count, 0)
	assert_eq(fb.light_requests(), 0)
	ViewPrefs.effects_density = old
