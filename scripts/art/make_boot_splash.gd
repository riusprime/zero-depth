extends SceneTree
## Writes the start-up splash, assets/ui/menu/boot_splash.png: the owner's menu logo (assets/ui/menu/logo.png, used
## as sent, only scaled) centred on the loading cover's ink (AstralChrome.INK), 1920 x 1080. project.godot's
## application/boot_splash shows it while the engine starts, and BootSplash draws the same picture while the game
## loads, so the window shows one still title from launch to the menu. Run again if the logo changes:
##   godot --headless --path . -s scripts/art/make_boot_splash.gd

const OUT := "res://assets/ui/menu/boot_splash.png"
const SIZE := Vector2i(1920, 1080)


func _initialize() -> void:
	var logo := Image.load_from_file(ProjectSettings.globalize_path(BootSplash.LOGO))
	if logo == null or logo.is_empty():
		push_error("make_boot_splash: cannot read %s" % BootSplash.LOGO)
		quit(1)
		return
	logo.convert(Image.FORMAT_RGBA8)
	var w := int(BootSplash.LOGO_W)
	logo.resize(
		w, int(round(w * float(logo.get_height()) / logo.get_width())), Image.INTERPOLATE_LANCZOS
	)
	var img := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(BootSplash.INK)
	var at := (SIZE - logo.get_size()) / 2
	img.blend_rect(logo, Rect2i(Vector2i.ZERO, logo.get_size()), at)
	img.convert(Image.FORMAT_RGB8)
	var err := img.save_png(ProjectSettings.globalize_path(OUT))
	print("make_boot_splash: %s (%d)" % [OUT, err])
	quit(0 if err == OK else 1)
