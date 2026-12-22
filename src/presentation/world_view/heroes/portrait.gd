## Selection-only hand props. The real combat blade and bolt belong to KitView.
## Parent these to the display actor and use the reach solver's hand positions.
extends Node3D

const Heroes := preload("rigs.gd")
const Cut := preload("cut.gd")
const Sword := preload("rune_blade.gd")
var _arcs: Node3D


static func equip(actor: PlayerAvatar) -> Node3D:
	if not (actor is Heroes.Reed or actor is Heroes.Keeper) or actor.epic:
		return null
	var props := actor.get_node_or_null("Portrait")
	if props:
		return props
	var piece := new()
	piece.name = "Portrait"
	actor.add_child(piece)
	if actor is Heroes.Reed:
		actor.display_guard = true
		Sword.install(piece, true)
	else:
		piece._pulse()
		piece.hide()
	# Also pose a paused or reduced-motion stage before its first draw.
	actor._pose(0.0)
	actor.stride.pose(actor)
	actor.arms.pose(0.0, actor._cloak_frame(), actor._pelvis.basis, false)
	actor._rebuild_cloak()
	piece.follow(actor, 0.0)
	return piece


func follow(actor: PlayerAvatar, time: float) -> void:
	if actor is Heroes.Reed:
		var angle := 0.516 + 0.037 * sin(time * 2.19)
		var frame := actor._cloak_frame().basis * Basis(Vector3.UP, 0.095)
		transform = Transform3D(frame * Basis(Vector3.RIGHT, angle), actor.arms.hand_point(0))
	elif actor is Heroes.Keeper:
		var glow := smoothstep(0.48, 0.98, actor.offering)
		visible = glow > 0.005
		scale = Vector3.ONE * maxf(glow, 0.001)
		position = (
			actor.palm_centre() + Vector3.UP * (0.055 + 0.087 * glow + 0.012 * sin(time * 2.1))
		)
		rotation.y = -0.61
		_arcs.rotation.x = time * 0.82


## Attach the final material before the node enters the stage. Replacing a
## temporary override on a live mesh can retire it during a renderer update.
func _mesh(label: String, shape: Mesh, surface: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = shape
	part.material_override = surface
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _glow(p: Vector3, width: float, opacity: float) -> void:
	var aura := QuadMesh.new()
	aura.size = Vector2.ONE * width
	var light := _mesh("Glow", aura, Sword.radial(opacity))
	light.position = p + Vector3.RIGHT * 0.026


func _pulse() -> void:
	var pulse := SphereMesh.new()
	pulse.radius = 0.033
	pulse.height = 0.066
	pulse.radial_segments = 12
	pulse.rings = 6
	_mesh("Pulse", pulse, Sword.luminous(Sword.CORE, 1.44))
	var arcs := Cut.new()
	for j in 3:
		for i in 7:
			var a := j * TAU / 3.0 + i * 0.218
			var b := a + 0.225
			arcs.quad(
				Vector3(0, cos(a), sin(a)) * 0.081,
				Vector3(0, cos(b), sin(b)) * 0.081,
				Vector3(0, cos(b), sin(b)) * 0.088,
				Vector3(0, cos(a), sin(a)) * 0.088,
				Vector3.LEFT,
				Color.WHITE
			)
	_arcs = _mesh("Orbit", arcs.mesh(), Sword.luminous(Sword.CYAN, 1.4))
	_glow(Vector3.ZERO, 0.301, 0.94)
	_glow(Vector3.ZERO, 0.154, 0.96)
