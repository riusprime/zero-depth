extends Node3D
## Character props and silhouettes. Render flashes and endpoints directly
## from the simulation. No contacts or targeting are decided by the meshes.

const Display := preload("workshop_display.gd")
const Decoy := preload("decoy.gd")
const Danger := preload("danger_shots.gd")
const Tailored := preload("res://src/presentation/world_view/tailored_avatar.gd")
const Cut := preload("mason_cut.gd")
const Rig := preload("machine_rig.gd")
const Painted := preload("painted_spirit.gd")
const Ram := preload("ram.gd")
const Beasts := preload("menagerie.gd")
const Bursts := preload("spirit_bursts.gd")
const Hunt := preload("hunt.gd")
const Parts := preload("workshop.gd")
const PART := Parts.Part
const Trial := preload("hero_world.gd")
const ICE := Color("#47E7FF")
const GOLD := Color("#FFB54A")
const WHITE := Color("#FFF1D1")
const MINT := Color("#65FFCF")
const PRISM_RAY := Color("#B249FF")
const STEEL := Color("#333346")

var audio: AudioDirector
var world: Trial
var _items: Array[Beasts] = []
var _cells: Array[Node3D] = []
var _guardian: Beasts
var _bursts: Bursts
var _forms := {}
var _species := Hunt.BASE
var _allies: Array[Beasts] = []
var _young: Array[Beasts] = []
var _orb_echoes: Array[MeshInstance3D] = []
var _elements: Array[Color] = []
var _skill_node: Node3D
var _echoes: Array[Beasts] = []
var _devices: Array[Rig] = []
var _panels: Array[Node3D] = []
var _shield_start := -1
var _shield_end := -1
var _battery: Node3D
var _display: Display
var _first_unseen := -1
var _pack_fx: PackFx
var _recent_blasts := {}
var _danger: Danger
var _line_mesh := ImmediateMesh.new()
# Optional on every platform. Keep the same mesh, colours, primitive order and tick.
var _drawing: Object
var _last_cast := -1
var _hero: PlayerAvatar
var _grounds: Array[RaisedGround] = []
var _forming_until := -1


func build(w: Trial, hero: PlayerAvatar, pose_now := true) -> void:
	world = w
	if ClassDB.class_exists(&"ZdEffects"):
		_drawing = ClassDB.instantiate(&"ZdEffects") as Object
	_first_unseen = w.tick
	if get_parent() is WorldViewRoot:
		_pack_fx = (get_parent() as WorldViewRoot).pack_fx
		_grounds = (get_parent() as WorldViewRoot).actors.grounds
		if w.boss_flow != null and w.boss_flow.arrive_left > 0:
			# Allow the spirits their first four simulation ticks to reach their flanks.
			_forming_until = w.tick + w.boss_flow.arrive_left + 4
			hide()
	_hero = hero
	_edge_light(hero)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var lines := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lines.material_override = mat
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lines.mesh = _line_mesh
	add_child(lines)
	for o in w.props:
		var wall := _part(self, SimPlane.to_3d(o.center))
		_box(wall, Vector3(0, 0.44, 0), Vector3(0.7, 0.88, 3.0), STEEL)
		_box(wall, Vector3(0, 0.9, 0), Vector3(0.76, 0.12, 3.05), Color("#76748B"))
		for side in [-1, 1]:
			_box(wall, Vector3(0, 0.95, side * 1.33), Vector3(0.78, 0.09, 0.087), GOLD, true)
	match w.mode:
		Trial.Kit.CRESCENT:
			if _drawing != null:
				for kind in Beasts.Models.FUR.size():
					if kind == Beasts.Kind.RAM or Painted.MODELS.has(kind):
						continue
					var prototype := Beasts.new()
					_forms[kind] = Beasts.Rig.bake(prototype, kind)
					prototype.free()
			_bursts = Bursts.new()
			add_child(_bursts)
			_species = w.hunt.form
			for i in 2:
				_items.append(_spirit(_species, i))
				_echoes.append(_spirit(Hunt.Host.SHADE, 4 + i))
			_skill_node = Decoy.new()
			add_child(_skill_node)
			_guardian = _spirit(Hunt.Host.SENTINEL, 2)
			_guardian.hide()
			_danger = Danger.new()
			add_child(_danger)
		Trial.Kit.WORKSHOP:
			_skill_node = _bulwark()
			for p in w.machine.cells:
				var socket := _part(self, SimPlane.to_3d(p, _ground_height(p)))
				var base := Cut.new()
				base.ward_disc(0.14, 0.371)
				base.finish(socket, "Socket")
				var cell := _part(socket, Vector3.UP * 0.67)
				_cell(cell)
				_cylinder(cell, -0.472, 0.193, 0.027, MINT, true)
				_cells.append(cell)
			_battery = _part(self)
			_battery.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
			_cell(_battery)
			_display = Display.new()
			add_child(_display)
			var floor_view := get_parent() as WorldViewRoot
			_display.build(floor_view.actors if floor_view else null)
	# A staged floor has its own first sync after every branch is in the tree.
	if pose_now:
		sync()


## A cool rim helps the cream and copper read against the warm Ruins light.
func _edge_light(hero: PlayerAvatar) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("#B9D8FF")
	light.light_energy = 1.65
	light.omni_range = 2.45
	hero.add_child(light)
	light.position = Vector3(0.91, 1.5, 0.86)


func _part(parent: Node3D, at := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node


func _shape(parent: Node3D, mesh: Mesh, at: Vector3, c: Color, glow: bool) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	parent.add_child(obj)
	obj.mesh = mesh
	obj.position = at
	var mat := AvatarBase.plain_material(c)
	if not glow and c != STEEL:
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 0.26
	if glow:
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 1.45
	obj.material_override = mat
	return obj


func _box(parent: Node3D, at: Vector3, size: Vector3, c: Color, glow := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _shape(parent, mesh, at, c, glow)


func _cylinder(parent: Node3D, y: float, r: float, h: float, c: Color, glow := false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.radial_segments = 8
	mesh.height = h
	_shape(parent, mesh, Vector3.UP * y, c, glow)


func _cell(parent: Node3D) -> void:
	var battery := Cut.new()
	battery.gem(Vector3.ZERO, Vector3(0.191, 0.326, 0.191), Cut.MINT, 0.77, 5)
	battery.orbit(Vector3.ZERO, Vector3.UP, 0.218, 0.044, Cut.GOLD, 0.19, 0, TAU, 5)
	for s: float in [-1, 1]:
		battery.key(Vector3.UP * 0.293 * s, 0.096, 0.084)
	battery.finish(parent, "Cell")


func _spirit(kind: int, index: int) -> Beasts:
	var pet: Beasts
	if kind == Beasts.Kind.RAM:
		pet = Ram.new()
	elif Painted.MODELS.has(kind):
		pet = Painted.new()
	else:
		pet = Beasts.new()
	add_child(pet)
	pet.build(kind, index, _forms, _drawing)
	return pet


func _bulwark() -> Node3D:
	var wall := _part(self)
	for i in range(-2, 3):
		var face := Cut.new()
		var h := 1.154 - 0.059 * absf(i)
		face.sweep(
			[Vector3.UP * 0.024, Vector3.UP * 0.139, Vector3.UP * (h - 0.135), Vector3.UP * h],
			[
				Vector2(0.094, 0.247),
				Vector2(0.129, 0.352),
				Vector2(0.127, 0.352),
				Vector2(0.099, 0.253)
			],
			Cut.PINE,
			0.06,
			8,
			Vector3.RIGHT
		)
		for j: float in [-1, 1]:
			var edge := Vector3(0, 0.145, j * 0.281)
			face.sweep(
				[edge, Vector3(0, h - 0.124, j * 0.305), Vector3(0, h, j * 0.226)],
				[0.066, 0.075, 0.059],
				Cut.GOLD
			)
			var pos := Vector3(0.124 * j, h * 0.507, 0)
			face.gem(pos, Vector3(0.036, 0.378, 0.224), GOLD, 0.19, 4)
			face.gem(
				pos + Vector3.RIGHT * (j * 0.031), Vector3(0.033, 0.29, 0.165), Cut.BASALT, 0.0, 4
			)
			face.mark(
				pos + Vector3(0.071 * j, -0.083, 0), Vector3.UP * 0.181, Vector3.BACK * 0.093, 0.036
			)
		face.sweep(
			[Vector3(0, h, -0.259), Vector3(0, h + 0.049, 0), Vector3(0, h, 0.259)],
			[0.077, 0.113, 0.077],
			Cut.BONE
		)
		face.sweep(
			[Vector3(0, h + 0.062, -0.256), Vector3(0, h + 0.159, 0), Vector3(0, h + 0.062, 0.256)],
			[0.025, 0.033, 0.025],
			MINT,
			1.43
		)
		_panels.append(face.finish(wall, "Shield%d" % (i + 2), Vector3(0, 0, i * 0.681)))
	return wall


func _shadow(at: Vector2, radius: float, ground := 0.0) -> void:
	if _drawing != null:
		_drawing.shadow(_line_mesh, at, radius, ground)
		return
	const SHADE := Color(0.015, 0.019, 0.057, 0.51)
	var c := SimPlane.to_3d(at, ground + 0.042)
	for i in 14:
		_line_mesh.surface_set_color(SHADE)
		_line_mesh.surface_add_vertex(c)
		_line_mesh.surface_set_color(Color(SHADE, 0))
		for k in [i, i + 1]:
			_line_mesh.surface_add_vertex(
				c + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 14.0) * radius
			)


func _ground_height(at: Vector2) -> float:
	var point := SimPlane.to_3d(at)
	for surface in _grounds:
		point.y = maxf(point.y, surface.height_at(point))
	return point.y


func _skill_view() -> void:
	if _skill_node == null:
		return
	var skill := world.skill
	_skill_node.visible = skill.active(world.tick)
	if not _skill_node.visible:
		return
	var p := skill.at
	var remain := skill.until - world.tick
	if world.mode == Trial.Kit.CRESCENT:
		_skill_node.position = SimPlane.to_3d(p)
		var ground := _ground_height(p)
		(_skill_node as Decoy).pose(world.tick, skill.swapped, ground)
		var tint := Color("#D1AEFF")
		_ring(p, 0.85, tint, 0.075, ground + 0.059)
		_ring(p, 0.85 + 1.6 * remain / skill.LURE, Color(tint, 0.6), 0.047, ground + 0.059)
		if not skill.swapped:
			var lift := maxf(ground, _ground_height(world.player_pos()))
			_beam(world.player_pos(), p, 0.044, Color(tint, 0.75), lift + 0.21)
	else:
		_skill_node.position = SimPlane.to_3d(p)
		_skill_node.rotation.y = SimPlane.yaw_of(skill.facing)
		if _shield_end != skill.until:
			_shield_start = world.tick
			_shield_end = skill.until
		for i in _panels.size():
			var age := world.tick - _shield_start
			var emerge := (
				1.0
				if ViewPrefs.reduced_motion or skill.launched
				else smoothstep(0, 10, age - abs(i - 2) * 1.5)
			)
			_panels[i].scale.y = 0.16 + 0.84 * emerge
			_panels[i].rotation.z = (
				-0.16 if skill.launched and not ViewPrefs.reduced_motion else 0.0
			)
		var dir := Kin.dir(skill.facing)
		var side := dir.orthogonal() * skill.WIDTH
		_strip(p - side, p + side, 0.52, Color(MINT, 0.34))
		if not skill.launched:
			for i in 3:
				var a := p + dir * (0.62 + 0.5 * i)
				for s in [-1, 1]:
					_strip(a + dir * 0.32, a + side * 0.2 * s, 0.1, Color(GOLD, 0.84))


func sync() -> void:
	if _forming_until >= 0:
		(get_parent() as WorldViewRoot).transit.pose_companions(self, world.player_pos())
		if not visible:
			return
		if world.tick >= _forming_until:
			_forming_until = -1
	_line_mesh.clear_surfaces()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# The two permanent spirits stay visible throughout the Crescent kit. Toggling
	# their visibility every sync dirtied every mesh in both joint hierarchies.
	if world.mode != Trial.Kit.CRESCENT:
		for item in _items:
			item.hide()
	if _hero is Tailored:
		var pulse := world.cast_tick >= 0 and world.cast_tick != _last_cast
		var throw_angle := -1
		if pulse and world.machine.tool.get("start", -1) == world.cast_tick:
			throw_angle = world.machine.tool.get("facing", -1)
		(_hero as Tailored).command(world.attacking(), pulse, world.hunt.returning > 0, throw_angle)
		_last_cast = world.cast_tick
	_elements.clear()
	if world.campaign:
		var elements := Modifiers.bolt(world).elements
		if ElementLooks.first(elements) != &"":
			_elements = ElementLooks.pair(elements)
	var p := world.player_pos()
	if world.mode == Trial.Kit.WORKSHOP:
		_ring(p, 0.62, Color(ICE, 0.65), 0.032)
	match world.mode:
		Trial.Kit.CRESCENT:
			_bursts.begin(world.tick)
			_hunter_view()
		Trial.Kit.WORKSHOP:
			_workshop_view()
	_skill_view()
	for fx in world.flashes:
		var age: float = world.tick - fx.at
		var span := 24.0 if fx.style in [&"guardian", &"recall"] else 13.0
		if fx.style == &"plate_repair":
			span = 28.0
		if fx.style == &"magnet":
			span = fx.get("span", Parts.PULL_TICKS)
		if age >= span:
			continue
		var t := age / span
		if _bursts and fx.style in [&"bite", &"ward", &"guardian", &"recall", &"echo"]:
			_bursts.hit(fx, SimPlane.to_3d(fx.pos, _ground_height(fx.pos)), t, _pack_fx)
			continue
		var glow := GOLD if fx.style == &"press" else ICE
		match fx.style:
			&"magnet":
				glow = Color("#D399FF")
			&"shatter":
				glow = Color("#B4BEFF")
			&"echo":
				glow = Color("#FFF586")
			&"impact", &"scrap":
				glow = Color("#FF6E40")
			&"charge", &"wire", &"arc":
				glow = MINT
		if fx.style in [&"mortar", &"mortar_echo", &"drone_blast"]:
			if _pack_fx == null or fx.style == &"mortar_echo":
				_shell_sparks(fx.pos, t, fx.style == &"mortar_echo")
			continue
		if fx.style == &"plate_repair":
			_repair_flash(fx.pos, t)
			continue
		if fx.style == &"plate_hit":
			var y := _ground_height(fx.pos) + 0.36
			_ring(fx.pos, 0.6 + 0.27 * t, Color("#FF6B44", 1.0 - t), 0.11, y)
			continue
		if fx.style == &"machine_break":
			continue
		if fx.style == &"elements":
			_halo(fx.pos, 0.28 + t * fx.r, 1.0 - t, 0.54)
			continue
		if fx.style == &"swap":
			_beam(fx.pos, fx.end, 0.45 * (1 - t), Color("#D1AEFF"), 0.84)
		elif fx.style in [&"rivet", &"sentry_shot"]:
			_beam(fx.pos, fx.end, 0.08 * (1 - t), Color(GOLD, 1 - t), 0.77)
		elif fx.style in [&"arc", &"wire", &"drive"]:
			_beam(fx.pos, fx.end, fx.r * (1 - t), Color(glow, 1 - t), 0.62)
		elif fx.style == &"magnet":
			var width: float = (
				fx.r * (0.5 if ViewPrefs.reduced_motion else 1.0 - smoothstep(0, 1, t))
			)
			var tint := Color(glow, 0.65 * (1.0 - t * t))
			if fx.get("lane", false):
				var side: Vector2 = (fx.end - fx.pos).orthogonal().normalized() * width * 0.5
				_strip(fx.pos + side, fx.end + side, 0.054, tint, 0.12)
				_strip(fx.pos - side, fx.end - side, 0.054, tint, 0.12)
			else:
				_ring(fx.pos, width, tint, 0.054)
		elif fx.get("lane", false):
			_lane(fx.pos, fx.end, fx.r, Color(glow, 0.25 * (1 - t)), 0.08)
			_beam(fx.pos, fx.end, 0.08, Color(glow, 1 - t), 0.22)
		else:
			_ring(
				fx.pos,
				fx.r * (1.0 - (1 - t) * (1 - t)),
				Color(glow, 1.0 - t),
				0.08 + 0.11 * (1 - t)
			)
	_line_mesh.surface_end()


func _halo(at: Vector2, radius: float, alpha := 0.9, height := 0.16) -> void:
	if _elements.is_empty():
		return
	var phase := 0.0 if ViewPrefs.reduced_motion else world.tick * 0.036
	if _drawing != null:
		_drawing.halo(
			_line_mesh,
			at,
			radius,
			phase,
			Color(_elements[0], alpha),
			Color(_elements[1], alpha),
			height
		)
		return
	var first := at + Vector2.from_angle(phase) * radius
	for i in 20:
		var second := at + Vector2.from_angle(phase + (i + 1) * TAU / 20.0) * radius
		_strip(first, second, 0.095, Color(_elements[i / 10], alpha), height)
		first = second


func _host_view(hunt: Hunt) -> void:
	if _species != hunt.form:
		_species = hunt.form
		for i in 2:
			_items[i].hide()
			_items[i].queue_free()
			_items[i] = _spirit(_species, i)
	while _allies.size() > hunt.host.size():
		var old: Beasts = _allies.pop_back()
		old.hide()
		old.queue_free()
	for k in hunt.host.size():
		var ally := hunt.host[k]
		if k == _allies.size():
			_allies.append(null)
		var pet := _allies[k]
		if not pet or pet.kind != ally.kind:
			if pet:
				pet.hide()
				pet.queue_free()
			pet = _spirit(ally.kind, 6 + k)
			_allies[k] = pet
		if ally.kind == Hunt.Host.SENTINEL:
			(pet as Painted).windup(ally.next - world.tick, world.tick - ally.hit)
		pet.pose(ally.pos, ally.face, world.tick, ally.hit, 0.62, 0.0, _ground_height(ally.pos))
		_shadow(ally.pos, 0.45, pet.position.y)
	_guardian.visible = hunt.guard_until > world.tick
	if _guardian.visible:
		var left := hunt.guard_next - world.tick
		(_guardian as Painted).windup(left, Stats.period(world, 54) - left)
		_guardian.pose(
			hunt.guard_pos,
			hunt.guard_face,
			world.tick,
			hunt.guard_next - Stats.period(world, 54),
			1.48,
			0.0,
			_ground_height(hunt.guard_pos)
		)
		_shadow(hunt.guard_pos, 1.09, _guardian.position.y)
		# The guardian carries its own lit crest. Only its actual strike gets a wave.


func _brood_view(hunt: Hunt) -> void:
	for i in range(hunt.brood.size(), _young.size()):
		_young[i].hide()
	for lane in 2:
		var idx := Hunt.Swarm.prey(world, hunt, lane)
		if idx > 0:
			var at := world.actors.pos(idx)
			var r := world.actors.radius[idx] + 0.22
			var crimson := Color("#FF5982")
			_ring(at, r, crimson, 0.07, 0.14)
			for side in [-1, 1]:
				_strip(
					at + Vector2(side * 0.17, -r - 0.29), at + Vector2(0, -r), 0.085, crimson, 0.22
				)
	for i in hunt.brood.size():
		var child := hunt.brood[i]
		if child.until <= world.tick:
			if i < _young.size():
				_young[i].hide()
			continue
		while i >= _young.size():
			var sibling := _spirit(Hunt.Host.SPIDER, 16 + _young.size())
			sibling.visible = _young.size() == i
			_young.append(sibling)
		_young[i].show()
		_young[i].pose(
			child.pos, child.face, world.tick, child.hit, 0.51, 0.0, _ground_height(child.pos)
		)
		_shadow(child.pos, 0.35, _young[i].position.y)
		if hunt.form == Hunt.Form.MOONWHEEL and hunt.returning == 0:
			_ring(child.anchor, child.orbit, Color(MINT, 0.29), 0.045)


func _hunter_view() -> void:
	var hunt := world.hunt
	_danger.sync(world)
	_host_view(hunt)
	_brood_view(hunt)
	for pool in hunt.embers:
		var fade: float = minf(1.0, (pool.end - world.tick) / 22.0)
		var pink := Color("#FFAACE")
		_ring(pool.pos, 0.62, Color(pink, fade * 0.70), 0.05)
		_ring(pool.pos, 0.33, Color(pink, fade * 0.27), 0.44)
	if hunt.form == Hunt.Form.MOONWHEEL:
		_ring(hunt.centre, hunt.orbit_radius(world), Color(ICE, 0.30), 0.05)
	if hunt.form == Hunt.Form.STAMPEDE and hunt.flight == 0:
		var p := world.player_pos()
		# The player already has a team ring. Extend it with a single centre line.
		var end := world.clip_path(p, p + Kin.dir(world.aim_angle) * hunt.order_reach(), 0.14)
		var hue := Color(ThemePalette.color(&"player_core"), 0.78)
		if end.distance_squared_to(p) > 0.55 * 0.55:
			_strip(p.move_toward(end, 0.55), end, 0.039, hue, _ground_height(p) + 0.061)
	for line in hunt.lines:
		var color := GOLD if line.tether else MINT
		if line.echo:
			color = Color("#B098FF")
		_beam(line.a, line.b, 0.065 if line.echo else 0.105, color, 0.6 if line.echo else 0.82)
	for orb in hunt.lanterns:
		var glow := Color("#B098FF") if orb.echo else Color("#FFA06B")
		_beam(orb.origin, orb.at, 0.053, Color(glow, 0.64), 0.77)
		_ring(orb.at, 0.13, glow, 0.19, 0.78)
		_ring(orb.at, 0.09, WHITE, 0.1, 0.8)
	var ghost := not hunt.past.is_empty() and bool(hunt.past.live)
	for i in 2:
		var echo := _echoes[i]
		echo.visible = ghost
		if ghost:
			echo.pose(
				hunt.past.a if i == 0 else hunt.past.b, world.aim_angle, world.tick, -100, 0.65
			)
	for i in 2:
		var s := hunt.pair[i]
		var pet := _items[i]
		pet.show()
		var idx := world.actors.index_of(s.target) if s.target >= 0 else -1
		var face := world.aim_angle
		if idx > 0:
			face = Kin.angle_of(world.actors.pos(idx) - s.pos)
		var leap := sin(PI * hunt.returning / Hunt.RETURN) * 0.46
		var at := s.pos
		if _forming_until >= 0:
			at = world.player_pos() + Vector2(0.61, 0.61) * (1.0 if i == 0 else -1.0)
		if hunt.form == Hunt.Form.WARDENS:
			var left := s.next_bite - world.tick
			var distance := s.pos.distance_to(s.anchor)
			var since := roundi((s.ripple - 0.19) / 0.18) if s.ripple > 0 else 100
			(pet as Painted).windup(left if s.posted else -1, since, distance if s.posted else 0.0)
		elif hunt.form == Hunt.Form.AMBUSH:
			(pet as Painted).crouch = hunt.pouncing
			if hunt.closing:
				var progress := clampf(s.pos.distance_to(hunt.centre) / 2.85, 0, 1)
				leap = 0.36 * sin(PI * progress)
		pet.pose(at, face, world.tick, s.hit, 0.89 + 0.073 * s.charge, leap, _ground_height(at))
		_shadow(at, 0.669, pet.position.y)
		_halo(at, 0.51, 0.9, pet.position.y + 0.16)
		if hunt.returning > 0:
			var back := s.pos.move_toward(s.homeward, 1.35)
			_beam(back, s.pos, 0.124, Color(MINT, 0.56), 0.39 + leap)
		if s.posted and hunt.form == Hunt.Form.WARDENS:
			if not s.pos.is_equal_approx(s.anchor):
				_ring(s.anchor, 0.65, WHITE, 0.055, _ground_height(s.anchor) + 0.06)
			if s.ripple > 0:
				_bursts.front(pet.position, s.ripple, Bursts.ICE if i == 0 else Bursts.MOON)
		if hunt.pouncing or hunt.closing:
			_beam(s.pos, hunt.centre, 0.12, Color(MINT, 0.7), 0.58)
			_ring(hunt.centre, 2.1, Color(MINT, 0.45), 0.06)
		if idx > 0:
			var target := world.actors.pos(idx)
			_ring(target, world.actors.radius[idx] + 0.12 + i * 0.14, ICE, 0.045)
		for j in s.charge:
			var pip := s.pos + Vector2(1, -1) * (j - 1) * 0.14
			_ring(pip, 0.06, MINT, 0.095, 1.41)
	var prey := world.actors.index_of(hunt.aimed) if hunt.aimed >= 0 else -1
	if prey > 0:
		_ring(world.actors.pos(prey), world.actors.radius[prey] + 0.4, WHITE, 0.052)
	if hunt.bank() > 0:
		var radius := Stats.area(world, 3.65 if hunt.bank() == 6 else 2.0 + hunt.bank() * 0.16)
		_ring(world.player_pos(), radius, Color(MINT, 0.32 if hunt.bank() == 6 else 0.14), 0.038)


func _orb_view(i: int, unit: WorkshopDevice, radius: float) -> void:
	var y := _ground_height(unit.finish)
	var orb := _devices[i].carrier
	orb.position.y += (y - _devices[i].position.y) / _devices[i].scale.y
	_shadow(unit.finish, 0.54 * radius, y)
	var length := unit.pos.distance_to(unit.end)
	var n := maxi(2, ceili(length / 0.74))
	var last := unit.pos
	var line := unit.pos.direction_to(unit.end)
	for k in range(1, n + 1):
		var point := unit.pos.lerp(unit.end, float(k) / n)
		var floor_y := _ground_height(last.lerp(point, 0.5))
		_strip(last, point, 0.129, Color(Cut.PINE, 0.78), floor_y + 0.061)
		_strip(last, point, 0.043, Color(MINT, 0.88), floor_y + 0.071)
		if k < n and point.distance_to(unit.pos) > 0.5:
			_lozenge(point, line, 0.109, Cut.GOLD, floor_y + 0.081)
		last = point
	var tip_y := _ground_height(unit.end)
	_lozenge(unit.end, line, 0.237, Cut.GOLD, tip_y + 0.09)
	_ring(unit.end, 0.292, MINT, 0.042, tip_y + 0.075)
	if not ViewPrefs.reduced_motion:
		# At a Junction follow the new route rather than the anchor's original line.
		var path := unit
		if unit.rail != Vector2.INF:
			for device in world.machine.devices:
				if device.pos == unit.rail:
					path = device
					break
		var behind := path.pos if unit.direction > 0 else path.end
		var dir := unit.finish.direction_to(behind)
		for j in 3:
			var width := (0.117 - 0.027 * j) * radius
			var d := (0.56 + 0.303 * j) * radius
			if unit.finish.distance_to(behind) > d:
				_lozenge(unit.finish + dir * d, dir, width, Color(MINT, 0.89 - 0.24 * j), y + 0.36)
	if not unit.preview.is_empty():
		var at: Vector2 = unit.preview.at
		var d: Vector2 = at.direction_to(unit.preview.to)
		var tip := at + d * 0.77
		var high := _ground_height(at) + 0.19
		_strip(at, tip, 0.095, MINT, high)
		for side in [-1, 1]:
			_strip(tip, tip - d * 0.32 + d.orthogonal() * 0.22 * side, 0.115, MINT, high)
	if unit.split.is_empty():
		return
	while _orb_echoes.size() <= i:
		var echo := MeshInstance3D.new()
		add_child(echo)
		_orb_echoes.append(echo)
	var copy := _orb_echoes[i]
	var source := orb as MeshInstance3D
	copy.mesh = source.mesh
	copy.material_override = source.material_override
	var split_y := _ground_height(unit.split.pos)
	copy.position = SimPlane.to_3d(unit.split.pos, split_y + 0.38)
	copy.rotation.y = 0.0 if ViewPrefs.reduced_motion else -world.tick * 0.149
	copy.scale = Vector3.ONE * radius * 0.63
	copy.show()
	_shadow(unit.split.pos, radius * 0.38, split_y)
	_ring(unit.split.pos, radius * 0.63, MINT, 0.05, split_y + 0.17)


func _lozenge(p: Vector2, axis: Vector2, size: float, color: Color, height: float) -> void:
	var across := axis.orthogonal() * size * 0.72
	var d := axis * size
	_line_mesh.surface_set_color(color)
	for point: Vector2 in [p + d, p + across, p - across, p - d, p + across, p - across]:
		_line_mesh.surface_add_vertex(SimPlane.to_3d(point, height))


func _workshop_view() -> void:
	for echo in _orb_echoes:
		echo.hide()
	var m := world.machine
	var mods := m.upgrades
	while _devices.size() > m.devices.size():
		var old: Rig = _devices.pop_back()
		old.hide()
		old.queue_free()
	for patch in mods.patches:
		_ring(patch.pos, 0.86, Color(ICE, 0.66), 0.085)
		_ring(patch.pos, 0.42, Color(ICE, 0.21), 0.75)
	for id in mods.chilled:
		var idx := world.actors.index_of(id)
		if idx > 0:
			_ring(world.actors.pos(idx), world.actors.radius[idx] + 0.12, ICE, 0.07)
	_display.sync(self, _battery)
	_one_shots()
	for i in _cells.size():
		_cells[i].visible = m.refill[i] <= world.tick
		_cells[i].rotation.y = 0.0 if ViewPrefs.reduced_motion else world.tick * 0.035
		if _cells[i].visible:
			_ring(m.cells[i], 0.54, ICE, 0.055, _ground_height(m.cells[i]) + 0.06)
	for i in m.devices.size():
		var unit := m.devices[i]
		if i == _devices.size():
			_devices.append(null)
		if not _devices[i] or _devices[i].form != m.form:
			if _devices[i]:
				_devices[i].hide()
				_devices[i].queue_free()
			var rig := Rig.new()
			add_child(rig)
			rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
			rig.build(m.form)
			_devices[i] = rig
		var fresh := not _devices[i].tracks(unit)
		var base_y := _ground_height(unit.pos)
		var landing_y := base_y
		if m.form == Parts.Form.MORTAR and unit.landing >= world.tick:
			landing_y = _ground_height(unit.finish)
			_mortar_sight(unit.finish, landing_y, unit.landing - world.tick)
		_devices[i].pose(unit, world.tick, mods.radius(world), landing_y - base_y)
		_devices[i].position.y = base_y
		_shadow(unit.pos, 0.745, base_y)
		_armor(unit)
		_halo(unit.finish if m.form == Parts.Form.SAW else unit.pos, 0.56)
		if unit.surge_until > world.tick:
			_ring(unit.pos, 0.76, Color(GOLD, 0.80), 0.09, 0.24)
		if m.form == Parts.Form.MINE:
			_ring(unit.pos, 1.48, Color("#FF6454") if unit.armed else STEEL, 0.065)
		if m.form == Parts.Form.SAW:
			_orb_view(i, unit, mods.radius(world))
		if fresh and is_inside_tree():
			_devices[i].reset_physics_interpolation()
		if m.form == Parts.Form.PRISM:
			if unit.active and not Heat.stalled(world):
				_lane(unit.pos, unit.finish, 2 * mods.radius(world), Color(PRISM_RAY, 0.25), 0.18)
				_beam(unit.pos, unit.finish, 0.174, PRISM_RAY, 0.8)
				_ring(unit.finish, mods.radius(world), PRISM_RAY, 0.075)
		var col := ICE if unit.powered else GOLD
		if unit.charged_until > world.tick:
			col = MINT
			_ring(unit.pos, 0.68, MINT, 0.065, 1.08)
		if PART.RELAY in mods.parts and unit.live(world.tick):
			var idx := Parts.link(world, m.devices, unit)
			if idx >= 0:
				var to := m.devices[idx].pos
				_beam(unit.pos, to, 0.045, MINT, 0.61)
				_lane(unit.pos, to, 1.1, Color(MINT, 0.11))
		var at := unit.finish if m.form == Parts.Form.SAW else unit.pos
		var disc := m.form not in [Parts.Form.PRISM, Parts.Form.MORTAR]
		if PART.HYDRAULICS in mods.parts and disc:
			_ring(at, mods.core(world), Color("#FF915B"), 0.036)
		if unit.echo_at > world.tick:
			_ring(unit.pos, 0.78, Color("#FFF188"), 0.055, 0.28)
		if m.form == Parts.BASE:
			if m.nearby == i:
				_ring(at, 6.0, Color(col, 0.27), 0.045)
		elif disc:
			_ring(at, mods.radius(world), Color(col, 0.58), 0.045, _ground_height(at) + 0.061)
		if unit.powered:
			var height := _ground_height(unit.pos)
			var t := 0.0 if ViewPrefs.reduced_motion else fmod(world.tick / 63.0, 1.0)
			_ring(unit.pos, 0.57, ICE, 0.067, height + 0.17)
			_ring(unit.pos, 0.51, Color(ICE, 1.0 - t), 0.036, height + 0.24 + t * 0.87)
		if m.nearby == i:
			_ring(unit.pos, 0.81, WHITE, 0.065)
	_ring(m.target, 0.51, GOLD if m.charges > 0 else STEEL, 0.063)
	if m.drawing:
		_strip(m.anchor, m.target, 0.15, GOLD)
		_ring(m.anchor, 0.48, WHITE, 0.055)
	elif m.form == Parts.Form.PRESS:
		_ring(m.target, mods.radius(world), Color(GOLD, 0.19), 0.025)


## One small X at the committed target. The arms close as the round descends.
func _mortar_sight(at: Vector2, height: float, left: int) -> void:
	var progress := 0.0 if ViewPrefs.reduced_motion else 1.0 - smoothstep(0, Rig.SHELL_FLIGHT, left)
	var radius := lerpf(0.52, 0.33, progress)
	var tint := GOLD.lerp(WHITE, progress)
	var y := height + 0.08
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		var arm: Vector2 = axis * radius
		_strip(at - arm * 1.11, at + arm * 1.11, 0.143, Color("#261726"), y)
		_strip(at - arm, at + arm, 0.076, tint, y + 0.012)


## A smaller, distinct glint for Aftershock, also used without the effects pack.
func _shell_sparks(at: Vector2, t: float, echo: bool) -> void:
	var y := _ground_height(at) + 0.18
	var r := (0.32 if echo else 0.65) * (1.0 - (1.0 - t) * (1.0 - t))
	var tint := Color(WHITE if echo else GOLD, 1.0 - t)
	for k in 6:
		var ray := Vector2.from_angle(k * TAU / 6.0 + 0.2)
		_strip(at + ray * r, at + ray * (r + 0.21), 0.086 * (1.0 - t), tint, y)


## Three gold tabs report integrity at the base, clear of the moving orb
## or a mortar's landing point. Healthy machines leave the field clear.
func _armor(unit: WorkshopDevice) -> void:
	if unit.plates == WorkshopDevice.PLATES:
		return
	var z := _ground_height(unit.pos) + 1.43
	var right := Vector2(1, 1).normalized()
	var color := Color("#FF6B44") if unit.plates == 1 else GOLD
	if unit.plates == 1 and not ViewPrefs.reduced_motion:
		color = color.lerp(WHITE, 0.21 + 0.2 * sin(world.tick * 0.16))
	var half := right * 0.46
	_strip(unit.pos - half, unit.pos + half, 0.21, Color("#1C1227"), z)
	for k in WorkshopDevice.PLATES:
		var mid := unit.pos + right * (k - 1) * 0.29
		var col := color if k < unit.plates else Color("#675663")
		_strip(mid - right * 0.12, mid + right * 0.12, 0.115, col, z + 0.01)


func _repair_flash(pos: Vector2, t: float) -> void:
	var z := _ground_height(pos) + 1.44
	if not ViewPrefs.reduced_motion:
		z += t * 0.44
	var right := Vector2(1, 1).normalized()
	var col := Color(MINT, 1.0 - t * t)
	_strip(pos - right * 0.19, pos + right * 0.19, 0.13, col, z)
	_strip(pos - right * 0.054, pos + right * 0.054, 0.64, col, z)
	_ring(pos, 0.65, col, 0.052, z - 1.16)


## A fine core within a translucent falloff. Keep the centre line straight
## to show the true contact path. The travelling glint stays inside it.
func _beam(a: Vector2, b: Vector2, width: float, col: Color, y: float) -> void:
	if _drawing != null:
		var glint := -1.0
		if not ViewPrefs.reduced_motion and ViewPrefs.effects_density == "high":
			glint = fmod(world.tick / 32.0, 1.0)
		_drawing.beam(_line_mesh, a, b, width, col, y, WHITE, glint)
		return
	var side := (b - a).orthogonal().normalized() * width
	var bright := Color(col.lerp(WHITE, 0.65), col.a)
	for s: float in [-1, 1]:
		var edge := side * s * 1.48
		var inner := side * s * 0.36
		_line_mesh.surface_set_color(Color(col, col.a * 0.78))
		_line_mesh.surface_add_vertex(SimPlane.to_3d(a + inner, y))
		_line_mesh.surface_add_vertex(SimPlane.to_3d(b + inner, y))
		_line_mesh.surface_set_color(Color(col, 0.0))
		_line_mesh.surface_add_vertex(SimPlane.to_3d(b + edge, y))
		_line_mesh.surface_add_vertex(SimPlane.to_3d(b + edge, y))
		_line_mesh.surface_add_vertex(SimPlane.to_3d(a + edge, y))
		_line_mesh.surface_set_color(Color(col, col.a * 0.78))
		_line_mesh.surface_add_vertex(SimPlane.to_3d(a + inner, y))
	_strip(a, b, width * 0.72, bright, y)
	if not ViewPrefs.reduced_motion and ViewPrefs.effects_density == "high":
		var t := fmod(world.tick / 32.0, 1.0)
		var center := a.lerp(b, t)
		var flare := side * sin(PI * t)
		_line_mesh.surface_set_color(Color(WHITE, col.a))
		for v: Vector2 in [
			a.lerp(b, maxf(0, t - 0.18)),
			center + flare,
			center - flare,
			center - flare,
			center + flare,
			a.lerp(b, minf(1, t + 0.07))
		]:
			_line_mesh.surface_add_vertex(SimPlane.to_3d(v, y + 0.01))


## Distance to a segment gives a capsule in Workshop._targets. Fade to
## that exact radius, including the half-circles beyond both endpoints.
func _lane(a: Vector2, b: Vector2, width: float, col: Color, y := 0.057) -> void:
	if _drawing != null:
		_drawing.lane(_line_mesh, a, b, width, col, y)
		return
	var dir := (b - a).normalized()
	if dir.is_zero_approx():
		return
	var edge := dir.orthogonal() * width * 0.5
	var ca := SimPlane.to_3d(a, y)
	var cb := SimPlane.to_3d(b, y)
	var clear := Color(col, 0)
	for s: float in [-1, 1]:
		var start := ca if s < 0 else cb
		var cross := SimPlane.to_3d(edge * s)
		_line_mesh.surface_set_color(col)
		_line_mesh.surface_add_vertex(ca)
		_line_mesh.surface_add_vertex(cb)
		_line_mesh.surface_set_color(clear)
		_line_mesh.surface_add_vertex(cb + cross)
		_line_mesh.surface_add_vertex(cb + cross)
		_line_mesh.surface_add_vertex(ca + cross)
		_line_mesh.surface_set_color(col)
		_line_mesh.surface_add_vertex(ca)
		var prev := start + cross
		for i in range(1, 13):
			var next := start + cross.rotated(Vector3.UP, i * PI / 12.0)
			_line_mesh.surface_set_color(col)
			_line_mesh.surface_add_vertex(start)
			_line_mesh.surface_set_color(clear)
			_line_mesh.surface_add_vertex(prev)
			_line_mesh.surface_add_vertex(next)
			prev = next


func _strip(a: Vector2, b: Vector2, width: float, col: Color, y := 0.057) -> void:
	if _drawing != null:
		_drawing.strip(_line_mesh, a, b, width, col, y)
		return
	var n := (b - a).orthogonal().normalized() * width * 0.5
	_line_mesh.surface_set_color(col)
	for v: Vector2 in [a + n, a - n, b + n, b + n, a - n, b - n]:
		_line_mesh.surface_add_vertex(SimPlane.to_3d(v, y))


## Shared radial edges keep tiny orbs solid and the widest ranges round.
func _ring(c: Vector2, r: float, col: Color, width: float, y := 0.059) -> void:
	if _drawing != null:
		_drawing.ring(_line_mesh, c, r, col, width, y)
		return
	if r <= 0.0 or width <= 0.0:
		return
	var segments := clampi(ceili(32.0 * sqrt(r)), 16, 96)
	var outer := r + width * 0.5
	var inner := maxf(0.0, r - width * 0.5)
	var at := SimPlane.to_3d(c, y)
	var a := at + Vector3.RIGHT * inner
	var b := at + Vector3.RIGHT * outer
	_line_mesh.surface_set_color(col)
	for i in range(1, segments + 1):
		var dir := SimPlane.to_3d(Vector2.from_angle(i * TAU / segments))
		var p := at + dir * inner
		var q := at + dir * outer
		_line_mesh.surface_add_vertex(a)
		_line_mesh.surface_add_vertex(b)
		_line_mesh.surface_add_vertex(q)
		if inner > 0.0:
			_line_mesh.surface_add_vertex(a)
			_line_mesh.surface_add_vertex(q)
			_line_mesh.surface_add_vertex(p)
		a = p
		b = q


## Shared by shells and bomb drones. Only merge nearly simultaneous visuals
## at the same spot. Damage and on-hit effects remain per shell.
func _shell_blast(at: Vector2, tick: int, size: float) -> void:
	for spot: Vector2 in _recent_blasts.keys():
		if tick - _recent_blasts[spot] > 4:
			_recent_blasts.erase(spot)
		elif spot.distance_squared_to(at) < 0.36:
			return
	_recent_blasts[at] = tick
	if _pack_fx != null:
		var site := SimPlane.to_3d(at, _ground_height(at) + 0.12)
		var k := 0.78 if ViewPrefs.reduced_motion else 1.0
		_pack_fx.spawn(&"explosion_fire_c", site, size * k, {}, -1.0, 2.8, ["Smoke"])
	if audio:
		audio.play(&"mine_blast", at, 1.06, -4.0 if size > 0.5 else -8.0)


func _one_shots() -> void:
	if world.tick == _first_unseen:
		return
	for fx in world.flashes:
		if fx.at < _first_unseen:
			continue
		if fx.style in [&"mortar", &"drone_blast"]:
			_shell_blast(fx.pos, fx.at, 0.62 if fx.style == &"mortar" else 0.42)
			continue
		if not audio:
			continue
		match fx.style:
			&"sentry_shot":
				audio.play(&"sentry_fire", fx.pos)
			&"plate_hit":
				audio.play(&"armor_hit", fx.pos, 0.9, -5.0)
			&"machine_break":
				audio.play(&"container_break", fx.pos, 0.79)
			&"plate_repair":
				audio.play(&"guard_block", fx.pos, 1.24, -6.0)
			&"launch":
				audio.play(&"bomb_lob", fx.pos)
			&"detonate":
				audio.play(&"bomb_blast", fx.pos, 0.88)
			&"cell_pick":
				audio.play(&"shard_collect", fx.pos, 1.12)
			&"cell_install":
				audio.play(&"item_pickup", fx.pos, 1.06, -4.0)
			&"hook":
				audio.play(&"glaive_throw", fx.pos, 0.8)
			&"slam":
				audio.play(&"gate_slam", fx.pos, 1.05)
	_first_unseen = world.tick
