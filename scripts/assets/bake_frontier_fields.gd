extends SceneTree
## Red Canyon and Starfall share a tile. Bake terrain, skylight and small
## mineral seams here, not in a shader per pixel. All distances wrap in 32 m.
## godot --headless --path . -s res://scripts/assets/bake_frontier_fields.gd
const OUTPUT := "res://assets/textures/kit/frontier_fields.png"
const SIZE := 1024
const CELLS := 23


func _initialize() -> void:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	# Nine neighbouring cells. One jittered mineral seed per cell.
	var points := PackedVector3Array()
	for y in range(-1, CELLS + 1):
		for x in range(-1, CELLS + 1):
			var i := posmod(y, CELLS) * CELLS + posmod(x, CELLS)
			points.append(
				Vector3(x + 0.1 + 0.80 * _hash(i), y + 0.1 + 0.80 * _hash(i + 641), _hash(i + 1407))
			)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5) / SIZE
			var soft := _noise(p * 4.0, 4)
			var mid := _noise(p * 13.0, 13)
			var grit := _noise(p * 83.0, 83)
			var stone := _quartz(p, points, soft, mid, grit)
			var canyon := _canyon(p, soft, mid, grit)
			image.set_pixel(x, y, Color(canyon.x, canyon.y, stone.x, stone.y).linear_to_srgb())
	var err := image.save_png(OUTPUT)
	if err != OK:
		push_error(error_string(err))
	quit(err)


func _hash(i: int) -> float:
	var a := (i * 19349663 + 746543) & 0x7fffffff
	a = ((a ^ (a >> 13)) * 1274126177) & 0x7fffffff
	return float(a ^ (a >> 16)) / 2147483648.0


func _noise(q: Vector2, n: int) -> float:
	var a := floori(q.x)
	var b := floori(q.y) * n
	var c := (a + 1) % n
	var d := (b + n) % (n * n)
	var tx := smoothstep(0.0, 1.0, q.x - a)
	var ty := smoothstep(0.0, 1.0, q.y - floorf(q.y))
	return lerpf(lerpf(_hash(b + a), _hash(b + c), tx), lerpf(_hash(d + a), _hash(d + c), tx), ty)


## Sandstone veins follow long, wavy bedding planes. Dry wind has worn away
## the top ledges. The canyon walls cast a few large broken-edged shadows.
func _canyon(p: Vector2, soft: float, mid: float, grit: float) -> Vector2:
	var shelf := p.y * 19.0 + p.x * 2.0 + soft * 2.1 + 0.49 * mid + 0.19 * grit
	var strata := _hash(posmod(floori(shelf), 19) + 127)
	var h := fposmod(shelf, 1.0)
	var lip := 1.0 - smoothstep(0.0, 0.11, absf(h - 0.85))
	var value := 0.15 + 0.31 * mid + 0.29 * strata + 0.14 * grit + 0.13 * lip
	value -= 0.095 * (1.0 - smoothstep(0.0, 0.09, h))
	var ridge := p.x * 2.0 - p.y + 0.47 * (soft - 0.5) + 0.15 * (mid - 0.5)
	var gap := absf(fposmod(ridge, 1.0) - 0.5)
	var light := 1.0 - smoothstep(0.123, 0.20, gap + 0.027 * grit)
	var haze := 1.0 - smoothstep(0.063, 0.46, gap)
	return Vector2(value, (light * 0.85 + haze * 0.15) * (0.50 + 0.40 * soft + 0.10 * mid))


## Oblique basalt plates with a narrow mineral rim. Select only scattered
## seams for the luminous inlay, and taper its ends with the aurora above.
func _quartz(
	p: Vector2, points: PackedVector3Array, soft: float, mid: float, grit: float
) -> Vector2:
	var q := Vector2(p.x + p.y, p.y) * CELLS
	q = (q + Vector2(mid - 0.5, soft - 0.5) * 0.45).posmod(CELLS)
	var at := floori(q.y) * (CELLS + 2) + floori(q.x)
	var d1 := 9.0
	var d2 := 9.0
	var plane := 0.0
	var slope := 0.0
	for j in 3:
		for i in 3:
			var cell := points[at + j * (CELLS + 2) + i]
			var dx := q.x - cell.x
			var dy := q.y - cell.y
			var d := dx * dx + dy * dy
			if d < d1:
				d2 = d1
				d1 = d
				plane = cell.z
				slope = dx - dy
			elif d < d2:
				d2 = d
	var line := 1.0 - smoothstep(0.006, 0.065, d2 - d1)
	var edge := 1.0 - smoothstep(0.008, 0.049, absf(d2 - d1 - 0.10))
	var plate := 0.22 + 0.39 * plane + 0.13 * mid + 0.075 * grit + 0.037 * slope
	var inlay := smoothstep(0.67, 0.92, mid * 0.82 + soft * 0.18)
	var ribbon := sin(TAU * (p.x + 2.0 * p.y + 0.41 * (soft - 0.5))) * 0.5 + 0.5
	var cloud := smoothstep(0.48, 0.98, 0.34 * ribbon + 0.66 * soft)
	return Vector2(plate + edge * 0.098 - line * 0.17, minf(1.0, cloud * 0.53 + line * inlay))
