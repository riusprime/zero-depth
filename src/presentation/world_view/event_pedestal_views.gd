class_name EventPedestalViews
extends Node3D
## Event rooms in the world: one lit pedestal per event (a stepped hexagonal base, a slanted lectern
## column and a floating violet glyph crystal over it, with its own light); the Wandering Drone's ring on the floor
## filling as you hold it; and a gold crown ring under every elite.
## v0.8.0 N17 (owner O75: "the name displayed on top of the model of the curses device … you get to see it when you
## click it not from the text over the 3d model"): no name floats over a pedestal any more; its name shows in the
## panel interact opens (EventPanel). The turning, glowing crystal is the cue that it can be used. The curse room's
## altar (WorldReader.event_curse_altar) is its own model: a dark stone altar with a cracked crystal (code-made; the
## owner's `curse_altar` model replaces the stone through assets/models/manifest.json, ShopModels), in its dark room
## (CurseRoomView: the shroud, the cold light, the ritual sigils and, v0.8.0 N19, the crystals).
## A ready pedestal glows and its glyph turns; an active one (a fight or a defence) pulses red or cyan; a spent one
## goes dark. Glowing materials have emission on from creation; only energies and colours change (flash-safe).
## Reads only (EI-07).

const Core := preload("unstable_core.gd")
const SCARLET := Color("#ff4957")
const GLOW := Color("#B98CFF")
const FIGHT := Color("#FF5A4D")
const GUARD := Color("#ffb447")
const ELITE := Color("#F2C14E")
const STONE := Color("#3A3F4C")
const STONE_TOP := Color("#545B6A")
const GLYPH_Y := 1.45
const GLYPH_ENERGY := 2.6
const LIGHT_ENERGY := 1.3
## The curse altar's stone, and the owner's model that replaces it.
const CURSE_STONE := Color("#4A4C5E")  # Lifted from #1C1D24 (a black silhouette); starting value
const CURSE_TOP := Color("#62647A")  # Lifted from #2A2B36; starting value
const CURSE_MODEL_ID := &"curse_altar"
## The owner's altar texture is near black, so its copy of the
## material is brightened (albedo only, no self-glow, so details still shade); the shared material is untouched.
## S5b (owner: "whited out"): the old emission flattened everything. Starting value.
const CURSE_ALBEDO_LIFT := 2.8
## The altar's crystal
## light: cold violet, low, short, no shadow (BIOME_PERF_AND_LIGHT: never one of the 4 shadow casters), faded out with
## distance, pulsing gently with the room's glyphs (CurseRoomView.GLOW_SPEED; reduced motion: steady).
const CURSE_LIGHT := Color("#9C8CFF")
const CURSE_LIGHT_ENERGY := 0.8
const CURSE_LIGHT_RANGE := 2.4
const CURSE_PULSE := 0.25
const RING_SEGMENTS := 48
const BEACON := preload("res://assets/models/devices/power_beacon.glb")
const CHARGE := preload("res://src/presentation/world_view/beacon_charge.gdshader")
const CRYSTAL := preload("res://src/presentation/world_view/beacon_crystal.gdshader")

## The curse room's dressing (null on a floor without one); the altar draws the owner's model.
var curse_room: CurseRoomView
var curse_uses_model := false
var _crystals: Dictionary[int, ShaderMaterial] = {}
var _charge := ShaderMaterial.new()
var _sparks: Array[MeshInstance3D] = []
var _power := 0.0
var _radius := 0.0
var _reader: WorldReader
var _curse_k := -1
var _roots: Array[Node3D] = []
var _glyphs: Array[Node3D] = []
var _glyph_mats: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _done_applied: Array[bool] = []
var _ring: MeshInstance3D
var _ring_fill: Node3D
var _fill_mat := StandardMaterial3D.new()
var _crowns: Array[MeshInstance3D] = []
var _crown_mat := StandardMaterial3D.new()
var _crown_mesh: ArrayMesh
var _t := 0.0


func _init() -> void:
	name = "EventPedestals"
	for m: StandardMaterial3D in [_fill_mat, _crown_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
	_fill_mat.albedo_color = Color(GUARD, 0.8)
	_crown_mat.albedo_color = Color.WHITE
	_crown_mat.vertex_color_use_as_albedo = true
	_crown_mat.vertex_color_is_srgb = true
	_crown_mat.render_priority = -3


## Builds one pedestal per event on the floor (once; pedestals never move).
func setup(reader: WorldReader) -> void:
	_reader = reader
	for k in reader.event_count():
		var root := make_curse_altar(k) if k == reader.event_curse_altar() else make_pedestal(k)
		root.position = SimPlane.to_3d(reader.event_pos(k))
		add_child(root)
		_roots.append(root)
		_done_applied.append(false)
	if reader.event_curse_altar() >= 0:  # The dark room round it
		curse_room = CurseRoomView.new()
		add_child(curse_room)
		curse_room.setup(reader)
	_ring = MeshInstance3D.new()
	_charge.shader = CHARGE
	_ring.material_override = _charge
	var field := PlaneMesh.new()
	field.size = Vector2.ONE * 2.24
	_ring.mesh = field
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	_ring_fill = Node3D.new()
	_ring_fill.visible = false
	add_child(_ring_fill)
	# Raised facets at the perimeter stay visible across steps and uneven ground.
	var prism := RewardViews.bipyramid(4, 0.054, 0.13, 0.09)
	for i in 24:
		var spark := _mesh(prism, _fill_mat)
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring_fill.add_child(spark)
		_sparks.append(spark)


func pedestal_count() -> int:
	return _roots.size()


## The Label3D nodes over the pedestals (none: the name shows only in the panel).
func label_count() -> int:
	return find_children("*", "Label3D", true, false).size()


func pedestal_root(k: int) -> Node3D:
	return _roots[k]


func glyph_energy(k: int) -> float:
	return _glyph_mats[k].emission_energy_multiplier


## Crown rings shown now (one per living elite).
func crown_count() -> int:
	var n := 0
	for c in _crowns:
		n += 1 if c.visible else 0
	return n


func ring_visible() -> bool:
	return _ring.visible


func sync(reader: WorldReader) -> void:
	_reader = reader
	_sync_ring(reader)
	_sync_crowns(reader)


func _process(delta: float) -> void:
	if _reader == null:
		return
	_t += delta
	if _ring.visible:
		var t := 0.0 if ViewPrefs.reduced_motion else _power * 20.0
		_charge.set_shader_parameter("clock", t)
		for i in _sparks.size():
			var u := float(i) / _sparks.size()
			var a := u * TAU
			var spark := _sparks[i]
			spark.visible = u <= _power
			if spark.visible:
				var wave := sin(3.0 * t - a * 4.0)
				spark.position = Vector3(sin(a) * _radius, 0.17 + 0.055 * wave, -cos(a) * _radius)
				spark.rotation.y = t + a
				spark.scale = Vector3.ONE * (1.0 if i % 3 == 0 else 0.6)
	for k in _roots.size():
		var state := _reader.event_state(k)
		var done := state == WorldReader.EVENT_DONE
		var clock := 0.0 if ViewPrefs.reduced_motion else _t
		if done and _done_applied[k]:
			# The spent beacon still shimmers and follows motion settings.
			if _crystals.has(k):
				_crystals[k].set_shader_parameter("clock", clock)
			continue
		var c := GUARD if _reader.event_choice_cost(k, 0) == WorldReader.EVENT_COST_DEFEND else GLOW
		if _reader.event_name_key(k) == &"EVENT_UNSTABLE_CORE":
			c = SCARLET
		var settled := done
		var energy := GLYPH_ENERGY
		var turn := 0.9
		match state:
			WorldReader.EVENT_ACTIVE:
				c = GUARD  # A defence (the Ambush Cache's fight is gone)
				clock = 0.0 if ViewPrefs.reduced_motion else _power * 20.0
				var pulse := 0.5 + 0.5 * sin(clock * 4.0 + _power * _power * 25.0)
				energy = GLYPH_ENERGY * (0.75 + 0.65 * _power + 0.44 * pulse)
				turn = 0.0
				_glyphs[k].rotation.y = clock * (1.2 + 0.6 * _power)
			WorldReader.EVENT_DONE:
				energy = 0.15
				turn = 0.0
		if _crystals.has(k):
			var crystal := _crystals[k]
			if state == WorldReader.EVENT_DONE and _reader.beacon_received(k) >= 0:
				var age := _reader.tick() - _reader.event_done_tick()
				if age >= 0 and age < 26:
					settled = false  # Finish the receipt flash before retiring the pedestal.
					var peak := 0.8 if ViewPrefs.reduced_motion else 2.25
					energy += GLYPH_ENERGY * peak * (1.0 - smoothstep(0, 26, age))
			crystal.set_shader_parameter("clock", clock)
			crystal.set_shader_parameter("energy", energy / GLYPH_ENERGY)
			crystal.set_shader_parameter("progress", _power if _reader.event_defend() == k else 0.0)
		var m := _glyph_mats[k]
		m.albedo_color = c
		m.emission = c
		m.emission_energy_multiplier = energy
		_lights[k].light_color = c
		_lights[k].light_energy = LIGHT_ENERGY * energy / GLYPH_ENERGY
		if k == _curse_k:  # Its own soft light, breathing with the glyphs
			var pulse := curse_pulse() if state == WorldReader.EVENT_READY else 1.0
			m.emission_energy_multiplier = energy * pulse
			_lights[k].light_color = CURSE_LIGHT if state == WorldReader.EVENT_READY else c
			_lights[k].light_energy = CURSE_LIGHT_ENERGY * pulse * energy / GLYPH_ENERGY
		if not ViewPrefs.reduced_motion:
			_glyphs[k].rotation.y += turn * delta
		_glyphs[k].position.y = (GLYPH_Y + (sin(clock * 2.0 + k) * 0.06 if not done else -0.2))
		_done_applied[k] = settled


## The pedestal model: stepped hexagonal base, a slanted lectern, the glyph crystal and its light.
func make_pedestal(k: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Pedestal%d" % k
	if _reader.event_choice_cost(k, 0) == WorldReader.EVENT_COST_DEFEND:
		var beacon := BEACON.instantiate() as Node3D
		beacon.name = "PowerBeacon"
		beacon.scale = Vector3.ONE * 2.15
		beacon.position.y = 1.07
		n.add_child(beacon)
		var jewel := ShaderMaterial.new()
		jewel.shader = CRYSTAL
		_crystals[k] = jewel
		for part: MeshInstance3D in beacon.find_children("*", "MeshInstance3D", true, false):
			# Reuse all three PBR maps. Only the cut stone and its inlays change hue.
			var source := part.get_active_material(0) as BaseMaterial3D
			if source != null:
				jewel.set_shader_parameter("paint", source.albedo_texture)
				jewel.set_shader_parameter("grain", source.normal_texture)
				jewel.set_shader_parameter("surface", source.roughness_texture)
				part.material_override = jewel
		var orbit := _glyph_node(n)
		for j in 3:
			var gem := _mesh(RewardViews.bipyramid(4, 0.052, 0.13, 0.08), _glyph_mats[k])
			gem.position = Vector3(0.78, 0.05, 0).rotated(Vector3.UP, j * TAU / 3.0)
			gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			orbit.add_child(gem)
		_add_light(n, 4.5)
		return n
	if _reader.event_name_key(k) == &"EVENT_UNSTABLE_CORE":
		var heart := _glyph_node(n)
		Core.mount(n, heart, _glyph_mats[k])
		_add_light(n, 3.2)
		return n
	var stone := _stone(STONE)
	var top := _stone(STONE_TOP)
	n.add_child(_mesh(RewardViews.prism(6, 0.9, 0.82, 0.16, 0.0, 0.0, 21 + k), stone))
	n.add_child(_mesh(RewardViews.prism(6, 0.66, 0.6, 0.14, 0.16, 0.26, 23 + k), top))
	n.add_child(_mesh(RewardViews.prism(5, 0.26, 0.2, 0.72, 0.3, 0.3, 25 + k), stone))
	var lectern := _mesh(RewardViews.prism(4, 0.36, 0.42, 0.1, 0.0, 0.0, 27 + k), top)
	lectern.position.y = 1.02
	lectern.rotation_degrees.x = -18.0
	n.add_child(lectern)
	var glyph := _glyph_node(n)
	var crystal := _mesh(RewardViews.bipyramid(3, 0.16, 0.26, 0.2), _glyph_mats[k])
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glyph.add_child(crystal)
	for j in 2:
		var shard := _mesh(RewardViews.bipyramid(3, 0.04, 0.09, 0.07), _glyph_mats[k])
		shard.position = Vector3(0.24 if j == 0 else -0.24, 0.05 * (j * 2 - 1), 0.0)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.add_child(shard)
	_add_light(n, 4.5)
	return n


## The curse room's altar: a squat dark stone altar (a plinth, a block with a sunken top, two
## horn-like side stones) and over it a cracked crystal (two halves split apart, chips between them) that glows and
## turns like a pedestal's. The owner's `curse_altar` model (docs/OWNER_TODO.md §3.1) replaces the stone once the
## manifest lists it; the crystal and its light stay.
func make_curse_altar(k: int) -> Node3D:
	var n := Node3D.new()
	n.name = "CurseAltar"
	var model := ShopModels.get_model(CURSE_MODEL_ID)
	curse_uses_model = not model.is_empty()
	if curse_uses_model:
		var body := _mesh(model["mesh"], _lifted(model["material"]))
		body.name = "Model"
		n.add_child(body)
	else:
		var stone := _stone(CURSE_STONE)
		var top := _stone(CURSE_TOP)
		n.add_child(_mesh(RewardViews.prism(4, 0.95, 0.9, 0.18, 0.0, 0.0, 41), stone))
		n.add_child(_mesh(RewardViews.prism(4, 0.68, 0.6, 0.62, 0.18, 0.12, 43), top))
		n.add_child(_mesh(RewardViews.prism(4, 0.78, 0.74, 0.12, 0.8, 0.0, 45), stone))
		for j in 2:
			var horn := _mesh(RewardViews.prism(3, 0.12, 0.05, 0.5, 0.0, 0.2, 47 + j), stone)
			horn.position = Vector3(0.0, 0.92, 0.52 if j == 0 else -0.52)
			horn.rotation_degrees.x = 14.0 if j == 0 else -14.0
			n.add_child(horn)
	var glyph := _glyph_node(n)
	for j in 2:  # the crystal, split in two along its height
		var half := _mesh(RewardViews.bipyramid(3, 0.15, 0.27, 0.18), _glyph_mats[k])
		half.position = Vector3(0.05 * (j * 2 - 1), 0.02 * j, 0.0)
		half.rotation_degrees.z = 9.0 * (j * 2 - 1)
		half.scale = Vector3(0.55, 1.0, 1.0)
		half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.add_child(half)
	for j in 3:  # chips flaking off the crack
		var chip := _mesh(RewardViews.bipyramid(3, 0.03, 0.06, 0.05), _glyph_mats[k])
		chip.position = Vector3(0.2 * (j - 1), -0.18 + 0.12 * j, 0.12 * (1 - j))
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.add_child(chip)
	_add_light(n, CURSE_LIGHT_RANGE)
	var light := _lights[k]
	light.name = "CrystalLight"
	light.light_color = CURSE_LIGHT
	light.light_energy = CURSE_LIGHT_ENERGY
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 8.0
	_curse_k = k
	return n


## The curse altar's pulse now (1 ± CURSE_PULSE on the glyphs' beat; 1 under reduced motion).
func curse_pulse() -> float:
	if ViewPrefs.reduced_motion:
		return 1.0
	return 1.0 + CURSE_PULSE * sin(_t * CurseRoomView.GLOW_SPEED)


## The altar's crystal light (null without a curse altar; tests read it).
func curse_light() -> OmniLight3D:
	return _lights[_curse_k] if _curse_k >= 0 else null


## The glowing crystal's node and material (the next pedestal's), turned and lit by _process.
func _glyph_node(n: Node3D) -> Node3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = GLOW
	mat.emission_enabled = true
	mat.emission = GLOW
	mat.emission_energy_multiplier = GLYPH_ENERGY
	_glyph_mats.append(mat)
	var glyph := Node3D.new()
	glyph.position.y = GLYPH_Y
	n.add_child(glyph)
	_glyphs.append(glyph)
	return glyph


func _add_light(n: Node3D, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = GLOW
	light.light_energy = LIGHT_ENERGY
	light.omni_range = reach
	light.position.y = GLYPH_Y
	n.add_child(light)
	_lights.append(light)


## The Wandering Drone's ring: the full circle dim, the share held bright.
func _sync_ring(reader: WorldReader) -> void:
	var k := reader.event_defend()
	_ring.visible = k >= 0
	_ring_fill.visible = k >= 0
	if k < 0:
		return
	var at := SimPlane.to_3d(reader.event_pos(k), 0.04)
	var r := reader.event_defend_radius_m()
	_radius = r
	_power = reader.event_defend_progress()
	_ring.scale = Vector3(r, 1, r)
	_charge.set_shader_parameter("progress", _power)
	_charge.set_shader_parameter(
		"inside", reader.player_pos().distance_to(reader.event_pos(k)) <= r
	)
	_ring.position = at
	_ring_fill.position = at + Vector3(0, 0.01, 0)


func _sync_crowns(reader: WorldReader) -> void:
	var n := 0
	for i in reader.elite_indices():
		if reader.actor_dead(i) or reader.elite_vanished(i):
			continue
		if n >= _crowns.size():
			var c := MeshInstance3D.new()
			if _crown_mesh == null:
				_crown_mesh = _crown_band()
			c.mesh = _crown_mesh
			c.material_override = _crown_mat
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(c)
			_crowns.append(c)
		var crown := _crowns[n]
		var r := reader.actor_radius(i) + 0.25
		crown.scale = Vector3(r, 1.0, r)
		crown.position = SimPlane.to_3d(reader.actor_pos(i), 0.05)
		crown.visible = true
		n += 1
	for j in range(n, _crowns.size()):
		_crowns[j].visible = false


## Eight hammered gold insets on the outer edge of the hostile team band.
## The gaps expose the team colour and leave room for the threat marks.
static func _crown_band() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for slot in 8:
		for i in 12:
			for corner in [0, 1, 3, 3, 2, 0]:
				var k := float(i + (1 if corner >= 2 else 0)) / 12.0
				var a := (slot + .09 + .82 * k) * TAU / 8.0
				var taper := pow(maxf(0.0, sin(k * PI)), .46)
				var peak := maxf(0.0, 1.0 - absf(k - .5) * 8.0) if slot % 2 == 0 else .0
				var width := .038 * taper + .046 * peak
				var outside: bool = corner % 2 == 1
				var shade := ELITE.lightened(.47 + .32 * peak) if outside else ELITE.darkened(.21)
				st.set_color(Color(shade, taper))
				st.add_vertex(
					Vector3(cos(a), 0, sin(a)) * (1.0 + width if outside else .99 - width)
				)
	return st.commit()


## A flat ring band on the floor (radius r, width w) covering `share` of the turn from the top.
static func arc_mesh(r: float, w: float, share: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := maxi(1, int(ceil(RING_SEGMENTS * clampf(share, 0.0, 1.0))))
	var span := TAU * clampf(share, 0.001, 1.0)
	for s in segs:
		var a0 := span * s / segs
		var a1 := span * (s + 1) / segs
		var o0 := Vector3(sin(a0), 0, cos(a0))
		var o1 := Vector3(sin(a1), 0, cos(a1))
		var p := [o0 * (r - w * 0.5), o0 * (r + w * 0.5), o1 * (r + w * 0.5), o1 * (r - w * 0.5)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(p[idx])
	return st.commit()


func _stone(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	m.vertex_color_use_as_albedo = true
	return ActorViews.flashable(m)


func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	return m


static func _lifted(mat: Material) -> Material:
	var std := mat as StandardMaterial3D
	if std == null:
		return mat
	var m := std.duplicate() as StandardMaterial3D
	m.albedo_color = std.albedo_color * CURSE_ALBEDO_LIFT
	m.albedo_color.a = 1.0
	return m
