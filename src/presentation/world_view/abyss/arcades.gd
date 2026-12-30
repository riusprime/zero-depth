extends RefCounted
## A broken road crosses the lip at fixed bearings. The standing arcade
## backs onto the dark, far corner. Foreground pieces hang below gun height.
## Both door aprons remain free for arrival and for split exits.
const Art := preload("abyss_art.gd")
const Causeway := preload("causeway.gd")
const PropRig := preload("../prop_vat.gd")
const SPAN := AABB(Vector3(-25, -11, -25), Vector3(50, 20, 50))
const UP := Vector3.UP
const DEPTH := 4.7
# Local x, height, z, overall size. North and south are left open.
const ISLANDS := [
	Vector4(-15.53, 0.19, -15.96, 3.17),
	Vector4(-19.36, -0.91, -10.47, 2.26),
	Vector4(-7.93, -1.08, -19.77, 1.77),
	Vector4(-17.76, -1.64, 13.41, 2.44),
	Vector4(13.45, -1.89, -17.51, 2.03),
	Vector4(17.68, -2.47, 13.76, 2.98),
	Vector4(9.07, -2.72, 19.44, 1.97),
]
const BEARINGS := [0.51, -0.69, 3.86, 2.41, -0.63, -2.63, 3.38]
const TILTS := [-0.069, 0.38, -0.54, 0.071, 0.33, -0.41, 0.15]

var spans: MultiMeshInstance3D
var feet: MultiMeshInstance3D
var backdrop: MeshInstance3D
var sky: ShaderMaterial


func build(host: Node3D) -> void:
	spans = PropRig.draw_set(Causeway.KEY, Causeway.build, ISLANDS.size(), SPAN)
	spans.name = "BrokenProcession"
	feet = PropRig.draw_set(Causeway.KEY, Causeway.build.bind(true), 4, SPAN, "foot")
	feet.name = "SocketStairs"
	for batch in [spans, feet]:
		host.add_child(batch)
		Art.stencil(batch)
	sky = Art.optical(preload("deep_sky.gdshader"), 0)
	sky.set_shader_parameter(&"clouds", FxTextures.texture_at(Art.GRAIN))
	backdrop = Art.piece(host, "UnlitDeep", Art.plate(), sky)
	backdrop.hide()


func draw(s: Dictionary, hero: Vector3, time: float, lift: float, pull: float, seal: bool) -> void:
	# A free-placement lab floor can exercise all attacks without excising
	# a disk of its own scenery. It has no outer Void to carry the islands.
	var open: bool = seal and lift > 0.0 and int(s.get("room", 0)) >= 0
	backdrop.visible = open
	var n := 0
	if open:
		var ratio := float(s.arena_radius) / 18.0
		var extent: Vector2 = s.rect.size * 0.5
		backdrop.position = -Vector3.ONE * DEPTH
		backdrop.scale = Vector3(extent.x - 0.57, 1, extent.y - 0.57)
		var center := SimPlane.to_3d(s.center)
		sky.set_shader_parameter(&"center", Vector2(center.x, center.z) - Vector2.ONE * DEPTH)
		sky.set_shader_parameter(&"radius", s.arena_radius)
		sky.set_shader_parameter(&"time_s", time)
		sky.set_shader_parameter(&"tension", pull)
		(spans.material_override as ShaderMaterial).set_shader_parameter(&"abyss_hero", hero)
		n = 4 if ViewPrefs.effects_density == "low" else ISLANDS.size()
		for i in n:
			_island(i, ratio, time, lift, pull)
	spans.multimesh.visible_instance_count = n
	var visible: bool = s.state != &"cleared" and bool(s.active)
	feet.multimesh.visible_instance_count = 4 if visible else 0
	if visible:
		(feet.material_override as ShaderMaterial).set_shader_parameter(&"abyss_hero", hero)
		var frame := Basis.from_scale(Vector3.ONE * Art.socket_scale(s))
		var sunk := 0.0 if s.state != &"victory" else 1.0 - lift
		for i in 4:
			var at := SimPlane.to_3d(s.anchors[i] - s.center) - UP * (sunk * 0.61)
			var ramp := Basis(UP, (i + 1) * PI * 0.5) * frame
			var broken := int(s.broken) & (1 << i)
			var split := 0.87 if broken else 0.0
			var glow := 0.13 if broken else 0.41 + 0.51 * pull
			PropRig.set_pose(feet, i, Transform3D(ramp, at), Vector4(0, split, 0, 0), glow)


func _island(i: int, ratio: float, t: float, lift: float, pull: float) -> void:
	var v: Vector4 = ISLANDS[i]
	var pos := Vector3(v.x, v.y, v.z) * ratio
	var yaw := float(BEARINGS[i])
	var pitch := float(TILTS[i])
	var turn := Basis(UP, yaw) * Basis(Vector3.BACK, pitch)
	var f := 0.5 + 0.47 * cos(i * 3.81 + t * 0.49)
	var g := 0.5 + 0.31 * sin(i * 2.28 + t * 0.82) + 0.14 * pull
	if ViewPrefs.reduced_motion:
		g = 0.38
		f = 0.23
	var scale_m := ratio * v.w
	pos.y -= 4.71 * (1.0 - lift)
	var xf := Transform3D(turn * Basis.from_scale(Vector3.ONE * scale_m), pos)
	PropRig.set_pose(spans, i, xf, Vector4(f, g, 0, 0), 0.27 + pull * 0.24)
