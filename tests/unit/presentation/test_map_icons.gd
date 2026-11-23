extends GutTest
## One icon set for the map and the door runes: a rune's glyph is the map icon's own silhouette, and the curse eye
## and the event lantern are separate shapes.


func test_every_silhouette_has_shapes_inside_its_half_size() -> void:
	for kind in MapIcons.SILHOUETTES:
		var polys := MapIcons.fill_polys(kind, 10.0)
		assert_gt(polys.size(), 0, "%s has shapes" % kind)
		for poly in polys:
			for v in poly:
				assert_lte(absf(v.x), 10.001, "%s inside the half-size" % kind)
				assert_lte(absf(v.y), 10.001, "%s inside the half-size" % kind)
		assert_true(MapIcons.has(kind), "%s is drawn by the set" % kind)


func test_each_door_rune_kind_wears_a_map_icon_and_its_colour() -> void:
	for k in DoorRuneViews.Kind.values():
		var icon: StringName = DoorRuneViews.ICONS[k]
		assert_true(icon in MapIcons.SILHOUETTES, "kind %d wears a silhouette" % k)
		assert_eq(
			DoorRuneViews.COLORS[k], MapIcons.color_of(icon), "kind %d: the icon's colour" % k
		)


func test_the_rune_glyph_is_the_icons_silhouette() -> void:
	for k in DoorRuneViews.Kind.values():
		var img := DoorRuneViews.glyph(k).get_image()
		var polys := MapIcons.fill_polys(DoorRuneViews.ICONS[k], DoorRuneViews.ICON_HALF)
		var px := DoorRuneViews.TEX_PX
		var agree := 0
		var total := 0
		for y in range(0, px, 2):
			for x in range(0, px, 2):
				var at := Vector2((x + 0.5) / px * 2.0 - 1.0, (y + 0.5) / px * 2.0 - 1.0)
				if at.length() > 0.7:  # inside the icon's reach, clear of the ring
					continue
				var inside := false
				for poly in polys:
					inside = inside or Geometry2D.is_point_in_polygon(at, poly)
				total += 1
				if inside == (img.get_pixel(x, y).a > 0.5):
					agree += 1
		assert_gt(float(agree) / total, 0.92, "kind %d: the glyph matches the icon" % k)


func test_the_curse_eye_and_the_event_lantern_are_separate() -> void:
	assert_ne(DoorRuneViews.Kind.CURSE, DoorRuneViews.Kind.EVENT)
	assert_ne(
		DoorRuneViews.COLORS[DoorRuneViews.Kind.CURSE],
		DoorRuneViews.COLORS[DoorRuneViews.Kind.EVENT]
	)
	assert_ne(
		MapIcons.fill_polys(&"curse", 10.0)[0].size(), MapIcons.fill_polys(&"event", 10.0)[0].size()
	)


func test_the_curse_room_gets_the_eye_rune() -> void:
	var seen := false
	for s in 12:
		var w := RunLab.new(SharedContent.repo(), 400 + s, &"blade").floor_world()
		var reader := WorldReader.new(w)
		var curse := reader.event_curse_room()
		if curse < 0:
			continue
		for p in DoorRuneViews.plan(reader):
			if p["room"] == curse:
				seen = true
				assert_eq(p["kind"], DoorRuneViews.Kind.CURSE, "the curse room's rune is the eye")
	if not seen:
		pending("none of these seeds has a curse room")
