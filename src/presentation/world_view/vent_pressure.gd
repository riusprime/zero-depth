extends RefCounted
## Open pressure front and the floor's reflected heat. These keep a readable
## radius even when no VFX atlas is available or the hero budget is full.
const Collar := preload("vent_collar.gd")
const LOBES := 9
const HISS := Color("#B3D0E2")
const FIRE := Color("#FF6A16")


static func _point(angle: float, r: float, height: float) -> Vector3:
	return Vector3(cos(angle) * r, height, sin(angle) * r)


static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	return st


static func _v(st: SurfaceTool, p: Vector3, c: Color, strength: float) -> void:
	st.set_color(Color(c, strength))
	st.add_vertex(p)


## A pointed crest rolling back over a slate-coloured trailing face. The
## cuts go to zero at different places so the floor shows through.
static func crest(half_arc: float = PI) -> ArrayMesh:
	var st := _start()
	var tint := [Color("#57728D"), Color("#9BAFC4"), Color("#FFF7E9"), Color("#E7F5FF")]
	var weight := [0.0, 0.53, 1.0, 0.08]
	var sector := half_arc < PI - 0.0001
	var step := TAU / LOBES
	for i in LOBES:
		var first := step * i + 0.088 * sin(i * 2.17)
		var last := step * (i + 1) + 0.088 * sin(((i + 1) % LOBES) * 2.17)
		var h := 0.10 + 0.083 * cos(i * 2.47)
		var prev := []
		var alpha := 0.0
		for j in 8:
			var u := float(j) / 7.0
			var a := lerpf(first, last, u)
			var curl := sin(PI * pow(u, 1.45))
			var peak := 0.045 + h * curl
			var w := 0.07 + 0.15 * curl
			var now := [
				_point(a - w * 0.75, 0.96 - w, 0.01),
				_point(a - w * 0.23, 0.92 - 0.07 * curl, peak * 0.68),
				_point(a, 0.966, peak),
				_point(a, 1.0, 0.008)
			]
			var strength := 0.18 + 0.82 * curl
			# Pressure Valve channels the same crest through the next attack's
			# cone. Use the unwrapped angle so neither lip wraps at the seam.
			if sector:
				var turns := [a - w * 0.75, a - w * 0.23, a, a]
				for k in 4:
					var v: Vector3 = now[k]
					var angle := (clampf(turns[k] / TAU, 0.0, 1.0) * 2.0 - 1.0) * half_arc
					now[k] = _point(angle, Vector2(v.x, v.z).length(), v.y)
				strength *= smoothstep(0.0, 0.19, minf(a, TAU - a))
			if j > 0:
				for n in 3:
					var m := n + 1
					_v(st, prev[n], tint[n], weight[n] * alpha)
					_v(st, prev[m], tint[m], weight[m] * alpha)
					_v(st, now[n], tint[n], weight[n] * strength)
					_v(st, now[n], tint[n], weight[n] * strength)
					_v(st, prev[m], tint[m], weight[m] * alpha)
					_v(st, now[m], tint[m], weight[m] * strength)
			prev = now
			alpha = strength
	st.index()
	return st.commit()


## Warm streaks refocus as the air rolls out. Each run has a soft spine
## and transparent ends so it never draws a line over a paving seam.
static func wake() -> ArrayMesh:
	var st := _start()
	for k in 16:
		var azimuth := TAU * k / 16.0 + 0.13 * cos(8.33 * k)
		var inner := 0.34 + 0.16 * sin(k * 1.12)
		var wide := 0.14 + 0.075 * sin(5.41 * k)
		var head := 0.94 + 0.046 * cos(k * 2.17)
		var brightness := 0.38 + 0.14 * cos(k * 5.32)
		var prev := []
		var alpha := 0.0
		for j in 8:
			var u := float(j) / 7.0
			var arch := sin(u * PI)
			var r := lerpf(inner, head, u)
			var a := azimuth - 0.29 * (1.0 - u) * (1.0 - u)
			var now := [
				_point(a, r, 0.028),
				_point(a + wide * arch, r, 0.028),
				_point(a - wide * arch, r, 0.028)
			]
			var strength := brightness * arch * arch
			if j > 0:
				for n in [1, 2]:
					_v(st, prev[0], Color.WHITE, alpha)
					_v(st, prev[n], Color.WHITE, 0.0)
					_v(st, now[0], Color.WHITE, strength)
					_v(st, now[0], Color.WHITE, strength)
					_v(st, prev[n], Color.WHITE, 0.0)
					_v(st, now[n], Color.WHITE, 0.0)
			prev = now
			alpha = strength
	st.index()
	return st.commit()


## An attached valve jet uses the atlas's actual painted nozzle at its
## base. Direct it away from the head in projection as well as in 3D.
static func _jet(
	layer: VfxCore, point: Vector3, d: Vector3, width: float, length: float, c: Color, cell: int
) -> void:
	var basis := layer._cam_basis
	var roll := atan2(d.dot(basis.y), d.dot(basis.x)) - PI * 0.5
	var jet := layer._facing(point, width, length, false, roll)
	# The atlas has about 8 % clear space below both painted nozzles.
	jet.origin -= jet.basis.y * 0.086
	layer._put(&"steam", jet, c, cell, 0.0, cell * 0.3)


static func draw_ports(layer: VfxCore, collar: Collar, tick: int) -> void:
	if not collar.visible:
		return
	var calm := ViewPrefs.reduced_motion
	var sparse := ViewPrefs.effects_density == "low" or calm
	for k in 2:
		var p := collar.nozzle(k)
		var d := collar.exhaust(k)
		var front := maxf(d.dot(layer._cam_basis.z), 0.0)
		var axis := (d + Vector3.UP * (0.32 - front * 0.52)).normalized()
		if collar.release_left > 0.0:
			var u := 1.0 - collar.release_left / Collar.RELEASE
			var air := 1.0 - smoothstep(0.17, 0.81, u)
			var blast := 0.57 if calm else (0.46 + smoothstep(0.0, 0.29, u) * 0.85)
			var reach := blast * (1.0 - 0.32 * front)
			if air > 0.01:
				_jet(layer, p, axis, reach * 0.69, reach, Color(HISS, air * 0.89), k)
			if not sparse:
				var end := p + axis * (0.48 + u * 0.78) + Vector3.UP * (u * u * 0.31)
				var puff := Color(HISS, 0.40 * sin(u * PI))
				var xf := layer._facing(end, 0.39 + u * 0.44, 0.38 + u * 0.61, true, k - u * 0.7)
				layer._put(&"smoke", xf, puff, 3 - k, 0.018 + 0.085 * u, k)
				if air > 0.01:
					layer.streak(&"spark", p, p + axis * 0.54, 0.11, Color(FIRE, air * air), k)
		elif collar.warning or collar.spent:
			var u := fmod(float(tick + k * 19) / 35.0, 1.0)
			if not sparse:
				var s := 0.51 if collar.spent else 0.32
				var drift := p + d * (u * 0.21 + 0.052) + Vector3.UP * u * s
				var xf := layer._facing(
					drift, s * (0.25 + 0.56 * u), s * (0.61 + u), true, 0.22 - k * 0.44
				)
				var tint := Color(HISS, (0.42 if collar.spent else 0.33) * sin(PI * u))
				layer._put(&"smoke", xf, tint, k, 0.018 + 0.11 * u, k)
			if collar.warning:
				layer.sprite(&"glow", p, 0.48, Color(FIRE, 0.54), 0, 0)
			elif collar.exhale > 0.05:
				var exhaust := 0.37 + collar.exhale * 0.42
				var pale := Color(0.42, 0.66, 0.81, 0.59 * collar.exhale)
				_jet(layer, p, axis, exhaust * 0.57, exhaust, pale, k)


## A few gusts of kicked-up vapour drift along the wave. Keep the centre
## empty and the pressure front at the release site even on a dash.
static func draw_froth(layer: VfxCore, at: Vector3, radius: float, u: float) -> void:
	if ViewPrefs.reduced_motion or ViewPrefs.effects_density == "low" or u <= 0.045:
		return
	for k in LOBES:
		var a := TAU * (k + 0.55) / LOBES - 0.07 * u
		var d := _point(a, 1.0, 0.0)
		var p := at + d * radius * (0.79 + 0.14 * u)
		p.y += 0.046 + u * (0.10 + 0.075 * cos(k * 2.47))
		var size := (0.77 + 0.28 * sin(k * 3.43)) * (0.71 + u)
		var alpha := 0.19 * smoothstep(0.05, 0.25, u) * (1.0 - smoothstep(0.25, 1.0, u))
		# Lie parallel to the paving so a low puff never cuts a horizontal
		# line into the floor. Stretch the leading wisps along the wave.
		var xf := layer._flat(p, size, -a - PI * 0.5)
		xf.basis.y *= 0.32 + 0.14 * u
		layer._put(&"smoke", xf, Color(HISS, alpha), k % 4, 0.025 + u * 0.17, k * 0.17)
