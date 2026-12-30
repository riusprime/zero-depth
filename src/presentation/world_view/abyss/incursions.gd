extends RefCounted
## A small, tilted singularity opens at each scripted spawn. Faceted chips
## flow toward each threatened pillar, then converge on impact. The two
## amber studs above each pillar show integrity even without motion.
const Art := preload("abyss_art.gd")
const Stone := preload("heart_stone.gd")
const BOUNDS := AABB(Vector3(-20, -1, -20), Vector3(40, 10, 40))
var mouths: MultiMeshInstance3D
var shards: MultiMeshInstance3D
var _flow: ShaderMaterial
var _lit: ShaderMaterial


func build(host: Node3D) -> void:
	_flow = Art.optical(preload("rift.gdshader"), 0, true)
	_flow.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	mouths = Art.batch(host, "Incursions", Art.ball(), _flow, 2, BOUNDS)
	var chip := Stone.new()
	chip.seed_crystal(Vector3.ZERO, 0.42, 1.0, Stone.SUN)
	_lit = Art.optical(preload("cinder.gdshader"), 0, true)
	shards = Art.batch(host, "CoreGuard", chip.mesh(), _lit, 88, BOUNDS)


func draw(s: Dictionary, hero: Vector3, time: float, sub: float) -> void:
	var gates := 0
	var count := 0
	if s.state == &"defense":
		_flow.set_shader_parameter(&"time_s", time)
		_flow.set_shader_parameter(&"abyss_hero", hero)
		_lit.set_shader_parameter(&"abyss_hero", hero)
		count = _health(s)
		var side := int(s.get("defense_side", -1))
		if side >= 0 and not (int(s.shattered) & (1 << side)):
			count = _beacon(count, s, side, time)
		for attack: Dictionary in s.incursions:
			var target := SimPlane.to_3d(s.anchors[attack.side] - s.center, 1.71)
			var pos := SimPlane.to_3d(attack.pos - s.center, 1.0)
			if attack.portal:
				var age := float(attack.age) + sub
				var growth := smoothstep(0.0, 31.0, age)
				var closing := float(attack.get("portal_end", attack.tell))
				growth *= 1.0 - smoothstep(closing - 8.0, closing + 28.0, age)
				var portals := 2 if attack.pair else 1
				for k in portals:
					var at: Vector2 = attack.hunter if k > 0 else attack.mouth
					var p := SimPlane.to_3d(at - s.center, 1.21)
					var axis := Art.SCREEN * Basis(Vector3.BACK, -0.3 + k * 0.6)
					var body := Basis.from_scale(Vector3(0.91, 1.2, 0.48) * maxf(0.01, growth))
					var args := Vector4(float(k), 1.0 - k, Art.fraction(age, attack.tell), 1.0)
					Art.put(mouths, gates, Transform3D(axis * body, p), args)
					gates += 1
					count = _halo(count, p, time, growth, k == 0)
			if attack.alive or attack.age < attack.tell:
				count = _trace(count, pos, target, attack.windup, time)
	mouths.multimesh.visible_instance_count = gates
	shards.multimesh.visible_instance_count = count


## A tall double chevron and four stone brackets identify a single landing.
## Keep the foot of the pillar open for heroes intercepting a strike.
func _beacon(first: int, s: Dictionary, side: int, time: float) -> int:
	var feet := SimPlane.to_3d(s.anchors[side] - s.center)
	var wave := 0.0 if ViewPrefs.reduced_motion else sin(time * 4.2)
	var mark := feet + Vector3.UP * 3.12 + Art.SCREEN.y * (0.50 + wave * 0.09)
	var count := first
	for row in 2:
		var tip := mark + Art.SCREEN.y * (0.45 * row)
		for hand: int in [-1, 1]:
			var center := tip + Art.SCREEN.x * (hand * 0.32) + Art.SCREEN.y * 0.21
			var axis := Art.SCREEN * Basis(Vector3.BACK, -hand * 0.99)
			var body := Basis.from_scale(Vector3(0.39, 1.03, 0.33))
			var light := Vector4(0.0, 0.96, 0.89, 1.65 - row * 0.62)
			Art.put(shards, count, Transform3D(axis * body, center), light)
			count += 1
	var radius := 1.51 + 0.08 * wave
	var turn := 0.0 if ViewPrefs.reduced_motion else 0.13 * time
	for wing in 4:
		for j in 3:
			var angle := wing * PI * 0.5 + (j - 1) * 0.28 + turn
			var radial := Vector3.RIGHT.rotated(Vector3.UP, angle)
			var at := feet + radial * radius + Vector3.UP * 0.18
			var axis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, PI * 0.5)
			var body := Basis.from_scale(Vector3(0.22, 0.54, 0.31))
			var light := Vector4(0.0, 0.95, 0.93, 1.0 if j == 1 else 0.7)
			Art.put(shards, count, Transform3D(axis * body, at), light)
			count += 1
	return count


func _health(s: Dictionary) -> int:
	var count := 0
	for i in 4:
		if int(s.shattered) & (1 << i):
			continue
		var hp := 1 if int(s.cracked) & (1 << i) else 2
		var active := i == int(s.get("defense_side", -1))
		for j in hp:
			var mark := SimPlane.to_3d(s.anchors[i] - s.center, 2.95)
			mark += Art.SCREEN.x * (j - (hp - 1) * 0.5) * 0.48
			var xf := Transform3D(Art.SCREEN.scaled(Vector3.ONE * 0.46), mark)
			var light := Vector4(0, 1.0, 0.97, 1.17) if active else Vector4(0, 0.23, 0.55, 0.91)
			Art.put(shards, count, xf, light)
			count += 1
	return count


func _halo(first: int, p: Vector3, time: float, growth: float, gold: bool) -> int:
	if ViewPrefs.reduced_motion:
		time = 0.0
	var n := 6 if ViewPrefs.effects_density == "low" else 14
	for i in n:
		var theta := i * TAU / n + time * 0.92
		var spin := Art.SCREEN * Basis(Vector3.BACK, theta)
		var radius := 1.39 + 0.27 * sin(i * 3.04 + time)
		var at := p + spin.y * radius * growth
		var axis := spin * Basis(Vector3.BACK, 1.09)
		var body := Vector3(0.13, 0.34, 0.16) * maxf(0.001, growth)
		var xf := Transform3D(axis * Basis.from_scale(body), at)
		Art.put(shards, first + i, xf, Vector4(0.0, 0.87 if gold else 0.0, 0.84, 0.87))
	return first + n


func _trace(first: int, p: Vector3, to: Vector3, progress: float, time: float) -> int:
	if p.distance_squared_to(to) < 0.02:
		return first
	if ViewPrefs.reduced_motion:
		time = 0.0
	var n := 5 if ViewPrefs.effects_density == "low" else 10
	var axis := Art.beam(p, to).basis.orthonormalized()
	for i in n:
		var u := fposmod(time * 0.48 + float(i) / n, 1.0)
		var at := p.lerp(to, u) + Vector3.UP * (0.61 * sin(PI * u))
		var size := maxf(0.001, sin(PI * u)) * (0.77 + progress)
		var body := Vector3(0.16, 0.41, 0.13) * size
		var pose := Transform3D(axis * Basis.from_scale(body), at)
		Art.put(shards, first + i, pose, Vector4(u, 0.88, 0.43, 0.77 + progress))
	return first + n
