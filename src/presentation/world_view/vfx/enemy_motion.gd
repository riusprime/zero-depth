extends RefCounted
## Footfalls, wakes and the instant a body releases an attack. A read of
## actor columns covers VAT, native batches, critter surges and live rigs.
## These accents run last in VfxLayer, behind all gameplay effects. Only
## small pieces leave a body, never a new damage boundary or projectile.

enum Mark {
	NONE,
	STEP,
	STONE,
	STEEL,
	ASH,
	ICE,
	LEAF,
	GLIDE,
	SILK,
	PULL,
	SLAM,
	BASH,
	SWIPE,
	RUSH,
	FIRE,
	CAST,
	TOLL,
	GLASS,
	DROP,
}

## [travel, release, material / light tint, emission height in metres].
## The trace uses travel distance. A charge leaves a wake even on a short
## active state. A stationary caster sheds or draws motes on its own beat.
const LOOKS := {
	WorldReader.KIND_CHARGER: [Mark.STEP, Mark.RUSH, Color("#ffb177"), 0.39],
	WorldReader.KIND_WARDEN: [Mark.STONE, Mark.SLAM, Color("#ffb36c"), 0.19],
	WorldReader.KIND_NEEDLE: [Mark.STEEL, Mark.FIRE, Color("#a9deff"), NeedleAvatar.MUZZLE_AT.y],
	WorldReader.KIND_HATCHLING: [Mark.STEP, Mark.RUSH, Color("#ffcf88"), 0.25],
	WorldReader.KIND_ARC_CASTER: [Mark.GLIDE, Mark.CAST, Color("#c298ff"), 1.21],
	WorldReader.KIND_BOMB_DRONE: [Mark.GLIDE, Mark.DROP, Color("#ffbc53"), 1.39],
	WorldReader.KIND_LENS_DRONE: [Mark.GLIDE, Mark.FIRE, Color("#e2b5ff"), LensDroneAvatar.HOVER_Y],
	WorldReader.KIND_SWARMER: [Mark.STEP, Mark.SWIPE, Color("#ff9a68"), 0.24],
	WorldReader.KIND_SPLITTER: [Mark.STEP, Mark.SWIPE, Color("#ffb362"), 0.59],
	WorldReader.KIND_SPLITLING: [Mark.STEP, Mark.SWIPE, Color("#ffc685"), 0.34],
	WorldReader.KIND_SHIELD_BEARER: [Mark.STONE, Mark.BASH, Color("#ffd084"), 0.67],
	WorldReader.KIND_MENDER: [Mark.GLIDE, Mark.CAST, Color("#81ffc4"), 1.14],
	WorldReader.KIND_MINE_LAYER: [Mark.STEEL, Mark.DROP, Color("#ffe28d"), 0.29],
	WorldReader.KIND_SNIPER: [Mark.STEEL, Mark.FIRE, Color("#bfe9ff"), SniperAvatar.MUZZLE_AT.y],
	WorldReader.KIND_RUBBLE_WARDEN: [Mark.STONE, Mark.SLAM, Color("#9fc2da"), 0.22],
	WorldReader.KIND_DIM_NEEDLE:
	[Mark.STEEL, Mark.FIRE, Color("#b2bcff"), NeedleAvatar.MUZZLE_AT.y],
	WorldReader.KIND_EMBER_CHARGER: [Mark.ASH, Mark.RUSH, Color("#ff8428"), 0.39],
	WorldReader.KIND_FROST_CHARGER: [Mark.ICE, Mark.RUSH, Color("#8dddff"), 0.39],
	WorldReader.KIND_SPLIT_SNIPER:
	[Mark.STEEL, Mark.FIRE, Color("#f0adff"), SniperAvatar.MUZZLE_AT.y],
	WorldReader.KIND_WIRE_WEAVER: [Mark.STEEL, Mark.CAST, Color("#96d8ff"), 0.61],
	WorldReader.KIND_SCRAP_HOUND: [Mark.STEEL, Mark.RUSH, Color("#ffab62"), 0.29],
	WorldReader.KIND_ROCK_LURKER: [Mark.STONE, Mark.SLAM, Color("#d2b69a"), 0.18],
	WorldReader.KIND_STONE_THROWER: [Mark.STONE, Mark.BASH, Color("#ffbf7e"), 0.98],
	WorldReader.KIND_KILN_BEETLE: [Mark.ASH, Mark.SLAM, Color("#ff9c36"), 0.22],
	WorldReader.KIND_CINDER_PRIEST: [Mark.ASH, Mark.CAST, Color("#ffae4d"), 1.21],
	WorldReader.KIND_FROST_SPITTER: [Mark.ICE, Mark.CAST, Color("#8adfff"), 0.58],
	WorldReader.KIND_GLACIER_TURTLE: [Mark.ICE, Mark.SLAM, Color("#bcf4ff"), 0.19],
	WorldReader.KIND_STAR_WARPER: [Mark.GLIDE, Mark.GLASS, Color("#e6bcff"), 0.84],
	WorldReader.KIND_GRAVITY_NODE: [Mark.PULL, Mark.NONE, Color("#91baff"), 1.09],
	WorldReader.KIND_DUST_MITE: [Mark.STEP, Mark.NONE, Color("#dfaf7d"), 0.08],
	WorldReader.KIND_CAVE_BAT: [Mark.SILK, Mark.NONE, Color("#bda2ec"), 0.58],
	WorldReader.KIND_EMBER_FLEA: [Mark.ASH, Mark.NONE, Color("#ff9333"), 0.14],
	WorldReader.KIND_ICE_CRAB: [Mark.ICE, Mark.NONE, Color("#a0e9ff"), 0.1],
	WorldReader.KIND_VOID_MOTE: [Mark.GLIDE, Mark.NONE, Color("#deafff"), 0.48],
	WorldReader.KIND_VOID_STALKER: [Mark.STEP, Mark.GLASS, Color("#c2a2ff"), 0.34],
	WorldReader.KIND_VOID_SENTRY: [Mark.PULL, Mark.FIRE, Color("#ffb371"), 0.94],
	WorldReader.KIND_VOID_RAY: [Mark.GLIDE, Mark.GLASS, Color("#f992ec"), 0.72],
	WorldReader.KIND_VOID_BLOOM: [Mark.PULL, Mark.CAST, Color("#f59eff"), 0.81],
	WorldReader.KIND_VOID_WEAVER: [Mark.STEP, Mark.FIRE, Color("#e594ff"), 0.7],
	WorldReader.KIND_VOID_KNIGHT: [Mark.GLIDE, Mark.CAST, Color("#dd94ff"), 1.11],
	WorldReader.KIND_FAULT_REGENT: [Mark.GLIDE, Mark.SLAM, Color("#ffb561"), 1.44],
	WorldReader.KIND_STAR_MOTE: [Mark.GLIDE, Mark.NONE, Color("#ffe6a1"), 0.48],
	WorldReader.KIND_ACORN_BEETLE: [Mark.LEAF, Mark.NONE, Color("#bbde6b"), 0.12],
	WorldReader.KIND_BRASS_TICK: [Mark.STEEL, Mark.NONE, Color("#ffcb68"), 0.11],
	WorldReader.KIND_CLAY_SCARAB: [Mark.STEP, Mark.NONE, Color("#fa8f58"), 0.11],
	WorldReader.KIND_BRIAR_CHARGER: [Mark.LEAF, Mark.RUSH, Color("#bae956"), 0.42],
	WorldReader.KIND_ECHO_WARDEN: [Mark.STONE, Mark.TOLL, Color("#ffca78"), 0.62],
	WorldReader.KIND_SLING_NEEDLE:
	[Mark.STEEL, Mark.FIRE, Color("#ffbe6e"), NeedleAvatar.MUZZLE_AT.y],
	WorldReader.KIND_ROOTBINDER: [Mark.LEAF, Mark.CAST, Color("#dbf673"), 0.87],
	WorldReader.KIND_THORNBACK: [Mark.LEAF, Mark.GLASS, Color("#ffb139"), 0.62],
	WorldReader.KIND_BELL_KEEPER: [Mark.STEEL, Mark.TOLL, Color("#daa2ff"), 0.73],
	WorldReader.KIND_CHAIN_WRAITH: [Mark.GLIDE, Mark.SWIPE, Color("#d9acff"), 0.87],
	WorldReader.KIND_CARPET_RIDER: [Mark.SILK, Mark.RUSH, Color("#ff8d8a"), 0.34],
	WorldReader.KIND_GLASSBLOWER: [Mark.GLIDE, Mark.GLASS, Color("#ffcd74"), 0.84],
	WorldReader.KIND_BREAKER: [Mark.STONE, Mark.SLAM, Color("#ffc35b"), 0.49],
	WorldReader.KIND_RIFT_HUNTER: [Mark.GLIDE, Mark.SWIPE, Color("#d395ff"), 0.83],
	WorldReader.KIND_CONDUIT: [Mark.GLIDE, Mark.CAST, Color("#87f2eb"), 1.48],
	WorldReader.KIND_IRON_DUELIST: [Mark.STEEL, Mark.SWIPE, Color("#fc8052"), 1.04],
	WorldReader.KIND_RAMPART: [Mark.STONE, Mark.RUSH, Color("#fdb447"), 0.54],
	WorldReader.KIND_STANDARD_BEARER: [Mark.STEP, Mark.CAST, Color("#58e7b8"), 1.44],
	WorldReader.KIND_HARPOONER: [Mark.STEEL, Mark.FIRE, Color("#60d6ff"), EliteAvatar.HOOK_START.y],
	# Bosses already own their impacts. Add weight to the feet and a local
	# recoil at release, leaving the attack-specific timing and shapes intact.
	WorldReader.KIND_GATEKEEPER: [Mark.STONE, Mark.BASH, Color("#ffad6d"), 0.55],
	WorldReader.KIND_BROOD_MOTHER: [Mark.STEP, Mark.CAST, Color("#cbef7d"), 0.69],
	WorldReader.KIND_SIEGE_ENGINE: [Mark.STEEL, Mark.BASH, Color("#ffb762"), 0.62],
	WorldReader.KIND_WARLORD: [Mark.STONE, Mark.BASH, Color("#ffe193"), 0.68],
	WorldReader.KIND_HIVE_LENS: [Mark.GLIDE, Mark.CAST, Color("#9eedff"), 1.27],
	WorldReader.KIND_FOUNDRY: [Mark.ASH, Mark.BASH, Color("#ff9842"), 0.61],
	WorldReader.KIND_TIDECALLER: [Mark.GLIDE, Mark.CAST, Color("#81f4ff"), 1.23],
	WorldReader.KIND_TWIN_WARDEN: [Mark.STEEL, Mark.BASH, Color("#ffc569"), 0.62],
	WorldReader.KIND_TWIN_WARDEN_VIOLET: [Mark.GLIDE, Mark.CAST, Color("#bc9df9"), 1.05],
	WorldReader.KIND_CLOCKWORK_JUDGE: [Mark.STEEL, Mark.TOLL, Color("#ffe190"), 1.12],
	WorldReader.KIND_LANTERN_SHADE: [Mark.GLIDE, Mark.CAST, Color("#a3c6ff"), 1.12],
	WorldReader.KIND_COLOSSUS: [Mark.STONE, Mark.BASH, Color("#e5be8c"), 0.56],
	WorldReader.KIND_PRISM: [Mark.GLIDE, Mark.GLASS, Color("#96f6ff"), 1.28],
	WorldReader.KIND_NEMESIS: [Mark.GLIDE, Mark.CAST, Color("#deabff"), 0.9],
	WorldReader.KIND_GRAFTHEART: [Mark.LEAF, Mark.CAST, Color("#b7ec69"), 0.94],
	WorldReader.KIND_TOLLMASTER: [Mark.STEEL, Mark.TOLL, Color("#d89cff"), 1.2],
	WorldReader.KIND_SILK_LEVIATHAN: [Mark.SILK, Mark.CAST, Color("#ffc467"), 0.98],
}

const TRAIL_CAP := 24
const RELEASE_CAP := 16
const ROCK_CAP := 56
const CHIP := &"footstone"
const CUT := &"claw"
const MAX_AGE := 24

# The per-actor history dies on despawn. The two shorter queues have
# separate limits so a wave of footsteps cannot evict attack accents.
var _tracks: Dictionary[int, Track] = {}
var _trails: Array[Beat] = []
var _releases: Array[Beat] = []
var _actors: ActorViews
var _stone := GroundSlamViews.STONE
var _gen := 0
var _tick := -1
var _trail_limit := TRAIL_CAP
var _release_limit := RELEASE_CAP


class Track:
	var kind: int
	var radius: float
	var state: int
	var at: Vector2
	var stride := 0.0
	var last := -1
	var side := 1.0
	var hand := 0
	var next_mote := 0


class Beat:
	var mark: Mark
	var kind: int
	var at: Vector3
	var front: Vector3
	var side: Vector3
	var radius: float
	var tint: Color
	var height: float
	var seed: int
	var born: int
	var life: float


func prepare(layer: VfxCore, actors: ActorViews, stone: Color) -> void:
	_actors = actors
	_stone = stone
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.roughness = 0.95
	mat.metallic_specular = 0.15
	layer._pool(CHIP, GroundSlamViews.rock_mesh(), mat, ROCK_CAP)
	var edge := StandardMaterial3D.new()
	edge.vertex_color_use_as_albedo = true
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	layer._pool(CUT, _claw_mesh(), edge, RELEASE_CAP)
	layer.drawers.append(draw_fx)


# A tapered cut with a hot spine. Both halves tilt in height and flare
# radially so the arc reads from the iso camera at every attack bearing.
static func _claw_mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for k in 19:
		var q := float(k) / 18.0
		var angle := (q - 1.0) * 1.52
		var axis := Vector3(cos(angle), 0.0, sin(angle))
		var breadth := sin(PI * q) * (0.25 + 0.95 * q)
		var center := axis + Vector3.UP * ((1.0 - q) * 0.39)
		for j in 3:
			var offset := float(j - 1) * breadth
			points.append(center + (axis * 0.16 - Vector3.UP * 0.14) * offset)
			colors.append(Color(Color.WHITE, sqrt(q) if j == 1 else 0.0))
			if k == 0 or j == 0:
				continue
			var i := points.size() - 1
			indices.append_array(PackedInt32Array([i - 4, i - 3, i, i - 4, i, i - 1]))
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func sync(reader: WorldReader) -> void:
	var now := reader.tick()
	if now < _tick or now - _tick > MAX_AGE:
		_tracks.clear()
		_releases.clear()
		_trails.clear()
	var elapsed := maxi(1, now - _tick)
	_tick = now
	var scale: float = AttackFormCanvas.DENSITY_PARTICLES.get(ViewPrefs.effects_density, 1.0)
	_trail_limit = 0 if ViewPrefs.reduced_motion else ceili(TRAIL_CAP * scale)
	_release_limit = ceili(RELEASE_CAP * scale)
	_trim(_trails, _trail_limit)
	_trim(_releases, _release_limit)
	var ids := reader.actor_ids_column()
	var kinds := reader.actor_kinds_column()
	var xs := reader.actor_pos_x_column()
	var ys := reader.actor_pos_y_column()
	var eggs := reader.any_egg()
	_gen += 1
	var seen := 0
	# Rotate the first slot to share a full trail budget among a surge.
	var count := ids.size() - 1
	var first := int(fposmod(now * 0.61803398875, 1.0) * count)
	for slot in count:
		var i := slot + first + 1
		if i > count:
			i -= count
		var kind := kinds[i]
		var id := ids[i]
		if (
			not LOOKS.has(kind)
			or _actors.hoisted.has(id)
			or id == _actors._cart_id
			or not _actors._anim_on.get(id, true)
		):
			_tracks.erase(id)
			continue
		var state := reader.actor_state(i)  # LatchedReader keeps even a one-tick release.
		if state == WorldReader.STATE_SPAWN or state > WorldReader.STATE_RECOVER:
			_tracks.erase(id)
			continue
		if (
			(eggs and reader.actor_egg_permille(i) >= 0)
			or (kind == WorldReader.KIND_ROCK_LURKER and reader.lurker_hidden(i))
			or (kind == WorldReader.KIND_RIFT_HUNTER and reader.elite_vanished(i))
			or (WorldReader.is_boss_kind(kind) and reader.boss_hidden(i))
		):
			_tracks.erase(id)
			continue
		var at := Vector2(xs[i], ys[i])
		var track: Track = _tracks.get(id)
		if track == null or track.kind != kind:
			track = Track.new()
			track.kind = kind
			track.at = at
			track.state = state
			track.radius = clampf(reader.actor_radius(i), 0.19, 0.94)
			track.stride = fposmod(id * 0.61803398875, 1.0)
			track.next_mote = now + (id * 7) % 17
			track.hand = reader.actor_spell(i)
			_tracks[id] = track
		var delta := at - track.at
		track.at = at
		track.last = _gen
		seen += 1
		var style: Array = LOOKS[kind]
		if (
			(
				state != track.state
				or kind == WorldReader.KIND_CINDER_PRIEST
				or kind == WorldReader.KIND_MENDER
				or (state == WorldReader.STATE_WINDUP and style[1] == Mark.TOLL)
			)
			and style[1] != Mark.NONE
		):
			_attack(reader, i, track, state, style)
		track.state = state
		if _trails.size() < _trail_limit:
			_travel(reader, i, track, delta, elapsed, style)
	# No history held past death. Do not retain the sim's columns or actors.
	if _tracks.size() != seen:
		for id: int in _tracks.keys():
			if _tracks[id].last != _gen:
				_tracks.erase(id)


func _trim(queue: Array[Beat], maximum: int) -> void:
	var n := 0
	for beat in queue:
		if _tick - beat.born < beat.life and n < maximum:
			queue[n] = beat
			n += 1
	queue.resize(n)


func _attack(reader: WorldReader, i: int, track: Track, state: int, style: Array) -> void:
	var release := state == WorldReader.STATE_ACTIVE and track.state != state
	var kind := track.kind
	if kind == WorldReader.KIND_BELL_KEEPER or kind == WorldReader.KIND_ECHO_WARDEN:
		# The first toll goes immediately to another WINDUP.
		var hand := reader.actor_spell(i)
		release = (
			release
			or (state == WorldReader.STATE_WINDUP and track.state == state and hand > track.hand)
		)
		# Bell Keeper's first blow uses +Z and the second uses -Z.
		# Echo Warden only has a clapper on the +Z gauntlet.
		var second := kind == WorldReader.KIND_BELL_KEEPER and state == WorldReader.STATE_ACTIVE
		track.side = -1.0 if second else 1.0
		track.hand = hand
	elif kind == WorldReader.KIND_MENDER:
		var target := reader.actor_heal_target(i)
		release = target > 0 and target != track.hand
		track.hand = target
	elif kind == WorldReader.KIND_CINDER_PRIEST:
		var pulse := reader.priest_pulse(i)
		release = pulse == 0 and track.hand > 770
		track.hand = pulse
	if release and _releases.size() < _release_limit:
		var front := Vector2.from_angle(SimPlane.yaw_of(reader.actor_facing(i)))
		var mark: Mark = style[1]
		if (
			kind == WorldReader.KIND_IRON_DUELIST
			and reader.elite_attack(i) == WorldReader.ELITE_ABILITY
		):
			mark = Mark.RUSH
		elif (
			kind == WorldReader.KIND_STANDARD_BEARER
			and reader.elite_attack(i) == WorldReader.ELITE_BASIC
		):
			mark = Mark.SLAM
		_emit(track, style, mark, front, reader.actor_id(i), true)


func _travel(
	reader: WorldReader, i: int, track: Track, delta: Vector2, elapsed: int, style: Array
) -> void:
	var kind := track.kind
	var mark: Mark = style[0]
	var rush: bool = track.state == WorldReader.STATE_ACTIVE and style[1] == Mark.RUSH
	var casting: bool = (
		track.state == WorldReader.STATE_WINDUP and style[1] in [Mark.CAST, Mark.GLASS]
	)
	var pulse := (
		kind == WorldReader.KIND_GRAVITY_NODE
		or (kind == WorldReader.KIND_MENDER and track.hand > 0)
		or (kind == WorldReader.KIND_CINDER_PRIEST and track.hand > 0)
	)
	if (pulse or casting) and _tick >= track.next_mote:
		track.next_mote = _tick + (16 if pulse else 10)
		var front := Vector2.from_angle(SimPlane.yaw_of(reader.actor_facing(i)))
		_emit(track, style, Mark.PULL, front, reader.actor_id(i), false)
		return
	if (track.state != WorldReader.STATE_MOVE and not rush) or delta == Vector2.ZERO:
		return
	# Don't bridge a warp or snap. Accumulate actual travel, not elapsed
	# time, so stopped feet never kick and slow monsters take longer steps.
	var distance := delta.length()
	if distance > 0.48 * elapsed + 0.12:
		return
	var stride := 0.43 + track.radius * 0.67
	if rush:
		stride = 0.34
	elif mark == Mark.GLIDE or mark == Mark.SILK:
		stride *= 0.76
	track.stride += distance / stride
	if track.stride >= 1.0:
		track.stride = fposmod(track.stride, 1.0)
		_emit(track, style, mark, delta / distance, reader.actor_id(i), false)


func _emit(
	track: Track, style: Array, mark: Mark, direction: Vector2, id: int, attack: bool
) -> void:
	var at := _actors._grounded(track.at)
	if _actors.cull != null and not _actors.cull.shows(at, 2.4):
		return
	var beat := Beat.new()
	beat.mark = mark
	beat.kind = track.kind
	beat.radius = track.radius
	beat.tint = style[2]
	beat.height = style[3]
	beat.seed = id * 613 + _tick * 41
	beat.born = _tick
	beat.at = at
	beat.front = SimPlane.to_3d(direction)
	beat.side = beat.front.cross(Vector3.UP) * track.side
	track.side = -track.side
	if mark == Mark.FIRE:
		beat.at += _barrel(id, beat)
	if attack:
		beat.life = 19.0 if mark == Mark.SLAM or mark == Mark.TOLL else 13.0
		_releases.append(beat)
	else:
		beat.life = 21.0 if mark == Mark.PULL or mark == Mark.LEAF else 15.0
		_trails.append(beat)


# Read the actual articulated barrel only on the release, never every crowd
# frame. Native avatars expose this in facing space without leaving the batch.
func _barrel(id: int, b: Beat) -> Vector3:
	if b.kind == WorldReader.KIND_HARPOONER:
		var tip := EliteAvatar.HOOK_START
		return b.front * tip.x + Vector3.UP * tip.y + b.front.cross(Vector3.UP) * tip.z
	var root := _actors.actor_node(id)
	if root != null and root.has_meta(&"enemy_avatar"):
		var avatar: AvatarBase = root.get_meta(&"enemy_avatar")
		if avatar is NeedleAvatar or avatar is SniperAvatar:
			var tip: Vector3 = avatar.muzzle_at()
			return b.front * tip.x + Vector3.UP * tip.y + b.front.cross(Vector3.UP) * tip.z
	return b.front * (b.radius + 0.19) + Vector3.UP * b.height


func draw_fx(layer: VfxCore) -> void:
	var now := layer.now()
	var still := ViewPrefs.reduced_motion
	var sparse := layer.density < 0.7 or layer.sprites_asked > VfxCore.MAX_SPRITES * 0.6
	for beat in _releases:
		var age := (now - beat.born) / beat.life
		if age >= 0.0 and age < 1.0:
			_release(layer, beat, age, still, sparse)
	if still or layer.sprites_asked >= VfxCore.MAX_SPRITES * 0.75:
		return
	for beat in _trails:
		var age := (now - beat.born) / beat.life
		if age >= 0.0 and age < 1.0:
			_wake(layer, beat, age, sparse)


func _wake(layer: VfxCore, b: Beat, u: float, sparse: bool) -> void:
	var r := b.radius
	var s := 0.41 + 1.42 * r
	var ease := u * (2.0 - u)
	var arc := 4.0 * u * (1.0 - u)
	var tint := Color(b.tint, 1.0 - u * u)
	var foot := b.at + (b.side * 0.75 - b.front * 0.55) * r
	var out := b.side * 0.45 - b.front
	var tip := foot + out * (0.32 * ease * s) + Vector3.UP * (0.06 + 0.17 * arc * s)
	match b.mark:
		Mark.STEP, Mark.STONE:
			var heavy := b.mark == Mark.STONE
			_dust(layer, foot + out * 0.17 * ease, s * (1.4 if heavy else 1.0), u, b.seed)
			if not sparse or heavy:
				_rock(layer, foot, out, s * (1.1 if heavy else 0.77), u, b.seed, b.tint)
			if heavy and not sparse:
				_rock(layer, foot, b.side, s * 0.85, u, b.seed + 11, b.tint)
		Mark.STEEL:
			var tail := tip - out * (0.38 * s * (1.0 - ease))
			layer.streak(&"spark", tail, tip, 0.082 * s, tint, 2)
			if not sparse:
				_rock(layer, foot, out, s * 0.67, u, b.seed, b.tint)
		Mark.ASH:
			var p := tip + Vector3.UP * (0.39 * s * u)
			layer.sprite(&"ember", p, s * (0.34 - 0.2 * u), Color(Color.WHITE, 1.0 - u), 3, 2.4 * u)
			if not sparse:
				layer.sprite(&"glow", p, 0.55 * s, Color(b.tint, 0.51 * (1.0 - u)), 0, 0.0)
		Mark.ICE:
			var skim := foot + out * (0.46 * ease * s) + Vector3.UP * 0.06
			layer.streak(&"spark", foot + Vector3.UP * 0.06, skim, 0.087 * s, tint, 2)
			if not sparse:
				layer.sprite(&"steam", tip, 0.63 * s, Color(b.tint, 0.45 * (1.0 - u)), 0, 0.5 * u)
		Mark.LEAF:
			# Thin, tumbling green flakes in the same lit draw as the grit.
			var drift := tip + b.side * (0.13 * sin(u * TAU)) + Vector3.UP * (0.22 * arc * s)
			var axes := Basis(b.front, 1.3 + u * 5.4) * Basis(Vector3.UP, u * 3.2)
			var size := Vector3(0.28, 0.045, 0.16) * s * (1.0 - u * u)
			layer._put(CHIP, Transform3D(axes * Basis.from_scale(size), drift), b.tint, 0, 0.0, 0.0)
			if not sparse:
				layer.sprite(&"spark", drift, s * 0.15, tint, 3, 0.6)
		Mark.GLIDE, Mark.SILK:
			# Alternate the left and right wake, leaving each one suspended
			# where it peeled off the moving wing, carpet or hovering core.
			var origin := b.at + Vector3.UP * b.height + (b.side - b.front * 0.55) * r
			var wave := b.side * (0.13 * ease) + Vector3.UP * (0.12 * arc - 0.16 * u)
			var end := origin + wave - b.front * (0.51 * s * ease)
			var start := origin - b.front * (0.64 * s) + wave * 0.3
			layer.streak(&"spark", start, end, s * 0.115, Color(tint, tint.a * 0.78), 2)
			if not sparse and b.mark == Mark.GLIDE:
				layer.sprite(&"spark", end, s * 0.21, tint, 0, u * 1.54)
		Mark.PULL:
			# A helical lift from the ground into the casting hand.
			var theta := u * 2.7 + float(b.seed % 13)
			var axis := b.front * cos(theta) + b.side * sin(theta)
			var p := b.at + axis * r * (2.08 - u) + Vector3.UP * (0.17 + b.height * u)
			var gain := sin(PI * u)
			if b.kind == WorldReader.KIND_GRAVITY_NODE:
				var xf := Basis(axis, theta) * Basis.from_scale(Vector3(0.16, 0.14, 0.19) * gain)
				layer._put(CHIP, Transform3D(xf, p), _stone.lightened(0.24), 0, 0.0, 0.0)
			layer.sprite(&"spark", p, s * 0.25, Color(b.tint, gain), 0, theta)
			if not sparse:
				layer.sprite(&"glow", p, s * 0.52, Color(b.tint, 0.63 * gain), 0, 0.0)


func _dust(layer: VfxCore, p: Vector3, s: float, u: float, seed: int) -> void:
	var tint := Color(_stone.lightened(0.41), 0.58 * (1.0 - u))
	layer.sprite(
		&"smoke", p + Vector3.UP * s * (0.13 + 0.17 * u), s * (0.36 + 0.55 * u), tint, seed % 4, u
	)


## A single ballistic throw and a smaller skip, both meeting the same
## ground height. Shorter fragments lose height and settle sooner.
func _rock(
	layer: VfxCore, p: Vector3, dir: Vector3, s: float, u: float, seed: int, tint: Color
) -> void:
	var k := 0.69 + 0.52 * VfxCore.h(seed, 1)
	var skip := u > 0.73
	var t := (u - 0.73) / 0.27 if skip else u / 0.73
	var y := (0.036 if skip else 0.23) * k * s * 4.0 * t * (1.0 - t)
	var size := s * k * (1.0 - smoothstep(0.75, 1.0, u))
	var at := p + dir * (0.56 * u * s * k) + Vector3.UP * (y + 0.055 * size)
	var spin := Basis(dir.normalized(), (4.6 + k) * u) * Basis(Vector3.UP, seed % 13)
	var xf := Transform3D(spin * Basis.from_scale(Vector3(0.18, 0.15, 0.22) * size), at)
	var stone := _stone.lerp(tint, 0.38).lightened(0.16 * k)
	layer._put(CHIP, xf, stone, 0, 0.0, 0.0)


func _release(layer: VfxCore, b: Beat, u: float, still: bool, sparse: bool) -> void:
	var s := 0.38 + b.radius * 1.46
	var ease := u * (2.0 - u)
	var fade := 1.0 - ease
	var hot := Color(b.tint.lightened(0.32), 1.0 - u)
	var at := b.at + Vector3.UP * b.height + b.front * b.radius
	if b.mark == Mark.FIRE:
		at = b.at
	elif b.mark == Mark.DROP:
		at -= b.front * b.radius
	elif b.mark == Mark.TOLL:
		at += b.side * b.radius * 0.94
	if still:
		layer.sprite(&"glow", at, 0.88 * s, Color(b.tint, 0.5 * fade), 0, 0.0)
		return
	match b.mark:
		Mark.SLAM, Mark.BASH:
			var slam := b.mark == Mark.SLAM
			var front := slam or b.kind == WorldReader.KIND_SHIELD_BEARER
			var foot := b.at + b.front * (b.radius * (1.13 if front else 0.65))
			var n := (5 if slam else 3) if not sparse else 2
			for i in n:
				var a := lerpf(-1.88, 1.88, float(i) / float(n - 1))
				var axis := b.side * sin(a) + b.front * cos(a)
				_rock(
					layer,
					foot + axis * 0.1,
					axis,
					s * (1.48 if slam else 0.93),
					u,
					b.seed + i,
					b.tint
				)
			if b.kind == WorldReader.KIND_KILN_BEETLE:
				layer.sprite(&"ember", at, s * (1.1 + ease), Color(Color.WHITE, hot.a), 2, 0.4 * u)
			elif b.kind == WorldReader.KIND_GLACIER_TURTLE:
				layer.sprite(&"flake", at, s * (1.0 + ease), Color(hot, fade), 0, 0.0)
			else:
				_dust(layer, foot, s * 1.39, u, b.seed)
			if not sparse:
				var edge := b.side * s * (0.18 + ease * 0.67)
				layer.streak(&"spark", at - edge, at + edge, 0.19 * s, Color(hot, fade), 2)
		Mark.SWIPE:
			# Short curved cut, tip leading the heel. Its whole path stays
			# at the striking limb, independent of any damage geometry.
			var swing := smoothstep(0.0, 0.87, u)
			var angle := lerpf(-0.49, 1.48, swing)
			var axes := Basis(b.front, Vector3.UP, b.side) * Basis(Vector3.UP, -angle)
			var scale := b.radius * 1.42 + 0.24
			var center := b.at + Vector3.UP * b.height * (1.34 - 0.86 * swing)
			var pose := Transform3D(axes.scaled(Vector3.ONE * scale), center)
			var shine := sin(PI * sqrt(u))
			layer._put(CUT, pose, Color(b.tint, shine), 0, 0.0, 0.0)
			if not sparse:
				layer.sprite(&"spark", center + axes.x * scale, 0.3 * s, Color(hot, shine), 0, u)
		Mark.RUSH:
			# Twin eddies shear away from the back of a charging body.
			for sign_side: float in [-1.0, 1.0]:
				var side := b.side * sign_side
				var start := b.at + side * b.radius + Vector3.UP * b.height
				var tail := start + (side * 0.32 - b.front * (0.68 + u * 0.51)) * s
				layer.streak(
					&"spark", tail - b.front * 0.38, start + b.front * 0.44, 0.23 * s, hot, 2
				)
				if not sparse and b.kind != WorldReader.KIND_CARPET_RIDER:
					var foot := b.at + side * (0.32 + ease * 0.35) * s
					if b.kind == WorldReader.KIND_EMBER_CHARGER:
						layer.sprite(
							&"ember", start, s * (0.8 - 0.4 * u), Color(Color.WHITE, hot.a), 1, u
						)
					elif b.kind == WorldReader.KIND_FROST_CHARGER:
						layer.sprite(&"steam", start, 0.85 * s, Color(b.tint, hot.a), 0, u)
					else:
						_dust(layer, foot, s, u, b.seed)
		Mark.FIRE:
			# Bloom at the barrel, narrow hot core and two spent sparks.
			layer.sprite(&"glow", at, 0.94 * s, Color(b.tint, 0.86 * fade), 0, 0.0)
			layer.sprite(&"spark", at, s * (0.22 + 0.61 * fade), hot, 0, u * 0.94)
			layer.streak(
				&"spark", at - b.front * 0.21, at + b.front * (1.17 * fade), 0.32 * s, hot, 2
			)
			if not sparse:
				for sign_side: float in [-1.0, 1.0]:
					var dir := (b.front + sign_side * b.side + Vector3.UP * 0.6) * 0.43
					var p := at + dir * ease
					layer.streak(&"spark", p - dir * 0.61, p + dir * 0.13, 0.127 * s, hot, 2)
		Mark.CAST, Mark.GLASS:
			# An opened hand casts a fan of light. Brittle tips break
			# into a few tumbling facets; no second blast at the target.
			var glass := b.mark == Mark.GLASS
			var n := 2 if sparse else 4
			layer.sprite(&"glow", at, 0.91 * s, Color(b.tint, fade), 0, 0.0)
			if glass and not sparse:
				layer.sprite(
					&"shatter",
					at,
					(0.49 + 0.64 * ease) * s,
					Color(b.tint, fade),
					b.seed % 4,
					0.5 * u
				)
			for i in n:
				var a := float(i) * TAU / n + 0.64
				var axis := b.side * sin(a) + Vector3.UP * cos(a)
				var p := at + axis * (0.17 + 0.38 * ease) * s + b.front * 0.22 * ease
				if glass:
					layer.sprite(&"spark", p, s * (0.29 - 0.2 * u), hot, 2, a + u * 4.8)
				else:
					layer.streak(&"spark", p - axis * (0.41 * s), p + axis * 0.11, 0.18 * s, hot, 2)
		Mark.TOLL:
			# A hollow resonance expanding at hand height, well above the
			# flat warning. Echo once on the same origin.
			layer.sprite(&"ring", at, (0.38 + 1.12 * ease) * s, Color(b.tint, 0.74 * hot.a), 0, 0.0)
			if not sparse and u > 0.23:
				layer.sprite(&"ring", at, 1.12 * u * s, Color(hot, fade), 0, 0.0)
		Mark.DROP:
			# Dust beneath a mine. Airborne claws vent in opposite
			# directions, keeping the falling bomb unobscured.
			for sign_side: float in [-1.0, 1.0]:
				var p := at + b.side * sign_side * s * (0.19 + ease * 0.4)
				layer.sprite(
					&"steam",
					p,
					s * (0.37 + 0.31 * u),
					Color(b.tint, 0.61 * hot.a),
					2,
					sign_side * u
				)
				if not sparse:
					layer.sprite(&"spark", p, 0.25 * s, Color(hot, fade), 0, 0.0)
