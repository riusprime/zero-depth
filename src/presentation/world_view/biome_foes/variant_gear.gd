extends RefCounted
## Small fittings on the existing avatars. Each is a child of a moving bone
## before the live rig is merged or the base's regular VAT pose is baked.
const Cut := preload("carving.gd")
const OAK := Color("#824734")
const BONE := Color("#f3d9a1")
const LEAF := Color("#a7c44e")
const BRASS := Color("#bf8a43")
const PEWTER := Color("#9489a9")
const SILVER := Color("#d9d4e5")
const LIP := Color("#fbd080")
const BRONZE := Color("#975038")
const WINE := Color("#991e36")
const LAPIS := Color("#5890c8")
static var _meshes := {}


static func antlers(body: Node3D) -> void:
	if not _meshes.has(&"BriarHorns"):
		var cut := Cut.new()
		for s in [-1, 1]:
			var base := Vector3(0.012, 0.589, s * 0.121)
			var bend := Vector3(-0.066, 0.717, s * 0.313)
			var tine := Vector3(0.084, 0.778, s * 0.414)
			cut.taper(base, bend, 0.067, 0.052, OAK)
			cut.taper(bend, tine, 0.055, 0.036, BRONZE)
			cut.taper(tine, tine + Vector3(0.121, 0.045, -0.07 * s), 0.038, 0.001, BONE)
			cut.taper(bend, bend + Vector3(-0.057, 0.18, 0.064 * s), 0.051, 0.001, BONE)
			cut.leaf(base, base + Vector3(-0.142, 0.157, -0.042 * s), 0.065, LEAF)
			cut.leaf(bend, bend + Vector3(-0.101, 0.031, 0.12 * s), 0.059, LEAF)
		_meshes[&"BriarHorns"] = cut.mesh()
	_mount(body, &"BriarHorns", Vector3.ZERO)


static func clapper(fist: Node3D, centre: Vector3) -> void:
	if not _meshes.has(&"EchoClapper"):
		var cut := Cut.new()
		var end := Vector3(0.344, 0.077, 0)
		cut.pin(Vector3(-0.19, 0.077, 0), end, 0.046, PEWTER.darkened(0.35))
		cut.pin(Vector3(0.112, 0.077, 0), end, 0.059, SILVER)
		cut.bulb(end, Vector3(0.148, 0.147, 0.147), PEWTER)
		cut.loop(end, Vector3.UP * 0.143, Vector3.BACK * 0.143, 0.023, SILVER)
		cut.loop(
			end + Vector3.RIGHT * 0.068,
			Vector3.UP * 0.121,
			Vector3.BACK * 0.121,
			0.016,
			PEWTER.darkened(0.3)
		)
		cut.badge(end + Vector3.RIGHT * 0.145, 0.055, 0.074, Color("#6a4d8c"))
		_meshes[&"EchoClapper"] = cut.mesh()
	_mount(fist, &"EchoClapper", centre)


static func sling(barrel: Node3D, muzzle: Vector3) -> void:
	if not _meshes.has(&"StripedSling"):
		var cut := Cut.new()
		for s in [-1, 1]:
			var fork := Vector3(-0.165, 0.0, s * 0.056)
			var tip := Vector3(-0.003, 0.117, s * 0.288)
			cut.taper(fork, tip, 0.046, 0.038, BRASS)
			cut.bulb(tip, Vector3.ONE * 0.054, LIP, 7)
			var seat := Vector3(-0.144, 0.101, s * 0.026)
			for i in 6:
				cut.taper(
					seat.lerp(tip, i / 6.0),
					seat.lerp(tip, (i + 1) / 6.0),
					0.024,
					0.024,
					WINE if i % 2 else BONE
				)
		cut.bulb(Vector3(-0.15, 0.111, 0), Vector3(0.065, 0.051, 0.065), LAPIS, 8)
		_meshes[&"StripedSling"] = cut.mesh()
	_mount(barrel, &"StripedSling", muzzle)


static func _mount(joint: Node3D, key: StringName, at: Vector3) -> void:
	var piece := MeshInstance3D.new()
	piece.name = key
	piece.position = at
	piece.mesh = _meshes[key]
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = 0.83
	# Untextured accessory in a textured VAT mesh. Skip the skin atlas.
	finish.set_meta(SoloVat.LOOK, &"accent")
	piece.material_override = finish
	joint.add_child(piece)
