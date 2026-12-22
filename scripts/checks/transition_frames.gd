extends SceneTree
## Editor entry point. The Windows release check autoloads the same route
## in a disposable copy of the export, whose normal boot scene starts itself.

const Route := preload("transition_route.gd")


func _initialize() -> void:
	root.add_child(Route.new())
	var boot := (load("res://src/app/boot.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	current_scene = boot
