extends RefCounted
## Low, worn inlays. One static mesh per room, lit by the stage and drawn below
## the ground warnings, with a second layer only where the workings are exposed.
const STONE := preload("res://assets/textures/kit/stone_hollow_crown.png")
const FINISH := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec2 p;
void vertex(){ p=VERTEX.xz; }
void fragment(){
	vec2 edge=min(UV,1.0-UV) / max(fwidth(UV),vec2(0.001));
	float d=min(edge.x,edge.y);
	float rough=texture(grain,p*0.16).g-0.65;
	float pits=texture(grain,p.yx*0.73).g-0.65;
	float n=clamp(rough*7.7+pits*4.6,-0.6,0.6);
	float bevel=smoothstep(0.05,1.55,d+0.74*n);
	float rim=bevel*(1.0-smoothstep(1.0,2.4,d+0.3*n));
	float warm=0.48+0.48*bevel+0.37*rim+0.58*n;
	ALBEDO=COLOR.rgb*warm;
	EMISSION=COLOR.rgb*(0.041+0.068*rim);
	METALLIC=UV2.x;
	ROUGHNESS=clamp(0.93-0.55*UV2.x-0.26*n,0.32,1.0);
	ALPHA=UV2.y*clamp(0.94+0.29*n,0.62,1.0);
}
"""
const BRASS := Color("#ab7940")
const AGED := Color("#735338")
const BROWN := Color("#634d3e")
const PATINA := Color("#665f47")
const IRON := Color("#33323c")
const DARK := Color("#25222a")
const LEAF := Color("#777736")
const GREEN := Color("#394a35")
const INK := Color("#29362c")
const AMBER := Color("#bb7330")
const CLAY := Color("#ae5639")
const TEAL := Color("#356566")
const BONE := Color("#dfb173")
const LAKE := Color("#24535a")
const SUN := Color("#d78738")
const ZERO := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _st := SurfaceTool.new()
var _pivot := ZERO
var _alpha := 0.81
var _gloss := 0.0


func build(biome: StringName, size: Vector2, seed: int) -> MeshInstance3D:
	return tile_from(pack(biome, size, seed))


func pack(biome: StringName, size: Vector2, seed: int) -> Array:
	_rng.seed = seed ^ 94873
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match biome:
		&"wispwood":
			_orchard()
		&"belfry":
			_escapement()
		&"hanging_market":
			_mosaic()
	_approaches(biome, size)
	_edge(biome, size)
	return _st.commit_to_arrays()


static func tile_from(surface: Array) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	var tile := MeshInstance3D.new()
	tile.name = "Court"
	tile.mesh = mesh
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(FINISH)
	mat.set_shader_parameter(&"grain", STONE)
	mat.render_priority = -58
	tile.material_override = mat
	tile.position.y = 0.012
	return tile


func _corner(v: Vector2, uv: Vector2) -> void:
	_st.set_uv(uv)
	_st.add_vertex(Vector3(v.x, 0.0, v.y))


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, dye: Color) -> void:
	_st.set_color(dye.srgb_to_linear())
	_st.set_uv2(Vector2(_gloss, _alpha))
	_st.set_normal(Vector3.UP)
	_corner(a + _pivot, ZERO)
	_corner(b + _pivot, Vector2.RIGHT)
	_corner(c + _pivot, Vector2.ONE)
	_corner(c + _pivot, Vector2.ONE)
	_corner(d + _pivot, Vector2.DOWN)
	_corner(a + _pivot, ZERO)


func _mark(at: Vector2, arm: Vector2, wide: float, color: Color) -> void:
	var v := arm.orthogonal().normalized() * wide
	_quad(at - arm - v, at - arm + v, at + arm + v, at + arm - v, color)


func _arch(a: float, b: float, ri: float, ro: float, col: Color) -> void:
	var u := Vector2.from_angle(a)
	var v := Vector2.from_angle(b)
	_quad(u * ri, u * ro, v * ro, v * ri, col)


func _ring(n: int, inner: float, width: float, dye: Color, pad := 0.008, phase := 0.0) -> void:
	for i in n:
		var a := phase + TAU * i / n
		_arch(
			a + pad * 0.5,
			a + TAU / n - pad * 0.5,
			inner,
			inner + width,
			dye.darkened(_rng.randf() * 0.13)
		)


func _diamond(p: Vector2, arm: Vector2, w: float, tint: Color) -> void:
	var n := arm.orthogonal().normalized() * w
	_quad(p - arm, p - n, p + arm, p + n, tint)


## Tangled roots and undergrowth have grown through the ancient seed beds.
func _orchard() -> void:
	_alpha = 0.53
	_ring(76, 6.12, 0.71, INK, 0.004)
	_ring(76, 6.91, 0.23, GREEN, 0.005, 0.022)
	_ring(48, 3.54, 0.28, GREEN, 0.007)
	for i in 12:
		var t := TAU * i / 12.0
		var u := Vector2.from_angle(t)
		var v := u.orthogonal()
		_alpha = 0.48
		var start := u * 1.35
		for j in 8:
			var k := j / 8.0
			var h := (j + 1) / 8.0
			var x := Vector2.from_angle(t + 0.22 * k) * (1.35 + k * 4.69)
			var y := Vector2.from_angle(t + 0.22 * h) * (1.35 + h * 4.69)
			var a := v * sin(PI * k) * 0.57
			var b := v * sin(PI * h) * 0.57
			_quad(x - a, y - b, y - b * 0.74, x - a * 0.74, INK)
			_quad(x + a, y + b, y + b * 0.67, x + a * 0.67, LEAF)
			start = y
		_alpha = 0.62
		_diamond(start, u * 0.59, 0.2, BROWN)
		_diamond(start, u * 0.34, 0.09, LEAF)
		var cluster := u * _rng.randf_range(5.8, 7.4)
		_root(t, _rng.randf_range(6.7, 7.85))
		_litter(cluster, 27)
	_litter(Vector2(1.8, 2.6), 13)
	_litter(Vector2(-2.8, -1.7), 19)


func _root(t: float, r: float) -> void:
	var sign_x := 1 if _rng.randi() % 2 == 0 else -1
	var old := Vector2.from_angle(t) * r
	var dir := Vector2.from_angle(t + PI * 0.29 * sign_x)
	for i in 17:
		var f := 1.0 - i / 17.0
		dir = dir.rotated(_rng.randf_range(-0.45, 0.5) - 0.07 * sign_x)
		var new := old + dir * _rng.randf_range(0.19, 0.43)
		var a := dir.orthogonal() * f
		var mid := (old + new) * 0.5
		_alpha = 0.42
		_mark(mid, dir * 0.27, 0.21 * f, INK)
		_alpha = 0.74
		_mark(mid, dir * 0.229, 0.103 * f, BROWN)
		_mark(mid + a * 0.04, dir * 0.216, 0.027 * f, Color("#978149"))
		if i % 4 == 1:
			_diamond(new + a * 0.14, a * 0.21, 0.093 * f, GREEN)
		old = new


func _litter(center: Vector2, count: int) -> void:
	for i in count:
		var u := Vector2.from_angle(_rng.randf() * TAU)
		var at := center + u * pow(_rng.randf(), 1.6) * 1.79
		var v := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.073, 0.18)
		var shade := AMBER.lerp(LEAF, _rng.randf()).darkened(_rng.randf() * 0.25)
		_alpha = 0.49
		_diamond(at + Vector2(0.021, 0.026), v * 1.12, v.length() * 0.66, INK)
		_alpha = 0.98
		_diamond(at, v, v.length() * 0.52, shade)


## Brass indexing plates, rivets, a star wheel and the west/east gear wells.
func _escapement() -> void:
	_gloss = 0.32
	_ring(84, 5.91, 0.64, DARK, 0.0)
	_ring(84, 5.97, 0.51, AGED, 0.002)
	_ring(84, 6.39, 0.073, BRASS, 0.004)
	_ring(72, 5.98, 0.04, BRASS, 0.005)
	_ring(60, 4.24, 0.1, PATINA, 0.005)
	_ring(60, 4.37, 0.06, BRASS, 0.002)
	_ring(32, 1.54, 0.2, AGED)
	_ring(32, 1.72, 0.06, BRASS)
	for i in 60:
		var t := TAU * i / 60.0
		var u := Vector2.from_angle(t)
		var v := u.orthogonal()
		if i % 5:
			_mark(u * 6.13, u * 0.12, 0.034, DARK)
			_mark(u * 6.307, u * 0.026, 0.02, BRASS)
		else:
			_mark(u * 6.25, u * 0.51, 0.13, DARK)
			_mark(u * 6.25, u * 0.47, 0.097, BRASS)
			_diamond(u * 6.18, u * 0.21, 0.086, AGED)
			_diamond(u * 5.16, u * 0.51, 0.184, AGED)
			_diamond(u * 5.16, u * 0.39, 0.092, BRASS)
			for sign_x: float in [-1, 1]:
				_mark(u * 6.23 + v * 0.24, v * 0.048, 0.05, DARK)
				_mark(u * 6.23 + v * 0.24, v * 0.025, 0.027, BRASS)
			_alpha = 0.42
			_diamond(u * 2.85, u * 0.96, 0.41, PATINA)
			_alpha = 0.84
	_mechanism(ZERO, 1.12, 18)
	for i in 4:
		var at := Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * 8.62
		_mechanism(at, 1.15, 20)
		_mechanism(at + at.orthogonal().normalized() * 1.97, 0.69, 12)
	_pivot = ZERO


func _mechanism(at: Vector2, r: float, count: int) -> void:
	_pivot = at
	_alpha = 0.78
	_ring(count * 2, 0.003, r * 1.31, DARK, 0.0)
	_ring(count * 2, r * 1.26, r * 0.11, IRON, 0.0)
	_ring(count * 2, r * 1.35, r * 0.055, AGED)
	_ring(count * 2, r * 0.75, r * 0.24, AGED, 0.0)
	_ring(count * 2, r * 0.79, r * 0.036, BRASS, 0.0)
	_ring(count, r * 0.19, r * 0.14, AGED, 0.0)
	for j in count:
		var dir := Vector2.from_angle(j * TAU / count)
		_mark(dir * r * 1.06, dir * r * 0.112, r * 0.083, AGED)
		if j % 3 == 0:
			_mark(dir * r * 0.53, dir * r * 0.24, r * 0.078, PATINA)
		if j % 4 == 0:
			_mark(dir * r * 1.31, dir * r * 0.036, r * 0.036, BRASS)


## Fired clay tesserae form a broad eight-pointed rose, worn through the
## middle. Two different frets break the symmetry of the outer compass.
func _mosaic() -> void:
	_alpha = 0.58
	_ring(96, 5.43, 0.17, TEAL)
	_ring(96, 6.67, 0.15, CLAY)
	_ring(72, 4.91, 0.23, CLAY, 0.006, 0.03)
	for i in 64:
		var t := TAU * i / 64
		var u := Vector2.from_angle(t)
		var v := u.orthogonal()
		var tint := TEAL if i % 2 == 0 else CLAY
		_alpha = 0.63
		_quad(
			u * 5.65 - v * 0.266,
			u * 6.59 - v * 0.31,
			u * 6.59 + v * 0.31,
			u * 5.65 + v * 0.266,
			BONE
		)
		_alpha = 0.87
		_diamond(u * 6.12, u * 0.49, 0.283, tint)
		_diamond(u * 6.12, u * 0.18, 0.102, BONE)
		if i % 4 == 0:
			_diamond(u * 7.23, u * 0.37, 0.224, CLAY)
			_diamond(u * 7.23, u * 0.21, 0.113, BONE)
	_alpha = 0.46
	for i in 8:
		var t := TAU * i / 8
		var u := Vector2.from_angle(t)
		var v := u.orthogonal()
		for sign_x: float in [-1, 1]:
			var shoulder := u * 3.18 + v * 0.93 * sign_x
			_quad(u * 4.93, shoulder, u * 2.01, u * 2.83, TEAL)
			_quad(u * 4.31, shoulder - v * 0.33 * sign_x, u * 2.33, u * 2.71, CLAY)
		_diamond(u * 3.39, u * 0.46, 0.24, SUN)
		_diamond(u * 1.39, u * 0.88, 0.481, TEAL)
		_diamond(u * 1.39, u * 0.61, 0.301, BONE)
	_ring(36, 0.71, 0.19, CLAY)


## Keep the visual language visible when a player kites the boss beyond
## the centre. The runs stop well inside the real doorway and exit.
func _approaches(biome: StringName, size: Vector2) -> void:
	for i in 4:
		var arm := Vector2.from_angle(PI * (i * 0.5 + 0.25))
		var across := arm.orthogonal()
		var reach := minf(size.x, size.y) * 0.63
		match biome:
			&"wispwood":
				for n in 3:
					var f := 9.6 + n * 5.7
					if f + 5.0 > reach:
						break
					for j: float in [-1, 1]:
						var dir := arm.rotated(j * (0.14 + n * 0.095))
						var point := dir * f
						_litter(point, 28)
						_root(dir.angle(), f)
						for k in 6:
							var vine := dir.rotated(0.39 * k)
							var base := point + vine * _rng.randf_range(0.16, 0.87)
							_alpha = 0.76
							_diamond(base, vine * 0.33, 0.16, INK)
							_diamond(base, vine * 0.28, 0.13, LEAF)
			&"belfry":
				for j: float in [-1, 1]:
					for n in 9:
						var r := 10.3 + n * 1.6
						if r > reach:
							break
						var at := arm * r + across * j * 0.59
						_alpha = 0.74
						_mark(at, arm * 0.79, 0.147, DARK)
						_mark(at, arm * 0.77, 0.071, PATINA)
						_mark(at + arm * 0.65, arm * 0.037, 0.038, BRASS)
						if n % 3 == 2:
							_mark(arm * r, across * 0.91, 0.24, DARK)
							_mark(arm * r, across * 0.86, 0.189, AGED)
							_mark(arm * r + across * j * 0.74, arm * 0.056, 0.055, BRASS)
				for s: float in [-1.0, 1.0]:
					_pivot = arm * 15.3 + across * s * 5.04
					_alpha = 0.69
					for sign_x: float in [-1, 1]:
						_mark(arm * sign_x * 1.44, across * 1.51, 0.063, AGED)
						_mark(across * sign_x * 1.44, arm * 1.51, 0.063, AGED)
					for n in 7:
						_mark(arm * (n - 3) * 0.32, across * 1.15, 0.089, DARK)
						_mark(arm * ((n - 3) * 0.32 + 0.086), across * 1.15, 0.026, PATINA)
					_pivot = ZERO
			&"hanging_market":
				_alpha = 0.68
				for sign_x: float in [-1, 1]:
					for n in 20:
						var r := 7.94 + n * 0.75
						if r > reach:
							break
						var pos := arm * r + across * sign_x * 1.8
						_mark(pos, arm * 0.369, 0.198, BONE)
						_diamond(pos, arm * 0.329, 0.173, CLAY if n % 2 == 0 else TEAL)
						if n % 5 == 1:
							var tip := pos + across * sign_x * 0.53
							_diamond(tip, arm * 0.4, 0.28, TEAL)
							_diamond(tip, arm * 0.18, 0.117, BONE)


func _edge(biome: StringName, size: Vector2) -> void:
	_pivot = ZERO
	for side in 4:
		var u := Vector2.from_angle(PI * side * 0.5)
		var v := u.orthogonal()
		var near := absf(u.dot(size)) * 0.5
		var width := absf(v.dot(size)) * 0.5
		var n := int(width * 2.0)
		for j in n:
			var at := u * (near - 0.87) + v * ((j + 0.5) * width * 2.0 / n - width)
			match biome:
				&"wispwood":
					if _rng.randf() < 0.47:
						_litter(at - u * 0.7, 17)
				&"belfry":
					_mark(at, v * 0.486, 0.104, AGED)
					if j % 3 == 0:
						_mark(at, u * 0.15, 0.048, BRASS)
				&"hanging_market":
					_alpha = 0.74
					_mark(at, v * 0.498, 0.283, BONE)
					_diamond(at, v * 0.28, 0.255, TEAL)
					for sign_x: float in [-1, 1]:
						_diamond(at + v * sign_x * 0.379, v * 0.117, 0.19, CLAY)
						_mark(at + u * sign_x * 0.316, v * 0.498, 0.038, TEAL)
