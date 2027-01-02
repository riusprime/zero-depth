class_name RobePreview
extends Control
## The Wardrobe's character-select stage: the hero, large and lit, slowly turning in its own small world (a
## SubViewport with a real PlayerAvatar), wearing the robe the player has focused in the list. A robe that is a locked
## epic one shows as a black silhouette of its shape (every piece unlit black, its lights out). Under the hero, the
## equip slot says wordlessly what a confirm would do: a filled diamond for the robe worn now, an open one for an owned
## robe, a padlock for one not owned (it flashes rose when the player tries to equip it). Presentation only: it reads
## the look it is given and writes nothing.

enum Slot { WORN, OPEN, LOCKED }

## The turn's speed (radians a second): a full turn about every 14 s, slow enough to read the robe's back.
const TURN := 0.45
const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")
## Where the camera sits and looks (the hero's local frame: +X its front, so yaw 0 faces the camera).
const EYE := Vector3(4.1, 1.3, 0.0)
const AIM := Vector3(0.0, 0.74, 0.0)
const SLOT_Y := 34.0
const HALO := Color("#B5BDF0")

var viewport := SubViewport.new()
var avatar: PlayerAvatar
var silhouette := false
var slot := Slot.WORN
## The look shown now (a Wardrobe.look).
var look: Dictionary = {}
var _rig: GDScript = Heroes.Keeper
var _pivot := Node3D.new()
var _black := StandardMaterial3D.new()
var _halo := GradientTexture2D.new()
var _t := 0.0
var _deny := 0.0


func _init() -> void:
	name = "RobePreview"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_black.albedo_color = Color.BLACK
	var g := Gradient.new()
	g.set_color(0, Color(HALO, 0.26))
	g.set_color(1, Color(HALO, 0.0))
	_halo.gradient = g
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(0.5, 0.0)
	_halo.width = 256
	_halo.height = 256
	var box := SubViewportContainer.new()
	box.name = "Stage"
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	viewport.name = "View"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(viewport)
	_build_world()


func _ready() -> void:
	# The portal sets up each slot before it enters the tree. Avoid building a spare Keeper.
	if avatar == null:
		_make_avatar()
	# Godot enables a scripted _process on first entry. The preview already
	# advances the rig and owns its animation clock, including reduced motion.
	avatar.set_process(false)


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#AEB6D8")
	env.ambient_light_energy = 0.43
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = 30.0
	cam.transform = Transform3D(Basis(), EYE).looking_at(AIM, Vector3.UP)
	viewport.add_child(cam)
	# Keep room for the facets on Cream and Divine under all three lights.
	# This viewport composites onto the menu without the map's tonemapper.
	for l: Array in [
		[Vector3(3.0, 3.0, -2.0), Color("#FFF1E0"), 0.76],
		[Vector3(2.0, 0.5, 3.0), Color("#9FB4F2"), 0.33],
		[Vector3(-3.0, 2.5, 0.5), Color("#DCE4FF"), 0.61],
	]:
		var d := DirectionalLight3D.new()
		d.light_color = l[1]
		d.light_energy = l[2]
		d.transform = Transform3D(Basis(), l[0]).looking_at(Vector3.ZERO, Vector3.UP)
		viewport.add_child(d)
	_pivot.name = "Pivot"
	_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(_pivot)


## A fresh hero (also how a silhouette goes back to its own materials).
func _make_avatar() -> void:
	if avatar != null:
		_pivot.remove_child(avatar)
		avatar.free()
	avatar = _rig.new()
	avatar.name = "Hero"
	avatar.sets_energy = false
	avatar.setup()
	_pivot.add_child(avatar)
	if is_node_ready():
		avatar.set_process(false)


## Shows `p_look` (a Wardrobe.look) on the hero, as a black silhouette when `dark`, over the equip slot `p_slot`.
func show_robe(p_look: Dictionary, dark: bool, p_slot: Slot) -> void:
	if avatar == null or avatar.get_script() != _rig or (silhouette and not dark):
		_make_avatar()
	look = p_look
	silhouette = dark
	slot = p_slot
	avatar.set_look(look)
	if silhouette:
		_blacken()
	queue_redraw()


## A try to equip a robe that isn't owned: the padlock flashes.
func deny() -> void:
	_deny = 1.0
	queue_redraw()


## Every drawn piece of the hero unlit black, its lights out (re-done each frame: the epic robe grows pieces).
func _blacken() -> void:
	var stack: Array[Node] = [avatar]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		# Keep the whole floor effect off. The rig advances its circle every frame
		# and otherwise restores the opaque square as soon as the hero moves.
		if n is AffinityRunes:
			n.visible = false
			continue
		# Glow cards, trail sprites and motes have no place in the silhouette.
		if (
			n is MultiMeshInstance3D
			or n is CPUParticles3D
			or (n is MeshInstance3D and n.mesh is QuadMesh)
		):
			(n as Node3D).visible = false
		elif n is GeometryInstance3D:
			(n as GeometryInstance3D).material_override = _black
		elif n is Light3D:
			(n as Light3D).visible = false
		stack.append_array(n.get_children())


func _process(delta: float) -> void:
	_t += delta
	_pivot.rotation.y = _t * TURN
	avatar.advance(delta)
	if silhouette:
		_blacken()
	if _deny > 0.0:
		_deny = maxf(0.0, _deny - delta * 2.5)
		queue_redraw()


## The halo behind the hero (so a black silhouette still reads) and the equip slot under it.
func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.46)
	var r := minf(size.x, size.y) * 0.5
	draw_texture_rect(_halo, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
	var at := Vector2(roundf(size.x * 0.5) + 0.5, size.y - SLOT_Y)
	match slot:
		Slot.WORN:
			AstralChrome.dia(
				self, at, 13.0, AstralCardArt.LINE_HI, Color(AstralCardArt.ACCENT, 0.85), 1.4
			)
			AstralChrome.dia(self, at, 19.0, Color(AstralCardArt.LINE_HI, 0.35))
		Slot.OPEN:
			AstralChrome.dia(
				self, at, 13.0, AstralCardArt.LINE_HI, Color(AstralChrome.INK, 0.7), 1.4
			)
		Slot.LOCKED:
			var tint := Color(AstralCardArt.DIM, 0.8).lerp(HudStyle.A_WARN, _deny)
			BuildCard.padlock(self, at + Vector2(0, -6), tint, 0.5)
