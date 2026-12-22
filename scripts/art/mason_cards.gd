extends SceneTree
## Render transparent inventory art from the live Workshop. The destination
## defaults to the ignored build directory so an art review never replaces assets.
##
## godot --path . -s scripts/art/mason_cards.gd -- res://build/mason-cards

const Workshop := preload("res://src/app/character_trial/machines.gd")
const TOOLS := ["barrier", "bomb", "tether"]
const Rig := preload("res://src/app/character_trial/machine_rig.gd")
const Cut := preload("res://src/app/character_trial/mason_cut.gd")
const Aerial := preload("res://src/app/character_trial/drone_view.gd")
const Halo := preload("res://scripts/art/mason_edge.gdshader")
const DEFAULT_DIR := "res://build/mason-cards/"
const FIRE := Color("#FF6F39")
const WIDTH := 256
const SIZE := WIDTH * 3

var _stage := SubViewport.new()
var _finish := SubViewport.new()
var _camera := Camera3D.new()
var _path := ""


func _initialize() -> void:
	_render.call_deferred()


func _light(at: Vector3, energy: float, tint: Color) -> void:
	var l := DirectionalLight3D.new()
	_stage.add_child(l)
	l.position = at
	l.look_at(Vector3.ZERO, Vector3.UP)
	l.light_energy = energy
	l.light_color = tint
	l.light_specular = 0.48


func _stage_setup() -> void:
	_stage.size = Vector2i(SIZE, SIZE)
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.transparent_bg = true
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_stage)
	_stage.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#D6DBFA")
	env.ambient_light_energy = 0.18
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	_camera.environment = env
	_light(Vector3(1, 3.5, 1), 1.15, Color("#FFE6D6"))
	_light(Vector3(1, 0.5, -2), 0.34, Color("#91D8FF"))
	_light(Vector3(-2, 1.5, -1), 2.0, Color("#FFF3CA"))
	_finish.size = _stage.size
	_finish.transparent_bg = true
	_finish.disable_3d = true
	_finish.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_finish)
	var art := TextureRect.new()
	art.size = _finish.size
	art.texture = _stage.get_texture()
	var material := ShaderMaterial.new()
	material.shader = Halo
	art.material = material
	_finish.add_child(art)


func _render() -> void:
	var args := OS.get_cmdline_user_args()
	_path = DEFAULT_DIR if args.is_empty() else args[0]
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_path)) != OK:
		push_error("Cannot create output folder " + _path)
		quit(1)
		return
	_stage_setup()
	await process_frame
	for i in range(-1, 20 + TOOLS.size()):
		var stand := Node3D.new()
		_stage.add_child(stand)
		stand.rotation.y = 0.83
		var pitch := 24.0
		if i <= 5:
			var model := Rig.new()
			stand.add_child(model)
			var form := i if i >= 0 else Rig.Gear.BASE
			model.build(form)
			var u := Rig.Device.new(Vector2.ZERO)
			u.finish = Vector2.RIGHT
			u.end = u.finish
			u.next = 21
			model.pose(u, 0, 1.0)
			model.pose(u, 24, 1.0)
			if i == 0:
				pitch = 43.0
				stand.rotation.y = 0.18
			if i == 1:
				model.get_node("OrbAnchor").hide()
				model.carrier.position = Vector3.ZERO
				model.carrier.rotation.y = 0.25
			if i == 3:
				stand.rotation.y = 0.59
				model.axle.rotation.z = 0.795
			if i == 4:
				pitch = 34.0
		elif i >= 20:
			_equipment(stand, i)
			pitch = 12.0 if i == 20 else 25.0
		elif i >= 17:
			var d := Aerial.new()
			stand.add_child(d)
			var data := d._build({"kind": i - 6, "id": i})
			if data.pod:
				data.pod.position.y = -0.219
			stand.rotation.y = 0.35 if i != 17 else 0.61
			pitch = 43.0 if i == 18 else 27.0
		else:
			_symbol(stand, i)
			pitch = 22.0 if i not in [8, 15, 16] else 38.0
			stand.rotation.y = 0.21 if i not in [14, 16] else 0.48
		_fit(stand, deg_to_rad(pitch))
		# Warm the 3D and compositing passes before reading the first card.
		if i == -1:
			for frame in 5:
				await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := _finish.get_texture().get_image()
		image.resize(WIDTH, WIDTH, Image.INTERPOLATE_LANCZOS)
		var filename := "icon_engineer" + ("" if i < 0 else "_%02d" % i) + ".png"
		if i >= 20:
			filename = "icon_engineer_%s.png" % TOOLS[i - 20]
		if (
			image.get_used_rect().size.x < 80
			or image.get_used_rect().size.y < 120
			or image.save_png(_path.path_join(filename)) != OK
		):
			push_error("Invalid render " + filename)
			quit(1)
			return
		print(filename, " ", image.get_used_rect())
		stand.free()
	_finish.queue_free()
	_stage.queue_free()
	await process_frame
	await process_frame
	quit()


func _fit(stand: Node3D, pitch: float) -> void:
	var offset := 6.0 * Vector3(cos(pitch), sin(pitch), 0)
	_camera.position = offset
	_camera.look_at(Vector3.ZERO)
	var bounds := Rect2()
	var first := true
	for obj: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
		if not obj.is_visible_in_tree() or not obj.mesh:
			continue
		var pose := _camera.transform.affine_inverse() * obj.global_transform
		for v: Vector3 in obj.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p := pose * v
			var screen := Vector2(p.x, p.y)
			bounds = Rect2(screen, Vector2.ZERO) if first else bounds.expand(screen)
			first = false
	var centre := bounds.get_center()
	_camera.position += _camera.basis * Vector3(centre.x, centre.y, 0)
	_camera.size = maxf(bounds.size.x, bounds.size.y) * 1.169


func _equipment(stand: Node3D, id: int) -> void:
	var model := Workshop.new()
	stand.add_child(model)
	stand.rotation.y = 0.41
	match id:
		20:
			var barrier := model._bulwark()
			for i in 5:
				barrier.get_child(i).visible = i > 0 and i < 4
				barrier.get_child(i).position.x = 0.133 if i == 2 else -0.07
				barrier.get_child(i).rotation.y = 0.245 * (2 - i)
		21, 22:
			var tool := Workshop.Display.new()
			model.add_child(tool)
			tool.build(null)
			tool._rope.hide()
			tool._flash.hide()
			for spark in tool._sparks:
				spark.hide()
			if id == 21:
				tool._winch.hide()
				tool._drum.rotation.z = PI * 0.5
				tool._halo.rotation.y = 0.33
			else:
				tool._ball.hide()
				for j in 3:
					tool._jaws[j].rotation = Vector3(0, TAU * j / 3.0, -0.14)


func _symbol(stand: Node3D, id: int) -> void:
	var shape := Cut.new()
	var u := Vector3.UP
	var x := Vector3.RIGHT
	var z := Vector3.BACK
	match id:
		6:  # Gravity Well
			shape.gem(Vector3.ZERO, Vector3(0.224, 0.317, 0.224), Cut.TWILIGHT, 0.73, 5)
			for i in 3:
				var a := i * TAU / 3.0
				shape.orbit(Vector3.ZERO, x, 0.505, 0.133, Cut.GOLD, 0.12, a, 1.77, 5)
				var radial := u.rotated(x, a + 1.324)
				var start := radial * 0.558 + x * 0.07
				shape.sweep(
					[start, start * 0.71, start * 0.36],
					[0.046, 0.149, 0.001],
					Cut.TWILIGHT,
					0.47,
					4
				)
		7:  # Impact Rune
			shape.ward_disc(-0.2, 0.506)
			shape.sweep([u * 0.537, u * 0.239, -u * 0.192], [0.07, 0.281, 0.002], FIRE, 0.47, 4)
			for s: float in [-1, 1]:
				var side := z * s
				shape.sweep(
					[side * 0.265 + u * 0.49, side * 0.384 + u * 0.32, side * 0.173],
					[0.02, 0.129, 0.001],
					Cut.GOLD,
					0.14,
					4
				)
			shape.orbit(u * 0.246, u, 0.278, 0.092, Cut.BONE, 0, 0, TAU, 4)
		8:  # Aftershock
			shape.gem(Vector3.ZERO, Vector3(0.155, 0.426, 0.155), Cut.GOLD, 0.14, 4)
			for i in 3:
				shape.orbit(
					u * 0.223 * (i - 1),
					u,
					0.596 - i * 0.073,
					0.098,
					Cut.MINT if i != 1 else Cut.GOLD,
					0.64,
					0.28,
					5.86,
					10
				)
		9:  # Frost Rune
			shape.key(Vector3.ZERO, 0.326, 0.434, Color("#35A5E2"), 6)
			shape.mark(Vector3(0.291, -0.162, 0), u * 0.315, z * 0.156, 0.064, Cut.FOAM)
			for s: float in [-1, 1]:
				shape.gem(z * 0.415 * s, Vector3(0.101, 0.218, 0.107), Cut.BLUE, 0.64, 4)
		10:  # Shatter
			for i in 7:
				var ray := u.rotated(x, i * TAU / 7)
				shape.sweep(
					[ray * 0.079, ray * 0.34, ray * (0.573 if i % 2 == 0 else 0.511)],
					[0.024, 0.117, 0.001],
					Cut.BLUE if i % 2 else Cut.TWILIGHT,
					0.72,
					4
				)
			shape.gem(x * 0.082, Vector3.ONE * 0.172, Cut.FOAM, 1.31, 5)
		11:  # Rune Link
			for s: float in [-1, 1]:
				shape.key(z * 0.417 * s, 0.196, 0.277, Cut.PINE)
				shape.gem(z * 0.417 * s + u * 0.279, Vector3.ONE * 0.109, Cut.MINT, 0.98, 4)
			shape.sweep(
				[
					z * 0.413 + u * 0.279,
					z * 0.156 + u * 0.171,
					u * 0.321,
					-z * 0.155 + u * 0.174,
					-z * 0.417 + u * 0.279
				],
				[0.014, 0.067, 0.046, 0.079, 0.022],
				Cut.MINT,
				0.98,
				4
			)
		12:  # Surge
			shape.orbit(Vector3.ZERO, x, 0.431, 0.091, Cut.GOLD, 0.19, 0, TAU, 8)
			shape.sweep(
				[
					Vector3(0.05, 0.621, -0.197),
					Vector3(0.073, 0.064, 0.172),
					Vector3(0.082, 0.012, -0.17),
					Vector3(0.122, -0.579, 0.16)
				],
				[0.006, 0.169, 0.129, 0.002],
				Cut.MINT,
				0.89,
				5,
				x
			)
		13:  # Third Machine
			for i in 3:
				var p := u.rotated(x, TAU * i / 3.0) * 0.379
				shape.key(p, 0.255, 0.312, Cut.BONE)
				shape.gem(p + x * 0.235, Vector3(0.063, 0.135, 0.101), Cut.JADE, 0.24, 4)
		14:  # Salvage
			shape.key(Vector3.ZERO, 0.199, 0.304, Cut.PINE)
			for i in 2:
				var a := PI * i + 0.17
				shape.orbit(Vector3.ZERO, x, 0.456, 0.134, Cut.GOLD, 0.13, a, 2.19, 6)
				var ray := u.rotated(x, a + 2.18)
				var at := ray * 0.452
				shape.sweep(
					[at - x.cross(ray) * 0.067, at + x.cross(ray) * 0.27],
					[0.175, 0.004],
					Cut.MINT,
					0.4,
					4,
					x
				)
		15, 16:  # Junction and Splitter
			var from := x * 0.497 - u * 0.147
			shape.line(from, Vector3.ZERO, 0.141, Cut.GOLD, 0.47)
			for s: float in [-1, 1]:
				var tip := Vector3(-0.43, 0.225, 0.425 * s)
				var color := Cut.GOLD if id == 15 and s == 1 else Cut.MINT
				shape.line(Vector3.ZERO, tip * 0.71, 0.122, color, 0.54)
				shape.sweep([tip * 0.612, tip * 1.07], [0.165, 0.001], color, 0.76, 4, u)
			if id == 15:
				shape.key(Vector3.ZERO, 0.186, 0.215, Cut.PINE)
			else:
				shape.gem(Vector3.ZERO, Vector3(0.194, 0.346, 0.212), Cut.TWILIGHT, 0.38, 4)
				shape.orbit(Vector3.ZERO, u, 0.237, 0.056, Cut.GOLD, 0.04, 0, TAU, 4)
	shape.finish(stand, "Modifier")
