class_name LockdownView
extends Node3D
## v0.9.0 LK (owner Q21: "a visible seal with a sound"; FV, MI2: the owner's bar gate is `lockdown_seal`; W24, W71: a
## hazard per biome, each with a ground warning before it hurts): the floor's Lockdowns, reading only
## (WorldReader.lockdown, lockdown_doors).
## - The bars: in every doorway of every Lockdown room, iron bars (the owner's `lockdown_seal` through ShopModels, 0.4 x
##   2.6 x 3.0 m, stretched across the doorway's width; a code stand-in of iron rods when it isn't listed) wait above
##   the doorway, unseen. On the seal they slide down into it (DROP_S, a slam: take_thud asks the camera for a thud);
##   on the open they grind up out of sight (RISE_S). The sounds are AudioEvents' (`lockdown_close`, `lockdown_open`).
## - Hazard Lockdowns: each strike marked on the ground shows a warning disc that fills and brightens until it lands;
##   then the biome's hazard (Ruins sparking cables `hazard_cable`, Night Rocks a falling rock `hazard_rock`, Red
##   Canyon a heat vent `hazard_vent`, Frozen Shore cracking ice `hazard_ice`, Starfall a falling star `hazard_star`;
##   the owner's models through ShopModels by those ids, code stand-ins when one isn't listed) bursts or falls there
##   for IMPACT_S. On the owner's models the code adds what moves or glows: the cable's spark at its frayed ends, the
##   vent's lit crack under the grate and its hot plume, the ice plate's shards tipping apart as it cracks; the rock
##   and the star fall from the sky onto the floor.
## - v0.9.0 BV: per biome (InteractionLooks): the owner's bars tinted (the stand-in rods in the biome's metal) and
##   each warning disc ringed by a dark band (`warn_rim`; ART_DIRECTION's hazard "orange with a dark band") so the
##   hostile orange reads on Red Canyon's red ground too. The hazard stand-ins read against their own ground and stay
##   out of the hero's attack colours: Ruins a dark cable post with a hostile-yellow spark (it was storm blue), Night
##   Rocks a dark faceted rock (it was grey on blue), Red Canyon a dark basalt vent under a hot plume, Frozen Shore a
##   deep-blue ice spike cluster (it was near-white on snow, and frost's hue), Starfall a pale-gold falling star.

const Fittings := preload("res://src/presentation/world_view/regional_fittings.gd")
const MODEL_SEAL := &"lockdown_seal"
## The biomes' hazard props (docs/art/requests/v0.9.0_ART_LIST.md), and the ones that fall from the sky.
const HAZARDS := {
	&"ruins": &"hazard_cable",
	&"night_rocks": &"hazard_rock",
	&"red_canyon": &"hazard_vent",
	&"frozen_shore": &"hazard_ice",
	&"starfall": &"hazard_star",
	&"void": &"hazard_monolith",
	&"wispwood": &"hazard_briar",
	&"belfry": &"hazard_weight",
	&"hanging_market": &"hazard_load",
}
const FALLING := [
	&"hazard_rock", &"hazard_star", &"hazard_weight", &"hazard_load", &"hazard_monolith"
]
const SEAL_H := 2.6
## How high the bars wait above the doorway (m), and how long they take to drop and to rise (s).
const LIFT_M := 3.0
const DROP_S := 0.3
const RISE_S := 1.3
const ROD_GAP := 0.32
const WARN := Color("#FF5A1F")
const IMPACT_S := 0.6
## The hazard stand-ins' bodies (dark against their ground; Frozen Shore's deep ice, Starfall's pale-gold
## star) and the hot parts (the cable's hostile-yellow spark, the vent's plume): none in the hero's attack colours.
const STAND_IN_BODY := {
	&"hazard_cable": Color("#2E2B29"),
	&"hazard_rock": Color("#2C3040"),
	&"hazard_vent": Color("#3A2420"),
	&"hazard_ice": Color("#3F6E9C"),
	&"hazard_star": Color("#FFF2A8"),
}
const SPARK := Color("#FFE066")
## On the owner's models (m, the model's frame): the cable's frayed ends, where its spark jumps; the vent's crack under
## the grate (a lit disc of this radius just over the floor) and its plume's height; how far the ice's shards tip
## (rad) and sink (m) as the plate cracks.
const CABLE_SPARK_AT := Vector3(0.86, 0.25, -0.33)
const VENT_CRACK_R := 0.32
const VENT_CRACK_Y := 0.04
const VENT_PLUME_Y := 0.75
const ICE_TIP := 0.32
const ICE_SINK := 0.06
const PLUME := Color("#FF4E1A")
const THUD := 0.35

var uses_model := false
var hazard_id := &""
var hazard_uses_model := false
## The biome whose look is drawn (InteractionLooks.resolve).
var biome := &""
## The bars came down since the last take_thud (the camera's thud).
var _thud := false
## Each Lockdown room's bars (one root a doorway) and how far down they are (0 up, unseen .. 1 in the doorway).
var _bars := {}
var _down := {}
var _goal := {}
var _sealed := -1
var _marks: Array[MeshInstance3D] = []
var _mark_mat := StandardMaterial3D.new()
var _iron := StandardMaterial3D.new()
var _impact: Node3D
var _impact_left := 0.0
var _landed := -1
## The ice plate's shards (the owner's model) and each one's outward direction on the floor.
var _shards: Array[MeshInstance3D] = []
var _shard_out: Array[Vector3] = []
## The warnings' dark band.
var _rim_mat := StandardMaterial3D.new()


func setup(reader: WorldReader, p_biome: StringName) -> void:
	name = "Lockdowns"
	biome = InteractionLooks.resolve(p_biome)
	_iron.albedo_color = InteractionLooks.color(biome, "metal")
	_iron.metallic = 0.6
	_iron.roughness = 0.55
	var d := _read(reader)
	var kinds: PackedInt32Array = d["kinds"]
	var rooms: PackedInt32Array = d["rooms"]
	var any_hazard := false
	for k in rooms.size():
		var room := rooms[k]
		var roots: Array[Node3D] = []
		for door: Dictionary in reader.lockdown_doors(room):
			roots.append(_build_bars(room, door))
		_bars[room] = roots
		_down[room] = 0.0
		_goal[room] = 0.0
		if k < kinds.size() and kinds[k] == WorldReader.LOCKDOWN_HAZARD:
			any_hazard = true
	if any_hazard:
		_build_hazard(p_biome)
	_sealed = int(d["sealed"])
	if _sealed >= 0:  # a floor resumed sealed: the bars already stand
		_down[_sealed] = 1.0
		_goal[_sealed] = 1.0
	_apply()
	sync(reader)


## The Lockdowns' read, plus the Overrun room as one more sealed
## room (its waves stay the Arenas'; the bars, the thud and the sounds are these), the Normal kind. A floor with only
## an Overrun reads as no Lockdowns beside it.
static func _read(reader: WorldReader) -> Dictionary:
	var d := reader.lockdown()
	if not bool(d.get("active", false)):
		d = {
			"rooms": PackedInt32Array(),
			"kinds": PackedInt32Array(),
			"sealed": -1,
			"landed_tick": -1,
			"landed_pos": Vector2.ZERO,
		}
	var o := reader.overrun()
	if bool(o.get("active", false)):
		var rooms: PackedInt32Array = d["rooms"]
		var kinds: PackedInt32Array = d["kinds"]
		rooms.append(int(o["room"]))
		kinds.append(WorldReader.LOCKDOWN_NORMAL)
		d["rooms"] = rooms
		d["kinds"] = kinds
		if int(d["sealed"]) < 0 and bool(reader.arenas().get("overrun_sealed", false)):
			d["sealed"] = int(o["room"])
	return d


func sync(reader: WorldReader) -> void:
	var d := _read(reader)
	var sealed := int(d["sealed"])
	if sealed != _sealed:
		if _sealed >= 0:
			_goal[_sealed] = 0.0
		if sealed >= 0 and _goal.has(sealed):
			_goal[sealed] = 1.0
		_sealed = sealed
	_sync_marks(reader, d)
	var landed := int(d["landed_tick"])
	if landed >= 0 and landed != _landed and _impact != null:
		_impact.position = SimPlane.to_3d(d["landed_pos"])
		_impact.visible = true
		_impact_left = IMPACT_S
	_landed = landed


func _process(delta: float) -> void:
	for room: int in _down:
		var now: float = _down[room]
		var goal: float = _goal[room]
		if now < goal:
			_down[room] = minf(goal, now + delta / DROP_S)
			if _down[room] >= 1.0:
				_thud = true
		elif now > goal:
			_down[room] = maxf(goal, now - delta / RISE_S)
	_apply()
	if _impact != null and _impact_left > 0.0:
		_impact_left -= delta
		var t := clampf(1.0 - _impact_left / IMPACT_S, 0.0, 1.0)
		var drop := (1.0 - minf(1.0, t * 3.0)) * 6.0 if FALLING.has(hazard_id) else 0.0
		var base := 0.0 if hazard_uses_model else _base_y(hazard_id)  # a model stands on the floor
		var prop := _impact.get_child(0) as Node3D
		prop.position.y = base if ViewPrefs.reduced_motion else base + drop
		if hazard_id == &"hazard_briar" and not ViewPrefs.reduced_motion:
			prop.scale.y = clampf(minf(t, 1.0 - t) * 5.0, 0.1, 1.0)
		_crack(t)
		_impact.visible = _impact_left > 0.0


## The ice plate's shards at `t` of the impact (0 whole .. 1 tipped apart): each tips up along its outward edge and
## sinks a little.
func _crack(t: float) -> void:
	var u := minf(1.0, t * 2.5)
	for k in _shards.size():
		var out := _shard_out[k]
		var axis := Vector3(out.z, 0.0, -out.x)
		var b := Basis.IDENTITY if axis.is_zero_approx() else Basis(axis.normalized(), -ICE_TIP * u)
		_shards[k].transform = Transform3D(b, out * 0.08 * u + Vector3(0, -ICE_SINK * u, 0))


## Tests: the ice plate's shards (empty unless the owner's ice is drawn).
func shard_count() -> int:
	return _shards.size()


## Whether the bars slammed down since the last call (the camera's thud), once.
func take_thud() -> bool:
	var t := _thud
	_thud = false
	return t


## The hazard prop's height off the floor (its stand-in's middle).
static func _base_y(id: StringName) -> float:
	match id:
		&"hazard_vent":
			return 1.1
		&"hazard_cable":
			return 0.8
		&"hazard_ice":
			return 0.45
		_:
			return 0.5


func _apply() -> void:
	for room: int in _bars:
		var down: float = _down[room]
		for root: Node3D in _bars[room]:
			var bars := root.get_child(0) as Node3D
			bars.position.y = LIFT_M * (1.0 - down)
			bars.visible = down > 0.001


## Tests: how far down room `room`'s bars are (0 up and unseen .. 1 in the doorways), their doorways, and the
## warnings shown now.
func bars_down(room: int) -> float:
	return float(_down.get(room, 0.0))


func bars_visible(room: int) -> bool:
	for root: Node3D in _bars.get(room, []):
		if (root.get_child(0) as Node3D).visible:
			return true
	return false


func door_count(room: int) -> int:
	return (_bars.get(room, []) as Array).size()


func warnings_shown() -> int:
	var n := 0
	for m in _marks:
		if m.visible:
			n += 1
	return n


## Settles the bars at once (tests; a frame's _process does it over DROP_S / RISE_S in play).
func settle() -> void:
	for room: int in _down:
		_down[room] = _goal[room]
	_apply()


func _build_bars(room: int, door: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Seal%d_%d" % [room, get_child_count()]
	root.position = SimPlane.to_3d(door["center"])
	root.rotation.y = SimPlane.yaw_of(int(door["angle"]))
	add_child(root)
	var bars := Node3D.new()
	bars.name = "Bars"
	root.add_child(bars)
	var width: float = door["width"]
	uses_model = attach_bars(bars, biome, width, _iron) or uses_model
	return root


## The Crown's curved doorway uses the same ironwork as a sealed combat room.
static func attach_bars(bars: Node3D, style: StringName, width: float, iron: Material) -> bool:
	if style in InteractionLooks.REGIONS:
		Fittings.rails(bars, style, width, 0.21, SEAL_H, true)
	var model := ShopModels.get_model(MODEL_SEAL)
	if not model.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "Model"
		mi.mesh = model["mesh"]
		mi.set_surface_override_material(0, InteractionLooks.tinted(model["material"], style))
		mi.scale = Vector3(1.0, 1.0, width / 3.0)
		bars.add_child(mi)
		return true
	var rods := maxi(2, int(width / ROD_GAP))
	for k in rods:
		var z := -width * 0.5 + (float(k) + 0.5) * width / float(rods)
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.045
		c.height = SEAL_H
		c.radial_segments = 6
		var rod := MeshInstance3D.new()
		rod.mesh = c
		rod.material_override = iron
		rod.position = Vector3(0.0, SEAL_H * 0.5, z)
		bars.add_child(rod)
	for y in [0.35, SEAL_H - 0.3]:
		var b := BoxMesh.new()
		b.size = Vector3(0.14, 0.12, width)
		var bar := MeshInstance3D.new()
		bar.mesh = b
		bar.material_override = iron
		bar.position = Vector3(0.0, y, 0.0)
		bars.add_child(bar)
	return false


## The warnings' pool and the biome's hazard prop (its model, else a stand-in).
func _build_hazard(p_biome: StringName) -> void:
	hazard_id = HAZARDS.get(p_biome, &"hazard_cable")
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_mat.albedo_color = Color(WARN, 0.5)
	_mark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rim_mat.albedo_color = Color(InteractionLooks.color(biome, "warn_rim"), 0.75)
	var rim_mesh := TorusMesh.new()  # the dark band round the disc (scaled with it)
	rim_mesh.inner_radius = 0.93
	rim_mesh.outer_radius = 1.05
	rim_mesh.rings = 24
	rim_mesh.ring_segments = 4
	for k in 3:
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.height = 0.03
		c.radial_segments = 24
		var m := MeshInstance3D.new()
		m.name = "Warning%d" % k
		m.mesh = c
		m.material_override = _mark_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		var rim := MeshInstance3D.new()
		rim.name = "Rim"
		rim.mesh = rim_mesh
		rim.material_override = _rim_mat
		rim.scale = Vector3(1.0, 0.25, 1.0)
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(rim)
		add_child(m)
		_marks.append(m)
	_impact = Node3D.new()
	_impact.name = "Hazard"
	_impact.visible = false
	add_child(_impact)
	if biome in InteractionLooks.REGIONS or biome == &"void":
		hazard_uses_model = true
		Fittings.hazard(_impact, biome)
		return
	var model := ShopModels.get_model(hazard_id)
	if not model.is_empty():
		hazard_uses_model = true
		_impact.add_child(_model_hazard(hazard_id, model))
		return
	var mi := MeshInstance3D.new()
	mi.name = "StandIn"
	mi.mesh = _stand_in(hazard_id)
	mi.material_override = _stand_in_mat(hazard_id)
	_stand_in_detail(mi, hazard_id)
	_impact.add_child(mi)


## The owner's hazard: its mesh (the ice as its shards) and the code's hot parts on it.
func _model_hazard(id: StringName, model: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var meshes: Array = ShopModels.parts(id) if id == &"hazard_ice" else [model["mesh"]]
	for k in meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "Shard%d" % k if meshes.size() > 1 else "Mesh"
		mi.mesh = meshes[k]
		mi.set_surface_override_material(0, model["material"])
		root.add_child(mi)
		if meshes.size() > 1:
			_shards.append(mi)
			var c := _centre_of(meshes[k])
			_shard_out.append(Vector3(c.x, 0.0, c.z).normalized())
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission_energy_multiplier = 2.2
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match id:
		&"hazard_cable":
			glow.albedo_color = SPARK
			glow.emission = SPARK
			var spark := MeshInstance3D.new()
			spark.name = "Spark"
			spark.mesh = RewardViews.bipyramid(4, 0.2, 0.25, 0.25)
			spark.material_override = glow
			spark.position = CABLE_SPARK_AT
			spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(spark)
		&"hazard_vent":
			glow.albedo_color = PLUME
			glow.emission = PLUME
			var crack := MeshInstance3D.new()
			crack.name = "Crack"
			var disc := CylinderMesh.new()
			disc.top_radius = VENT_CRACK_R
			disc.bottom_radius = VENT_CRACK_R
			disc.height = 0.02
			disc.radial_segments = 16
			crack.mesh = disc
			crack.material_override = glow
			crack.position.y = VENT_CRACK_Y
			crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(crack)
			var hot := StandardMaterial3D.new()
			hot.emission_enabled = true
			hot.emission_energy_multiplier = 2.2
			hot.albedo_color = Color(PLUME, 0.7)
			hot.emission = PLUME
			hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var plume := MeshInstance3D.new()
			plume.name = "Plume"
			var c := CylinderMesh.new()
			c.top_radius = 0.45
			c.bottom_radius = 0.18
			c.height = 1.2
			plume.mesh = c
			plume.material_override = hot
			plume.position.y = VENT_PLUME_Y
			plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(plume)
	return root


## The middle of the triangles a part mesh draws (its arrays keep the whole model's vertices).
static func _centre_of(mesh: Mesh) -> Vector3:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var sum := Vector3.ZERO
	for v in idx:
		sum += verts[v]
	return sum / maxf(1.0, idx.size())


func _sync_marks(reader: WorldReader, d: Dictionary) -> void:
	var at: PackedVector2Array = d.get("strike_pos", PackedVector2Array())
	var due: PackedInt32Array = d.get("strike_tick", PackedInt32Array())
	var warn := maxi(1, int(d.get("warn_ticks", 1)))
	var r := float(d.get("radius", 1.0))
	for k in _marks.size():
		var m := _marks[k]
		m.visible = k < at.size()
		if not m.visible:
			continue
		var t := clampf(1.0 - float(due[k] - reader.tick()) / float(warn), 0.0, 1.0)
		var s := r * (0.35 + 0.65 * t)
		m.scale = Vector3(s, 1.0, s)
		m.position = SimPlane.to_3d(at[k], 0.03)
	_mark_mat.albedo_color = Color(WARN, 0.35 + 0.4 * absf(fmod(reader.tick() / 8.0, 2.0) - 1.0))


static func _stand_in(id: StringName) -> Mesh:
	match id:
		&"hazard_rock", &"hazard_star":
			var s := SphereMesh.new()
			s.radius = 0.55 if id == &"hazard_rock" else 0.35
			s.height = s.radius * 2.0
			s.radial_segments = 8
			s.rings = 4
			return s
		&"hazard_vent":
			var c := CylinderMesh.new()
			c.top_radius = 0.2
			c.bottom_radius = 0.7
			c.height = 2.2
			return c
		&"hazard_ice":
			var p := PrismMesh.new()
			p.size = Vector3(0.8, 0.9, 0.8)
			return p
		_:
			var b := BoxMesh.new()
			b.size = Vector3(0.18, 1.6, 0.18)
			return b


static func _stand_in_mat(id: StringName) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var c: Color = STAND_IN_BODY.get(id, WARN)
	m.albedo_color = c
	m.roughness = 0.85
	m.emission_enabled = id == &"hazard_star" or id == &"hazard_ice"
	m.emission = c
	m.emission_energy_multiplier = 2.0 if id == &"hazard_star" else 0.35
	return m


## The stand-in's hot part, a child of its body (it moves with it): the cable's spark, the vent's plume, the
## ice's two smaller spikes; none on the rock and the star.
static func _stand_in_detail(body: MeshInstance3D, id: StringName) -> void:
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission_energy_multiplier = 2.2
	match id:
		&"hazard_cable":
			glow.albedo_color = SPARK
			glow.emission = SPARK
			var spark := MeshInstance3D.new()
			spark.name = "Spark"
			spark.mesh = RewardViews.bipyramid(4, 0.2, 0.25, 0.25)
			spark.material_override = glow
			spark.position.y = 0.85
			body.add_child(spark)
		&"hazard_vent":
			glow.albedo_color = Color(PLUME, 0.7)
			glow.emission = PLUME
			glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var plume := MeshInstance3D.new()
			plume.name = "Plume"
			var c := CylinderMesh.new()
			c.top_radius = 0.45
			c.bottom_radius = 0.18
			c.height = 1.2
			plume.mesh = c
			plume.material_override = glow
			plume.position.y = 1.6
			plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(plume)
		&"hazard_ice":
			for k in 2:
				var spike := MeshInstance3D.new()
				spike.name = "Spike%d" % k
				var p := PrismMesh.new()
				p.size = Vector3(0.5, 0.6, 0.5)
				spike.mesh = p
				spike.material_override = body.material_override
				spike.position = Vector3(0.55 if k == 0 else -0.45, -0.15, 0.3 if k == 0 else -0.35)
				spike.rotation.z = 0.3 if k == 0 else -0.3
				body.add_child(spike)
