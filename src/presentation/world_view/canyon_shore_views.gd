class_name CanyonShoreViews
extends Node3D
## ENEMIES.md R5-R8: what the Red Canyon's and the Frozen Shore's signature enemies leave on the floor,
## read through WorldReader (EI-07), in the premade packs' effects (PD-13):
## - a Kiln Beetle's burst waiting: the pack's enemy fire patch growing over its fuse (VfxLayer.field &"fire", hostile:
##   zone_fire_foe_a/b) inside the pack's fire ring at its full radius (VfxLayer.ring &"fire": ring_fire); its blow is
##   the pack's explosion (explosion_fire_a, vfx_explosion_01) at its size;
## - a lava vent: a low, broken basalt cone over the pack's enemy fire patch,
##   dim at rest. Molten cracks travel inward from the true danger edge in
##   time with the priest's staff. A fan of molten stone erupts from the throat and
##   showers cinders onto the existing warning footprint.
## - a Frost Spitter's throw: the blue arc from the spitter to the landing (VfxLayer.line &"frost", ice_area's frost
##   line, in short pieces along the lob) and the landing ring (VfxLayer.ring &"frost": ring_frost), through its windup
##   and the flight; the blob itself is the pack's frost orb (vx2_small_frost) riding the arc; its landing the pack's
##   frost burst (burst_frost). The slick it leaves is the Frost Charger's (VariantViews: zone_frost);
## - a Glacier Turtle's shell breaking: the pack's shatter (burst_shatter) at the turtle; each chunk a fractured
##   shard of the shell on a frost patch (VfxLayer.field &"frost").
## Nothing here decides.

## The kinds this view draws something for (the spitters' arcs, the turtles' shells).
const KINDS := [WorldReader.KIND_FROST_SPITTER, WorldReader.KIND_GLACIER_TURTLE]
const VENT_MAT := Color("#3A2420")
const ICE_MAT := Color("#7FB8E0")
const MINERAL := """
shader_type spatial;
render_mode cull_back;
uniform vec4 dye : source_color;
uniform bool ice;
instance uniform float pulse = 0.0;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	float r = length(local.xz);
	float h = local.y;
	if (ice) {
		// Darken the foot, catching frost only on exposed breaks.
		float light = smoothstep(-0.2,0.12,h);
		float snow = smoothstep(0.11,0.179,h+local.x*0.16);
		float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.7);
		float seam = 1.0-smoothstep(0.004,0.015,abs(h+local.z*0.46+local.x*0.42-0.017));
		ALBEDO = mix(dye.rgb*(0.23+0.79*light),vec3(0.83,0.97,1.0),snow+0.18*seam);
		EMISSION = dye.rgb*(0.23*light+rim*0.63+0.19*seam+0.26*snow);
		ROUGHNESS = 0.28+0.58*snow;
	} else {
		// The dark inner throat and undercut catch light from the fuse.
		float lip = 1.0-smoothstep(0.104,0.19,r);
		float pit = 1.0-smoothstep(0.078,0.12,r);
		float bevel = smoothstep(0.025,0.129,h);
		float seam = 1.0-smoothstep(0.003,0.026,abs(r+h*0.86-0.329));
		ALBEDO = dye.rgb*(0.55+1.23*bevel+0.58*seam);
		EMISSION = mix(vec3(0.34,0.031,0.003),vec3(3.21,0.78,0.042),pulse*pulse)
			* (lip*(1.12-pit*0.80)+seam*0.23+bevel*0.041);
		ROUGHNESS = 0.86;
	}
}
"""
const BLAST_ID := &"explosion_fire_a"
## The pack blast's spawn scale (it was radius * 0.6,
## 1.5 for the 2.5 m burst). The true danger area is still the ground ring across the fuse, not this visual.
const BLAST_SCALE := 0.6
const VentPlume := preload("vent_plume.gd")
## The explosions leave out their smoke cloud (it hung for seconds over the floor).
const NO_SMOKE: Array = ["Smoke"]
const BLOB_ID := &"vx2_small_frost"
const LAND_ID := &"burst_frost"
const SHATTER_ID := &"burst_shatter"
## The arc's peak over its length, and its pieces.
const ARC_RISE := 0.35
const ARC_PIECES := 8

## The effects layer (WorldViewRoot sets it; null: no patches) and the pack (null: no one-shots).
var vfx: VfxCore = null
var pack_fx: PackFx = null
var _tick := 0.0
var _bursts: Array = []
var _vents: Array = []
var _blobs: Array = []
var _arcs: Array = []
var _chunks: Array = []
var _cones: Array[MeshInstance3D] = []
var _ice: Array[MeshInstance3D] = []
var _seen_bursts := {}
var _seen_blobs := {}
var _orbs := {}
var _plume_mesh: ArrayMesh
var _shells := {}
var _vent_mesh: ArrayMesh
var _ice_mesh: ArrayMesh


func sync(reader: WorldReader) -> void:
	_tick = float(reader.tick())
	_sync_bursts(reader.kiln_bursts())
	_vents = reader.lava_vents()
	_sync_cones()
	_sync_blobs(reader.ice_blobs())
	_chunks = reader.ice_chunks()
	_sync_ice()
	_arcs.clear()
	var spitters := reader.any_kind(WorldReader.KIND_FROST_SPITTER)
	var turtles := reader.any_kind(WorldReader.KIND_GLACIER_TURTLE)
	if spitters or turtles:
		for i in reader.indices_of_kinds(KINDS):  # Only the two kinds drawn here
			var kind := reader.actor_kind(i)
			if kind == WorldReader.KIND_FROST_SPITTER:
				var tg := reader.telegraph(i)
				if tg.get("shape", &"") == &"ice_arc":
					_arcs.append(
						[tg["from"], tg["to"], tg["radius"], tg["progress"], reader.actor_id(i)]
					)
			elif kind == WorldReader.KIND_GLACIER_TURTLE:
				_sync_shell(reader, i)
	for id in _shells.keys():
		if reader.actor_index(id) < 0:
			_shells.erase(id)


## Counts drawn this frame (tests): bursts waiting, vents, arcs (windups and flights), chunks.
func counts() -> Dictionary:
	return {
		"bursts": _bursts.size(),
		"vents": _vents.size(),
		"arcs": _arcs.size() + _blobs.size(),
		"chunks": _chunks.size()
	}


## A VfxCore drawer: the bursts' fire, the vents' pulse, the arcs and rings, the chunks' frost.
func draw_fx(layer: VfxCore) -> void:
	var vl := layer as VfxLayer
	if vl == null:
		return
	for b: Array in _bursts:
		var c := SimPlane.to_3d(b[0], 0.0)
		var p := float(b[2]) / 1000.0
		vl.field(&"fire", c, float(b[1]) * lerpf(0.25, 1.0, p), 0.45 + 0.55 * p, _tick, b[3], true)
		vl.ring(&"fire", c, float(b[1]), 0.5 + 0.5 * p, _tick, b[3])
	for v: Array in _vents:
		var c := SimPlane.to_3d(v[0], 0.0)
		var pulse := float(v[2]) / 1000.0
		var sd: int = int(v[5]) * 16 + 7
		var rest := 0.3 if v[4] else 0.15
		vl.field(&"fire", c, float(v[1]), rest + 0.28 * pulse, _tick, sd, true)
	for a: Array in _arcs:
		_arc(vl, a[0], a[1], float(a[2]), 0.45 + 0.55 * float(a[3]) / 1000.0, int(a[4]))
	for b: Array in _blobs:
		_arc(vl, b[0], b[1], float(b[2]), 1.0, int(b[4]))
	for ch: Array in _chunks:
		vl.field(
			&"frost", SimPlane.to_3d(ch[0], 0.0), WorldReader.ICE_CHUNK_RADIUS_M, 0.7, _tick, ch[1]
		)


## The blue arc from `from` to `to` and its landing ring.
func _arc(vl: VfxLayer, from: Vector2, to: Vector2, r: float, fade: float, sd: int) -> void:
	var prev := arc_point(from, to, 0.0)
	for k in range(1, ARC_PIECES + 1):
		var q := arc_point(from, to, float(k) / ARC_PIECES)
		vl.line(&"frost", prev, q, fade, _tick, sd + k)
		prev = q
	vl.ring(&"frost", SimPlane.to_3d(to, 0.0), r, fade, _tick, sd)


## The point `u` (0..1) along the lob from `from` to `to` (3D, up to ARC_RISE of its length high at the middle).
static func arc_point(from: Vector2, to: Vector2, u: float) -> Vector3:
	var flat := from.lerp(to, u)
	var lift := 4.0 * u * (1.0 - u) * ARC_RISE * from.distance_to(to)
	return SimPlane.to_3d(flat, SimPlane.CORE_HEIGHT * (1.0 - u) + lift)


## PackFx.spawn leaves an animated scene's particles looping for the scene's whole length (the 0.5 s sparks run
## twice in its 1.2 s): the blast plays its particles once.
static func blast_once(node: Node3D) -> void:
	if node == null:
		return
	for c in node.get_children():
		if c is GPUParticles3D:
			(c as GPUParticles3D).one_shot = true
			(c as GPUParticles3D).restart()


func _sync_bursts(now: Array) -> void:
	var live := {}
	for b: Array in now:
		live[b[3]] = b
	for sd: int in _seen_bursts.keys():  # gone since the last frame: it blew
		if not live.has(sd):
			var was: Array = _seen_bursts[sd]
			if pack_fx != null:
				blast_once(
					pack_fx.spawn(
						BLAST_ID, SimPlane.to_3d(was[0], 0.0), BLAST_SCALE, {}, -1.0, 1.0, NO_SMOKE
					)
				)
			_seen_bursts.erase(sd)
	for sd: int in live:
		_seen_bursts[sd] = live[sd]
	_bursts = now


## A single lit mesh and material per type. Feet stay on the original fire
## and frost patches. The pulse follows the priest's existing fuse.
func _mineral(dye: Color, ice: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(MINERAL)
	mat.set_shader_parameter("ice", ice)
	mat.set_shader_parameter("dye", dye)
	return mat


## Connect two irregular rings. Low basalt shoulder, broken lip and an
## inset throat for fire. A broad keel and a tilted cut for the shell ice.
static func mineral_mesh(ice: bool) -> ArrayMesh:
	var rings := []
	var n := 7 if ice else 10
	for i in n:
		var az := TAU * i / n
		var axis := Vector3(cos(az), 0.0, sin(az))
		var chip := 0.5 + 0.5 * sin(i * 19.7 + 4.3)
		var flake := 0.5 + 0.5 * cos(i * 5.3 - 1.1)
		if ice:
			rings.append(
				[
					axis * (0.13 + 0.05 * chip) - Vector3.UP * 0.2,
					axis * (0.17 + 0.055 * flake) - Vector3.UP * (0.095 + 0.03 * chip),
					axis * (0.13 + 0.04 * chip) + Vector3.UP * (0.025 + 0.07 * flake),
					axis * (0.07 + 0.035 * chip) + Vector3(0.054, 0.152 + axis.x * 0.046, -0.02)
				]
			)
		else:
			rings.append(
				[
					axis * (0.39 + 0.11 * flake) - Vector3.UP * 0.16,
					axis * (0.33 + 0.055 * chip) - Vector3.UP * (0.037 + 0.054 * flake),
					axis * (0.19 + 0.073 * flake) + Vector3.UP * (0.064 + 0.064 * chip),
					axis * (0.141 + 0.027 * chip) + Vector3.UP * (0.12 + 0.04 * flake)
				]
			)
	var tris := []
	var core := Vector3(0.054, 0.152, -0.02) if ice else Vector3(0, 0.028, 0)
	for i in n:
		var a: Array = rings[i]
		var b: Array = rings[(i + 1) % n]
		for k in 3:
			tris.append([a[k], b[k], a[k + 1]])
			tris.append([b[k], b[k + 1], a[k + 1]])
		tris.append([a[3], b[3], core])
	return AvatarBase.flat_mesh(tris, Vector3(0, -0.10, 0))


func _sync_cones() -> void:
	while _cones.size() > _vents.size():
		_cones.pop_back().queue_free()
	while _cones.size() < _vents.size():
		var mi := MeshInstance3D.new()
		if _vent_mesh == null:
			_vent_mesh = mineral_mesh(false)
			_vent_mesh.surface_set_material(0, _mineral(VENT_MAT, false))
			_plume_mesh = VentPlume.new().build()
		mi.mesh = _vent_mesh
		var plume := MeshInstance3D.new()
		plume.mesh = _plume_mesh
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.visible = false
		mi.add_child(plume)
		add_child(mi)
		_cones.append(mi)
	for k in _vents.size():
		_cones[k].position = SimPlane.to_3d(_vents[k][0], 0.16)
		_cones[k].rotation.y = float(_vents[k][5]) * 1.3
		var since := int(_vents[k][3])
		var pulse := maxf(float(_vents[k][2]) / 1000.0, VentPlume.glow(since))
		_cones[k].set_instance_shader_parameter("pulse", pulse)
		VentPlume.pose(
			_cones[k].get_child(0) as MeshInstance3D,
			since,
			float(_vents[k][1]),
			float(_vents[k][2]) / 1000.0
		)


func _sync_blobs(now: Array) -> void:
	var live := {}
	for b: Array in now:
		live[b[4]] = b
	for sd: int in _seen_blobs.keys():  # landed since the last frame
		if not live.has(sd):
			var was: Array = _seen_blobs[sd]
			if pack_fx != null:
				pack_fx.spawn(LAND_ID, SimPlane.to_3d(was[1], 0.0), float(was[2]) * 0.8)
			var orb: Node3D = _orbs.get(sd)
			if orb != null and pack_fx != null:
				pack_fx.release(orb)
			_orbs.erase(sd)
			_seen_blobs.erase(sd)
	for sd: int in live:
		var b: Array = live[sd]
		_seen_blobs[sd] = b
		if pack_fx == null:
			continue
		var at := arc_point(b[0], b[1], float(b[3]) / 1000.0)
		var orb: Node3D = _orbs.get(sd)
		if orb == null or not pack_fx.is_live(orb):
			orb = pack_fx.spawn(BLOB_ID, at, 1.0, {}, 0.0)
			_orbs[sd] = orb
		if orb != null:
			orb.global_position = at
	_blobs = now


func _sync_ice() -> void:
	while _ice.size() > _chunks.size():
		_ice.pop_back().queue_free()
	while _ice.size() < _chunks.size():
		var mi := MeshInstance3D.new()
		if _ice_mesh == null:
			_ice_mesh = mineral_mesh(true)
			_ice_mesh.surface_set_material(0, _mineral(ICE_MAT, true))
		mi.mesh = _ice_mesh
		add_child(mi)
		_ice.append(mi)
	for k in _chunks.size():
		_ice[k].position = SimPlane.to_3d(_chunks[k][0], 0.2)
		_ice[k].rotation.y = float(_chunks[k][1]) * 1.3


func _sync_shell(reader: WorldReader, i: int) -> void:
	var id := reader.actor_id(i)
	var on := reader.shell_on(i)
	if bool(_shells.get(id, on)) and not on and pack_fx != null:
		pack_fx.spawn(SHATTER_ID, SimPlane.to_3d(reader.actor_pos(i), 0.5), 1.0)
	_shells[id] = on
