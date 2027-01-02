extends SceneTree
## Rendered regression check. Run with a private test profile, interpolation on,
## --fixed-fps 180 --resolution 480x270 -s scripts/checks/void_interpolation.gd
## Alternating lanes compact the shot and collapse pools. No shot or trail should
## cross the central strip. The positive check rejects empty or failed renders.
const W := preload("res://tests/support/mx4_world.gd")


class Probe:
	extends WorldReader
	var rows: Array[Dictionary] = []

	func void_shots() -> Array[Dictionary]:
		return rows


var probe: Probe
var view: VoidView
var frames := 0
var bad := 0
var launch := 0
var peak := 0
var step := 0
var lit := 0


func _initialize():
	boot.call_deferred()


func boot():
	root.size = Vector2i(480, 270)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := W.world(&"gun", [&"gun_void"], [])
	probe = Probe.new(w)
	view = VoidView.new()
	root.add_child(view)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.0
	cam.position = Vector3(0, 12, 0)
	cam.rotation.x = -PI / 2
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color.BLACK
	root.add_child(cam)
	for k in 6:
		await physics_frame
	print("interpolated ", view.is_physics_interpolated_and_enabled())
	physics_frame.connect(tick_probe)
	while step < 85:
		await RenderingServer.frame_post_draw
		var frame = root.get_texture().get_image()
		var count = 0
		if _visible_shot(frame):
			lit += 1
		for x in range(frame.get_width() / 2 - 67, frame.get_width() / 2 + 68):
			for y in range(frame.get_height() / 2 - 40, frame.get_height() / 2 + 40):
				if frame.get_pixel(x, y).b > 0.1:
					count += 1
		peak = maxi(peak, count)
		if count > 0:
			if bad < 4:
				print("bridge ", step, " ", count)
			if step <= 4:
				launch += 1
			bad += 1
		frames += 1
	print("VOID_PROBE frames=", frames, " invalid=", bad, " launch=", launch, " peak=", peak)
	print("Frames with visible shots ", lit)
	var ok := (
		bad == 0
		and lit > frames / 2
		and frames >= 240
		and view.is_physics_interpolated_and_enabled()
	)
	quit(0 if ok else 1)


func _visible_shot(frame: Image) -> bool:
	for x in [88, 392]:
		for dx in range(-18, 20, 3):
			for y in range(90, 169, 4):
				if frame.get_pixel(x + dx, y).b > 0.15:
					return true
	return false


func tick_probe():
	step += 1
	probe._w.tick += 1
	probe.rows.clear()
	for k in range(maxi(0, step / 4 - 3), step / 4 + 1):
		var pos = Vector2(4.5 if k % 2 == 0 else -4.5, 0.07 * (step - k * 4))
		probe.rows.append({"id": k + 1, "pos": pos, "dir": Vector2.UP, "aura": 2.4})
	view.sync(probe)
