extends RefCounted

const Roster := preload("roster.gd")
const Fixtures := preload("machines.gd")
const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")


static func pick(main: Main, challenge := &"") -> void:
	var profile := main.profile
	var repo := main.hub.repo if main.hub != null else ContentRepository.load_all()
	var outfit := Wardrobe.hero_look(repo, profile, Wardrobe.affinity_of(profile))
	var menu := BuildPicker.new(
		Roster.portal_defs(repo),
		Roster.selected(profile),
		Roster.locks(profile),
		outfit,
		main.hub.portal_actors if main.hub != null else null
	)
	if challenge != &"":
		menu.show_challenge(challenge)
	menu.picked.connect(
		func(id: StringName) -> void:
			if Roster.locks(profile).has(id):
				return
			if challenge != &"":
				main.challenges.enter(challenge, main)
			_enter(main, id)
	)
	if challenge != &"":
		menu.back_pressed.connect(
			func() -> void:
				main.hub.portal_actors.store(menu)
				main.challenges.open(main)
		)
	else:
		menu.back_pressed.connect(main._close_station if main.hub != null else main.show_main_menu)
	main._set_menu(menu)


static func _enter(main: Main, id: StringName) -> void:
	Roster.remember(main.profile, id)
	main.profile.save_file()
	main._stage_seed = main._seeds.next()
	var go := func() -> void:
		main.loads.behind(main.get_tree(), main.ui, main._covered_start, Main.FADE_SECONDS)
	if main.hub == null or main.challenges.active != &"":
		go.call()
	else:
		main.hub.walk_into_portal(go, main._close_station)


static func rig(view: WorldViewRoot, id: StringName) -> void:
	if id == &"blade":
		view.actors.hero_look = {}
	if Roster.enabled(id):
		view.actors.hero_rig = Heroes.Summoner if id == Roster.SPIRIT else Heroes.Engineer
		view.actors.hero_look = {}


## Finish meshes while the covered floor is private. Audio and pose
## updates bind only after the scene has entered.
static func prepare(view: WorldViewRoot, world: World, player: int) -> Fixtures:
	if not world is Roster.Hero:
		return null
	var fixtures := Fixtures.new()
	view.add_child(fixtures)
	var root := view.actors.actor_node(player)
	fixtures.build(world, root.get_meta(&"avatar"), false)
	return fixtures


static func attach(main: Main, fixtures: Fixtures = null) -> void:
	if fixtures == null:
		fixtures = prepare(main.view, main.driver.world, main.driver.reader.actor_id(0))
		if fixtures == null:
			return
		fixtures.sync()
	fixtures.audio = main.audio
	main.driver.frame_ticked.connect(fixtures.sync)
