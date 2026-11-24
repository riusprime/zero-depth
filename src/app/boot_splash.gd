class_name BootSplash
extends Control
## The game's first scene: the title (the owner's menu logo on the loading cover's ink, the same picture as
## project.godot's boot splash) while main.tscn loads on a loader thread. Loading main.tscn compiles every script of
## the game (about 8 s in the Windows export, one core); read on the main thread, that held the window with no frame
## drawn, so Windows showed it as not responding. Here the window keeps drawing and answering, and the load takes one
## core, never the machine. When the scene is read, Main goes in this splash's place and the splash frees itself.
## App only: nothing here reads or writes the sim.

const MAIN := "res://src/app/main.tscn"
const LOGO := "res://assets/ui/menu/logo.png"
## The logo's width on the 1920 x 1080 base, as scripts/art/make_boot_splash.gd draws it into the boot splash.
const LOGO_W := 640.0
const INK := Color("#070913")  # AstralChrome.INK, the loading cover's

## The main scene once it is in the tree (tests).
var main: Node = null
var _logo: Texture2D = null
var _requested := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo = load(LOGO) as Texture2D
	_requested = ResourceLoader.load_threaded_request(MAIN, "PackedScene") == OK
	if not _requested:
		push_warning("BootSplash: could not start loading %s on a thread; reading it now" % MAIN)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	if _logo == null:
		return
	var s := Vector2(LOGO_W, LOGO_W * float(_logo.get_height()) / float(_logo.get_width()))
	draw_texture_rect(_logo, Rect2((size - s) * 0.5, s), false)


func _process(_delta: float) -> void:
	if main != null:
		return
	if _requested:
		var status := ResourceLoader.load_threaded_get_status(MAIN)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			push_warning("BootSplash: the threaded load of %s failed; reading it now" % MAIN)
	var scene := (
		(ResourceLoader.load_threaded_get(MAIN) if _requested else load(MAIN)) as PackedScene
	)
	if scene == null:
		scene = load(MAIN) as PackedScene
	_swap(scene)


## Main goes where the splash is (the tree's current scene when the splash was), and the splash goes.
func _swap(scene: PackedScene) -> void:
	main = scene.instantiate()
	var parent := get_parent()
	var tree := get_tree()
	var was_current := tree.current_scene == self
	parent.remove_child(self)
	parent.add_child(main)
	if was_current:
		tree.current_scene = main
	queue_free()
