class_name BreakablesView
extends Node3D
## v0.9.0 DX (owner W §4 C: "Certain walls, statues, or props contain subtle visual clues indicating that they can be
## destroyed"; §5; Q23: the Skill breaks the wall, no hint text, the hidden room unseen until it breaks;
## docs/art/requests/v0.9.0_ART_LIST.md §3.2): the floor's destructibles, reading only (WorldReader.crack_*,
## breakable_*). Each piece is the owner's model through ShopModels when it is listed, else this code stand-in.
## - The cracked wall (`cracked_wall`): a stone section filling the dead end's doorway, almost like the wall round it,
##   with a faint web of cracks from one point; each Skill hit it takes darkens the cracks (CRACK_DARK). Broken
##   (`cracked_wall_broken`): a jagged frame and rubble at its foot on both sides, and the hidden room
##   (StageView.reveal_hidden) comes into sight with a warm light inside.
## - Containers (`container_crate`, `container_urn`, `container_barrel`): broken, the piece goes and a few chips fly and
##   fade (DEBRIS_S).
## - Explosive barrels (`explosive_barrel`): a battered red barrel with a fuse cap; lit, a red light on it blinks faster
##   and faster until it blows (the `barrel_fuse` sound is AudioEvents'), and on the owner's barrel its lid and fuse
##   rattle on it; the blast is one of the packs' fire explosions the size of its reach (PD-13; the owner: one
##   exploding animation, never two), a code ball of fire only when the packs aren't there, with a flash of light
##   (BLAST_S), and `blasted` asks the camera for a thud. The owner's barrel keeps its own red (no biome tint).
## - v0.9.0 BV: per biome (InteractionLooks, the stage's prop_style): the owner's wall models tinted, the room's
##   light, the biome's accent at the wall's feet; the containers' wood, clay and hoops and their chips (Ruins brown
##   wood and clay, Night Rocks blue-grey, Red Canyon bleached wood and terracotta, Frozen Shore frosted grey under a
##   snow cap, Starfall violet); the explosive barrel's red body and band (dark with a yellow band on Red Canyon's red
##   ground, so it still reads).

const Fittings := preload("res://src/presentation/world_view/regional_fittings.gd")
const STONE := Color("#5A544C")
const CRACK := Color("#C9D3D6")  # Lighter than the slab (was #2A2622)
const WOOD := Color("#7A5634")
const RED := Color("#8E2B1E")
const FIRE := Color("#FF8A2A")
const WALL_H := 3.0
## How dark the cracks are with no hit (very faint) and the share each hit adds.
const CRACK_BASE := 0.06  # S15c starting value (S15b 0.85 was too obvious; S15 0.12)
## S15b starting values: the crack bars (was 2 x 4 cm), their colour (lighter than the slab).
const CRACK_W := 0.06
const CRACK_D := 0.08
const SEAM_COLOR := Color("#7FD8E8")
## S15c starting values: the runes that shine on both faces of the slab when the hero is near.
const SHINE_RADIUS_M := 3.5
const SHINE_IN_S := 0.4
const SHINE_OUT_S := 0.8
const SHINE_ENERGY := 2.0
const SHINE_PULSE := 0.3  # +- share of the glow
const SHINE_PERIOD_S := 2.0
const SHINE_FIT := 0.8  # a rune is this share of the smaller side of its face
const SHINE_TEXTURE := "res://assets/textures/kit/rune_marking.png"
const SLAB_FADE := 0.7  # the slab's dither when the cutaway picks it (starting value)
const CRACK_DARK := 0.25
const DEBRIS_S := 0.6
const BLAST_S := 0.35
const MODEL_WALL := &"cracked_wall"
const MODEL_WALL_BROKEN := &"cracked_wall_broken"
const MODELS := [&"container_crate", &"container_urn", &"container_barrel", &"explosive_barrel"]
## The packs' fire explosion a barrel's blast plays, and its size per metre of the blast's reach (the pack's fireball
## is about 3 m across at scale 1).
const BLAST_ID := &"explosion_fire_a"
const BLAST_PER_M := 0.6
## The owner's barrel lid's rattle while the fuse burns: how far it lifts (m) and tips (rad) at the fuse's blink.
const LID_LIFT := 0.025
const LID_TIP := 0.06

## The wall section (whole) and its broken frame; the props by index; true on the sync a barrel blew (the thud).
var wall: Node3D
var rubble: Node3D
var revealed := false
var blasted := false
var props: Array[Node3D] = []
## How dark the cracks are now (CRACK_BASE .. 1) and each barrel's fuse light (0 / 1; others 0); tests read them.
var crack_shade := 0.0
var fuse_glow := PackedFloat32Array()
## The biome whose look is drawn, and its container materials (wood, clay, hoop, keg, band), made once.
var biome := &""
## The slab as a wall spec ([center, half, yaw, height]; empty with no cracked wall). WorldViewRoot puts it
## after StageView.wall_specs for the wall cutaway, and fade_slab gets the indices that picks.
var slab_spec: Array = []
var slab_index := -1
## How bright the runes are now (0.. 1; they shine when the hero is near).
var shine := 0.0
## The pack effects the blasts play (WorldViewRoot's, found up the tree; tests may set it) and how many explosions
## this view has played (one per barrel: tests read it).
var pack_fx: PackFx = null
var explosions := 0
var _accent_biome := &""
var _mats := {}
var _reader: WorldReader
var _stage: StageView
var _stone := StandardMaterial3D.new()
var _crack_mat := StandardMaterial3D.new()
var _room_light: OmniLight3D
var _fuse_lights: Array[OmniLight3D] = []
## Each prop's lid (the owner's explosive barrel), else null.
var _lids: Array[Node3D] = []
var _seen := PackedByteArray()
var _fx: Array = []
var _slab_faded := false
var _runes: Array[MeshInstance3D] = []
var _rune_mat := StandardMaterial3D.new()
var _slab_center := Vector2.ZERO


func setup(reader: WorldReader, stage: StageView, cover: Color) -> void:
	name = "Breakables"
	_reader = reader
	_stage = stage
	_accent_biome = InteractionLooks.of_stage(stage)
	biome = InteractionLooks.resolve(_accent_biome)
	_stone.albedo_color = cover.darkened(0.15) if cover != Color() else STONE
	_stone.roughness = 1.0
	_crack_mat.albedo_color = CRACK
	_crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if reader.has_cracked_wall():
		_build_wall(reader)
	for i in reader.breakable_count():
		_build_prop(i, reader.breakable_kind(i), reader.breakable_pos(i))
	_seen.resize(reader.breakable_count())
	fuse_glow.resize(reader.breakable_count())
	for i in reader.breakable_count():
		_seen[i] = 1 if reader.breakable_broken(i) else 0
		props[i].visible = not reader.breakable_broken(i)
	sync(reader)


func sync(reader: WorldReader) -> void:
	blasted = false
	if wall != null:
		var hits := reader.crack_max() - reader.crack_hp()
		crack_shade = minf(1.0, CRACK_BASE + CRACK_DARK * hits)
		_crack_mat.albedo_color.a = crack_shade
		if reader.crack_broken() and not revealed:
			revealed = true
			wall.visible = false
			rubble.visible = true
			_room_light.visible = true
			if _stage != null:
				_stage.reveal_hidden(reader.crack_room())
	for i in props.size():
		if reader.breakable_broken(i) and _seen[i] == 0:
			_seen[i] = 1
			props[i].visible = false
			if reader.breakable_kind(i) == WorldReader.BREAKABLE_EXPLOSIVE:
				blasted = true
				_blast(reader.breakable_pos(i), reader.barrel_radius())
			else:
				_debris(reader.breakable_pos(i), reader.breakable_kind(i))
		fuse_glow[i] = 0.0
		if reader.breakable_fusing(i):
			fuse_glow[i] = 1.0 if fuse_blink(reader, i) else 0.0
		if i < _fuse_lights.size() and _fuse_lights[i] != null:
			_fuse_lights[i].visible = fuse_glow[i] > 0.5
		if i < _lids.size() and _lids[i] != null:  # the lid jumps on each blink
			var on := fuse_glow[i]
			_lids[i].position.y = LID_LIFT * on
			_lids[i].rotation.z = LID_TIP * on * (1.0 if (reader.tick() / 4) % 2 == 0 else -1.0)


## Barrel i's fuse light is on now: it blinks every 12 ticks at first, every 3 at the end.
static func fuse_blink(reader: WorldReader, i: int) -> bool:
	var total := maxi(1, reader.barrel_fuse_ticks())
	var t := reader.tick() - reader.breakable_fuse_tick(i)
	var period := maxi(3, 12 - 9 * t / total)
	return (t % period) < period / 2 + 1


## Fades the whole slab when the cutaway picks its wall_specs entry (the indices StageView.apply_occlusion gets).
func fade_slab(indices: PackedInt32Array) -> void:
	if wall == null or slab_index < 0:
		return
	var want := slab_index in indices
	if want == _slab_faded:
		return
	_slab_faded = want
	for n: Node in wall.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).transparency = SLAB_FADE if want else 0.0


func _process(delta: float) -> void:
	if wall != null and wall.visible and _reader != null:
		# Runes shine when the hero is near (reads the hero's position; presentation time, decides nothing)
		var near := _reader.player_pos().distance_to(_slab_center) <= SHINE_RADIUS_M
		if near:
			shine = minf(1.0, shine + delta / SHINE_IN_S)
		else:
			shine = maxf(0.0, shine - delta / SHINE_OUT_S)
		var pulse := 1.0 + SHINE_PULSE * sin(TAU * Time.get_ticks_msec() / 1000.0 / SHINE_PERIOD_S)
		_rune_mat.albedo_color = Color(SEAM_COLOR * (SHINE_ENERGY * pulse), shine)
	for k in range(_fx.size() - 1, -1, -1):
		var fx: Array = _fx[k]
		var node: Node3D = fx[0]
		var life: float = fx[2]
		fx[1] = float(fx[1]) + delta
		var u := clampf(float(fx[1]) / life, 0.0, 1.0)
		if fx[3] == 0:  # a chip: falls and shrinks
			node.position += (fx[4] as Vector3) * delta
			fx[4] = (fx[4] as Vector3) + Vector3(0, -9.0 * delta, 0)
			node.scale = Vector3.ONE * (1.0 - u)
		elif fx[3] == 1:  # the code's blast: grows to its reach and fades
			node.scale = Vector3.ONE * lerpf(0.2, float(fx[4]), u)
		else:  # the pack blast's flash: dims out
			(node as OmniLight3D).light_energy = 4.0 * (1.0 - u)
		if u >= 1.0:
			node.queue_free()
			_fx.remove_at(k)


func _build_wall(reader: WorldReader) -> void:
	var root := Node3D.new()
	root.name = "CrackedWall"
	root.position = SimPlane.to_3d(reader.crack_door_center())
	root.rotation.y = SimPlane.yaw_of(reader.crack_door_angle())
	# Every piece here, the rubble too, is drawn
	# once behind the loading cover (ShaderWarmup), so no material of the wall compiles mid-play.
	root.set_meta(ShaderWarmup.WARM_META, true)
	add_child(root)
	var width := reader.crack_door_width()
	var depth := maxf(reader.crack_door_depth(), 0.6) + 0.1
	var half_x := maxf(depth, 1.0) * 0.5  # the model slab is 1 m thick
	wall = Node3D.new()
	wall.name = "Whole"
	root.add_child(wall)
	var model := ShopModels.get_model(MODEL_WALL)
	if not model.is_empty():
		_model(wall, model, Vector3(1.0, 1.0, width / 3.0))
	else:
		_box(wall, Vector3(depth, WALL_H, width), Vector3(0, WALL_H * 0.5, 0), _stone)
	if biome in InteractionLooks.REGIONS:
		Fittings.rails(wall, biome, width, half_x, WALL_H)
	# A web of cracks from one point on all four vertical faces (two along the doorway, two at its ends).
	for face in [-1.0, 1.0]:
		for axis in 2:
			var at: Vector3
			if axis == 0:
				at = Vector3(face * (half_x + 0.01), WALL_H * 0.45, width * 0.1)
			else:
				at = Vector3(depth * 0.1, WALL_H * 0.45, face * (width * 0.5 + 0.01))
			for k in 6:
				var ang := TAU * k / 6.0 + 0.3
				var span := 0.55 + 0.1 * (k % 3)
				var bar: MeshInstance3D
				if axis == 0:
					bar = _box(wall, Vector3(CRACK_D, CRACK_W, span), at, _crack_mat)
					bar.rotation.x = ang
					bar.position += Vector3(0, sin(ang) * -0.3, cos(ang) * 0.3)
				else:
					bar = _box(wall, Vector3(span, CRACK_W, CRACK_D), at, _crack_mat)
					bar.rotation.z = ang
					bar.position += Vector3(cos(ang) * 0.3, sin(ang) * -0.3, 0)
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A rune on all four faces (both passage faces and both ends), invisible until the hero comes near.
	# Drawn from the floor's load at alpha 0 (was hidden until then: its first draw compiled its shader).
	_slab_center = reader.crack_door_center()
	_rune_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rune_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rune_mat.albedo_color = Color(SEAM_COLOR, 0.0)
	if ResourceLoader.exists(SHINE_TEXTURE):
		_rune_mat.albedo_texture = load(SHINE_TEXTURE)
	# faces: [position, yaw, size]: the two passage faces (+-x) and the two end faces (+-z), each fitted
	var fit_x := minf(width, WALL_H) * SHINE_FIT
	var fit_z := minf(half_x * 2.0, WALL_H) * SHINE_FIT
	var faces := [
		[Vector3(half_x + 0.03, WALL_H * 0.5, 0), PI * 0.5, fit_x],
		[Vector3(-half_x - 0.03, WALL_H * 0.5, 0), -PI * 0.5, fit_x],
		[Vector3(0, WALL_H * 0.5, width * 0.5 + 0.03), 0.0, fit_z],
		[Vector3(0, WALL_H * 0.5, -width * 0.5 - 0.03), PI, fit_z],
	]
	for f: Array in faces:
		var quad := MeshInstance3D.new()
		quad.name = "Rune"
		var qm := QuadMesh.new()
		qm.size = Vector2(float(f[2]), float(f[2]))
		quad.mesh = qm
		quad.material_override = _rune_mat
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.position = f[0]
		quad.rotation.y = f[1]
		wall.add_child(quad)
		_runes.append(quad)
	slab_spec = [
		reader.crack_door_center(),
		Vector2(depth * 0.5, width * 0.5),
		SimPlane.yaw_of(reader.crack_door_angle()),
		WALL_H
	]
	for side in [-1.0, 1.0]:  # The biome's touch at the wall's feet, on both sides
		var foot := Node3D.new()
		foot.name = "Foot"
		foot.position = Vector3(-side * (depth * 0.5 + 0.45), 0, side * width * 0.4)
		root.add_child(foot)
		InteractionLooks.add_accent(foot, _accent_biome, 0.3, 0.0)
	rubble = Node3D.new()
	rubble.name = "Broken"
	rubble.visible = false
	root.add_child(rubble)
	var broken := ShopModels.get_model(MODEL_WALL_BROKEN)
	if not broken.is_empty():
		_model(rubble, broken, Vector3(1.0, 1.0, width / 3.0))
	else:
		for side in [-1.0, 1.0]:  # the jagged frame's sides, and rubble on both sides of the gap
			_box(
				rubble,
				Vector3(depth, WALL_H, 0.35),
				Vector3(0, WALL_H * 0.5, side * width * 0.42),
				_stone
			)
			for k in 3:
				var chunk := _box(
					rubble,
					Vector3(0.45, 0.3, 0.4),
					Vector3(side * (depth * 0.5 + 0.35), 0.15, (k - 1) * width * 0.28),
					_stone
				)
				chunk.rotation.y = 0.5 * k
	_room_light = OmniLight3D.new()
	_room_light.name = "RoomLight"
	_room_light.light_color = InteractionLooks.color(biome, "room")
	_room_light.omni_range = 9.0
	_room_light.light_energy = 1.6
	_room_light.shadow_enabled = false
	_room_light.position = SimPlane.to_3d(reader.floor_room(reader.crack_room()).get_center(), 2.6)
	_room_light.visible = false
	add_child(_room_light)


func _build_prop(i: int, kind: int, at: Vector2) -> void:
	var root := Node3D.new()
	root.name = "Breakable%d" % i
	root.position = SimPlane.to_3d(at)
	root.rotation.y = 0.7 * i
	add_child(root)
	props.append(root)
	var regional := biome in InteractionLooks.REGIONS
	var model: Dictionary = {} if regional else ShopModels.get_model(MODELS[kind])
	var light: OmniLight3D = null
	var lid: Node3D = null
	if regional:
		lid = Fittings.container(root, biome, kind)
	elif not model.is_empty() and kind == WorldReader.BREAKABLE_EXPLOSIVE:
		lid = _barrel_model(root, model)
	elif not model.is_empty():
		_model(root, model, Vector3.ONE)
	else:
		var top := 0.7
		match kind:
			WorldReader.BREAKABLE_CRATE:
				_box(root, Vector3(0.7, 0.7, 0.7), Vector3(0, 0.35, 0), _look_mat("wood"))
			WorldReader.BREAKABLE_URN:
				_cyl(root, 0.18, 0.26, 0.75, Vector3(0, 0.375, 0), _look_mat("clay"))
				_cyl(root, 0.2, 0.2, 0.08, Vector3(0, 0.76, 0), _look_mat("clay_rim"))
				top = 0.8
			WorldReader.BREAKABLE_BARREL:
				_cyl(root, 0.3, 0.3, 0.9, Vector3(0, 0.45, 0), _look_mat("stave"))
				for y in [0.2, 0.7]:
					_cyl(root, 0.31, 0.31, 0.05, Vector3(0, y, 0), _look_mat("hoop"))
				top = 0.9
			_:
				_cyl(root, 0.32, 0.32, 1.0, Vector3(0, 0.5, 0), _look_mat("keg"))
				_cyl(root, 0.33, 0.33, 0.1, Vector3(0, 0.62, 0), _look_mat("keg_band"))
				_cyl(root, 0.06, 0.06, 0.12, Vector3(0.12, 1.06, 0), _look_mat("metal"))
				top = 0.0  # its top stays clear: the fuse cap and the blinking light
		if _accent_biome == &"frozen_shore" and top > 0.0:  # Snow on the container's top
			var cap := MeshInstance3D.new()
			cap.name = "Snow"
			var c := CylinderMesh.new()
			c.top_radius = 0.24
			c.bottom_radius = 0.3
			c.height = 0.07
			c.radial_segments = 10
			cap.mesh = c
			cap.material_override = InteractionLooks.accent_material(&"frozen_shore_snow")
			cap.position.y = top + 0.035
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(cap)
	if kind == WorldReader.BREAKABLE_EXPLOSIVE:
		light = OmniLight3D.new()
		light.name = "Fuse"
		light.light_color = Color("#FF3B2A")
		light.omni_range = 3.0
		light.light_energy = 2.5
		light.shadow_enabled = false
		light.position = Vector3(0.12, 1.25, 0)
		light.visible = false
		root.add_child(light)
	_fuse_lights.append(light)
	_lids.append(lid)


## The owner's explosive barrel, untinted (its red warns): the body, and the lid with its fuse as a node of its own
## (returned) that rattles while the fuse burns.
func _barrel_model(root: Node3D, model: Dictionary) -> Node3D:
	var meshes := ShopModels.parts(MODELS[WorldReader.BREAKABLE_EXPLOSIVE])
	var lid: Node3D = null
	for k in meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "Model" if k == 0 else "Lid"
		mi.mesh = meshes[k]
		mi.set_surface_override_material(0, model["material"])
		root.add_child(mi)
		if k > 0:
			lid = mi
	return lid


func _debris(at: Vector2, kind: int) -> void:
	var col := _look_mat("clay" if kind == WorldReader.BREAKABLE_URN else "wood")
	for k in 5:
		var chip := _box(self, Vector3(0.14, 0.1, 0.12), SimPlane.to_3d(at, 0.4), col)
		var ang := TAU * k / 5.0
		_fx.append([chip, 0.0, DEBRIS_S, 0, Vector3(cos(ang) * 1.6, 3.0, sin(ang) * 1.6)])


## One explosion for a barrel's blast: the packs' (PD-13) or, without them, the code's ball of fire; a flash of light
## with either.
func _blast(at: Vector2, radius: float) -> void:
	explosions += 1
	if pack_fx == null and is_inside_tree():
		pack_fx = GapPack.pack_of(get_parent())
	if pack_fx != null and pack_fx.has_id(BLAST_ID):
		pack_fx.spawn(BLAST_ID, SimPlane.to_3d(at, 0.1), radius * BLAST_PER_M)
		var flash := OmniLight3D.new()
		flash.name = "Flash"
		flash.light_color = FIRE
		flash.omni_range = radius * 3.0
		flash.light_energy = 4.0
		flash.position = SimPlane.to_3d(at, 0.6)
		add_child(flash)
		_fx.append([flash, 0.0, BLAST_S, 2, 0.0])
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(FIRE, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	var ball := MeshInstance3D.new()
	ball.name = "Blast"
	ball.mesh = sphere
	ball.material_override = m
	ball.position = SimPlane.to_3d(at, 0.6)
	ball.scale = Vector3.ONE * 0.2
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flash := OmniLight3D.new()
	flash.light_color = FIRE
	flash.omni_range = radius * 3.0
	flash.light_energy = 4.0
	ball.add_child(flash)
	add_child(ball)
	_fx.append([ball, 0.0, BLAST_S, 1, radius])


## How many effects (chips, blasts) are playing (tests read it).
func fx_count() -> int:
	return _fx.size()


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


## The biome's material for one container part (shared by every prop and chip of this floor).
func _look_mat(part: String) -> StandardMaterial3D:
	if _mats.has(part):
		return _mats[part]
	var c: Color
	match part:
		"clay_rim":
			c = InteractionLooks.color(biome, "clay").darkened(0.2)
		"stave":
			c = InteractionLooks.color(biome, "wood").darkened(0.1)
		"hoop":
			c = InteractionLooks.color(biome, "metal").lightened(0.06)
		_:
			c = InteractionLooks.color(biome, part)
	var m := _mat(c)
	_mats[part] = m
	return m


func _model(parent: Node3D, model: Dictionary, scale_by: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = model["mesh"]
	mi.set_surface_override_material(0, InteractionLooks.tinted(model["material"], biome))
	mi.scale = scale_by
	parent.add_child(mi)


func _cyl(parent: Node3D, top: float, bottom: float, h: float, pos: Vector3, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = 10
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node
