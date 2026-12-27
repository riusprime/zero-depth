class_name BossShieldView
extends Node3D
## While a boss fires its signature
## pattern (WorldReader.boss_shielded) a clear crystal shell in the boss's colour stands round it: low-poly facets that
## turn slowly, drawn as their edges and a rim where they turn side-on, the inside nearly clear so the boss shows
## through (SHELL_SHADER), rising in over SHOW_S as the shield comes up and gone when it opens. The player's hits
## spark off it (HitFeel already bursts on TAG_BLOCKED). Also the shell a burst pattern lobs (its telegraph's "lob",
## from the boss to its locked landing circle; an egg onto each locked circle of a marks attack with a
## pattern, the Brood Mother's Egg Storm). FINAL_BOSS.md F4: the Colossus's boulders, a big faceted chunk of dark stone
## (GroundSlamViews' rock, BOULDER_M across, flat-shaded, no glow) with a thin red rim, tumbling on its arc.
## Looks only (EI-07).

## The shell's colour by boss kind (each boss its own; a test pins that it is never the hero's cyan).
const COLORS := {
	WorldReader.KIND_GATEKEEPER: Color("#FFB45A"),
	WorldReader.KIND_WARLORD: Color("#FF4A5E"),
	WorldReader.KIND_BROOD_MOTHER: Color("#9BE05A"),
	WorldReader.KIND_HIVE_LENS: Color("#FF4AA8"),
	WorldReader.KIND_SIEGE_ENGINE: Color("#FF9A3A"),
	WorldReader.KIND_FOUNDRY: Color("#FFE08A"),
	WorldReader.KIND_COLOSSUS: Color("#C060FF"),  # The final boss's violet
	WorldReader.KIND_PRISM: Color("#FF4A6A"),
	WorldReader.KIND_NEMESIS: Color("#B070FF"),
	WorldReader.KIND_TIDECALLER: Color("#5FE0A8"),  # Sea green (not the hero's cyan)
	WorldReader.KIND_TWIN_WARDEN: Color("#FFB347"),  # Amber
	WorldReader.KIND_TWIN_WARDEN_VIOLET: Color("#B98CFF"),  # and violet
	WorldReader.KIND_CLOCKWORK_JUDGE: Color("#E8B84A"),  # Brass gold
	WorldReader.KIND_LANTERN_SHADE: Color("#F3DC9A"),  # Pale lantern gold
}
const DEFAULT_COLOR := Color("#E6E0FF")
## The shell's opacity by boss kind (1 for the others): the Prism's, round her whole fight, at half.
const OPACITY := {WorldReader.KIND_PRISM: 0.5}
## The faceted shell: its facets' edges (the sphere's own bands, `cells` of them round and high) a line in its own
## colour, a rim where a facet turns side-on, each facet a shade by how it faces up (a cut crystal, not a wire
## cage), the inside nearly clear; the far side fainter. Unshaded, so it reads in every biome.
const SHELL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity = 1.0;
uniform vec2 cells = vec2(7.0, 3.0);
void fragment() {
	vec2 g = UV * cells;
	vec2 d = abs(fract(g - 0.5) - 0.5) / max(fwidth(g), vec2(0.0001));
	float line = 1.0 - smoothstep(0.8, 2.0, min(d.x, d.y));
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float side = 1.0 - abs(dot(facet, normalize(VIEW)));
	float rim = smoothstep(0.55, 0.95, side);
	float lit = 0.5 + 0.5 * facet.y;
	float far_side = FRONT_FACING ? 1.0 : 0.3;
	ALBEDO = mix(tint.rgb * (0.75 + 0.35 * lit), mix(tint.rgb, vec3(1.0), 0.2), line);
	ALPHA = clamp((0.03 + 0.06 * lit + 0.28 * rim + 0.4 * line) * far_side * opacity, 0.0, 1.0);
}
"""
## The shell's facets: round and high (the SphereMesh's radial segments and rings, SHELL_SHADER's cells).
const FACETS_ROUND := 7
const FACETS_HIGH := 3
const SHOW_S := 0.15
const SPIN := 0.5
## Lobbed shells are keyed boss id × LOB_KEYS (a burst's), + 1 + k (marker k's egg).
const LOB_KEYS := 16
## The Colossus's boulder: its size (m) and its tumble (radians a second; none with reduced motion).
const BOULDER_M := 1.3
## The boulder's rim: a shell this much bigger than the rock, drawn from inside, in the Colossus's red.
const BOULDER_RIM := 1.09
const BOULDER_RIM_COLOR := Color("#B8283C")
const BOULDER_SPIN := 4.0

## One shell for the Brood Mother's lob and the egg it becomes. The lob and
## the landed mesh use the same local scale. Only the hatch heat changes.
const EGG_SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
uniform vec4 shell : source_color;
uniform vec4 spot : source_color;
uniform vec4 glow_color : source_color;
uniform float glow = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
void vertex() {
	lp = VERTEX;
	VERTEX.xz *= 1.0 - 0.35 * VERTEX.y;
}
void fragment() {
	vec2 uv = vec2(lp.x + lp.z*0.49, lp.y+lp.z*0.36);
	float n = texture(noise_tex,uv*0.76 + vec2(0.13,0.44)).r;
	float fine = texture(noise_tex,uv*1.83 + n*0.12).r;
	float face = clamp(dot(NORMAL,VIEW),0.0,1.0);
	float veil = smoothstep(0.12,0.64,face);
	float fleck = 0.82*n + 0.18*fine;
	float spots = smoothstep(0.53,0.65,fleck);
	float veins = 1.0 - smoothstep(0.018,0.060+0.03*glow,abs(fleck-0.545));
	float cracks = 1.0 - smoothstep(0.018,0.079,abs(fleck-0.36));
	vec3 glaze = mix(shell.rgb,spot.rgb*0.67,spots);
	ALBEDO = glaze * (0.25 + 0.75*veil) * (0.64+0.54*fine);
	EMISSION = glow_color.rgb * (0.044+veil*(0.068+veins*(0.32+2.35*glow)+cracks*glow));
	ROUGHNESS = 0.38 + 0.21*spots;
	SPECULAR = 0.48;
}
"""

## Boss id -> {"shell", "rim": MeshInstance3D, "shown": 0..1, "at", "radius"}.
var _shells := {}
## Boss id -> the lobbed shell's node.
var _lobs := {}
var _lob_mat := StandardMaterial3D.new()
## Immutable and shared by the in-flight eggs. Each landed egg drives its own heat.
var _egg_mat: ShaderMaterial
var _egg_mesh: SphereMesh
var _boulder_mat := StandardMaterial3D.new()
var _boulder_rim := StandardMaterial3D.new()
## The lobs that are boulders (their keys).
var _boulders := {}
var _t := 0.0
## One spare per kind, owned by this view. The material is never shared between live shields.
var _spares := {}
var _shell_shader := FxTextures.shader(SHELL_SHADER)


func _init() -> void:
	name = "BossShieldView"
	_lob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lob_mat.albedo_color = Color("#2A2422")
	_lob_mat.emission_enabled = true
	_lob_mat.emission = Color("#FF8A4A")
	_lob_mat.emission_energy_multiplier = 0.8
	_boulder_mat.albedo_color = Color("#3A3440")
	_boulder_mat.roughness = 0.95
	_boulder_mat.metallic_specular = 0.15
	_boulder_rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_boulder_rim.albedo_color = BOULDER_RIM_COLOR
	_boulder_rim.cull_mode = BaseMaterial3D.CULL_FRONT


## Build under cover. ShaderWarmup also draws a proxy of this hidden material.
func prepare(kinds: PackedInt32Array) -> void:
	for kind in kinds:
		if WorldReader.is_boss_kind(kind) and not _spares.has(kind):
			var entry := _new_for_kind(kind)
			(entry.shell as Node3D).hide()
			_spares[kind] = entry


func _new_for_kind(kind: int) -> Dictionary:
	var entry := _make_shell(COLORS.get(kind, DEFAULT_COLOR), float(OPACITY.get(kind, 1.0)))
	entry.kind = kind
	return entry


func _take(kind: int) -> Dictionary:
	if not _spares.has(kind):
		return _new_for_kind(kind)
	var entry: Dictionary = _spares[kind]
	_spares.erase(kind)
	entry.shown = 0.0
	(entry.shell as Node3D).show()
	return entry


func sync(reader: WorldReader) -> void:
	var seen := {}
	var lobs := {}
	var boulders := {}
	for i in reader.boss_indices():
		var id := reader.actor_id(i)
		if reader.boss_shielded(i):
			seen[id] = true
			if not _shells.has(id):
				_shells[id] = _take(reader.actor_kind(i))
			_shells[id]["at"] = SimPlane.to_3d(reader.actor_pos(i))
			_shells[id]["radius"] = reader.actor_radius(i)
		var tg := reader.telegraph(i)
		if not tg.is_empty() and tg.has("lob"):
			lobs[id * LOB_KEYS] = tg["lob"]
		if not tg.is_empty() and tg.has("items"):  # An egg per locked circle
			var items: Array = tg["items"]
			for k in items.size():
				if (items[k] as Dictionary).has("lob"):
					lobs[id * LOB_KEYS + 1 + k] = items[k]["lob"]
					if reader.actor_kind(i) == WorldReader.KIND_COLOSSUS:  # A boulder
						boulders[id * LOB_KEYS + 1 + k] = true
	for id in _shells.keys():
		if not seen.has(id):
			var entry: Dictionary = _shells[id]
			_shells.erase(id)
			if _spares.has(entry.kind):
				(entry.shell as Node).queue_free()
			else:
				(entry.shell as Node3D).hide()
				_spares[entry.kind] = entry
	for id in _lobs.keys():
		if not lobs.has(id):
			(_lobs[id] as Node).queue_free()
			_lobs.erase(id)
			_boulders.erase(id)
	for id in lobs:
		if not _lobs.has(id) and boulders.has(id):  # v0.8.0 FB1
			var b := MeshInstance3D.new()
			b.name = "Boulder"
			b.mesh = GroundSlamViews.rock_mesh()
			b.scale = Vector3.ONE * BOULDER_M
			b.material_override = _boulder_mat
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var rim := MeshInstance3D.new()
			rim.name = "Rim"
			rim.mesh = b.mesh
			rim.scale = Vector3.ONE * BOULDER_RIM
			rim.material_override = _boulder_rim
			rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b.add_child(rim)
			add_child(b)
			_lobs[id] = b
			_boulders[id] = true
		if not _lobs.has(id):
			var n := MeshInstance3D.new()
			if id % LOB_KEYS == 0:
				var s := SphereMesh.new()
				s.radius = 0.28
				s.height = 0.56
				s.radial_segments = 8
				s.rings = 4
				n.mesh = s
				n.material_override = _lob_mat
			else:
				_egg_in_flight(n)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)
			_lobs[id] = n
		var lob: Dictionary = lobs[id]
		var p := float(lob["progress"]) / 1000.0
		var from: Vector2 = lob["from"]
		var to: Vector2 = lob["to"]
		var body := _lobs[id] as Node3D
		body.position = SimPlane.to_3d(from.lerp(to, p), 0.8 + 3.2 * p * (1.0 - p))
		if id % LOB_KEYS != 0 and not _boulders.has(id):
			var turn := 0.0 if ViewPrefs.reduced_motion else p * TAU
			body.rotation = Vector3(turn, (id % LOB_KEYS) * 1.4, turn * 0.33)


func _egg_in_flight(n: MeshInstance3D) -> void:
	if _egg_mat == null:
		_egg_mesh = SphereMesh.new()
		_egg_mesh.radius = 0.5
		_egg_mesh.height = 1.0
		_egg_mesh.radial_segments = 14
		_egg_mesh.rings = 8
		_egg_mat = make_egg_material()
	n.name = "LobbedEgg"
	n.mesh = _egg_mesh
	n.scale = Vector3(0.56, 0.72, 0.56)
	n.material_override = _egg_mat


static func make_egg_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(EGG_SHADER)
	mat.set_shader_parameter("shell", Color(0.83, 0.86, 0.66))
	mat.set_shader_parameter("spot", Color(0.35, 0.45, 0.2))
	mat.set_shader_parameter("glow_color", Color(0.55, 1.0, 0.25))
	mat.set_shader_parameter("noise_tex", ProjectileMeshes.noise())
	return mat


## How many shells stand now (tests and the tour).
func count() -> int:
	return _shells.size()


func lob_count() -> int:
	return _lobs.size()


## The boulders in the air now (tests and the tour).
func boulder_count() -> int:
	return _boulders.size()


func _process(delta: float) -> void:
	_t += delta
	if not ViewPrefs.reduced_motion:  # The boulders tumble
		for id in _boulders:
			(_lobs[id] as Node3D).rotation = Vector3(_t * BOULDER_SPIN, _t * 0.7, id * 0.9)
	for id in _shells:
		var s: Dictionary = _shells[id]
		var first := float(s.shown) == 0.0
		s["shown"] = minf(1.0, float(s["shown"]) + delta / SHOW_S)
		var shell: Node3D = s["shell"]
		var r: float = (float(s["radius"]) + 0.45) * (0.6 + 0.4 * float(s["shown"]))
		shell.position = (s["at"] as Vector3) + Vector3(0, float(s["radius"]) * 0.9, 0)
		shell.scale = Vector3(r, r * 1.15, r)
		shell.rotation = Vector3(0, _t * SPIN, 0)
		if first and shell.is_inside_tree():
			shell.reset_physics_interpolation()


func _make_shell(c: Color, opacity: float) -> Dictionary:
	var root := Node3D.new()
	root.name = "BossShield"
	var facets := SphereMesh.new()
	facets.radius = 1.0
	facets.height = 2.0
	facets.radial_segments = FACETS_ROUND  # few facets: a cut crystal, not a bubble
	facets.rings = FACETS_HIGH
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = facets
	var m := ShaderMaterial.new()
	m.shader = _shell_shader
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("opacity", opacity)
	m.set_shader_parameter("cells", Vector2(FACETS_ROUND, FACETS_HIGH))
	shell.material_override = m
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shell)
	add_child(root)
	return {"shell": root, "shown": 0.0, "at": Vector3.ZERO, "radius": 1.0}


## The opacity of boss `id`'s shell now (tests), or -1 with none.
func shell_opacity(id: int) -> float:
	if not _shells.has(id):
		return -1.0
	var mi := (_shells[id]["shell"] as Node).get_node("Shell") as MeshInstance3D
	return float((mi.material_override as ShaderMaterial).get_shader_parameter("opacity"))
