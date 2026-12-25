extends SceneTree
## Offline lighting and relief masks for Night Rocks and Ruins.
## godot --headless --path . -s res://scripts/assets/bake_stone_fields.gd
## World wrapping is deliberate. No per-room textures, light nodes or runtime baking.

const OUTPUT := "res://assets/textures/kit/stone_fields.png"
const SIZE := 1024
const ROWS := 16

## Half-widths and half-lengths in metres. Asymmetric bays in a broken roof.
## The braces interrupt the light at oblique angles. Edges have a soft penumbra.
const OPENINGS := [
	Vector4(1.0, 8.0, 0.62, 4.3),
	Vector4(3.0, 7.0, 1.05, 5.2),
	Vector4(3.0, 24.0, 1.58, 6.1),
	Vector4(5.3, 25.0, 0.48, 3.3),
	Vector4(9.0, 18.0, 0.87, 4.3),
	Vector4(12.5, 30.0, 0.69, 3.8),
	Vector4(14.5, 1.0, 1.03, 5.2),
	Vector4(14.5, 15.0, 0.74, 3.0),
	Vector4(16.2, 15.5, 0.40, 4.0),
	Vector4(20.0, 26.0, 1.32, 5.2),
	Vector4(22.2, 27.0, 0.43, 3.5),
	Vector4(22.5, 13.0, 0.57, 4.8),
	Vector4(24.6, 14.0, 1.08, 6.5),
	Vector4(27.5, 5.5, 0.80, 3.4),
	Vector4(29.0, 21.0, 0.68, 5.2),
	Vector4(31.1, 20.0, 1.08, 6.2),
]


func _initialize() -> void:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5) / SIZE
			var slab := _slate(p) + 0.53 * (_slate((p * 3.0).posmod(1.0)) - 0.5)
			var pool := _moon(p)
			var block := _block(p, slab)
			var sun := _arcade(p)
			# RGB uses the ground material's sRGB sampler. Alpha is linear data.
			image.set_pixel(x, y, Color(slab, pool, block, sun).linear_to_srgb())
	var err := image.save_png(OUTPUT)
	if err != OK:
		push_error(error_string(err))
	quit(err)


func _hash(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h ^ (h >> 16)) / 2147483648.0


## A wandering lattice of flat triangular planes. The two integer shears tile.
func _slate(p: Vector2) -> float:
	var q := Vector2(p.x * 38 + p.y * 6, p.y * 46 - p.x * 4)
	q += Vector2(sin(TAU * (p.x * 3 + p.y)), cos(TAU * (p.y * 4 - p.x))) * 0.41
	var cell := q.floor()
	var uv := q - cell
	var side := 1 if uv.x + uv.y > 1.0 else 0
	# Cell coordinates repeat on the oblique torus.
	var tile := Vector2(46 * cell.x - 6 * cell.y, 4 * cell.x + 38 * cell.y)
	var id := tile.posmod(1772.0)
	var base := _hash(roundi(id.x), roundi(id.y))
	var face := _hash(roundi(id.y), roundi(id.x) + 71 * side)
	return 0.24 + 0.29 * base + 0.22 * face


## Skylight comes through openings above the arena, never follows the camera.
func _moon(p: Vector2) -> float:
	var q := p * 32.0
	q += Vector2(sin(TAU * (p.x + 2.0 * p.y)), cos(TAU * (p.y - p.x))) * 0.39
	var large := _pool(q, Vector2(11.0, 30.5), Vector2(6.9, 9.25))
	var small := _pool(q, Vector2(22.0, 11.5), Vector2(6.2, 7.25))
	var faint := _pool(q, Vector2(1.0, 14.0), Vector2(8.1, 4.5))
	return large + 0.53 * small + 0.29 * faint


func _pool(p: Vector2, center: Vector2, radius: Vector2) -> float:
	var d := ((p - center + Vector2(16.0, 16.0)).posmod(32.0) - Vector2(16.0, 16.0)) / radius
	var soft := maxf(0.0, 1.0 - d.length_squared())
	return soft * soft * soft


## Staggered block courses with a chipped corner, shaded joint and worn upper lip.
func _block(p: Vector2, slab: float) -> float:
	var row := floori(p.y * ROWS)
	var q := Vector2(p.x * 12.0 + _hash(row, 63), p.y * ROWS)
	var seed := _hash(posmod(floori(q.x), 12), row)
	var d := q - q.floor()
	var edge := (slab - 0.5) * 0.044
	var nick := absf(d.x - 0.5) + absf(d.y - 0.5)
	var chip := maxf(0.0, nick - 0.86 - seed * 0.11) * 0.58
	var near_edge := minf(d.x * 1.33, d.y) - chip + edge
	var far_edge := minf((1.0 - d.x) * 1.33, 1.0 - d.y) - chip - edge
	var joint := smoothstep(0.002, 0.042, minf(near_edge, far_edge))
	var light := 1.0 - smoothstep(0.04, 0.081, near_edge)
	var shade := 1.0 - smoothstep(0.025, 0.098, far_edge)
	var tone := 0.27 + 0.19 * seed + 0.22 * slab + 0.30 * light - 0.16 * shade
	return lerpf(0.09, tone, joint)


func _arcade(p: Vector2) -> float:
	var q := p * 32.0
	var penumbra := 0.20 + 0.08 * sin(TAU * (p.y * 2.0 + p.x))
	var light := 0.0
	for aperture: Vector4 in OPENINGS:
		var x := fposmod(q.x - aperture.x + 16.0, 32.0) - 16.0
		if absf(x) > aperture.z + 1.4:
			continue
		var y := fposmod(q.y - aperture.y + 16.0, 32.0) - 16.0
		var along := absf(y + x * 0.81)
		var inset := maxf(absf(x) - aperture.z * 0.86, along - aperture.w)
		if inset > 1.4:
			continue
		var falloff := 1.0 - smoothstep(0.0, 1.4, inset)
		var opening := 1.0 - smoothstep(-penumbra, penumbra, inset)
		var bar := absf(y - x * 0.92 + 1.9 + sin(aperture.x))
		var brace := smoothstep(0.14, 0.57, bar) if aperture.w > 4.5 else 1.0
		var fade := 1.0 - smoothstep(0.45, 1.15, along / aperture.w)
		light = maxf(light, 0.059 * falloff + 0.941 * opening * brace * (0.25 + 0.75 * fade))
	return light
