extends GutTest
## A shipped build with natural crits disabled for exact event and timer assertions.

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _world(build: StringName = &"blade", seed_value: int = 31, loop: int = 2) -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, _repo.get_def(&"build", build))
	t.crit_chance_permille = 0
	var w := World.new(seed_value, t)
	w.dummy_speed = 0.0
	w.dummy_fire_period = 100000
	w.set_item_tables(ContentCompiler.compile_items(_repo))
	w.reward_table = ContentCompiler.compile_rewards(_repo.get_def(&"rewards", &"floor"))
	w.ability_tables = ContentCompiler.compile_abilities(_repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	w.starbound_tables = ContentCompiler.compile_starbound(_repo)
	w.loop = loop
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	return w


func _take(w: World, k: int, n: int = 1) -> void:
	for i in n:
		Offers.apply(w, Offers.starbound_code(k))


func _hit(w: World, id: int, amount: int, tags := SimEvent.TAG_MELEE) -> int:
	var pid := w.actors.ids[0]
	var i := w.actors.index_of(id)
	return Damage.hit(w, i, amount, pid, pid, w.take_root(), tags, Vector2.ZERO, w.actors.pos(i))
