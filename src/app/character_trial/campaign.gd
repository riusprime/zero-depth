extends RefCounted

const Roster := preload("roster.gd")
const Fixtures := preload("machines.gd")
const Crescent := preload("res://src/presentation/world_view/summoner_avatar.gd")
const Workshop := preload("res://src/presentation/world_view/engineer_avatar.gd")


static func pick(main: Main) -> void:
	var profile := main.profile
	var repo := ContentRepository.load_all()
	var outfit := Wardrobe.hero_look(repo, profile, Wardrobe.affinity_of(profile))
	var menu := BuildPicker.new(
		Roster.portal_defs(repo), Roster.selected(profile), Roster.locks(profile), outfit
	)
	menu.picked.connect(
		func(id: StringName) -> void:
			if Roster.locks(profile).has(id):
				return
			_enter(main, id)
	)
	menu.back_pressed.connect(main._close_station if main.hub != null else main.show_main_menu)
	main._set_menu(menu)


static func _enter(main: Main, id: StringName) -> void:
	Roster.remember(main.profile, id)
	main.profile.save_file()
	main._stage_seed = main._seeds.next()
	var go := func() -> void:
		main.loads.behind(main.get_tree(), main.ui, main._covered_start, Main.FADE_SECONDS)
	if main.hub == null:
		go.call()
	else:
		main.hub.walk_into_portal(go, main._set_menu.bind(null))


static func rig(view: WorldViewRoot, id: StringName) -> void:
	if id == &"blade":
		view.actors.hero_look = {}
	if Roster.enabled(id):
		view.actors.hero_rig = Crescent if id == Roster.SPIRIT else Workshop
		view.actors.hero_look = {}


static func attach(main: Main) -> void:
	if not main.driver.world is Roster.Hero:
		return
	var fixtures := Fixtures.new()
	main.view.add_child(fixtures)
	var root := main.view.actors.actor_node(main.driver.reader.actor_id(0))
	fixtures.build(main.driver.world, root.get_meta(&"avatar"))
	fixtures.sync()
	main.driver.frame_ticked.connect(fixtures.sync)
