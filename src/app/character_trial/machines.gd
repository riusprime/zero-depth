extends Node3D
## Character props and silhouettes. Render flashes and endpoints directly
## from the simulation. No contacts or targeting are decided by the meshes.

const Tailored := preload("res://src/presentation/world_view/tailored_avatar.gd")
const Cut := preload("facet_mesh.gd")
const Rig := preload("machine_rig.gd")
const Beasts := preload("menagerie.gd")
const Hunt := preload("hunt.gd")
const Parts := preload("workshop.gd")
const PART := Parts.Part
const Trial := preload("hero_world.gd")
const ICE := Color("#47E7FF")
const GOLD := Color("#FFB54A")
const WHITE := Color("#FFF1D1")
const MINT := Color("#65FFCF")
const STEEL := Color("#333346")
const COPPER := Color("#D86825")

var world: Trial
var _items: Array[Beasts] = []
var _cells: Array[Node3D] = []
var _guardian: Beasts
var _species := Hunt.BASE
var _allies: Array[Beasts] = []
var _young: Array[Beasts] = []
var _blades: Array[MeshInstance3D] = []
var _elements: Array[Color] = []
var _skill_node: Node3D
var _echoes: Array[Beasts] = []
var _devices: Array[Rig] = []
var _panels: Array[Node3D] = []
var _shield_start := -1
var _shield_end := -1
var _battery: Node3D
var _line_mesh := ImmediateMesh.new()
var _last_cast := -1
var _hero: PlayerAvatar


func build(w: Trial, hero: PlayerAvatar) -> void:
	world = w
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
			for i in 2:
				_items.append(_spirit(Hunt.BASE, i))
				_echoes.append(_spirit(Hunt.Host.SHADE, 4 + i))
			_skill_node = _idol()
			_guardian = _spirit(Hunt.Host.SENTINEL, 2)
			_guardian.hide()
		Trial.Kit.WORKSHOP:
			_skill_node = _bulwark()
			for p in w.machine.cells:
				var socket := _part(self, SimPlane.to_3d(p))
				_cylinder(socket, 0.12, 0.38, 0.24, STEEL)
				_cylinder(socket, 0.25, 0.32, 0.03, ICE, true)
				var cell := _part(socket, Vector3.UP * 0.67)
				_cell(cell)
				_cells.append(cell)
			_battery = _part(self)
			_cell(_battery)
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
	battery.gem(Vector3.ZERO, Vector3(0.194, 0.304, 0.194), ICE, 1.52, 6)
	battery.band(0.0, 0.187, 0.039, WHITE, 0.19, 6)
	for s in [-1, 1]:
		battery.band(0.198 * s, 0.108, 0.053, GOLD, 0.35, 6)
	battery.finish(parent, "Cell")


func _spirit(kind: int, index: int) -> Beasts:
	var pet := Beasts.new()
	add_child(pet)
	pet.build(kind, index)
	return pet


func _idol() -> Node3D:
	var mask := Cut.new()
	mask.band(0.106, 0.415, 0.053, Color("#C4A5FF"), 1.15)
	mask.sweep(
		[Vector3.UP * 0.135, Vector3.UP * 0.25, Vector3.UP * 0.61, Vector3.UP * 0.89],
		[0.37, 0.31, 0.224, 0.266],
		Color("#6049B9"),
		0.32,
		9,
		Vector3.RIGHT
	)
	mask.sweep(
		[Vector3.UP * 0.77, Vector3.UP * 1.14, Vector3.UP * 1.36, Vector3.UP * 1.48],
		[0.19, 0.366, 0.257, 0.019],
		Color("#B094FF"),
		0.31,
		8,
		Vector3.RIGHT
	)
	mask.sweep([Vector3(0.195, 1.13, 0), Vector3(0.331, 1.121, 0)], [0.277, 0.216], STEEL)
	for s: float in [-1, 1]:
		mask.sweep(
			[
				Vector3(0.351, 1.11, s * 0.041),
				Vector3(0.352, 1.136, s * 0.102),
				Vector3(0.321, 1.19, s * 0.168)
			],
			[0.011, 0.046, 0.007],
			ICE,
			1.9,
			6
		)
		mask.sweep(
			[
				Vector3(0, 0.767, s * 0.19),
				Vector3(0, 1.098, s * 0.528),
				Vector3(0, 1.404, s * 0.512),
				Vector3(0, 1.696, s * 0.28)
			],
			[0.109, 0.119, 0.067, 0.005],
			WHITE,
			0.21,
			6,
			Vector3.RIGHT
		)
		mask.sweep(
			[
				Vector3(0.102, 0.801, 0),
				Vector3(-0.013, 0.63, s * 0.29),
				Vector3(-0.14, 0.345, s * 0.452)
			],
			[0.144, 0.138, 0.008],
			Color("#9E84DE")
		)
	mask.gem(Vector3.UP * 1.648, Vector3(0.119, 0.181, 0.119), ICE, 1.85, 4)
	mask.gem(Vector3(0.25, 0.72, 0), Vector3(0.065, 0.163, 0.106), GOLD, 1.42, 4)
	return mask.finish(self, "Decoy")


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
			STEEL,
			0.06,
			8,
			Vector3.RIGHT
		)
		for j: float in [-1, 1]:
			var edge := Vector3(0, 0.145, j * 0.281)
			face.sweep(
				[edge, Vector3(0, h - 0.124, j * 0.305), Vector3(0, h, j * 0.226)],
				[0.066, 0.075, 0.059],
				COPPER
			)
			var pos := Vector3(0.124 * j, h * 0.507, 0)
			face.gem(pos, Vector3(0.036, 0.378, 0.224), GOLD, 0.19, 4)
			face.gem(pos + Vector3.RIGHT * (j * 0.031), Vector3(0.033, 0.272, 0.132), MINT, 1.02, 4)
		face.sweep(
			[Vector3(0, h, -0.259), Vector3(0, h + 0.049, 0), Vector3(0, h, 0.259)],
			[0.077, 0.113, 0.077],
			COPPER
		)
		face.sweep(
			[Vector3(0, h + 0.062, -0.256), Vector3(0, h + 0.159, 0), Vector3(0, h + 0.062, 0.256)],
			[0.025, 0.033, 0.025],
			MINT,
			1.43
		)
		_panels.append(face.finish(wall, "Shield%d" % (i + 2), Vector3(0, 0, i * 0.681)))
	return wall


func _shadow(at: Vector2, radius: float) -> void:
	const SHADE := Color(0.015, 0.019, 0.057, 0.51)
	var c := SimPlane.to_3d(at, 0.042)
	for i in 14:
		_line_mesh.surface_set_color(SHADE)
		_line_mesh.surface_add_vertex(c)
		_line_mesh.surface_set_color(Color(SHADE, 0))
		for k in [i, i + 1]:
			_line_mesh.surface_add_vertex(
				c + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 14.0) * radius
			)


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
		var height := 0.09 if ViewPrefs.reduced_motion else 0.09 + 0.07 * sin(world.tick * 0.105)
		_skill_node.position = SimPlane.to_3d(p, height)
		_skill_node.rotation.y = -0.75
		var tint := Color("#D1AEFF")
		_ring(p, 0.85, tint, 0.075)
		_ring(p, 0.85 + 1.6 * remain / skill.LURE, Color(tint, 0.6), 0.047)
		if not skill.swapped:
			_beam(world.player_pos(), p, 0.044, Color(tint, 0.75), 0.21)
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
	_line_mesh.clear_surfaces()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for item in _items:
		item.hide()
	if _hero is Tailored:
		var pulse := world.cast_tick >= 0 and world.cast_tick != _last_cast
		(_hero as Tailored).command(world.attacking(), pulse, world.hunt.returning > 0)
		_last_cast = world.cast_tick
	_elements.clear()
	if world.campaign:
		var elements := Modifiers.bolt(world).elements
		if ElementLooks.first(elements) != &"":
			_elements = ElementLooks.pair(elements)
	var p := world.player_pos()
	_ring(p, 0.62, Color(ICE, 0.65), 0.032)
	match world.mode:
		Trial.Kit.CRESCENT:
			_hunter_view()
		Trial.Kit.WORKSHOP:
			_workshop_view()
	_skill_view()
	for fx in world.flashes:
		var age: float = world.tick - fx.at
		var span := 24.0 if fx.style in [&"guardian", &"recall"] else 13.0
		if age >= span:
			continue
		var t := age / span
		var glow := GOLD if fx.style == &"press" else ICE
		match fx.style:
			&"pull", &"magnet":
				glow = Color("#D399FF")
			&"shatter":
				glow = Color("#B4BEFF")
			&"echo":
				glow = Color("#FFF586")
			&"impact", &"scrap":
				glow = Color("#FF6E40")
			&"charge", &"wire", &"arc":
				glow = MINT
		if fx.style == &"elements":
			_halo(fx.pos, 0.28 + t * fx.r, 1.0 - t, 0.54)
			continue
		if fx.style == &"swap":
			_beam(fx.pos, fx.end, 0.45 * (1 - t), Color("#D1AEFF"), 0.84)
		elif fx.style == &"rivet":
			_beam(fx.pos, fx.end, 0.08 * (1 - t), Color(GOLD, 1 - t), 0.77)
		elif fx.style in [&"arc", &"pull", &"wire", &"drive"]:
			_beam(fx.pos, fx.end, fx.r * (1 - t), Color(glow, 1 - t), 0.62)
		elif fx.get("lane", false):
			_lane(fx.pos, fx.end, fx.r, Color(glow, 0.25 * (1 - t)), 0.08)
			_beam(fx.pos, fx.end, 0.08, Color(glow, 1 - t), 0.22)
		elif fx.style == &"magnet":
			_ring(fx.pos, fx.r * (1 - t), Color(glow, 1 - t), 0.078)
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
		pet.pose(ally.pos, ally.face, world.tick, ally.hit, 0.71)
		_shadow(ally.pos, 0.45)
	_guardian.visible = hunt.guard_until > world.tick
	if _guardian.visible:
		_guardian.pose(
			hunt.guard_pos,
			world.aim_angle,
			world.tick,
			hunt.guard_next - Stats.period(world, 54),
			1.68
		)
		_shadow(hunt.guard_pos, 1.09)
		_ring(hunt.guard_pos, 1.18, Color(GOLD, 0.82), 0.065)


func _brood_view(hunt: Hunt) -> void:
	for child in _young:
		child.hide()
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
			continue
		if i >= _young.size():
			_young.append(_spirit(Hunt.Host.SPIDER, 16 + i))
		_young[i].show()
		_young[i].pose(child.pos, child.face, world.tick, child.hit, 0.57)
		_shadow(child.pos, 0.35)
		if hunt.form == Hunt.Form.MOONWHEEL and hunt.returning == 0:
			_ring(child.anchor, child.orbit, Color(MINT, 0.42), 0.045)


func _hunter_view() -> void:
	var hunt := world.hunt
	_host_view(hunt)
	_brood_view(hunt)
	for pool in hunt.embers:
		var fade: float = minf(1.0, (pool.end - world.tick) / 22.0)
		var pink := Color("#FFAACE")
		_ring(pool.pos, 0.62, Color(pink, fade * 0.70), 0.05)
		_ring(pool.pos, 0.33, Color(pink, fade * 0.27), 0.44)
	if hunt.form == Hunt.Form.MOONWHEEL:
		_ring(hunt.centre, hunt.orbit_radius(world), Color(ICE, 0.46), 0.05)
	if hunt.form == Hunt.Form.STAMPEDE and hunt.flight == 0:
		var p := world.player_pos()
		_strip(
			p, world.clip_path(p, p + Kin.dir(world.aim_angle) * 9, 0.15), 0.065, Color(ICE, 0.42)
		)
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
		pet.pose(s.pos, face, world.tick, s.hit, 0.89 + 0.073 * s.charge, leap)
		_shadow(s.pos, 0.669)
		_halo(s.pos, 0.51)
		if hunt.returning > 0:
			var back := s.pos.move_toward(s.homeward, 1.35)
			_beam(back, s.pos, 0.124, Color(MINT, 0.56), 0.39 + leap)
		if s.posted and hunt.form == Hunt.Form.WARDENS:
			_ring(s.anchor, 0.65, WHITE, 0.055)
			if s.ripple > 0:
				_ring(s.pos, s.ripple, ICE, 0.16, 0.21)
				_ring(s.pos, maxf(0.1, s.ripple - 0.26), Color(ICE, 0.45), 0.065)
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


func _saw_view(i: int, unit, radius: float) -> void:
	_shadow(unit.finish, 0.54 * radius)
	if not unit.preview.is_empty():
		var at: Vector2 = unit.preview.at
		var d: Vector2 = at.direction_to(unit.preview.to)
		var tip := at + d * 0.77
		_strip(at, tip, 0.095, MINT, 0.19)
		for side in [-1, 1]:
			_strip(tip, tip - d * 0.32 + d.orthogonal() * 0.22 * side, 0.115, MINT, 0.19)
	if unit.split.is_empty():
		return
	while _blades.size() <= i:
		var blade := MeshInstance3D.new()
		add_child(blade)
		_blades.append(blade)
	var copy := _blades[i]
	var source := _devices[i].carrier as MeshInstance3D
	copy.mesh = source.mesh
	copy.material_override = source.material_override
	copy.position = SimPlane.to_3d(unit.split.pos, 0.38)
	copy.rotation.y = -world.tick * 0.39
	copy.scale = Vector3.ONE * radius * 0.63
	copy.show()
	_shadow(unit.split.pos, radius * 0.38)
	_ring(unit.split.pos, radius * 0.63, MINT, 0.05, 0.17)


func _workshop_view() -> void:
	for blade in _blades:
		blade.hide()
	var m := world.machine
	var p := world.player_pos()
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
	_battery.visible = m.carrying
	_battery.position = SimPlane.to_3d(p, 1.84)
	for i in _cells.size():
		_cells[i].visible = m.refill[i] <= world.tick
		_cells[i].rotation.y = world.tick * 0.035
		if _cells[i].visible:
			_ring(m.cells[i], 0.54, ICE, 0.055)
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
			rig.build(m.form)
			_devices[i] = rig
		_devices[i].pose(unit, world.tick, mods.radius(world))
		_shadow(unit.pos, 0.745)
		_halo(unit.finish if m.form == Parts.Form.SAW else unit.pos, 0.56)
		if unit.surge_until > world.tick:
			_ring(unit.pos, 0.76, Color(GOLD, 0.80), 0.09, 0.24)
		if m.form == Parts.Form.MINE:
			_ring(unit.pos, 1.48, Color("#FF6454") if unit.armed else STEEL, 0.065)
		if m.form == Parts.Form.MORTAR and unit.landing >= 0:
			_ring(unit.finish, mods.radius(world) * (unit.landing - world.tick) / 24.0, GOLD, 0.09)
		if m.form == Parts.Form.SAW:
			_saw_view(i, unit, mods.radius(world))
			_strip(unit.pos, unit.end, 0.42, STEEL)
			_strip(unit.pos, unit.end, 0.085, GOLD, 0.12)
			_ring(unit.end, 0.29, GOLD, 0.11)
		if m.form == Parts.Form.PRISM:
			if unit.active and not Heat.stalled(world):
				_lane(unit.pos, unit.finish, 2 * mods.radius(world), Color(MINT, 0.25), 0.18)
				_beam(unit.pos, unit.finish, 0.174, MINT, 0.8)
				_ring(unit.finish, mods.radius(world), MINT, 0.075)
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
		var at := unit.finish if m.form in [Parts.Form.SAW, Parts.Form.MORTAR] else unit.pos
		if PART.HYDRAULICS in mods.parts and m.form != Parts.Form.PRISM:
			_ring(at, mods.core(world), Color("#FF915B"), 0.036)
		if unit.echo_at > world.tick:
			_ring(unit.pos, 0.78, Color("#FFF188"), 0.055, 0.28)
		if m.form == Parts.BASE:
			if m.nearby == i:
				_ring(at, 6.0, Color(col, 0.27), 0.045)
		elif m.form != Parts.Form.PRISM and (m.form != Parts.Form.MORTAR or unit.landing >= 0):
			_ring(at, mods.radius(world), Color(col, 0.58), 0.045)
		if unit.powered and m.form != Parts.Form.PRESS:
			_ring(unit.pos, 0.63, ICE, 0.09, 0.28)
		if m.nearby == i:
			_ring(unit.pos, 0.81, WHITE, 0.065)
	_ring(m.target, 0.51, GOLD if world.action_cd == 0 else STEEL, 0.063)
	if m.drawing:
		_strip(m.anchor, m.target, 0.15, GOLD)
		_ring(m.anchor, 0.48, WHITE, 0.055)
	elif m.form == Parts.Form.PRESS:
		_ring(m.target, mods.radius(world), Color(GOLD, 0.19), 0.025)


## A fine core within a translucent falloff. Keep the centre line straight
## to show the true contact path. The travelling glint stays inside it.
func _beam(a: Vector2, b: Vector2, width: float, col: Color, y: float) -> void:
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
	var n := (b - a).orthogonal().normalized() * width * 0.5
	_line_mesh.surface_set_color(col)
	for v: Vector2 in [a + n, a - n, b + n, b + n, a - n, b - n]:
		_line_mesh.surface_add_vertex(SimPlane.to_3d(v, y))


## Shared radial edges keep tiny orbs solid and the widest ranges round.
func _ring(c: Vector2, r: float, col: Color, width: float, y := 0.059) -> void:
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
