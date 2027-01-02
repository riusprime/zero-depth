extends Node3D
## Presentation of the arena and the attacks. The actor itself belongs to
## BossAvatars. All coordinates in the draw batches are local to the arena.
const Dais := preload("dais.gd")
const Ruptures := preload("ruptures.gd")
const Salvo := preload("salvo.gd")
const Ray := preload("ray.gd")
const Wells := preload("wells.gd")
const Tethers := preload("tethers.gd")
const Incursions := preload("incursions.gd")
var rifts := Incursions.new()
var island := Dais.new()
var anchors := Tethers.new()
var bursts := Ruptures.new()
var shots := Salvo.new()
var ray := Ray.new()
var wells := Wells.new()
var scene := {}
var hero := Vector3.ZERO
var clock := 0.0
var _skip := false


static func mount(q: ViewBuildQueue, host: Node3D, stage: StageView) -> Node3D:
	var arena = new()
	arena.name = "HeartArena"
	arena.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	host.add_child(arena)
	q.add("abyss_ring", arena.island.build.bind(arena, stage))
	q.add("abyss_plaza", arena.island.pavers.build.bind(arena))
	q.add("abyss_arcade", arena.island.arcades.build.bind(arena))
	q.add("abyss_obelisks", arena.anchors.build.bind(arena))
	q.add("abyss_ruptures", arena.bursts.build.bind(arena))
	q.add("abyss_salvo", arena.shots.build.bind(arena))
	q.add("abyss_wells", arena.wells.build.bind(arena))
	q.add("abyss_ray", arena.ray.build.bind(arena))
	q.add("abyss_rifts", arena.rifts.build.bind(arena))
	return arena


func sync(reader: WorldReader) -> void:
	var record := reader.abyss()
	bursts.hear(reader, record)
	shots.sample(reader, record)
	rifts.sample(reader, record)
	feed(record, reader.player_pos())


func feed(record: Dictionary, player: Vector2) -> void:
	hero = SimPlane.to_3d(player)
	if record.is_empty():
		if not scene.is_empty():
			island.feed(record, hero)
		scene = {}
		hide()
		return
	scene = record
	position = SimPlane.to_3d(scene.center)
	visible = bool(scene.active) or position.distance_squared_to(hero) < 33.0 * 33.0
	island.feed(scene, hero)
	if visible:
		_skip = true
		_frame(0.0)


func _process(delta: float) -> void:
	if not visible or scene.is_empty():
		return
	if not ViewPrefs.reduced_motion:
		clock += clampf(delta, 0.0, 0.05)
	if _skip:
		_skip = false
	else:
		_frame(Engine.get_physics_interpolation_fraction())


func _frame(fraction: float) -> void:
	island.draw(scene, hero, clock, fraction)
	anchors.feed(scene, hero, clock, fraction)
	bursts.draw(hero, clock, fraction)
	shots.draw(scene, clock, fraction)
	wells.draw(scene, clock, fraction, hero)
	ray.draw(scene, hero, clock, fraction)
	if rifts.mouths != null:
		rifts.draw(scene, hero, clock, fraction)
