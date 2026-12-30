class_name ActorParts
extends RefCounted
## The pieces every actor node wears besides its body: the contact disc and the team ring under it, the dazed ring
## over a Charger and the floating health bar. Their meshes (one per size) and their unshaded materials (one per
## colour) are made once per view and shared by every actor, so a spawn builds no mesh and no material: a horde's
## top-up brings dozens of enemies in one frame, and building three meshes and three materials for each was most of
## that frame. A shared piece draws exactly as its own copy did (same sizes, colours and flags); nothing writes these
## meshes or materials per actor.

## The health bar's quad (m).
const BAR_SIZE := Vector2(ActorViews.BAR_W, 0.07)
## Draw after translucent cracks, inlays and contact flashes. Keep the hero
## one layer above enemy bars when the bodies cross in projection.
const BAR_PRIORITY := 8
## The contact disc's alpha (over the outline colour).
const DISC_ALPHA := 0.55

## The Trials uses a softer pool of team colour beneath each body.
## Set once before the view builds the shared meshes and materials.
var footlight := false
var contrast := preload("heroes/combat_cloth.gd").new()
var _contact: ImageTexture

var _meshes := {}
var _mats := {}


## The contact disc (a dark disc under the actor) and the team ring decal under `root` (identity never depends on
## body hue alone).
func add_rings(root: Node3D, radius: float, team_color: Color, outline: Color) -> MeshInstance3D:
	var contact := MeshInstance3D.new()
	contact.mesh = _disc(radius + 0.1)
	contact.material_override = _material(Color(outline, DISC_ALPHA), true, false)
	contact.position.y = 0.006
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(contact)
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh(radius)
	ring.scale = Vector3(1, 0.08, 1)
	ring.material_override = ring_material(team_color)
	ring.position.y = 0.02
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	return ring


## The dazed ring over a stunned Charger at `y` (hidden until it recovers).
func add_dazed(root: Node3D, y: float) -> MeshInstance3D:
	var dazed := MeshInstance3D.new()
	dazed.mesh = dazed_mesh()
	dazed.material_override = dazed_material()
	dazed.position.y = y
	dazed.scale = Vector3(1, 0.15, 1)
	dazed.visible = false
	dazed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dazed)
	return dazed


## The floating health bar at `y` over `root`, as in the reference; returns its pivot (BarChunks scales it toward
## its centre as HP drops).
func add_bar(root: Node3D, y: float, color: Color) -> Node3D:
	var bar_root := Node3D.new()
	bar_root.position = Vector3(0, y, 0)
	root.add_child(bar_root)
	var bar := MeshInstance3D.new()
	bar.mesh = _quad()
	bar.material_override = _material(color, false, true)
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pivot := Node3D.new()
	pivot.add_child(bar)
	bar_root.add_child(pivot)
	return pivot


## The meshes and materials made so far (tests: a spawn of a size and colour seen before makes none).
func made() -> int:
	return _meshes.size() + _mats.size()


## The same meshes and materials for EnemyBatch, which draws these pieces as instances of a batched enemy: the disc
## and the ring of an actor of contact radius `radius`, the dazed ring, the bar's quad, and their materials.
func disc_mesh(radius: float) -> Mesh:
	return _disc(radius + 0.1)


func ring_mesh(radius: float) -> Mesh:
	if not footlight:
		return _band(radius + .20)
	var key := [&"light", radius]
	if not _meshes.has(key):
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (radius + 0.36) * 2.36
		_meshes[key] = plane
	return _meshes[key]


## Flattening a PrimitiveMesh reads its vertex data from the renderer. Do
## this under cover, once per size. Unknown sizes still build on demand.
func queue_batch_rings(q: ViewBuildQueue, reader: WorldReader) -> void:
	if not ViewPrefs.enemy_vat or not ActorViews.batch_enemies:
		return
	var kinds: Array[int] = EnemyBatch.KINDS.duplicate()
	kinds.append_array(VatCrowd.VARIANT_KINDS)
	for radius in reader.enemy_contact_radii(kinds):
		q.add("warm_ring", batch_ring.bind(radius))
	q.add("warm_dazed", batch_dazed)


func batch_ring(radius: float) -> ArrayMesh:
	var key := [&"batch_ring", radius, footlight]
	if not _meshes.has(key):
		_meshes[key] = EnemyBatch.flattened(ring_mesh(radius), EnemyBatch.RING_FLAT)
	return _meshes[key]


func batch_dazed() -> ArrayMesh:
	if not _meshes.has(&"batch_dazed"):
		_meshes[&"batch_dazed"] = EnemyBatch.flattened(dazed_mesh(), EnemyBatch.DAZED_FLAT)
	return _meshes[&"batch_dazed"]


func dazed_mesh() -> Mesh:
	return _torus(0.22, 0.3)


func bar_mesh() -> Mesh:
	return _quad()


func disc_material(outline: Color) -> Material:
	return _material(Color(outline, DISC_ALPHA), true, false)


func ring_material(team_color: Color) -> Material:
	if not footlight:
		var band_key := [&"team_band", team_color]
		if not _mats.has(band_key):
			var band := ShaderMaterial.new()
			band.shader = preload("team_band.gdshader")
			band.set_shader_parameter(&"team", team_color)
			band.set_shader_parameter(&"keeper", team_color == ThemePalette.color(&"player_core"))
			band.render_priority = -4
			_mats[band_key] = band
		return _mats[band_key]
	var key := [&"light", team_color]
	if not _mats.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("footlight.gdshader")
		material.set_shader_parameter(&"team", team_color)
		material.render_priority = -4
		_mats[key] = material
	return _mats[key]


func dazed_material() -> Material:
	return _material(ThemePalette.color(&"proj_hostile").lightened(0.3), false, false)


func bar_material(color: Color) -> Material:
	return _material(color, false, true)


## Light the existing coat through large enemies. The live hood and poncho
## keep their animation, wardrobe material and the player's facing.
func light_keeper(avatar: PlayerAvatar) -> void:
	if not footlight:
		contrast.bind_hero(avatar)
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("keeper_silhouette.gdshader")
	mat.render_priority = 6
	if is_instance_valid(avatar.cloak):
		avatar.cloak.material_overlay = mat
	if is_instance_valid(avatar.hood):
		for child in avatar.hood.get_children():
			if child is MeshInstance3D and child != avatar.visor:
				child.material_overlay = mat


func _disc(r: float) -> CylinderMesh:
	var key := [&"disc", r]
	if not _meshes.has(key):
		var disc := CylinderMesh.new()
		disc.top_radius = r
		disc.bottom_radius = r
		disc.height = 0.01
		disc.rings = 0  # Straight sides need no intermediate rows.
		disc.cap_bottom = false
		_meshes[key] = disc
	return _meshes[key]


## CylinderMesh maps its upward cap into the lower-left UV quadrant.
## Fade out before the edge, including the vertical strip around the cap.
func _contact_texture() -> ImageTexture:
	if _contact == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.36, 0.7, 0.89, 1.0])
		g.colors = PackedColorArray(
			[
				Color.WHITE,
				Color.WHITE,
				Color(Color.WHITE, 0.76),
				Color(Color.WHITE, 0.21),
				Color(Color.WHITE, 0.0)
			]
		)
		# Actor pools are built on a worker. Finish the pixels before publishing a
		# texture so a deferred gradient update can't race a change of dimensions.
		var image := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		image.fill(Color(Color.WHITE, 0.0))
		for y in range(64, 128):
			for x in 64:
				var uv := Vector2(x, y) / 127.0
				var radius := uv.distance_to(Vector2(0.25, 0.75)) * 4.0
				image.set_pixel(x, y, g.sample(minf(1.0, radius)))
		_contact = ImageTexture.create_from_image(image)
	return _contact


## Thin, flat strip centred exactly on the previous team ring. UV.x
## is signed distance in metres, UV.y counts four sectors. This keeps
## the stroke equally thin under a small enemy and a large boss.
func _band(r: float) -> ArrayMesh:
	var key := [&"band", r]
	if _meshes.has(key):
		return _meshes[key]
	var sides := 64 if r < 1.4 else 96
	var xyz := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in sides + 1:
		var u := float(i) / float(sides)
		var axis := Vector3(cos(u * TAU), 0.0, sin(u * TAU))
		for x: float in [-.15, .15]:
			xyz.append(axis * (r + x))
			normals.append(Vector3.UP)
			uv.append(Vector2(x, u * 4.0))
		if i < sides:
			for j: int in [0, 1, 2, 1, 3, 2]:
				indices.append(i * 2 + j)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xyz
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var band := ArrayMesh.new()
	band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[key] = band
	return band


func _torus(inner: float, outer: float) -> TorusMesh:
	var key := [&"torus", inner, outer]
	if not _meshes.has(key):
		var torus := TorusMesh.new()
		torus.inner_radius = inner
		torus.outer_radius = outer
		# Keep the 64 steps around the silhouette. The tube is compressed
		# vertically to 8 or 15 percent and uses an unshaded material.
		torus.ring_segments = 8
		_meshes[key] = torus
	return _meshes[key]


func _quad() -> QuadMesh:
	if not _meshes.has(&"bar"):
		var quad := QuadMesh.new()
		quad.size = BAR_SIZE
		_meshes[&"bar"] = quad
	return _meshes[&"bar"]


## An unshaded material of colour `c`: `alpha` blends it (the disc), `billboard` turns it to the camera, kept at its
## scale and drawn over everything (the bar).
func _material(c: Color, alpha: bool, billboard: bool) -> StandardMaterial3D:
	var key := [c, alpha, billboard]  # The exact colour (a value key)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if alpha:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = _contact_texture()
			m.texture_repeat = false
		if billboard:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
			m.no_depth_test = true
			# With opaque rendering, a translucent floor mark was blended on
			# top of this quad even though the bar ignores depth.
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			m.render_priority = BAR_PRIORITY + int(c == ThemePalette.color(&"player_bar"))
		_mats[key] = m
	return _mats[key]
