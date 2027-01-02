extends GutTest
## Biome variants either tint the neutral armour or wear a full palette (EnemyPalettes.VERSIONS) on
## its base's model, while the base keeps its exact look; every version of a kind shares one set of body materials, so
## a crowd of them still draws as one instanced draw per piece.

const PAIRS := {
	WorldReader.KIND_EMBER_CHARGER: WorldReader.KIND_CHARGER,
	WorldReader.KIND_FROST_CHARGER: WorldReader.KIND_CHARGER,
	WorldReader.KIND_SPLIT_SNIPER: WorldReader.KIND_SNIPER,
	WorldReader.KIND_DIM_NEEDLE: WorldReader.KIND_NEEDLE,
	WorldReader.KIND_RUBBLE_WARDEN: WorldReader.KIND_WARDEN,
}


func test_every_version_has_its_own_colours_and_every_base_keeps_its_own() -> void:
	var armour := {
		WorldReader.KIND_BRIAR_CHARGER: WorldReader.KIND_CHARGER,
		WorldReader.KIND_ECHO_WARDEN: WorldReader.KIND_WARDEN,
		WorldReader.KIND_SLING_NEEDLE: WorldReader.KIND_NEEDLE,
	}
	assert_eq(EnemyPalettes.ARMOUR_CAST.size(), armour.size())
	assert_eq(EnemyPalettes.VERSIONS.size(), PAIRS.size())
	# The Void sentry borrows a Needle's firing contract and has its own rig.
	assert_eq(WorldReader.body_kind(WorldReader.KIND_VOID_SENTRY), WorldReader.KIND_VOID_SENTRY)
	assert_eq(BehaviourSchemas.VARIANT_OF[&"void_sentry"], &"needle")
	assert_eq(armour.size() + PAIRS.size() + 1, BehaviourSchemas.VARIANT_OF.size())
	for v: int in armour:
		var base: int = armour[v]
		assert_eq(WorldReader.body_kind(v), base)
		assert_true(EnemyPalettes.ARMOUR_CAST.has(v))
		assert_false(EnemyPalettes.VERSIONS.has(v))
		assert_gt(VariantLooks.cast(v, Color.TRANSPARENT).a, 0.0, "a visible armour tint")
		for palette: StringName in EnemyPalettes.TABLE:
			for slot in EnemyPalettes.SLOTS:
				assert_eq(
					EnemyPalettes.color(v, slot, palette), EnemyPalettes.color(base, slot, palette)
				)
	for v: int in PAIRS:
		var base: int = PAIRS[v]
		assert_true(EnemyPalettes.VERSIONS.has(v), "kind %d has its colours" % v)
		assert_false(EnemyPalettes.VERSIONS.has(base), "a base is no version")
		for slot in EnemyPalettes.SLOTS:
			var id: StringName = EnemyPalettes.KIND_IDS[base]
			assert_eq(
				EnemyPalettes.color(base, slot),
				EnemyPalettes.color_of(id, slot),
				"base %s %s: the palette's own" % [id, slot]
			)
		var vb := EnemyPalettes.color(v, &"body")
		var bb := EnemyPalettes.color(base, &"body")
		var apart := absf(vb.get_luminance() - bb.get_luminance()) + _hue_gap(vb, bb)
		assert_gt(apart, 0.2, "kind %d: its body reads apart from its base's (%.2f)" % [v, apart])
		assert_ne(EnemyPalettes.color(v, &"eye"), EnemyPalettes.color(base, &"eye"))


static func _version_body(kind: int) -> Color:
	# The Rubble Warden wears the enamel of the seven crust plates on its shell.
	if kind == WorldReader.KIND_RUBBLE_WARDEN:
		return Color(WardenAvatar.Vault.COLORS[&"crust"][0])
	return EnemyPalettes.color(kind, &"body")


func test_a_version_built_on_its_bases_model_wears_its_colours() -> void:
	for v: int in PAIRS:
		var base: int = PAIRS[v]
		var mine := _albedos(_avatar(base, -1))
		var theirs := _albedos(_avatar(base, v))
		assert_true(
			mine.has(EnemyPalettes.color(base, &"body").to_html()), "base %d: its own body" % base
		)
		assert_true(theirs.has(_version_body(v).to_html()), "version %d: its body colour" % v)
		assert_false(
			theirs.has(EnemyPalettes.color(base, &"body").to_html()),
			"version %d: none of its base's body colour" % v
		)


func test_versions_of_a_kind_share_their_materials_and_never_the_bases() -> void:
	var a := _avatar(WorldReader.KIND_CHARGER, WorldReader.KIND_EMBER_CHARGER)
	var b := _avatar(WorldReader.KIND_CHARGER, WorldReader.KIND_EMBER_CHARGER)
	var base := _avatar(WorldReader.KIND_CHARGER, -1)
	assert_eq(a.body_looks(), b.body_looks(), "every Ember Charger: the same shared materials")
	var n := 0
	var own: Array[Color] = []
	for slot in EnemyPalettes.SLOTS:
		own.append(EnemyPalettes.color(WorldReader.KIND_EMBER_CHARGER, slot))
	for m in a.body_looks():  # (the neutral core plate both wear is one shared material)
		if own.has(m.get_shader_parameter("albedo")):
			n += 1
			assert_false(base.body_looks().has(m), "its own colours: none of them a Charger's")
	assert_gt(n, 1, "its hood and its flap in its own colours")
	var s1 := _avatar(WorldReader.KIND_SNIPER, WorldReader.KIND_SPLIT_SNIPER)
	var s2 := _avatar(WorldReader.KIND_SNIPER, WorldReader.KIND_SPLIT_SNIPER)
	assert_eq(
		_albedos(s1), _albedos(s2), "every Split Sniper: the same colours on the owner's model"
	)


func test_the_game_view_builds_a_version_in_its_colours() -> void:
	# The node path carries materials. The VAT meshes are checked in test_variant_views.
	var old := ViewPrefs.enemy_vat
	ViewPrefs.enemy_vat = false
	var w := CombatLab.world()
	w.actors.invuln[0] = 1 << 24
	var ids := {}
	var k := 0
	for v: int in PAIRS:
		ids[v] = w.add_enemy(v, Vector2(4 + 2 * k, 3))
		k += 1
	var actors := ActorViews.new()
	add_child_autofree(actors)
	actors.sync(WorldReader.new(w))
	ViewPrefs.enemy_vat = old
	for v: int in ids:
		var av: AvatarBase = actors.actor_node(ids[v]).get_meta(&"enemy_avatar")
		assert_eq(av.look_kind, v, "kind %d wears its own colours" % v)
		assert_true(_albedos(av).has(_version_body(v).to_html()), "kind %d" % v)


func _avatar(body: int, look: int) -> AvatarBase:
	var a: AvatarBase
	match body:
		WorldReader.KIND_CHARGER:
			a = ChargerAvatar.new()
		WorldReader.KIND_WARDEN:
			a = WardenAvatar.new()
		WorldReader.KIND_NEEDLE:
			a = NeedleAvatar.new()
		WorldReader.KIND_SNIPER:
			a = SniperAvatar.new()
		_:
			a = HordeAvatar.new()
	a.look_kind = look
	a.enemy_tint = VariantLooks.cast(look, Color(0, 0, 0, 0))
	a.role_glow = ActorViews.ROLE_GLOW
	if a is HordeAvatar:
		(a as HordeAvatar).setup(body)
	else:
		a.call(&"setup")
	add_child_autofree(a)
	return a


## The body colours an avatar draws with (its shared plates' and its own materials'), as html.
static func _albedos(a: AvatarBase) -> Array[String]:
	var out: Array[String] = []
	for m in a.body_looks():
		out.append((m.get_shader_parameter("albedo") as Color).to_html())
	for m in a.body_materials:
		out.append(m.albedo_color.to_html())
	return out


static func _hue_gap(a: Color, b: Color) -> float:
	var d := absf(a.h - b.h)
	return minf(d, 1.0 - d) * minf(a.s, b.s) * 2.0


func test_a_versions_textured_base_takes_its_cast_but_never_the_role_glow() -> void:
	var a := NeedleAvatar.new()
	a.look_kind = WorldReader.KIND_DIM_NEEDLE
	a.setup()
	add_child_autofree(a)
	a.set_meta(&"mats", a.body_materials)
	var cast := VariantLooks.cast(WorldReader.KIND_DIM_NEEDLE, Color(0, 0, 0, 0))
	ActorViews.tint_greys(a, cast)
	ActorViews.role_glow(a, WorldReader.KIND_NEEDLE, ActorViews.ROLE_GLOW)
	var bases := 0
	for m: StandardMaterial3D in a.body_materials:
		if not m.has_meta(ActorViews.CAST_GREY):
			continue
		bases += 1
		assert_ne(m.albedo_color, Color.WHITE, "the base takes the version's cast")
		assert_eq(m.emission_energy_multiplier, 0.0, "a cast grey never glows flat all over")
	assert_gt(bases, 0, "the model's base plates were cast")


func test_the_same_rig_gets_distinct_armour_on_all_eight_maps_in_the_vat_and_live_paths() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	for kind: int in [
		WorldReader.KIND_ARC_CASTER, WorldReader.KIND_NEEDLE, WorldReader.KIND_CHARGER
	]:
		var colours := {}
		var keys := {}
		for id in def.biomes:
			var biome: BiomeDefinition = repo.get_def(&"biomes", id)
			var cast := biome.look.enemy_tint
			var coat := EnemyPalettes.regional(kind, &"body", cast)
			if (
				kind == WorldReader.KIND_ARC_CASTER
				and id not in [&"red_canyon", &"hanging_market", &"night_rocks", &"wispwood"]
			):
				coat = coat.lerp(ArcCasterAvatar.COLOR, 0.2)
			var baked := VatBake.reference_of(kind, cast, ActorViews.ROLE_GLOW)
			assert_true(_albedos(baked).has(coat.to_html()), "%s %d VAT" % [id, kind])
			baked.free()
			var live: AvatarBase
			if kind == WorldReader.KIND_ARC_CASTER:
				live = ArcCasterAvatar.new()
			elif kind == WorldReader.KIND_NEEDLE:
				live = NeedleAvatar.new()
			else:
				live = ChargerAvatar.new()
			live.enemy_tint = cast
			live.call(&"setup")
			assert_true(_albedos(live).has(coat.to_html()), "%s %d live" % [id, kind])
			live.free()
			colours[coat.to_html()] = true
			keys[VatBake.look_key(kind, cast, ActorViews.ROLE_GLOW, Color.BLACK)] = true
			assert_eq(EnemyPalettes.regional(kind, &"eye", cast), EnemyPalettes.color(kind, &"eye"))
		assert_eq(colours.size(), 8)
		assert_eq(keys.size(), 8)
