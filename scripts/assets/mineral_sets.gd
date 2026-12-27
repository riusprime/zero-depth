extends RefCounted
## Mineral groups for the high-frequency landscape pieces. Heights, crowns,
## split direction and stone count change as a whole, not via a material hue.
const SceneryTool := preload("scenery_builder.gd")
const SAND := Color(0.52, 0.215, 0.092)
const OCHRE := Color(0.714, 0.365, 0.141)
const CLAY := Color(0.319, 0.109, 0.057)
const SLATE := Color(0.138, 0.165, 0.246)
const BASALT := Color(0.066, 0.079, 0.14)
const FROST := Color(0.394, 0.74, 0.916)
const SNOW := Color(0.798, 0.884, 0.977)
const NIGHT := Color(0.108, 0.094, 0.199)
const TEAL := Color(0.085, 0.552, 0.594)
const LILAC := Color(0.598, 0.322, 0.697)
const QUARTZ := Color(0.125, 0.262, 0.43)
const IRON := Color(0.183, 0.133, 0.112)


static func library() -> Dictionary:
	return {
		&"mesa_chunk": [_terrace, _chimneys, _caprock, _pinnacle],
		&"star_monolith": [_shrine, _columns, _comet, _fissure],
		&"ice_rock": [_drift, _icefall, _shelf, _needle],
		&"rock_large": [_moon, _split, _seam, _outcrop],
		&"rock_spire": [_spire, _sisters, _obelisk],
	}


## Custom profiles have a horizontal radius and a height for each stratum.
## Each shelf's height varies along a single plane. Top faces stay planar.
static func _crag(
	s: SceneryTool,
	base: Vector3,
	size: Vector3,
	shape: Array,
	colors: Array,
	seed: int,
	lean := Vector2.ZERO,
	slope := Vector2(0.109, -0.063),
	sides := 7
) -> void:
	var radii := PackedVector2Array()
	for i in sides:
		var theta := TAU * i / sides + seed * 0.417
		radii.append(Vector2(cos(theta), sin(theta)) * (0.46 + 0.055 * sin(seed * 12.7 + i * 7.93)))
	var low := PackedVector3Array()
	var center := base
	var y0 := 0.0
	for j in shape.size():
		var pair: Vector2 = shape[j]
		var y := pair.y
		var hi := PackedVector3Array()
		for q: Vector2 in radii:
			var p := q * pair.x
			var h := y + p.dot(slope) * y
			hi.append(base + size * Vector3(p.x + lean.x * y, h, p.y + lean.y * y))
		if j == 0:
			s.face(hi, Vector3.DOWN, colors[0])
		else:
			var middle := (y + y0) * 0.5
			center = base + size * Vector3(lean.x * middle, middle, lean.y * middle)
			for k in sides:
				var next := (k + 1) % sides
				var tint: Color = colors[mini(j - 1, colors.size() - 1)]
				var gain := 0.94 + 0.123 * sin(seed * 2.7 + k * 3.415)
				var out := (hi[k] + hi[next] + low[k] + low[next]) * 0.25 - center
				out.y = 0.0
				s.face(
					PackedVector3Array([low[k], low[next], hi[next], hi[k]]),
					out,
					tint * Color(gain, gain, gain)
				)
		low = hi
		y0 = y
	s.face(low, Vector3.UP, colors[-1])


static func _butte(s: SceneryTool, at: Vector3, size: Vector3, key: int) -> void:
	_crag(
		s,
		at,
		size,
		[
			Vector2(1.0, 0),
			Vector2(0.92, 0.22),
			Vector2(0.79, 0.29),
			Vector2(0.74, 0.46),
			Vector2(0.84, 0.49),
			Vector2(0.70, 0.68),
			Vector2(0.66, 0.82),
			Vector2(0.81, 0.86),
			Vector2(0.73, 1.0)
		],
		[CLAY, SAND, CLAY, OCHRE, SAND, CLAY, SAND, OCHRE],
		key,
		Vector2(0.049, 0.0)
	)


static func _shard(
	s: SceneryTool,
	at: Vector3,
	size: Vector3,
	body: Color,
	tip: Color,
	key: int,
	lean := Vector2.ZERO
) -> void:
	_crag(
		s,
		at,
		size,
		[Vector2(1, 0), Vector2(0.81, 0.69), Vector2(0.78, 0.83), Vector2(0.079, 1)],
		[body, body.lerp(tip, 0.27), tip],
		key,
		lean,
		Vector2(0.13, 0.19),
		5
	)


static func _boulder(s: SceneryTool, at: Vector3, size: Vector3, col: Color, key: int) -> void:
	_crag(
		s,
		at,
		size,
		[Vector2(1, 0), Vector2(0.98, 0.34), Vector2(0.81, 0.75), Vector2(0.49, 1)],
		[col.darkened(0.18), col, col.lightened(0.063)],
		key,
		Vector2(-0.109, 0.06),
		Vector2(0.51, 0.07),
		6
	)


static func _scree(s: SceneryTool, at: Vector3, r: float, col: Color) -> void:
	for i in 5:
		var shift := Vector3(sin(1.67 * i) * 0.147, 0.0, cos(1.1 * i) * 0.093)
		var h := r * (0.061 + 0.028 * i)
		_boulder(s, at + shift * r, Vector3(h, h * 0.68, h * 1.14), col, i + 2)


static func _terrace(s: SceneryTool) -> void:
	_butte(s, Vector3(-0.173, 0, 0.0), Vector3(0.83, 0.88, 1.03), 13)
	_butte(s, Vector3(0.264, 0, -0.139), Vector3(0.58, 0.65, 0.81), 4)
	_butte(s, Vector3(0.213, 0, 0.294), Vector3(0.456, 0.379, 0.482), 21)
	_scree(s, Vector3(-0.116, 0, 0.452), 1.0, SAND)


static func _chimneys(s: SceneryTool) -> void:
	_butte(s, Vector3(0.016, 0, 0.011), Vector3(1.04, 0.316, 1.13), 9)
	_butte(s, Vector3(-0.223, 0.183, 0.028), Vector3(0.625, 0.848, 0.72), 5)
	_butte(s, Vector3(0.245, 0.217, -0.091), Vector3(0.481, 0.687, 0.644), 10)
	_scree(s, Vector3(0.287, 0, 0.39), 1.05, CLAY)


static func _caprock(s: SceneryTool) -> void:
	_butte(s, Vector3.ZERO, Vector3(1.093, 0.727, 1.114), 3)
	_boulder(s, Vector3(-0.016, 0.634, -0.014), Vector3(1.027, 0.19, 1.029), OCHRE, 19)
	_scree(s, Vector3(-0.128, 0.819, 0), 0.84, IRON)
	_boulder(s, Vector3(0.385, 0, 0.21), Vector3(0.321, 0.346, 0.419), CLAY, 2)


static func _pinnacle(s: SceneryTool) -> void:
	_butte(s, Vector3(0.128, 0, -0.041), Vector3(0.886, 1.186, 0.944), 16)
	_butte(s, Vector3(-0.261, 0, 0.189), Vector3(0.49, 0.678, 0.652), 6)
	_boulder(s, Vector3(0.274, 0, 0.29), Vector3(0.46, 0.36, 0.51), SAND, 14)
	_scree(s, Vector3(0.026, 0, 0.384), 0.75, CLAY)


static func _column(
	s: SceneryTool, x: float, z: float, r: float, h: float, i: int, vein: Color
) -> void:
	_crag(
		s,
		Vector3(x, 0, z),
		Vector3(r, h, r * 1.05),
		[
			Vector2(1, 0),
			Vector2(0.863, 0.19),
			Vector2(0.87, 0.747),
			Vector2(0.884, 0.773),
			Vector2(0.841, 0.948),
			Vector2(0.772, 1)
		],
		[BASALT, NIGHT, vein, NIGHT, SLATE],
		i,
		Vector2(0.05, 0),
		Vector2(-0.24, 0.082),
		6
	)


static func _shrine(s: SceneryTool) -> void:
	_column(s, 0.011, -0.069, 0.847, 1.34, 2, TEAL)
	_column(s, 0.302, 0.18, 0.458, 0.74, 3, TEAL)
	_column(s, -0.246, 0.241, 0.527, 0.605, 6, LILAC)
	_shard(
		s,
		Vector3(-0.082, 0, 0.32),
		Vector3(0.217, 0.49, 0.242),
		TEAL,
		FROST,
		5,
		Vector2(-0.42, 0.25)
	)
	_scree(s, Vector3(0.243, 0, 0.369), 1.1, SLATE)


static func _columns(s: SceneryTool) -> void:
	for q: Vector4 in [
		Vector4(-0.266, -0.197, 0.511, 0.916),
		Vector4(-0.035, 0.108, 0.503, 1.18),
		Vector4(0.282, -0.201, 0.432, 0.648),
		Vector4(-0.236, 0.341, 0.325, 0.457),
		Vector4(0.28, 0.222, 0.449, 0.563)
	]:
		_column(s, q.x, q.y, q.z, q.w, roundi(q.w * 50), LILAC)
	_scree(s, Vector3(0.027, 0, 0.366), 1.14, NIGHT)


static func _comet(s: SceneryTool) -> void:
	_boulder(s, Vector3.ZERO, Vector3(1.153, 0.672, 1.078), BASALT, 5)
	_shard(
		s,
		Vector3(-0.036, 0.298, 0),
		Vector3(0.477, 0.91, 0.627),
		NIGHT,
		LILAC,
		5,
		Vector2(-0.39, 0.07)
	)
	_shard(
		s,
		Vector3(0.223, 0.27, -0.094),
		Vector3(0.285, 0.773, 0.423),
		QUARTZ,
		TEAL,
		3,
		Vector2(0.57, -0.055)
	)
	_shard(
		s,
		Vector3(0.136, 0.218, 0.243),
		Vector3(0.235, 0.452, 0.238),
		NIGHT,
		LILAC,
		2,
		Vector2(0.283, 0.57)
	)
	_scree(s, Vector3(0.319, 0, 0.327), 0.73, SLATE)


static func _fissure(s: SceneryTool) -> void:
	_column(s, -0.208, -0.104, 0.711, 1.218, 15, TEAL)
	_column(s, 0.238, 0.031, 0.61, 1.002, 4, LILAC)
	_shard(
		s,
		Vector3(0.031, 0, 0.263),
		Vector3(0.294, 0.825, 0.211),
		QUARTZ,
		FROST,
		8,
		Vector2(0.647, 0.62)
	)
	_scree(s, Vector3(-0.118, 0, 0.335), 1.01, QUARTZ)


static func _packice(s: SceneryTool, x: float, z: float, w: float, h: float, key: int) -> void:
	_crag(
		s,
		Vector3(x, 0, z),
		Vector3(w, h, w * 1.061),
		[
			Vector2(1, 0),
			Vector2(0.843, 0.461),
			Vector2(0.712, 0.833),
			Vector2(0.751, 0.878),
			Vector2(0.601, 1)
		],
		[BASALT, QUARTZ, FROST, SNOW],
		key,
		Vector2(0, 0.073),
		Vector2(-0.287, 0.057)
	)


static func _drift(s: SceneryTool) -> void:
	_packice(s, -0.071, 0.058, 1.091, 0.742, 11)
	_packice(s, 0.183, -0.261, 0.565, 0.476, 7)
	_scree(s, Vector3(0.326, 0, 0.179), 1.01, FROST)
	_shard(
		s,
		Vector3(0.289, 0.074, 0.124),
		Vector3(0.195, 0.461, 0.164),
		TEAL,
		FROST,
		5,
		Vector2(0.331, 0.24)
	)


static func _icefall(s: SceneryTool) -> void:
	_packice(s, 0.218, -0.092, 0.81, 0.898, 3)
	_packice(s, -0.211, 0.082, 0.734, 0.645, 2)
	_packice(s, 0.104, 0.314, 0.492, 0.387, 1)
	_scree(s, Vector3(-0.234, 0, 0.382), 0.831, SNOW)


static func _shelf(s: SceneryTool) -> void:
	_packice(s, 0, 0, 1.125, 0.602, 4)
	_packice(s, -0.235, -0.162, 0.602, 0.852, 6)
	_boulder(s, Vector3(0.311, 0, 0.263), Vector3(0.54, 0.332, 0.424), QUARTZ, 4)
	for i in 3:
		_shard(
			s,
			Vector3(0.135 * i - 0.084, 0.344, -0.122),
			Vector3(0.177, 0.532 - i * 0.072, 0.246),
			QUARTZ,
			FROST,
			i + 3,
			Vector2(0.62, 0.44)
		)


static func _needle(s: SceneryTool) -> void:
	_packice(s, 0.062, -0.133, 0.976, 0.523, 9)
	_shard(
		s,
		Vector3(0.115, 0.084, 0.127),
		Vector3(0.593, 0.915, 0.652),
		QUARTZ,
		FROST,
		11,
		Vector2(0.221, -0.28)
	)
	_shard(
		s,
		Vector3(-0.216, 0.093, 0.162),
		Vector3(0.452, 0.640, 0.526),
		FROST,
		SNOW,
		7,
		Vector2(-0.224, 0.359)
	)
	_scree(s, Vector3(0.164, 0, 0.352), 1.04, SNOW)


static func _moon(s: SceneryTool) -> void:
	_boulder(s, Vector3(0.014, 0, -0.075), Vector3(1.11, 0.814, 1.092), SLATE, 3)
	_boulder(s, Vector3(0.29, 0, 0.246), Vector3(0.631, 0.492, 0.631), BASALT, 5)
	_shard(
		s,
		Vector3(0.013, 0, 0.313),
		Vector3(0.201, 0.434, 0.254),
		QUARTZ,
		FROST,
		5,
		Vector2(-0.564, 0.447)
	)
	_scree(s, Vector3(-0.21, 0, 0.273), 1.11, BASALT)


static func _split(s: SceneryTool) -> void:
	_boulder(s, Vector3(-0.118, 0, 0.074), Vector3(0.853, 0.874, 0.825), BASALT, 11)
	_boulder(s, Vector3(0.215, 0, -0.12), Vector3(0.714, 0.854, 0.82), SLATE, 7)
	_boulder(s, Vector3(0.313, 0, 0.108), Vector3(0.512, 0.328, 0.546), BASALT, 3)
	_scree(s, Vector3(-0.049, 0, 0.421), 0.91, SLATE)


static func _seam(s: SceneryTool) -> void:
	_boulder(s, Vector3(0.117, 0, -0.104), Vector3(0.984, 0.791, 0.914), SLATE, 6)
	_boulder(s, Vector3(-0.158, 0, 0.221), Vector3(0.792, 0.534, 0.64), SLATE, 4)
	for i in 3:
		_shard(
			s,
			Vector3(0.231 + 0.08 * i, 0.075, 0.214 - 0.081 * i),
			Vector3(0.191, 0.373 + 0.134 * i, 0.186),
			QUARTZ,
			TEAL,
			i,
			Vector2(0.299, 0.373)
		)


static func _outcrop(s: SceneryTool) -> void:
	_boulder(s, Vector3(-0.133, 0, -0.017), Vector3(0.821, 0.668, 1.034), BASALT, 7)
	_boulder(s, Vector3(0.256, 0, 0.032), Vector3(0.631, 0.39, 0.763), SLATE, 8)
	_scree(s, Vector3(0.14, 0, 0.342), 1.273, SLATE)
	_boulder(s, Vector3(-0.086, 0.472, 0.041), Vector3(0.577, 0.247, 0.41), SLATE, 2)


static func _spire(s: SceneryTool) -> void:
	_shard(
		s,
		Vector3(-0.03, 0, 0.0),
		Vector3(1.028, 1.82, 1.037),
		BASALT,
		SLATE,
		2,
		Vector2(-0.19, -0.054)
	)
	_shard(
		s,
		Vector3(0.241, 0, 0.261),
		Vector3(0.341, 0.782, 0.425),
		QUARTZ,
		FROST,
		8,
		Vector2(0.41, 0.13)
	)
	_scree(s, Vector3(-0.133, 0, 0.405), 1.271, BASALT)


static func _sisters(s: SceneryTool) -> void:
	_shard(
		s,
		Vector3(0.211, 0, 0.073),
		Vector3(0.742, 1.487, 0.835),
		BASALT,
		QUARTZ,
		5,
		Vector2(0.147, 0.051)
	)
	_shard(
		s,
		Vector3(-0.221, 0, -0.106),
		Vector3(0.689, 1.814, 0.921),
		SLATE,
		QUARTZ,
		13,
		Vector2(-0.079, -0.209)
	)
	_boulder(s, Vector3(-0.09, 0, 0.313), Vector3(0.648, 0.514, 0.638), BASALT, 21)


static func _obelisk(s: SceneryTool) -> void:
	_column(s, 0, 0, 1.077, 1.788, 7, QUARTZ)
	_shard(
		s,
		Vector3(0.256, 0, 0.217),
		Vector3(0.42, 0.627, 0.443),
		SLATE,
		QUARTZ,
		21,
		Vector2(0.173, 0.298)
	)
	_scree(s, Vector3(-0.12, 0, 0.413), 0.91, SLATE)
