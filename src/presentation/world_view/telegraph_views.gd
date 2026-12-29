class_name TelegraphViews
extends Node3D
## Enemy attack telegraphs (PRESENTATION §4): the attack's area on the ground for its whole windup, drawn from
## WorldReader.telegraph() (the function that resolves the hit). A full-opacity outline, and a fill that grows
## from 0 to 100% so the player reads *when* as well as *where*. Unshaded, so no shadow hides it.
## The bosses' shapes (ring, lanes, arc, discs, sweep, and the harmless ripple of a burrow) are drawn as
## flat triangles rebuilt each tick (ImmediateMesh) from the same dictionary the hit is resolved from.
## A telegraph with a "style" gets a mark on top of its shape: an Arc Caster's bolt a bright core line down
## each lane, its rune an inner ring with turning spokes, a Bomb Drone's bomb a cross-hair and the bomb itself flying
## from the drone ("from") to the circle's centre as the circle fills.
## A Sniper's line ("snipe") carries the bolt's bright core. A Shield Bearer's bash ("bash") has two
## chevrons down its lane. Four fuses converge over each of a Mine Layer's armed mines ("mine").
## A flood's standing lanes carry a style too: the Warlord's spears a row of spear heads down each lane,
## the Foundry's molten floor its crust alone under a dull ember edge (fixed colours; nothing toggles emission).
## A telegraph with "tracked" is drawn as a dull red outline (no
## fill) while it follows the player, and once "locked" as a bright filled flash that pulses until it strikes (steady
## with reduced motion). &"marks" draws each of its markers (circles, or a row and a column of lanes) in its own state.
## A telegraph
## with "ground": false (the Arc Caster's, Lens Drone's and Bomb Drone's fireball windups and lobs) is not drawn here.
## Nor are the melee kinds' lanes and discs, the Sniper's line ("snipe"), the Shield
## Bearer's bash ("bash") or the Needle's lanes. Their avatars tell the windup. The Arc Caster's rune,
## the Mine Layer's mines and regional ground attacks share this view with elite and boss warnings.
## The Gatekeeper's shock lanes (a `row_lanes` marks telegraph) are drawn as cracked ground
## instead of flat red: while they track the player, faint dark cracks along each lane (the dark outline kept);
## once locked, the ground darkens and the cracks darken, a faint warm glow in them at the top of each pulse until
## the strike (steady with reduced motion), under the bright edge (the dodge cue). The strike is StoneSpikeViews'.
## A &"marks" item may be an &"arc" too (a Nemesis card's swing beside its volley's lines and its blast).
## Every other boss ground attack with a look (BossStrikeLooks: per boss kind and move) fills with its own ground
## pattern instead of flat red: dark stone cracks, steel scratches, a dark acid stain, shimmering light, scorched
## ground with glowing cracks, molten crust, a cracked violet stain, ice cracks. While it tracks it keeps the dull
## outline and no fill; once locked the pattern pulses (steady with reduced motion) under the same bright edge, so
## the lock flash stays the dodge cue; an untracked windup's fill grows in the pattern, warming as it fills. The
## strike is BossStrikeViews'. The Prism's bolt and The Fallen's volleys are thin aim lines (AIM_LINES).

const RegionalCasts := preload("biome_foes/regional_casts.gd")
const ArrivalWarnings := preload("arrival_warnings.gd")
const RunicWarnings := preload("runic_warnings.gd")

## Shapes drawn as rebuilt meshes (BossAi.telegraph).
const MESH_SHAPES: Array[StringName] = [
	&"ring", &"lanes", &"arc", &"discs", &"sweep", &"ripple", &"marks"
]
## A floor's first windup of each shape built its nodes, meshes and materials mid-fight: the [shape, style]
## pairs prepare() pools POOL_N of at the floor's load: the plain shapes, the Arc Caster's rune, the Mine Layer's mines
## and the floods' spears and molten lanes. A telegraph that ends goes back to its pool (hidden) instead of freeing.
const PREPARED: Array = [
	[&"disc", &""],
	[&"lane", &""],
	[&"ring", &""],
	[&"lanes", &""],
	[&"arc", &""],
	[&"discs", &""],
	[&"sweep", &""],
	[&"ripple", &""],
	[&"marks", &""],
	[&"disc", &"rune"],
	[&"discs", &"mine"],
	[&"lanes", &"spears"],
	[&"lanes", &"molten"],
]
## The great javelin's recall line's key in _nodes (no actor's id: those start at 0).
const RECALL_KEY := -11
## Pooled telegraphs of each prepared pair (a starting value: two attackers winding up at once).
const POOL_N := 2
## The lock flash's pulse (per second) and its fill's alpha range.
const FLASH_HZ := 7.0
const FLASH_ALPHA := Vector2(0.45, 0.8)
const ARC_STEPS := 40

const Y := 0.035
const EDGE := 0.06
## A standing molten row's edge: a dull ember, so the lava reads by its crust and not a bright outline.
const MOLTEN_EDGE := Color("#8A3414")
## The thin aim lines (AIM_LINES): their half-width while they show, and once locked.
const AIM_HALF := Vector2(0.035, 0.06)
## Boss kind -> the moves whose lanes are drawn as thin aim lines down their middle instead of a filled strip: the
## Prism's bolt and The Fallen's volleys, a thin line like the one the Prism's Cross draws for its bolt.
const AIM_LINES := {
	WorldReader.KIND_PRISM: [WorldReader.MOVE_BOLT_FAN],
	WorldReader.KIND_NEMESIS: [WorldReader.MOVE_MIMIC_SHOTS],
}
## The cracked-ground marker's heat while tracking, and its pulse range once locked.
const CRACK_TRACK_HEAT := 0.2
const CRACK_LOCK_HEAT := Vector2(0.7, 1.0)
const CRACK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 hot : source_color = vec4(1.0, 0.42, 0.18, 1.0);
uniform vec4 char_color : source_color = vec4(0.12, 0.11, 0.115, 1.0);
uniform vec4 ink : source_color = vec4(0.09, 0.085, 0.09, 1.0);
uniform float heat = 0.2;
uniform float char_alpha = 0.0;
uniform float scale = 1.4;
uniform sampler2D cracks_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float cracks_on = 0.0;

varying vec3 wp;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz * scale;
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + hash2(i + g) - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float w = mix(0.05, 0.14, heat);
	float crack = 1.0 - smoothstep(w * 0.35, w, d2 - d1);
	if (cracks_on > 0.5) {  // fx_ground_cracks' shape: its cracks' thin cores (alpha where its red is high, linear)
		vec4 k = texture(cracks_tex, wp.xz * 0.3);
		crack = k.a * smoothstep(0.3, 0.78, k.r);
	}
	// Dark cracks like the stone slam's over a slight darkening of the floor; a faint warm glow in them only at the
	// top of the lock's pulse, just before the spikes.
	float warm = smoothstep(0.85, 1.0, heat) * 0.12;
	vec3 line = mix(ink.rgb, hot.rgb * 1.4, warm);
	ALBEDO = mix(char_color.rgb, line, clamp(crack, 0.0, 1.0));
	ALPHA = clamp(max(char_alpha, crack * mix(0.5, 0.95, heat)), 0.0, 1.0);
}
"""

## The enemies winding up or acting this tick (every telegraph, drawn here or told by an avatar): the
## hostile threats that dim the hero's effects (HeroFxBudget).
var threats := 0
## The syncs that walked the telegraphs; a sync with none showing and none possible returns before (tests read it).
var worked := 0
var _regional := RegionalCasts.new()
var _surface: ArrivalWarnings
var _projection: RunicWarnings
## An optional interior engraving. Never replace the sim's boundary, tracked
## outline, thin aim ray or the separate reconstruction on elevated ground.
var _inlay: RunicWarnings
## Only tone down the generic wash when this whole cue fitted in the batch.
var _etched := false
var _etched_fill: StandardMaterial3D
var _etched_flash: StandardMaterial3D
var _nodes := {}
var _extra: Array[Node3D] = []
var _pool := {}  # "shape|style" -> the idle telegraphs (hidden)
var _fill_mat := StandardMaterial3D.new()
var _edge_mat := StandardMaterial3D.new()
var _safe_mat := StandardMaterial3D.new()
var _core_mat := StandardMaterial3D.new()
var _bomb_mat := StandardMaterial3D.new()
var _molten_mat := StandardMaterial3D.new()
## A tracking marker's dull outline, a locked one's bright fill and edge.
var _dull_mat := StandardMaterial3D.new()
var _flash_fill_mat := StandardMaterial3D.new()
var _flash_edge_mat := StandardMaterial3D.new()
## The shock lanes' cracked ground, tracking and locked.
var _crack_track_mat := ShaderMaterial.new()
var _crack_lock_mat := ShaderMaterial.new()
## v0.8.0 AV part 2: per look, [the windup fill, the lock flash] (BossStrikeLooks.mark_material).
var _look_mats := {}
## The look of the telegraph being updated (&"" for none: the flat look).
var _look := &""
## True while the telegraph being updated is drawn as thin aim lines (AIM_LINES).
var _aim_line := false
## The boss looks the last sync drew (their materials pulse in _process; prepare() makes them all).
var _looks_live := {}
var _t := 0.0
var _materials_ready := false


func _ready() -> void:
	_prepare_materials()


func _prepare_materials() -> void:
	if _materials_ready:
		return
	_materials_ready = true
	if ArtLayers.has(ArtLayers.EFFECTS):
		_inlay = RunicWarnings.new(true)
		_inlay.set_surface(_surface)
	var c := ThemePalette.color(&"telegraph_hostile")
	for m: StandardMaterial3D in [_fill_mat, _edge_mat, _safe_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = c
	_safe_mat.albedo_color = Color("#75FFE1")
	_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fill_mat.albedo_color = Color(c, 0.45)
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_core_mat.albedo_color = ThemePalette.color(&"proj_hostile")
	_molten_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_molten_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_molten_mat.albedo_color = MOLTEN_EDGE
	_bomb_mat.albedo_color = Color("#1B1C20")
	_bomb_mat.emission_enabled = true
	_bomb_mat.emission = c
	_bomb_mat.emission_energy_multiplier = 0.6
	for m: StandardMaterial3D in [_dull_mat, _flash_fill_mat, _flash_edge_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dull_mat.albedo_color = Color(c.darkened(0.45), 0.85)
	_flash_fill_mat.albedo_color = Color(c.lightened(0.15), FLASH_ALPHA.y)
	if _inlay != null:
		_etched_fill = _fill_mat.duplicate()
		_etched_fill.albedo_color.a = 0.24
		_etched_flash = _flash_fill_mat.duplicate()
		_etched_flash.albedo_color.a = FLASH_ALPHA.y * 0.50
	_flash_edge_mat.albedo_color = Color(c.lightened(0.55), 1.0)
	var crack := FxTextures.shader(CRACK_SHADER)
	var cracks := BossStrikeMeshes.texture("fx_ground_cracks")  # v0.8.0 TX2
	for m: ShaderMaterial in [_crack_track_mat, _crack_lock_mat]:
		m.shader = crack
		m.set_shader_parameter("cracks_tex", cracks)
		m.set_shader_parameter("cracks_on", 1.0 if cracks != null else 0.0)
	_crack_track_mat.set_shader_parameter("heat", CRACK_TRACK_HEAT)
	_crack_lock_mat.set_shader_parameter("heat", CRACK_LOCK_HEAT.y)
	_crack_lock_mat.set_shader_parameter("char_alpha", 0.35)


func _process(delta: float) -> void:
	_t += delta
	var a := FLASH_ALPHA.y
	var heat := CRACK_LOCK_HEAT.y
	if not ViewPrefs.reduced_motion:
		var wave := 0.5 + 0.5 * cos(_t * TAU * FLASH_HZ)
		a = lerpf(FLASH_ALPHA.x, FLASH_ALPHA.y, wave)
		heat = lerpf(CRACK_LOCK_HEAT.x, CRACK_LOCK_HEAT.y, wave)
	_flash_fill_mat.albedo_color.a = a
	if _etched_flash != null:
		_etched_flash.albedo_color.a = a * 0.50
	var lock_glow := inverse_lerp(FLASH_ALPHA.x, FLASH_ALPHA.y, a)
	if _inlay != null:
		_inlay.set_lock_glow(lock_glow)
	if _projection != null:
		_projection.set_lock_glow(lock_glow)
	_crack_lock_mat.set_shader_parameter("heat", heat)
	var motion := 0.0 if ViewPrefs.reduced_motion else 1.0
	for look: StringName in _looks_live:  # The looks drawn now, not every prepared one
		var pair := _look_pair(look)
		(pair[1] as ShaderMaterial).set_shader_parameter("heat", heat)
		for m: ShaderMaterial in pair:
			m.set_shader_parameter("motion", motion)


## [fill, edge] materials for a telegraph: a tracking one has no fill and the dull edge, a locked one
## the flash; any other the usual pair.
func _mats(tg: Dictionary) -> Array:
	if _etched and _inlay.advances:
		# The inlay draws the progress or the full locked flash. Do not
		# double the fill on either branch. Keep the true outline opaque.
		return [null, _flash_edge_mat if tg.get("locked", false) else _edge_mat]
	if not tg.get("tracked", false):
		var fill := _etched_fill if _etched else _fill_mat
		return [fill if _look == &"" else _look_pair(_look)[0], _edge_mat]
	if tg.get("locked", false):
		return [_locked_fill(), _flash_edge_mat]
	return [null, _dull_mat]


func _locked_fill() -> Material:
	if _look != &"":
		return _look_pair(_look)[1]
	return _etched_flash if _etched else _flash_fill_mat


## v0.8.0 AV part 2: [windup fill, lock flash] of `look`, made on first use.
func _look_pair(look: StringName) -> Array:
	if not _look_mats.has(look):
		_look_mats[look] = [
			BossStrikeLooks.mark_material(look, 0.3, 0.25),
			BossStrikeLooks.mark_material(look, CRACK_LOCK_HEAT.y, 0.45)
		]
	return _look_mats[look]


## v0.8.0 AV part 2: the look of actor i's telegraph `tg` (a boss's ground attack with a look), else &"".
static func look_of(reader: WorldReader, i: int, tg: Dictionary) -> StringName:
	var kind := reader.actor_kind(i)
	if not WorldReader.is_boss_kind(kind):
		return &""
	return BossStrikeLooks.mark_look_for(kind, int(tg.get("move", -1)))


## True when actor i's telegraph `tg` is drawn as thin aim lines (AIM_LINES).
static func is_aim_line(reader: WorldReader, i: int, tg: Dictionary) -> bool:
	var moves: Array = AIM_LINES.get(reader.actor_kind(i), [])
	return tg.get("shape", &"") == &"lanes" and moves.has(int(tg.get("move", -1)))


func set_arrival_altar(altar: AltarStage) -> void:
	_surface = ArrivalWarnings.new(altar)
	add_child(_surface)
	_regional.ink.set_surface(_surface)
	if _projection != null:
		_projection.set_surface(_surface)
	if _inlay != null:
		_inlay.set_surface(_surface)


## Opt in per room. Special attacks keep their original, move-specific tells.
func use_runic_marks() -> void:
	if _projection == null:
		_projection = RunicWarnings.new()
		_projection.set_surface(_surface)
		add_child(_projection)


func sync(reader: WorldReader) -> void:
	if _inlay != null:
		_inlay.begin()
	if _projection != null:
		_projection.begin()
	if _surface != null:
		_surface.clear()
	# Only the actors that can have a telegraph are asked (most of a horde is walking, not winding up)
	var asked := reader.telegraph_indices()
	var casting := _regional.live()
	if casting:
		_regional.begin(reader, asked.size())
	if asked.is_empty() and _nodes.is_empty() and not reader.any_boss():
		_regional.finish()
		_finish_inlay()
		threats = 0  # Nothing shows and nothing can start: no work this frame
		if not _looks_live.is_empty():
			_looks_live = {}
		return
	worked += 1
	var seen := {}
	_looks_live = {}
	threats = 0
	for i in asked:
		var tg := reader.telegraph_cue(i)
		if tg.is_empty():
			continue
		threats += 1  # Every windup counts, on the ground or told by its avatar
		if tg.has(&"regional_motion") or RegionalCasts.KINDS.has(reader.actor_kind(i)):
			_regional.prepare(self)
			if not casting:
				_regional.begin(reader, asked.size())
				casting = true
			_regional.note(reader, i, tg)
		# Crossing Wave and The Fallen's recalled attacks send progress alone.
		# Their own views draw them. They still count toward the threat budget.
		if not tg.get("ground", true) or not tg.has("shape"):
			continue
		var id := reader.actor_id(i)
		seen[id] = true
		_show(reader, id, i, tg)
	_regional.finish()
	_look = &""
	var boss := reader.boss_index()
	var recall := reader.boss_javelin_recall_line(boss) if boss >= 0 else {}
	if not recall.is_empty():  # The great javelin's way back (its own telegraph, under a key of its own)
		threats += 1
		seen[RECALL_KEY] = true
		_show(reader, RECALL_KEY, boss, recall)
		_look = &""
	for id in _nodes.keys():
		if not seen.has(id):
			_put_back(_nodes[id])
			_nodes.erase(id)
	_finish_inlay()


func _finish_inlay() -> void:
	if _inlay == null:
		return
	if _inlay.used == 0:
		if _inlay.get_parent() == self:
			remove_child(_inlay)
	elif _inlay.get_parent() == null:
		add_child(_inlay)


## Telegraph `tg` of actor index i under key `id` (its node reused, or taken from the pool when its shape changes).
func _show(reader: WorldReader, id: int, i: int, tg: Dictionary) -> void:
	var n: Node3D = _nodes.get(id)
	var kind := reader.actor_kind(i)
	var look := look_of(reader, i, tg)
	var ray := is_aim_line(reader, i, tg)
	if _projection != null and not ray and _projection.project(tg, kind, look):
		if n != null:
			_put_back(n)
			_nodes.erase(id)
		return
	var style: StringName = tg.get("style", &"")
	if n == null or n.get_meta(&"shape") != tg["shape"] or n.get_meta(&"style") != style:
		if n != null:
			_put_back(n)
		n = _take(tg["shape"], style)
		_nodes[id] = n
	_look = look
	if _look != &"":
		_looks_live[_look] = true
	_aim_line = ray
	var aim_half := 0.0
	if ray:
		aim_half = AIM_HALF.y if tg.get("locked", false) else AIM_HALF.x
	_etched = _inlay != null and _inlay.project(tg, kind, look, aim_half)
	_update(n, tg)
	_etched = false
	_aim_line = false
	if _look != &"" and not tg.get("tracked", false):  # a windup's fill warms as it fills
		var heat := lerpf(0.15, 0.85, float(tg["progress"]) / 1000.0)
		(_look_pair(_look)[0] as ShaderMaterial).set_shader_parameter("heat", heat)
	if style != &"":
		_update_style(n, tg)
	if _surface != null:
		_surface.project(n)


## Draws `tgs` (telegraphs, as BossAi.telegraph builds them) in the ground look `look`, apart from the actors' own:
## a view that owns an instance of this one calls it in place of sync. The nodes are kept in `_extra`, reused frame
## to frame and returned to the pool when `tgs` shrinks.
func draw_extra(tgs: Array, look: StringName) -> void:
	if _inlay != null:
		_inlay.begin()
	if _surface != null:
		_surface.clear()
	_looks_live = {} if tgs.is_empty() or look == &"" else {look: true}
	_look = look
	while _extra.size() > tgs.size():
		_put_back(_extra.pop_back())
	for k in tgs.size():
		var tg: Dictionary = tgs[k]
		if k < _extra.size() and _extra[k].get_meta(&"shape") != tg["shape"]:
			_put_back(_extra[k])
			_extra[k] = _take(tg["shape"], &"")
		if k >= _extra.size():
			_extra.insert(k, _take(tg["shape"], &""))
		_etched = _inlay != null and _inlay.project(tg, -1, look)
		_update(_extra[k], tg)
		_etched = false
		if _surface != null:
			_surface.project(_extra[k])
	_finish_inlay()
	_look = &""


## The nodes `draw_extra` shows (tests).
func extra_nodes() -> Array[Node3D]:
	return _extra


## How many telegraphs are showing (tests and the tour).
func count() -> int:
	return _nodes.size()


## The floor's load (WorldViewRoot): POOL_N hidden telegraphs of each PREPARED pair, and every boss look's
## materials, so a floor's first windups make no node, mesh or material.
func prepare(in_fold := false, tint := Color.TRANSPARENT) -> void:
	_prepare_materials()
	_regional.prepare(self)
	_regional.accents.prepare(EnemyPalettes.Swatch.region(tint))
	if in_fold:
		_regional.fold.prepare()
	for look: StringName in BossStrikeLooks.LOOKS:
		_look_pair(look)
	for pair: Array in PREPARED:
		var idle: Array = _pool.get_or_add(_key(pair[0], pair[1]), [])
		while idle.size() < POOL_N:
			var n := _make(pair[0], pair[1])
			n.visible = false
			idle.append(n)  # (idle outside the tree; ShaderWarmup draws idle_pieces() once)


## The idle telegraphs of `shape` and `style` (tests).
func idle_count(shape: StringName, style: StringName = &"") -> int:
	return (_pool.get(_key(shape, style), []) as Array).size()


static func _key(shape: StringName, style: StringName) -> String:
	return "%s|%s" % [shape, style]


## An idle telegraph of `shape` and `style`, shown, or a new one.
func _take(shape: StringName, style: StringName) -> Node3D:
	var idle: Array = _pool.get(_key(shape, style), [])
	if not idle.is_empty():
		var n: Node3D = idle.pop_back()
		if n.get_parent() == null:
			add_child(n)  # (back in the tree)
		n.visible = true
		return n
	var made := _make(shape, style)
	add_child(made)
	return made


## Back to its pool, hidden (it keeps its meshes for the next windup of its shape). v0.10.5 PC (owner PERF_PLAYLOG_2:
## idle pool nodes in the tree cost every frame): it waits outside the tree, kept here (freed with the view).
func _put_back(n: Node3D) -> void:
	n.visible = false
	var idle: Array = _pool.get_or_add(_key(n.get_meta(&"shape"), n.get_meta(&"style")), [])
	idle.append(n)
	if n.get_parent() == self:
		remove_child(n)


## The idle telegraphs outside the tree (ShaderWarmup draws them once at the load).
func idle_pieces() -> Array[Node]:
	var out: Array[Node] = []
	if is_instance_valid(_inlay) and _inlay.get_parent() == null:
		out.append(_inlay)
	out.append_array(_regional.fold.idle_pieces())
	out.append_array(_regional.accents.idle_pieces())
	var batch: Variant = _regional.ink.batch_view
	if is_instance_valid(batch) and batch.get_parent() == null:
		out.append(batch)
	for key: String in _pool:
		for n: Variant in _pool[key]:  # (a Variant: freeing the view frees its in-tree pieces first)
			if is_instance_valid(n) and (n as Node).get_parent() == null:
				out.append(n)
	return out


## Count pooled telegraphs, independent of shared regional and inlay draws.
func idle_outside() -> int:
	var count := 0
	for pool: Array in _pool.values():
		count += pool.size()
	return count


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:  # the idle telegraphs outside the tree go with the view
		for n in idle_pieces():
			n.free()
		_pool.clear()


func _make(shape: StringName, style: StringName = &"") -> Node3D:
	var root := _make_shape(shape)
	root.set_meta(&"style", style)
	if style == &"":
		return root
	var deco := MeshInstance3D.new()
	deco.name = "Deco"
	deco.mesh = ImmediateMesh.new()
	deco.top_level = true
	deco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(deco)
	if style == &"rune":  # The owner's cast sigil in place of the code ring and spokes
		var mat := FxTextures.sigil_material(ThemePalette.color(&"telegraph_hostile"), 3)
		if mat != null:
			var sigil := MeshInstance3D.new()
			sigil.name = "Sigil"
			sigil.mesh = FxTextures.floor_quad(1.0)
			sigil.material_override = mat
			sigil.top_level = true
			sigil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sigil)
	if style == &"bomb":
		var bomb := MeshInstance3D.new()
		bomb.name = "Bomb"
		bomb.mesh = ArcCasterAvatar._octahedron(0.12)
		bomb.material_override = _bomb_mat
		bomb.top_level = true
		bomb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bomb)
	return root


func _make_shape(shape: StringName) -> Node3D:
	var root := Node3D.new()
	root.set_meta(&"shape", shape)
	if MESH_SHAPES.has(shape):
		for part in ["Fill", "Edge"]:
			var mi := MeshInstance3D.new()
			mi.name = part
			mi.mesh = ImmediateMesh.new()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		return root
	if shape == &"disc":
		var edge := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.rings = 48
		edge.mesh = torus
		edge.material_override = _edge_mat
		edge.name = "Edge"
		root.add_child(edge)
		var fill := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.height = 0.005
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.0
		cyl.radial_segments = 48
		fill.mesh = cyl
		fill.material_override = _fill_mat
		fill.name = "Fill"
		root.add_child(fill)
	else:
		for k in 4:
			var e := MeshInstance3D.new()
			e.mesh = BoxMesh.new()
			e.material_override = _edge_mat
			e.name = "Edge%d" % k
			root.add_child(e)
		var fill := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = Vector3(1, 0.005, 1)
		fill.mesh = q
		fill.material_override = _fill_mat
		fill.name = "Fill"
		root.add_child(fill)
	for c in root.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _update(n: Node3D, tg: Dictionary) -> void:
	var p := float(tg["progress"]) / 1000.0
	if MESH_SHAPES.has(tg["shape"]):
		_update_mesh(n, tg, p)
		return
	var mats := _mats(tg)
	if tg.get("tracked", false):  # No fill while tracking, a full flash once locked
		p = 1.0 if tg.get("locked", false) else 0.0
	for c in n.get_children():
		if c.name.begins_with("Edge"):
			(c as GeometryInstance3D).material_override = mats[1]
		elif c.name == "Fill":
			(c as GeometryInstance3D).material_override = mats[0] if mats[0] != null else _fill_mat
			(c as Node3D).visible = mats[0] != null
	if tg["shape"] == &"disc":
		var r: float = tg["radius"]
		n.position = SimPlane.to_3d(tg["center"], Y)
		var edge: MeshInstance3D = n.get_node("Edge")
		# A primitive mesh is built again on every property set: the ring only when its radius is new
		if edge.get_meta(&"r", -1.0) != r:
			edge.set_meta(&"r", r)
			var torus: TorusMesh = edge.mesh
			torus.inner_radius = r - EDGE
			torus.outer_radius = r
		edge.scale = Vector3(1, 0.05, 1)
		var fill: Node3D = n.get_node("Fill")
		var fr := maxf(r * p, 0.01)
		fill.scale = Vector3(fr, 1, fr)
		return
	var box: Obb = tg["obb"]
	n.position = SimPlane.to_3d(box.center, Y)
	n.rotation = Vector3(0, SimPlane.yaw_of(box.angle), 0)
	var hx := box.half.x
	var hy := box.half.y
	var sides := [
		[Vector3(0, 0, -hy), Vector3(hx * 2.0, 0.01, EDGE)],
		[Vector3(0, 0, hy), Vector3(hx * 2.0, 0.01, EDGE)],
		[Vector3(-hx, 0, 0), Vector3(EDGE, 0.01, hy * 2.0)],
		[Vector3(hx, 0, 0), Vector3(EDGE, 0.01, hy * 2.0)],
	]
	var sized: bool = n.get_meta(&"half", Vector2.INF) == box.half  # (the edges' boxes are built again on a size set)
	n.set_meta(&"half", box.half)
	for k in 4:
		var e: MeshInstance3D = n.get_node("Edge%d" % k)
		e.position = sides[k][0]
		if not sized:
			(e.mesh as BoxMesh).size = sides[k][1]
	# The fill runs from the attacker's end (-x) toward the far end as the windup completes.
	var fill: Node3D = n.get_node("Fill")
	var len := maxf(hx * 2.0 * p, 0.01)
	fill.scale = Vector3(len, 1, hy * 2.0)
	fill.position = Vector3(-hx + len * 0.5, 0, 0)


# --- styles ------------------------------------------------------------------------------------------


func _update_style(n: Node3D, tg: Dictionary) -> void:
	var deco: ImmediateMesh = (n.get_node("Deco") as MeshInstance3D).mesh
	deco.clear_surfaces()
	var p := float(tg["progress"]) / 1000.0
	var pts := []
	match tg["style"]:
		&"bolt", &"snipe":
			var lanes: Array = tg["obbs"] if tg.has("obbs") else [tg["obb"]]
			for o: Obb in lanes:
				var u := o.axis_u
				var side := o.axis_v * 0.035
				var a := o.center - u * o.half.x
				var b := o.center + u * o.half.x
				_quad(pts, a - side, b - side, b + side, a + side)
		&"rune":
			var c: Vector2 = tg["center"]
			var r: float = tg["radius"]
			var sigil := n.get_node_or_null("Sigil") as MeshInstance3D
			if sigil != null:
				sigil.global_position = SimPlane.to_3d(c, 0.035)
				sigil.scale = Vector3.ONE * r * 2.3
				var sm := sigil.material_override as ShaderMaterial
				sm.set_shader_parameter("alpha", 0.35 + 0.65 * p)
				sm.set_shader_parameter("turn", 0.0 if ViewPrefs.reduced_motion else p * PI * 0.5)
				return  # the deco stays empty: the sigil is the rune's mark
			_sector(pts, c, r * 0.6 - EDGE * 0.5, r * 0.6, 0.0, TAU)
			var turn := 0.0 if ViewPrefs.reduced_motion else p * PI * 0.5
			for k in 6:
				var ang := turn + TAU * k / 6.0
				var d := Vector2(cos(ang), sin(ang))
				var sd := Vector2(-d.y, d.x) * EDGE * 0.4
				_quad(
					pts, c + d * r * 0.6 - sd, c + d * r - sd, c + d * r + sd, c + d * r * 0.6 + sd
				)
		&"bomb":
			var c: Vector2 = tg["center"]
			var r: float = tg["radius"]
			for d: Vector2 in [Vector2.RIGHT, Vector2.UP]:
				var sd := Vector2(-d.y, d.x) * EDGE * 0.4
				_quad(
					pts,
					c - d * r * 0.35 - sd,
					c + d * r * 0.35 - sd,
					c + d * r * 0.35 + sd,
					c - d * r * 0.35 + sd
				)
			# The bomb flies along an arc from the drone's hover to the circle's centre as the circle fills.
			var from: Vector2 = tg.get("from", c)
			var y := BombDroneAvatar.HOVER_Y * (1.0 - p) + 2.4 * p * (1.0 - p) + 0.12
			var bomb := n.get_node("Bomb") as Node3D
			if _surface != null:
				y += _surface.height_at(from.lerp(c, p))
			bomb.global_position = SimPlane.to_3d(from.lerp(c, p), y)
			bomb.rotation = Vector3(p * 9.0, p * 5.0, 0)
		&"bash":
			var o: Obb = tg["obb"]
			for k in 2:
				var tip := o.center + o.axis_u * (o.half.x * (0.15 + 0.45 * k))
				var back := tip - o.axis_u * o.half.y * 0.8
				for sgn: float in [-1.0, 1.0]:
					var wing := back + o.axis_v * o.half.y * 0.7 * sgn
					var d := (tip - wing).normalized()
					var sd := Vector2(-d.y, d.x) * EDGE * 0.4
					_quad(pts, wing - sd, tip - sd, tip + sd, wing + sd)
		&"mine":
			var r: float = tg["radius"]
			for c: Vector2 in tg["centers"]:
				# Four separate fuses fold into the primed mine. Keep its middle
				# open so the physical trigger is visible down to the last frame.
				var tip := 0.16 if ViewPrefs.reduced_motion else lerpf(0.42, 0.16, p)
				for k in 4:
					var ang := TAU * k / 4.0
					var d := Vector2(cos(ang), sin(ang))
					var side := Vector2(-d.y, d.x) * r * 0.085
					var back := c + d * r * (tip + 0.17)
					_quad(pts, c + d * r * tip, back - side, back - d * r * 0.05, back + side)
		&"spears":  # A molten row has no marks: its crust is the look, its edge the dull ember
			for o: Obb in tg["obbs"]:
				_flood_marks(pts, o)
	var mat := _edge_mat
	if tg["style"] == &"bolt" or tg["style"] == &"snipe":
		mat = _core_mat
	_emit(deco, pts, mat)


## A standing spear lane's marks. Leave room for the rising blades.
func _flood_marks(pts: Array, o: Obb) -> void:
	var u := o.axis_u
	var v := o.axis_v
	var a := o.center - u * o.half.x
	var count := maxi(1, int(o.half.x * 2.0 / 1.10))
	var gap := o.half.x * 2.0 / count
	for k in count:
		var c := a + u * (gap * (0.5 + k))
		var w := v * minf(o.half.y * 0.45, 0.14)
		_quad(pts, c - u * gap * 0.18 - w, c + u * gap * 0.22, c - u * gap * 0.18 + w, c)


# --- boss shapes -------------------------------------------------------------------------------------


## The Fallen's Return covers almost the entire screen. Mark the inside explicitly even while tracking.
func _return_pocket(edge: ImmediateMesh, c: Vector2, radius: float, locked: bool) -> void:
	var safe := []
	var rim := radius - 0.07
	_sector(safe, c, rim - (0.105 if locked else 0.055), rim, 0.0, TAU)
	for k in 4:
		var outward := Vector2.RIGHT.rotated(TAU * k / 4.0)
		var side := outward.orthogonal() * 0.22
		var tip := c + outward * (rim - (0.67 if locked else 0.51))
		var tail := tip + outward * 0.27
		_strip(safe, tail + side, tip, 0.056)
		_strip(safe, tail - side, tip, 0.056)
	_emit(edge, safe, _safe_mat)


func _update_mesh(n: Node3D, tg: Dictionary, p: float) -> void:
	var fill: ImmediateMesh = (n.get_node("Fill") as MeshInstance3D).mesh
	var edge: ImmediateMesh = (n.get_node("Edge") as MeshInstance3D).mesh
	fill.clear_surfaces()
	edge.clear_surfaces()
	var ft := []
	var et := []
	var mats := _mats(tg)
	if tg.get("tracked", false):
		p = 1.0
	match tg["shape"]:
		&"marks":  # Each marker in its own state (dull while tracking, flashing once locked)
			_update_marks(n, tg)
			return
		&"ring":
			var c: Vector2 = tg["center"]
			var r0: float = tg["inner"]
			var r1: float = tg["outer"]
			_sector(ft, c, r0, r0 + (r1 - r0) * p, 0.0, TAU)
			_sector(et, c, r0, r0 + EDGE, 0.0, TAU)
			_sector(et, c, r1 - EDGE, r1, 0.0, TAU)
			if tg.get("move", -1) == WorldReader.MOVE_SHADOW_RETURN:
				_return_pocket(edge, c, r0, tg.get("locked", false))
		&"lanes":
			if _aim_line:
				_aim_lines(fill, edge, tg, p)
				return
			for o: Obb in tg["obbs"]:
				_lane(ft, et, o, p)
		&"arc":
			var a := _rad(tg["angle"])
			var h := _rad(tg["half_arc"])
			_fan(ft, et, tg["center"], tg["own_r"], tg["own_r"] + tg["reach"], a - h, a + h, p)
		&"sweep":
			var a0 := _rad(tg["start"])
			var a1 := a0 + _rad(tg["span"])
			var c: Vector2 = tg["center"]
			var r0: float = tg["own_r"]
			var r1: float = r0 + float(tg["reach"])
			_fan(ft, et, c, r0, r1, minf(a0, a1), maxf(a0, a1), p)
			var b := _rad(tg["beam"])
			var d := Vector2(cos(b), sin(b))
			var side := Vector2(-d.y, d.x) * 0.12
			_quad(et, c + d * r0 - side, c + d * r1 - side, c + d * r1 + side, c + d * r0 + side)
		&"discs":
			for c: Vector2 in tg["centers"]:
				var r: float = tg["radius"]
				_sector(ft, c, 0.0, maxf(r * p, 0.01), 0.0, TAU)
				_sector(et, c, r - EDGE, r, 0.0, TAU)
		&"ripple":
			var c: Vector2 = tg["center"]
			var r: float = tg["radius"]
			for k in 3:
				var rr := r * (0.45 + 0.3 * k)
				_sector(et, c, rr - EDGE * 0.6, rr, 0.0, TAU)
	if mats[0] != null:
		_emit(fill, ft, mats[0])
	# A standing molten row is past its lock: a dull ember edge, not the flash's bright one
	_emit(edge, et, _molten_mat if tg.get("style", &"") == &"molten" else mats[1])


## Lanes drawn as thin aim lines down their middles: dull while they show (and while they track), the windup's part
## run so far brighter, the whole line bright once locked (the lock is still the dodge cue).
func _aim_lines(fill: ImmediateMesh, edge: ImmediateMesh, tg: Dictionary, p: float) -> void:
	var locked: bool = tg.get("locked", false)
	var tracked: bool = tg.get("tracked", false)
	var full := []
	var run := []
	for o: Obb in tg["obbs"]:
		var back := o.center - o.axis_u * o.half.x
		var tip := o.center + o.axis_u * o.half.x
		var half := AIM_HALF.y if locked else AIM_HALF.x
		_strip(full, back, tip, half)
		if not tracked and p > 0.0:
			_strip(run, back, back.lerp(tip, p), AIM_HALF.x)
	_emit(edge, full, _flash_edge_mat if locked else _dull_mat)
	_emit(fill, run, _edge_mat)


func _strip(out: Array, a: Vector2, b: Vector2, half: float) -> void:
	var d := (b - a).normalized()
	var side := Vector2(-d.y, d.x) * half
	_quad(out, a - side, b - side, b + side, a + side)


## A marks telegraph: the locked markers' flash in the fill mesh (and their bright edges), the tracking
## ones' dull outlines in the edge mesh.
func _update_marks(n: Node3D, tg: Dictionary) -> void:
	var fill: ImmediateMesh = (n.get_node("Fill") as MeshInstance3D).mesh
	var edge: ImmediateMesh = (n.get_node("Edge") as MeshInstance3D).mesh
	var flash_f := []
	var flash_e := []
	var dull := []
	var crack_lock := []
	var crack_track := []
	var cracked := is_cracked(tg)
	for item: Dictionary in tg["items"]:
		var locked: bool = item["locked"]
		var f := []
		var e := []
		if item["shape"] == &"disc":
			var c: Vector2 = item["center"]
			var r: float = item["radius"]
			_sector(f, c, 0.0, r, 0.0, TAU)
			_sector(e, c, r - EDGE, r, 0.0, TAU)
		elif item["shape"] == &"arc":  # A card's swing (the Nemesis)
			var a := _rad(item["angle"])
			var h := _rad(item["half_arc"])
			var r0: float = item["own_r"]
			_fan(f, e, item["center"], r0, r0 + float(item["reach"]), a - h, a + h, 1.0)
		else:
			for o: Obb in item["obbs"]:
				_lane(f, e, o, 1.0)
		if cracked:  # The shock lanes crack the ground instead of a flat fill
			(crack_lock if locked else crack_track).append_array(f)
			(flash_e if locked else dull).append_array(e)
		elif locked:
			flash_f.append_array(f)
			flash_e.append_array(e)
		else:
			dull.append_array(e)
	_emit(fill, flash_f, _locked_fill())
	_emit(fill, crack_lock, _crack_lock_mat)
	_emit(fill, crack_track, _crack_track_mat)
	_emit(edge, flash_e, _flash_edge_mat)
	_emit(edge, dull, _dull_mat)


## A telegraph drawn as cracked ground (the Gatekeeper's shock lanes: a row_lanes marks telegraph).
static func is_cracked(tg: Dictionary) -> bool:
	return tg.get("shape", &"") == &"marks" and tg.get("move", -1) == WorldReader.MOVE_ROW_LANES


func _rad(units: int) -> float:
	return TAU * float(units) / 4096.0


## Triangles of an annular sector (sim plane) from radius r0 to r1, angles a0..a1 (radians).
func _sector(out: Array, c: Vector2, r0: float, r1: float, a0: float, a1: float) -> void:
	var steps := maxi(4, int(ceil(ARC_STEPS * absf(a1 - a0) / TAU)) + 4)
	for k in steps:
		var t0 := a0 + (a1 - a0) * k / steps
		var t1 := a0 + (a1 - a0) * (k + 1) / steps
		var d0 := Vector2(cos(t0), sin(t0))
		var d1 := Vector2(cos(t1), sin(t1))
		_quad(out, c + d0 * r0, c + d0 * r1, c + d1 * r1, c + d1 * r0)


## A sector fan: the fill grows outward from r0 with the windup, the outline is its two sides and both arcs.
func _fan(
	ft: Array, et: Array, c: Vector2, r0: float, r1: float, a0: float, a1: float, p: float
) -> void:
	_sector(ft, c, r0, r0 + maxf((r1 - r0) * p, 0.01), a0, a1)
	_sector(et, c, r1 - EDGE, r1, a0, a1)
	_sector(et, c, r0, r0 + EDGE, a0, a1)
	for a in [a0, a1]:
		var d := Vector2(cos(a), sin(a))
		var side := Vector2(-d.y, d.x) * EDGE * 0.5
		_quad(et, c + d * r0 - side, c + d * r1 - side, c + d * r1 + side, c + d * r0 + side)


## A lane: its outline, and a fill that runs from the attacker's end as the windup completes.
func _lane(ft: Array, et: Array, o: Obb, p: float) -> void:
	var u := o.axis_u
	var v := o.axis_v
	var hx := o.half.x
	var hy := o.half.y
	var back := o.center - u * hx
	var len := maxf(hx * 2.0 * p, 0.01)
	_quad(ft, back - v * hy, back + u * len - v * hy, back + u * len + v * hy, back + v * hy)
	var corners := [
		o.center - u * hx - v * hy,
		o.center + u * hx - v * hy,
		o.center + u * hx + v * hy,
		o.center - u * hx + v * hy
	]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x) * EDGE * 0.5
		_quad(et, a - side, b - side, b + side, a + side)


func _quad(out: Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	out.append_array([a, b, c, a, c, d])


func _emit(im: ImmediateMesh, pts: Array, mat: Material) -> void:
	if pts.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for q: Vector2 in pts:
		im.surface_set_normal(Vector3.UP)
		im.surface_add_vertex(SimPlane.to_3d(q, Y))
	im.surface_end()
