extends RefCounted
## Only the seal raises the circular arena and opens the surrounding drop.
## During the frozen victory sequence the wall sinks back into broken
## paving before the burst. The whole exit floor is restored before play.
const Art := preload("abyss_art.gd")
const Fracture := preload("fracture.gd")
const Arcades := preload("arcades.gd")
const Rim := preload("rim.gd")
const PropRig := preload("../prop_vat.gd")
const FOUNDATION := preload("dais_base.gdshader")
const FLOOR := preload("../fold_floor.gdshader")
var pavers := Fracture.new()
var arcades := Arcades.new()
var fault := Vector4.ZERO
var rim: MultiMeshInstance3D
var tiles: ShaderMaterial
var basement: ShaderMaterial
var radius := 0.0
var position := Vector3.ZERO
var aperture := Vector4.ZERO
var seal := 0.0
var scar := 0.0


func build(host: Node3D, stage: StageView) -> void:
	rim = PropRig.draw_set(Rim.KEY, Rim.build, Rim.SECTORS, Rim.BOUNDS)
	host.add_child(rim)
	Art.stencil(rim)
	if stage == null or stage.floor_material == null or stage.floor_material.shader != FLOOR:
		return
	if stage.edge == null or stage.edge.underside == null:
		return
	var bed := stage.edge.underside
	var surface := bed.material_override as StandardMaterial3D
	if surface == null:
		return
	tiles = stage.floor_material
	basement = Art.optical(FOUNDATION, 0)
	basement.set_shader_parameter(&"stone", surface.albedo_color)
	bed.material_override = basement
	bed.set_meta(&"shader_warm", true)


func feed(s: Dictionary, hero: Vector3) -> void:
	var present := not s.is_empty()
	if not present:
		_field(Vector4.ZERO)
	var bound := present and bool(s.sealed)
	var lift := 0.0
	if bound:
		lift = 1.0
		if s.state == &"rise" and not ViewPrefs.reduced_motion:
			lift = smoothstep(0.0, 0.45, Art.progress(s))
	var sinking: bool = present and s.state == &"victory"
	var ash := 0.0
	if sinking:
		var age := float(s.age)
		var burst := float(s.burst_tick)
		ash = smoothstep(burst * 0.21, burst * 0.89, age)
		lift = 1.0 - ash
	elif present and s.state == &"cleared":
		ash = 1.0
	if scar != ash:
		scar = ash
		if tiles != null:
			tiles.set_shader_parameter(&"abyss_scar", ash)
	var warning := 0.0
	if present and s.state == &"consume":
		var left := int(s.remaining)
		warning = 1.0 - smoothstep(36.0, 270.0, left)
	var at := SimPlane.to_3d(s.center) if present else Vector3.ZERO
	var r := float(s.arena_radius) if present else 0.0
	var dim := float(s.phase) * lift if bound or sinking else 0.0
	var light := Vector4(r, lift, dim, warning)
	if r != radius or position != at:
		radius = r
		position = at
		var cell: Rect2 = s.rect if present else Rect2()
		var crop := Vector4(at.x, at.z, cell.size.x * 0.5, cell.size.y * 0.5)
		if tiles != null:
			tiles.set_shader_parameter(&"abyss_extent", crop)
			basement.set_shader_parameter(&"abyss_extent", crop)
	if light != aperture:
		aperture = light
		seal = lift
		if tiles != null:
			tiles.set_shader_parameter(&"abyss_stage", light)
			basement.set_shader_parameter(&"abyss_stage", light)
		rim.multimesh.visible_instance_count = Rim.SECTORS if lift > 0 else 0
		if lift > 0:
			_present(r, lift, dim, warning)
	if bound or sinking:
		(rim.material_override as ShaderMaterial).set_shader_parameter(&"abyss_hero", hero)


func draw(s: Dictionary, hero: Vector3, time: float, sub: float) -> void:
	var real_floor := tiles != null
	pavers.draw(s, hero, time, sub, real_floor)
	arcades.draw(s, hero, time, seal, pavers.pressure, real_floor)
	if real_floor and pavers.cracks.visible:
		_field(Vector4(pavers.cell, Fracture.CELLS, pavers.pressure, pavers.dive))
	else:
		_field(Vector4.ZERO)


func _field(value: Vector4) -> void:
	if fault != value:
		fault = value
		if tiles != null:
			tiles.set_shader_parameter(&"abyss_fault", value)
			basement.set_shader_parameter(&"abyss_fault", value)


func _present(r: float, lift: float, phase: float, warning: float) -> void:
	var size := r / Rim.RADIUS
	for i in Rim.SECTORS:
		var h := 0.87 + 0.25 * sin(i * 2.45 + 0.87)
		var scale_frame := Basis.from_scale(Vector3(size, h, size))
		var theta := TAU * i / Rim.SECTORS
		var turn := Basis(Vector3.UP, theta) * scale_frame
		var xf := Transform3D(turn, Vector3.ZERO)
		var pulse := clampf(lift * 1.24 - 0.12 * (1.0 + cos(2.0 * theta)), 0.0, 1.0)
		var glow := 0.44 + phase * 0.24 + warning * 0.51
		PropRig.set_pose(rim, i, xf, Vector4(pulse, 0, 0, 0), glow)
