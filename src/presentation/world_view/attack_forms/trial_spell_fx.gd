extends SpellShapes
## Keep mutation and relic interactions in the same eight material batches
## as the shared spell effects. The campaign has no trial state to read.


func sync(
	zones: Dictionary, live: Array, fx: Dictionary, tick: int, pack: bool, focus := Vector2.ZERO
) -> void:
	var trial: Dictionary = zones.get("trial", {})
	begin(tick, trial.get("player", focus))
	if not trial.get("paused", false):
		if not trial.is_empty():
			_traces(trial)
		draw_spells(zones, live, fx, tick, pack, trial)
		for e: Array in trial.get("effects", []):
			_magic(e)
	finish()


func _traces(t: Dictionary) -> void:
	var start := SimPlane.to_3d(t.origin, 0.06)
	if t.thread > 0.0:
		var end := SimPlane.to_3d(t.end, 0.06)
		var a := minf(1, t.thread * 3.0)
		var n := clampi(ceili(start.distance_to(end) * 4.0), 4, 36)
		for i in n:
			var u := fposmod(float(i) / n + time * 0.51, 1.0)
			var p := start.lerp(end, u) + around(i * 2.4) * 0.12
			var h := 0.08 + 0.18 * sin(u * PI)
			fleck(p + UP * h, UP * 0.11, 0.052, Color(GOLD, a), i)
		patch(start, 0.72, GOLD, a * 0.53)
		patch(end, 0.72, GOLD, a * 0.53)
	if t.image > 0.0:
		var fade := minf(1.0, t.image * 3.0)
		patch(start, 1.2, ICE, fade * 0.63)
		for i in 7:
			var d := around(i * TAU / 7.0)
			shard(
				start + d * 0.55,
				UP * (0.32 + 0.23 * variation(i)) - d * 0.12,
				0.095,
				Color(ICE, fade),
				i
			)
	for p: Vector2 in t.touch:
		_key(SimPlane.to_3d(p, 0.16))
	for p: Vector2 in t.needles:
		shard(SimPlane.to_3d(p, 0.41), UP * 0.66, 0.13, ICE)
	for i in t.trails.size():
		var trail: Array = t.trails[i]
		_flame_front(
			SimPlane.to_3d(trail[0]),
			SimPlane.to_3d(trail[1]),
			0.58,
			minf(1, float(trail[2]) * 3.0),
			17 + 53 * i,
			false
		)


func _flame_front(a: Vector3, b: Vector3, r: float, fade: float, key: int, tall: bool) -> void:
	var n := clampi(ceili((a.distance_to(b) + 0.34) * (1.6 + density)), 2, 40)
	for i in n:
		var s := key + i
		var p := a.lerp(b, float(i) / (n - 1)) + around(i * 2.4) * r * 0.28
		var h := (0.69 + variation(s) * 0.67) * (1.64 if tall else 0.82) * fade
		flame(p, h, minf(0.5, 0.22 + r * 0.4) * fade, fade * 0.88, s)
		if i % 2 == 0:
			coals(p, maxf(0.74, r * 1.45), 0.76 * fade, s)
		var u := fposmod(time * 1.24 + variation(s), 1.0)
		var ember := p + UP * (u * h * 1.55) + around(i * 2.7) * u * 0.41
		fleck(ember, UP * 0.11, 0.033, Color(GOLD, fade * (1.0 - u)))


## Entries carry the spell's actual ends, radius, remaining life and stable
## root. Never extrapolate a wall or a charge blocker beyond its hit area.
func _magic(e: Array) -> void:
	var id := StringName(e[0])
	var a := SimPlane.to_3d(e[1])
	var b := SimPlane.to_3d(e[2])
	var r := maxf(0.08, float(e[3]))
	var fade := clampf(float(e[4]) * 5.0, 0.0, 1.0)
	var key := int(e[5])
	var ray := b - a
	var d := ray.normalized() if ray.length_squared() > 0.00001 else Vector3.FORWARD
	match id:
		&"firewalk", &"furnace_wall":
			_flame_front(a, b, r, fade, key, id == &"furnace_wall")
		&"glacier_gate":
			var count_pillars := clampi(ceili(ray.length() * 2.45), 2, 26)
			for i in count_pillars:
				var p := a.lerp(b, float(i) / (count_pillars - 1))
				var h := (0.89 + 0.72 * variation(i + key)) * fade
				var j := around(i * 2.4) * 0.28
				shard(p, UP * h + j, 0.34 * h, Color(ICE, fade), i)
				shard(p + j, UP * h * 0.64 - j * 0.35, 0.23 * h, Color(ICE, fade), i + 7)
				patch(p, 0.88, ICE, fade * 0.49, key + i)
		&"red_thread":
			tether(a + BODY, b + BODY, 0.045, Color(BLOOD, fade), key)
			tether(a + BODY, b + BODY, 0.028, Color(ROSE, fade), key + 1)
			for i in 6:
				var u := fposmod(i / 6.0 + time * 0.85, 1.0)
				var p := a.lerp(b, u) + BODY
				fleck(p, d * 0.27, 0.075, ROSE, i)
		&"thunderstep":
			patch(a, 0.65, ARC, fade)
			patch(b, 0.65, ARC, fade)
			tether(a + BODY * 0.42, b + BODY * 0.42, 0.049, Color(ARC, fade), key)
			for i in 9:
				var u := fposmod(variation(i) + time * 1.42, 1.0)
				fleck(a.lerp(b, u) + BODY * 0.4, UP * 0.22, 0.043, ICE, i)
		&"ember":
			_orb(b + BODY, FIRE, key)
			flame(b + BODY * 0.8, 0.61, 0.21, fade, key)
			for i in 4:
				fleck(b + BODY - d * (0.26 + 0.15 * i), d * 0.18, 0.061, GOLD, i)
		&"crescent":
			var turn := time * 12.0 + key
			var blade := Basis(UP, turn).scaled(Vector3.ONE * clampf(r * 1.5, 0.58, 1.05))
			emit(Form.BLADE, b + BODY, blade, ROSE, 1.6, key)
			for i in 5:
				var at := b + BODY - d * (0.07 + 0.13 * i)
				glow(at, 0.28 - 0.03 * i, BLOOD, (0.5 - i * 0.08) * fade, i)
		&"hail":
			shard(b + BODY - d * 0.69, d * 1.07, 0.14, ICE, key)
			glow(b + BODY, 0.22, ICE, 0.54)
		&"acid":
			_orb(b + BODY, ACID, key)
			fleck(b + BODY - d * 0.61, d * 0.48, 0.127, ACID, key)
		&"blight_bloom":
			for i in 5:
				var v := around(time * 2.6 + TAU * i / 5.0)
				shard(b + UP * 1.67, (v + UP * 0.62) * 0.42, 0.09, ACID, i)
			glow(b + UP * 1.81, 0.34, ACID, 0.66)
		&"ward":
			for i in 7:
				var v := around(time * 1.95 + TAU * i / 7.0)
				shard(b + v * 0.78 + UP * 0.48, UP * 0.52, 0.14, Color(ROSE, 0.76), i)
		&"charged_step":
			for i in 2:
				glow(b + around(time * 3.7 + PI * i) * 0.57 + UP * 0.31, 0.19, ICE, 0.9, i)
