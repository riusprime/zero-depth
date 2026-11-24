class_name OptionsApply
extends RefCounted
## The e2e tests' way to press Apply on the open Options menu (changes there wait for it), with a click.


## Clicks Apply and lets the frames settle; the focus returns to where the walk was, since a click moves it.
static func press(e: E2e, menu: OptionsMenu = null) -> void:
	var o := menu if menu != null else e.main.get_node("UI/OptionsMenu") as OptionsMenu
	var keep := o.get_viewport().gui_get_focus_owner()
	await e.click_at((o.find_child("Apply", true, false) as Control).get_global_rect().get_center())
	if keep != null and is_instance_valid(keep):
		keep.grab_focus()
	await e.frames(2)
