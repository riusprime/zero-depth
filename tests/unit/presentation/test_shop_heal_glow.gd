extends GutTest
## Healing at the shop glows green on the hero (ShopHealGlow): a heal bought shows the pack's ring and a held lift at
## the hero in the heal greens (not Venom's), following the hero; a reroll or a refused heal shows nothing; the pack
## table names both effects.

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _world() -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, _repo.get_def(&"build", &"blade"))
	var w := World.new(11, t)
	w.set_item_tables(ContentCompiler.compile_items(_repo))
	w.reward_table = ContentCompiler.compile_rewards(_repo.get_def(&"rewards", &"floor"))
	w.ability_tables = ContentCompiler.compile_abilities(_repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	w.shop_table = ContentCompiler.compile_shop(_repo.get_def(&"shop", &"terminal"))
	w.shop.id = w.take_root()
	w.shop.pos = Vector2(1.0, 0)
	w.shards = 500
	w.input_buffer[3] = 1
	Shop.interact(w)  # open at the counter
	return w


## TEST HELPER (labelled): the next tick, so the next shop action is a new one (a game never acts twice in a tick).
func _next(w: World) -> void:
	w.tick += 1


func _live(fx: PackFx, id: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for e: Dictionary in fx.get(&"_live"):
		if e["id"] == id:
			out.append(e["node"])
	return out


func test_the_pack_table_names_the_heal_ring_and_lift() -> void:
	var def := PackFx.shared_def()
	assert_true(def.row(ShopHealGlow.RING_ID) >= 0)
	assert_true(def.row(ShopHealGlow.LIFT_ID) >= 0)
	assert_eq(def.validate().size(), 0)


func test_a_heal_bought_glows_green_on_the_hero_and_follows_them() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var fx: PackFx = add_child_autofree(PackFx.new())
	var glow: ShopHealGlow = add_child_autofree(ShopHealGlow.new())
	glow.pack_fx = fx
	glow.setup(reader)
	glow.sync(reader)
	assert_eq(glow.played, 0, "nothing before a heal")
	w.actors.hp[0] = 10
	_next(w)
	assert_true(Shop.heal(w))
	glow.sync(reader)
	assert_eq(glow.played, 1, "the heal glows")
	assert_eq(_live(fx, ShopHealGlow.RING_ID).size(), 1, "a ring under the hero")
	var lift: Array[Node3D] = _live(fx, ShopHealGlow.LIFT_ID)
	assert_eq(lift.size(), 1, "a lift round the hero")
	var at := SimPlane.to_3d(reader.player_pos(), 0.05)
	assert_almost_eq(lift[0].global_position.distance_to(at), 0.0, 0.001)
	assert_eq(lift[0].get("secondary_color"), Color("#7CFF8A"), "the heal green")
	assert_ne(Color("#7CFF8A"), ElementLooks.core(&"venom"), "not Venom's green")
	w.actors.pos_x[0] += 1.5
	glow.sync(reader)
	at = SimPlane.to_3d(reader.player_pos(), 0.05)
	assert_almost_eq(lift[0].global_position.distance_to(at), 0.0, 0.001, "it follows the hero")
	glow.sync(reader)
	assert_eq(glow.played, 1, "once per heal")


func test_a_reroll_or_a_refused_heal_shows_nothing() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var glow: ShopHealGlow = add_child_autofree(ShopHealGlow.new())
	glow.setup(reader)
	_next(w)
	Shop.reroll(w)
	glow.sync(reader)
	assert_eq(glow.played, 0, "a reroll: no heal glow")
	w.actors.hp[0] = 10
	_next(w)
	Shop.heal(w)
	glow.sync(reader)
	assert_eq(glow.played, 1)
	_next(w)
	Shop.heal(w)  # once per shop: refused
	glow.sync(reader)
	assert_eq(glow.played, 1, "a refusal: none")
