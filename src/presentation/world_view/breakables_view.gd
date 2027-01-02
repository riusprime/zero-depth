class_name BreakablesView
extends Node3D
## A cracked wall is one animated assembly of local dressed stone. A faint
## mineral seam catches the light up close. The room and its loot become
## visible at the sim's impact tick, independent of the debris animation.
## - Containers (`container_crate`, `container_urn`, `container_barrel`): broken, the piece goes and a few chips fly and
##   fade (DEBRIS_S).
## - Explosive barrels (`explosive_barrel`): a battered red barrel with a fuse cap; lit, a red light on it blinks faster
##   and faster until it blows (the `barrel_fuse` sound is AudioEvents'), and on the owner's barrel its lid and fuse
##   rattle on it; the blast is one of the packs' fire explosions the size of its reach (PD-13; the owner: one
##   exploding animation, never two), a code ball of fire only when the packs aren't there, with a flash of light
##   (BLAST_S), and `blasted` asks the camera for a thud. The owner's barrel keeps its own red (no biome tint).

const Masonry := preload("crack_relief.gd")
const PropRig := preload("prop_vat.gd")
const FALL_S := 0.62
const Fittings := preload("res://src/presentation/world_view/regional_fittings.gd")
const STONE := Color("#5A544C")
const WOOD := Color("#7A5634")
const RED := Color("#8E2B1E")
const FIRE := Color("#FF8A2A")
const WALL_H := StageView.EDGE_WALL_HEIGHT * 1.08
const SHINE_RADIUS_M := 5.6
const SHINE_FULL_M := 2.9
const SHINE_IN_S := 0.4
const SHINE_OUT_S := 0.8
const SHINE_ENERGY := 2.4
const SHINE_PULSE := 0.3  # +- share of the glow
const SHINE_PERIOD_S := 2.0
const SLAB_FADE := 0.7  # the slab's dither when the cutaway picks it (starting value)
const DEBRIS_S := 0.6
const BLAST_S := 0.35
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
## One draw for all stone, fractured edges and the recessed seam.
var stone: MultiMeshInstance3D
var fall := 0.0
var fuse_glow := PackedFloat32Array()
## The biome whose look is drawn, and its container materials (wood, clay, hoop, keg, band), made once.
var biome := &""
## The slab as a wall spec ([center, half, yaw, height]; empty with no cracked wall). WorldViewRoot puts it
## after StageView.wall_specs for the wall cutaway, and fade_slab gets the indices that picks.
var slab_spec: Array = []
var slab_index := -1
## How much of the light in the recessed seam shows now.
var shine := 0.0
## The pack effects the blasts play (WorldViewRoot's, found up the tree; tests may set it) and how many explosions
## this view has played (one per barrel: tests read it).
var pack_fx: PackFx = null
var explosions := 0
var _pulse := 0.0
var _throat: OmniLight3D
var _accent_biome := &""
var _mats := {}
var _reader: WorldReader
var _stage: StageView
var _room_light: OmniLight3D
var _fuse_lights: Array[OmniLight3D] = []
## Each prop's lid (the owner's explosive barrel), else null.
var _lids: Array[Node3D] = []
var _seen := PackedByteArray()
var _fx: Array = []
var _slab_faded := false
var _loading := true
var _slab_face := Vector2.ZERO


func setup(reader: WorldReader, stage: StageView, cover: Color) -> void:
	name = "Breakables"
	_reader = reader
	_stage = stage
	_accent_biome = InteractionLooks.of_stage(stage)
	biome = InteractionLooks.resolve(_accent_biome)
	if reader.has_cracked_wall():
		_build_wall(reader, cover)
	for i in reader.breakable_count():
		_build_prop(i, reader.breakable_kind(i), reader.breakable_pos(i))
	_seen.resize(reader.breakable_count())
	fuse_glow.resize(reader.breakable_count())
	for i in reader.breakable_count():
		_seen[i] = 1 if reader.breakable_broken(i) else 0
		props[i].visible = not reader.breakable_broken(i)
	sync(reader)
	_loading = false


func sync(reader: WorldReader) -> void:
	blasted = false
	if wall != null and reader.crack_broken() and not revealed:
		revealed = true
		wall.visible = false
		rubble.visible = true
		_room_light.visible = true
		if _stage != null:
			_stage.reveal_hidden(reader.crack_room())
		fall = 1.0 if ViewPrefs.reduced_motion or _loading else 0.001
		stone.transparency = 0.0
		_draw_wall()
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
	if wall == null or revealed or slab_index < 0:
		return
	var want := slab_index in indices
	if want == _slab_faded:
		return
	_slab_faded = want
	stone.transparency = SLAB_FADE if want else 0.0


func _draw_wall() -> void:
	var pulse := 1.0 + SHINE_PULSE * sin(_pulse * TAU / SHINE_PERIOD_S)
	var intensity := 0.065 + shine * pulse * SHINE_ENERGY
	if revealed:
		intensity = (
			(0.32 if ViewPrefs.reduced_motion else 2.45) * (1.0 - smoothstep(0.0, 0.31, fall))
		)
	_throat.light_energy = intensity * 0.48
	_throat.visible = intensity > 0.14
	PropRig.set_pose(stone, 0, Transform3D.IDENTITY, Vector4(fall, 0, 0, 0), intensity)


func _process(delta: float) -> void:
	if wall != null and not revealed:
		var hero := _reader.player_pos()
		var distance := hero.distance_to(_slab_face)
		var target := 0.0
		# A grazing path through the host room catches the seam. Adjacent rooms
		# cannot light it through a wall. Astral retains its longer-range signal.
		if distance < SHINE_RADIUS_M:
			if _reader.floor_room(_reader.crack_host()).has_point(hero) or _reader.crack_in_reach():
				target = 1.0 - smoothstep(SHINE_FULL_M, SHINE_RADIUS_M, distance)
		if target > 0.0 or shine > 0.0:
			shine = move_toward(
				shine, target, delta / (SHINE_IN_S if target > shine else SHINE_OUT_S)
			)
			if not ViewPrefs.reduced_motion:
				_pulse += delta
			_draw_wall()
	elif revealed and fall < 1.0:
		fall = 1.0 if ViewPrefs.reduced_motion else minf(1.0, fall + delta / FALL_S)
		_draw_wall()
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


func _build_wall(reader: WorldReader, cover: Color) -> void:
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
	# Measure from the visible face. Door depth varies by layout.
	_slab_face = SimPlane.to_sim(root.transform * Vector3(-0.5 * depth, 0, 0))
	var height := 1.5 if reader.heart_room() else WALL_H
	var base := cover.lightened(0.32) if cover != Color() else STONE
	if _accent_biome == &"starfall":
		base = Color("#A185AC")
	if _accent_biome == &"void":
		base = Color("#544573")
	stone = PropRig.draw_set(
		Masonry.KEY, Masonry.build.bind(base), 1, Masonry.BOUNDS, base.to_html()
	)
	stone.scale = Vector3(depth, height / 3.0, width / 3.0)
	root.add_child(stone)
	stone.multimesh.visible_instance_count = 1
	_throat = OmniLight3D.new()
	_throat.name = "MineralLight"
	_throat.position = Vector3(-depth * 0.54, height * 0.57, 0.016)
	_throat.omni_range = 1.34
	_throat.light_color = Masonry.SEAM
	_throat.shadow_enabled = false
	_throat.light_specular = 0.25
	wall = Node3D.new()
	wall.name = "Whole"
	root.add_child(wall)
	wall.add_child(_throat)
	_draw_wall()
	slab_spec = [
		reader.crack_door_center(),
		Vector2(depth * 0.5, width * 0.5),
		SimPlane.yaw_of(reader.crack_door_angle()),
		height
	]
	rubble = Node3D.new()
	rubble.name = "Broken"
	rubble.visible = false
	root.add_child(rubble)
	for side: int in [-1, 1]:
		var foot := Node3D.new()
		foot.position = Vector3(0.35, 0.0, side * width * 0.42)
		rubble.add_child(foot)
		InteractionLooks.add_accent(foot, _accent_biome, 0.22, 0.0)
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
