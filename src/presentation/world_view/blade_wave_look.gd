class_name BladeWaveLook
extends RefCounted
## How a flying slash (the Blade's crescent: the finisher's wave, Wave, Split Wave, a counter) looks: a moon-shaped
## crescent as wide as the bolt, bowed forward, with a bright core near its front edge, a soft lip, and a short
## smear behind it that fades out, so it reads as a cut flying through the room and not as a wisp. It wears the VFX
## pack's transparent shader (assets/vfx_zd/blade/blade_wave.tres: a band gradient across the crescent, the pack's
## brush noise scrolling through it) recoloured to the slash's element, or the hero's core. Presentation only
## (EI-07).

const MATERIAL := "res://assets/vfx_zd/blade/blade_wave.tres"
## The bow: how far the front edge's middle stands ahead of its tips, per metre of half-width.
const BOW := 1.1
## The crescent's thickness at its middle (m) and the smear behind it (m, at the middle; shorter toward the tips).
const THICK := 0.24
const TRAIL := 0.6
## Where the front apex sits ahead of the bolt's centre (m).
const AHEAD := 0.2
## Samples along the crescent.
const SEGMENTS := 16
## UV.y at the three rows: the smear's end, the crescent's back edge, its front edge.
const V_TRAIL := 0.0
const V_BACK := 0.55
const V_FRONT := 1.0

static var _base: ShaderMaterial


## A material of its own for colour `c`: the core lifted toward white, the body the colour itself.
static func material(c: Color) -> ShaderMaterial:
	if _base == null:
		_base = load(MATERIAL) as ShaderMaterial
	var m := _base.duplicate() as ShaderMaterial
	m.set_shader_parameter(&"primary_color", Color(c.lerp(Color.WHITE, 0.5), 1.0))
	m.set_shader_parameter(&"secondary_color", Color(c, 1.0))
	return m


## The crescent `half_w` metres each side of its flight, aimed along +x round the bolt's centre, at height `h`.
static func mesh(half_w: float, h: float, mat: Material) -> ArrayMesh:
	var w := maxf(half_w, 0.1)
	var bow := BOW * w
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var rows: Array[PackedVector2Array] = [
		PackedVector2Array(), PackedVector2Array(), PackedVector2Array()
	]
	var alphas := PackedFloat32Array()
	var tapered := ArtLayers.has(ArtLayers.EFFECTS)
	for k in SEGMENTS + 1:
		var u := float(k) / SEGMENTS
		var s := 2.0 * u - 1.0  # -1 at one tip, 1 at the other
		var middle := 1.0 - s * s  # 1 at the middle, 0 at the tips
		var front := Vector2(AHEAD - bow * (1.0 - middle), s * w)
		var cut := middle * (0.61 + 0.39 * middle) if tapered else middle
		var back := front - Vector2(THICK * cut, 0.0)
		var tail := back - Vector2(TRAIL * (0.6 + 0.4 * middle), 0.0)
		rows[0].append(tail)
		rows[1].append(back)
		rows[2].append(front)
		# Sharpen the falloff at the tips without shortening the trailing arc.
		alphas.append(sqrt(middle) * (0.53 + 0.47 * middle) if tapered else sqrt(middle))
	var vs := PackedFloat32Array([V_TRAIL, V_BACK, V_FRONT])
	for r in 2:
		for k in SEGMENTS:
			# Clockwise seen from above (the pack shader culls back faces)
			var quad := [[r, k], [r + 1, k + 1], [r + 1, k], [r, k], [r, k + 1], [r + 1, k + 1]]
			for q: Array in quad:
				var row: int = q[0]
				var col: int = q[1]
				verts.append(SimPlane.to_3d(rows[row][col], h))
				uvs.append(Vector2(float(col) / SEGMENTS, vs[row]))
				cols.append(Color(1.0, 1.0, 1.0, alphas[col]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, mat)
	return m
