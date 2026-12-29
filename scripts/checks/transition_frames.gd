extends SceneTree
## Editor entry point. The Windows release check autoloads the same route
## in a disposable copy of the export, whose normal boot scene starts itself.

const Route := preload("transition_route.gd")


func _initialize() -> void:
	if (
		OS.get_environment("ZERO_DEPTH_RECORD_SHADERS") == "1"
		and OS.get_cmdline_user_args().has("--boost-graphics")
	):
		_prime_motion.call_deferred()
	else:
		_start()


## The Boost template enables motion-vector shaders before worker threads
## load materials. Ask the stock recorder for the same shaders with a small
## TAA draw before the boot scene starts any background loading.
func _prime_motion() -> void:
	root.use_taa = true
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.position = Vector3(0, 0, -3)
	root.add_child(mesh)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	mesh.queue_free()
	camera.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	print("BOOST motion primed")
	_start()


func _start() -> void:
	root.add_child(Route.new())
	var boot := (load("res://src/app/boot.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	current_scene = boot
