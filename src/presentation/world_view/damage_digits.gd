extends RefCounted
## Render the decimal damage pool in two passes using the same fallback font
## as Label3D. Generate the glyphs once per session, including their outlines.
## The per-hit layout is independent of the camera and of the throw animation.

const CELL := 96
const SIDE := 1024
const METRES := 0.005
const DIGITS_PER_INT := 19
const PER_GROUP := 4
const CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform vec4 rects[50];
uniform vec4 glyphs[50];
uniform float advances[50];
uniform bool outline;
uniform int thin_start;
uniform vec4 edge : source_color;
uniform vec4 thin_edge : source_color;
void vertex() {
    int slot = VERTEX_ID / 6;
    int id = int(INSTANCE_CUSTOM[slot]) - 1;
    // Unused digit slots collapse to zero area.
    if (id < 0) {
        VERTEX = vec3(0.0);
    } else {
        vec4 glyph = glyphs[id];
        vec2 point = glyph.xy + vec2(UV.x - 0.5, 0.5 - UV.y) * glyph.zw;
        for (int i = 0; i < slot; i++) {
            point.x += advances[int(INSTANCE_CUSTOM[i]) - 1];
        }
        VERTEX = vec3(point, 0.0);
        UV = rects[id].xy + UV * rects[id].zw;
        if (outline) {
            vec4 ink = id >= thin_start ? thin_edge : edge;
            COLOR = vec4(ink.rgb, ink.a * COLOR.a);
        }
    }
}
void fragment() {
    ALBEDO = COLOR.rgb;
    ALPHA = COLOR.a * texture(atlas, UV).a;
}
"""


class Glyph:
	var rect: Vector4
	var centre: Vector2
	var size: Vector2
	var advance: float


class Number:
	var visible := false
	var position: Vector3
	var scale: Vector3
	var text: String
	var modulate: Color
	var outline_modulate: Color
	var outline_size: int
	var font_size: int
	var groups := PackedColorArray()
	var starts := PackedFloat32Array()
	var width := 0.0
	var fill: Color


static var _texture: ImageTexture
static var _fonts := {}
var axes := Basis.IDENTITY
var instances := MultiMesh.new()
var _count := 0


static func _load_font(styles: Dictionary) -> bool:
	if _texture != null:
		return true
	var font := ThemeDB.fallback_font
	var ts := TextServerManager.get_primary_interface()
	var rid := font.get_rids()[0]
	_fonts.clear()
	if ts.font_is_multichannel_signed_distance_field(rid):
		return false
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_LA8)
	var row := 0
	for px: int in styles:
		var glyphs: Array[Glyph] = []
		var baseline := (font.get_ascent(px) - font.get_descent(px)) * 0.5
		for edge: int in [0, styles[px]]:
			var size := Vector2i(px, edge)
			for digit in 10:
				var index := ts.font_get_glyph_index(rid, px, 48 + digit, 0)
				ts.font_render_glyph(rid, size, index)
				var page := ts.font_get_glyph_texture_idx(rid, size, index)
				if page < 0:
					return false
				var source := ts.font_get_texture_image(rid, size, page)
				var uv := Rect2i(ts.font_get_glyph_uv_rect(rid, size, index))
				if (
					source == null
					or source.get_format() != image.get_format()
					or uv.size.x > CELL - 8
					or uv.size.y > CELL - 8
				):
					return false
				var at := Vector2i(digit * CELL + 4, row * CELL + 4)
				image.blit_rect(source, uv, at)
				var g := Glyph.new()
				g.rect = Vector4(at.x, at.y, uv.size.x, uv.size.y) / float(SIDE)
				g.size = ts.font_get_glyph_size(rid, size, index)
				g.centre = ts.font_get_glyph_offset(rid, size, index) + g.size * 0.5
				g.centre.y += baseline
				g.advance = ts.font_get_glyph_advance(rid, px, index).x
				glyphs.append(g)
			row += 1
		_fonts[px] = glyphs
	image.generate_mipmaps()
	_texture = ImageTexture.create_from_image(image)
	return true


## Four independent quads share one transform and colour. Each channel
## of INSTANCE_CUSTOM selects one glyph, with zero meaning unused.
static func _quad_strip() -> ArrayMesh:
	var positions := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in PER_GROUP:
		for p: Vector2 in [
			Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN
		]:
			positions.append(Vector3(p.x, p.y, 0))
			uv.append(p)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var strip := ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The vertex shader positions the digits in font pixels relative to the pen.
	strip.custom_aabb = AABB(
		Vector3(-CELL, -CELL, -1), Vector3(CELL * (PER_GROUP + 2), CELL * 2, 2)
	)
	return strip


func _material(shader: Shader, layer: int) -> ShaderMaterial:
	var rects := PackedVector4Array()
	var glyphs := PackedVector4Array()
	var advances := PackedFloat32Array()
	for font: Array in _fonts.values():
		for i in 10:
			var g: Glyph = font[10 * layer + i]
			rects.append(g.rect)
			glyphs.append(Vector4(g.centre.x, -g.centre.y, g.size.x, g.size.y))
			advances.append(g.advance)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = -layer
	mat.set_shader_parameter(&"atlas", _texture)
	mat.set_shader_parameter(&"rects", rects)
	mat.set_shader_parameter(&"glyphs", glyphs)
	mat.set_shader_parameter(&"advances", advances)
	mat.set_shader_parameter(&"outline", layer == 1)
	mat.set_shader_parameter(&"edge", DamageNumbers.EDGE_COLOR)
	mat.set_shader_parameter(&"thin_start", _fonts.keys().find(DamageNumbers.DOUBLE_CRIT_SIZE) * 10)
	mat.set_shader_parameter(&"thin_edge", DamageNumbers.DOUBLE_CRIT_EDGE)
	return mat


func setup(parent: Node3D, styles: Dictionary, capacity: int) -> bool:
	if styles.size() != 5 or not _load_font(styles):
		return false
	var shader := Shader.new()
	shader.code = CODE
	var material := _material(shader, 1)
	material.next_pass = _material(shader, 0)
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.use_custom_data = true
	instances.mesh = _quad_strip()
	instances.instance_count = capacity * ceili(float(DIGITS_PER_INT) / PER_GROUP)
	instances.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(node)
	return true


func layout(n: Number) -> void:
	var font: Array = _fonts[n.font_size]
	var first := _fonts.keys().find(n.font_size) * 10 + 1
	n.groups.clear()
	n.starts.clear()
	n.width = 0.0
	n.fill = n.modulate.srgb_to_linear()
	for start in range(0, n.text.length(), PER_GROUP):
		var group := Color(0, 0, 0, 0)
		n.starts.append(n.width)
		for k in mini(n.text.length() - start, PER_GROUP):
			var digit := n.text.unicode_at(start + k) - 48
			group[k] = float(first + digit)
			n.width += font[digit].advance
		n.groups.append(group)


func put(n: Number) -> void:
	var unit := n.scale.x * METRES
	var facing := axes.scaled(Vector3.ONE * unit)
	var pen := n.position - facing.x * (n.width * 0.5)
	n.fill.a = n.modulate.a
	for i in n.groups.size():
		instances.set_instance_transform(_count, Transform3D(facing, pen + facing.x * n.starts[i]))
		instances.set_instance_color(_count, n.fill)
		instances.set_instance_custom_data(_count, n.groups[i])
		_count += 1


func finish() -> void:
	if instances.visible_instance_count != _count:
		instances.visible_instance_count = _count
	_count = 0
