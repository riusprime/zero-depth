class_name BossStrikeShapes
extends RefCounted
## v0.8.0 AV part 2: BossStrikeViews' 3D shapes, laid out each draw into its pools: each strike kind's rocks, blades,
## bands, beams and ground quads, the arc swooshes' triangles, and the falling eggs' and shells' shadows. Presentation
## only; ticks are the sim's (the strike's age), so it pauses with the game.

const Y_GROUND := 0.045
const STONE := Color(0.46, 0.43, 0.4)
const STEEL := Color(0.72, 0.7, 0.68)
const METAL := Color(0.26, 0.26, 0.28)
const SHELL := Color(0.86, 0.83, 0.72)
const DUST := Color(0.64, 0.58, 0.52)
const STEAM := Color(0.86, 0.87, 0.9)
## Where the owner's rings sit in their quads (the ring's radius over the quad's side).
const DUST_RING_R := 0.4
## The widest dust front (m) drawn with the owner's ring (_dust_front); wider ones keep the code band.
const DUST_RING_MAX_M := 6.0
## The strike kinds whose whole look is the stone slam when their look has one (BossStrikeImpacts.STYLES): the craters,
## landings, eruptions and shells, and the Verdict's drop.
const SLAMMED: Array[StringName] = [&"crater", &"crack_impact", &"eruption", &"shell", &"beam"]
## The Brood Mother's acid: a dark olive film, the egg's shell broken on it.
const ACID_POOL := Color(0.3, 0.36, 0.1)
## The Siege Engine's rail shot: a dull orange core in a dull ember haze (a cannon's streak, not a white-hot laser).
const RAIL_CORE := Color(0.95, 0.5, 0.22)
const RAIL_HAZE := Color(0.72, 0.3, 0.14)
## The Focus Beam: a rose-gold core and a thin rose glow at a low brightness, no smoky strip (its glassy shards are
## BossStrikeImpacts'). The Shadow Swords' cut draws no beam at all: the blade flies its line (WardenBladeViews).
const FOCUS_CORE := Color(1.0, 0.82, 0.62)
const FOCUS_GLOW := Color(0.95, 0.5, 0.52)
const NO_BEAM: Array[StringName] = [&"tw_swords"]

## The views' pools (id -> {mm, used, cap, drawn}) and the swooshes' triangles ([position, colour]) this draw.
var pools := {}
var arc_add := []
var arc_mix := []
## The strikes' dust: the floor's colour, lightened (BossStrikeViews.floor_palette).
var dust := DUST
## The rail's shot is the owner's streak (RailStreakViews), so its code core and haze tubes are not drawn.
var rail_streak := false
## Which owner textures are installed (the rings and steam draw their code bands without them).
var _dust_tex := BossStrikeMeshes.textured("fx_dust_ring")
var _steam_tex := VfxCore.has_tex("fx_steam_puffs")
var _skid_tex := BossStrikeMeshes.textured("fx_skid_marks")


func put(pool: StringName, xf: Transform3D, c: Color, cd: Color) -> void:
	var p: Dictionary = pools[pool]
	var n: int = p["used"]
	if n >= int(p["cap"]):
		return
	var mm: MultiMesh = p["mm"]
	mm.set_instance_transform(n, xf)
	mm.set_instance_color(n, c)
	mm.set_instance_custom_data(n, cd)
	p["used"] = n + 1


func strike(s: Dictionary, age: float, after: float, dens: float, still: bool) -> void:
	var life: float = BossStrikeViews.LIFE[s["kind"]]
	var sd: int = s["seed"]
	var glow: Color = s["glow"]
	if SLAMMED.has(s["kind"]) and BossStrikeImpacts.STYLES.has(s.get("look", &"")):
		return  # Its whole look is BossStrikeImpacts' stone slam
	match s["kind"]:
		&"acid_splat":
			for k in (s["discs"] as Array).size():
				var d: Array = s["discs"][k]
				_splat(d[0], d[1], age, life, sd + k * 17, dens, still)
		&"javelins":
			for k in (s["discs"] as Array).size():
				var d: Array = s["discs"][k]
				_javelins(d[0], d[1], age, life, sd + k * 17)
		&"light_burst":
			for d: Array in s["discs"]:
				_light_burst(d[0], d[1], age, life, sd, glow)
		&"light_ring", &"shock_ring", &"steam_ring":
			_ring(s, age, life)
		&"dust_arc", &"steel_arc":
			_arc(s, age, life, dens, still)
		&"spears":
			var form := 0.0
			if s.get("look", &"") == &"gh_thorns":
				form = 1.0
			elif s.get("look", &"") == &"sl_cords":
				form = 2.0
			for k in (s["lanes"] as Array).size():
				_spears(s["lanes"][k], age, after, life, sd + k * 97, still, form)
		&"beam", &"rail":
			if NO_BEAM.has(s.get("look", &"")):
				return
			for k in (s["lanes"] as Array).size():
				_beam(s, s["lanes"][k], age, after, life, sd + k * 97)
		&"molten", &"fire_lanes":
			for k in (s["lanes"] as Array).size():
				_molten(s, s["lanes"][k], age, after, life, sd + k * 97, dens, still)
		&"skid":
			_skid(s, after, life, sd)


static func _h(a: int, b: int) -> float:
	return VfxCore.h(a, b)


static func _dir3(v: Vector2) -> Vector3:
	return Vector3(v.x, 0.0, -v.y)


## A tumbling rock `s` across at `p` (custom: heat, seed, glow index).
func _rock(
	p: Vector3, s: float, c: Color, heat: float, sd: int, k: int, spin: float, gi: float
) -> void:
	var axis := Vector3(_h(sd, k) - 0.5, 0.6, _h(sd + 1, k) - 0.5).normalized()
	var b := Basis(axis, spin + TAU * _h(sd + 2, k)).scaled(Vector3.ONE * s)
	put(&"rock", Transform3D(b, p), c, Color(heat, _h(sd + 3, k), gi, BossStrikeMeshes.pack(c)))


## A ground quad at `c` (3D), `along` its long axis (length `l`) and `w` across, pattern `pat` (BossStrikeMeshes.G_*).
## `sd` picks the owner texture's atlas cell (crater cracks, acid splat, dust ring); `sub` >= 0 is sent
## instead (a skid's repeats down its length). The noise offset comes from the glow.
func _ground(
	c: Vector3,
	along: Vector3,
	l: float,
	w: float,
	pat: float,
	heat: float,
	alpha: float,
	glow: Color,
	sd: int,
	sub: int = -1
) -> void:
	if alpha <= 0.005 or l <= 0.01:
		return
	var x := along.normalized()
	var z := x.cross(Vector3.UP)
	var b := Basis(x * l, Vector3.UP, z * w)
	var s := clampi(sub, 0, 15) if sub >= 0 else posmod(sd, 4)
	put(
		&"ground",
		Transform3D(b, Vector3(c.x, Y_GROUND, c.z)),
		glow,
		Color(pat + s / 16.0, clampf(heat, 0.0, 1.0), BossStrikeMeshes.pack(glow), alpha)
	)


## A band (ring) of radius `r`, `hgt` tall at `c`.
func _band(
	pool: StringName, c: Vector3, r: float, hgt: float, col: Color, bright: float, sd: int
) -> void:
	if col.a <= 0.005 or r <= 0.01:
		return
	var b := Basis(Vector3.RIGHT * r, Vector3.UP * hgt, Vector3.BACK * r)
	var cd := Color(
		clampf(col.a, 0.0, 1.0), float(sd % 89) / 89.0, bright, BossStrikeMeshes.pack(col)
	)
	put(pool, Transform3D(b, c), col, cd)


## A beam from `a` to `b`, `rad` thick; `owner_art`: drawn with the owner's beam strip when it is
## installed (the Focus Beam; the rail's shot is the owner's streak in RailStreakViews when installed, else this
## code look).
func _tube(
	a: Vector3, b: Vector3, rad: float, col: Color, bright: float, sd: int, owner_art := false
) -> void:
	var d := b - a
	if d.length() < 0.01 or col.a <= 0.005:
		return
	var side := d.cross(Vector3.UP).normalized()
	if side.length() < 0.5:
		side = Vector3.RIGHT
	var up := side.cross(d).normalized()
	var basis := Basis(d, up * rad, side * rad)
	var cd := Color(
		(4.0 if owner_art else 2.0) + clampf(col.a, 0.0, 1.0),
		float(sd % 89) / 89.0,
		bright,
		BossStrikeMeshes.pack(col)
	)
	put(&"beam", Transform3D(basis, a), col, cd)


static func _fade(age: float, life: float, tail: float) -> float:
	return clampf((life - age) / tail, 0.0, 1.0)


## A shockwave's dust front `r` round at `c`: the owner's dust ring flat on the floor (its ragged ring
## sits at about DUST_RING_R of the quad), or the code's band of dust `hgt` tall while the texture is missing.
func _dust_front(
	c: Vector3, r: float, hgt: float, alpha: float, sd: int, col: Color = DUST
) -> void:
	# A room-wide shockwave keeps the code's rolling band: the ring texture blown up to the room covers it (the shots).
	if _dust_tex and r <= DUST_RING_MAX_M:
		var s := r / DUST_RING_R
		_ground(
			c, Vector3(cos(sd), 0, sin(sd)), s, s, BossStrikeMeshes.G_DUST_RING, 0.0, alpha, col, sd
		)
	else:
		_band(&"band_mix", c, r, hgt, Color(col, alpha), 1.0, sd)


## An egg's acid darkens as the wet edge settles and shell fragments fall.
func _splat(
	c2: Vector2, r: float, age: float, life: float, sd: int, dens: float, still: bool
) -> void:
	var c := SimPlane.to_3d(c2)
	var grow := clampf(0.35 + age / 5.0, 0.0, 1.0)
	var fade := _fade(age, life, 24.0)
	_ground(
		c,
		Vector3(cos(sd), 0, sin(sd)),
		r * 2.5 * grow,
		r * 2.5 * grow,
		BossStrikeMeshes.G_SPLAT,
		clampf(1.0 - age / 27.0, 0.0, 1.0),
		fade,
		ACID_POOL,
		sd
	)
	var n := int(round(7.0 * dens))
	for k in n:  # the egg's shell, broken
		var a := TAU * _h(sd + 4, k)
		var t := clampf(age / 14.0, 0.0, 1.0)
		var out := r * (0.2 + 0.7 * _h(sd + 5, k)) * t
		var y := 0.08 + (1.6 * t - 1.6 * t * t) * (0.4 + _h(sd + 6, k))
		var p := c + Vector3(cos(a) * out, maxf(y, 0.06), sin(a) * out)
		_rock(p, 0.16 * fade, SHELL, 0.0, sd, k, 0.0 if still else age * 0.4, 0.0)


func _javelins(c2: Vector2, r: float, age: float, life: float, sd: int) -> void:
	var c := SimPlane.to_3d(c2)
	var heat := clampf(1.0 - age / 30.0, 0.0, 1.0)
	_ground(
		c,
		Vector3.RIGHT,
		r * 1.6,
		r * 1.6,
		BossStrikeMeshes.G_CRATER,
		heat * 0.5,
		_fade(age, life, 16.0),
		Color(1.0, 0.66, 0.3),
		sd
	)
	for k in 4:
		var a := TAU * (k + _h(sd + 4, k)) / 4.0
		var off := 0.0 if k == 0 else r * (0.35 + 0.35 * _h(sd + 5, k))
		var base := c + Vector3(cos(a) * off, 0.0, sin(a) * off)
		var lean := 0.25 + 0.2 * _h(sd + 6, k)
		var axis := Vector3(-sin(a), 0, cos(a))
		var hgt := 1.5 + 0.4 * _h(sd + 7, k)
		var drop := clampf(age / 4.0, 0.0, 1.0)  # thrown down from the sky in four ticks
		var sink := clampf((age - (life - 16.0)) / 16.0, 0.0, 1.0)
		var lift := (1.0 - drop) * 3.5
		var b := Basis(axis, lean) * Basis.from_scale(Vector3(1.2, hgt * (1.0 - sink * 0.9), 1.2))
		var p := base + b.y.normalized() * lift - Vector3.UP * hgt * 0.15 * drop
		put(&"blade", Transform3D(b, p), STEEL, Color(heat, _h(sd, k), 0.0, 0.0))


func _light_burst(c2: Vector2, r: float, age: float, life: float, sd: int, glow: Color) -> void:
	var c := SimPlane.to_3d(c2)
	var u := clampf(age / 12.0, 0.0, 1.0)
	var fade := _fade(age, life, 18.0)
	# A low edge running out on the floor and a short, dim column: the pack's pillar carries the light.
	_band(&"band_add", c, r * (0.4 + 1.1 * u), 0.2, Color(glow, fade * 0.5), 1.0, sd)
	_tube(
		c,
		c + Vector3.UP * 2.0 * (1.0 - u * 0.5),
		r * 0.22 * (1.0 - u),
		Color(glow, fade * 0.55),
		0.9,
		sd
	)
	_ground(
		c, Vector3.RIGHT, r * 2.0, r * 2.0, BossStrikeMeshes.G_CRATER, 1.0 - u, fade * 0.6, glow, sd
	)


func _ring(s: Dictionary, age: float, life: float) -> void:
	var g: Array = s["ring"]
	var c := SimPlane.to_3d(g[0])
	var r0: float = maxf(float(g[1]), 0.3)
	var r1: float = minf(float(g[2]), r0 + 16.0)  # a room-wide shockwave rolls out, not to the room's edge
	var sd: int = s["seed"]
	var glow: Color = s["glow"]
	var fade := _fade(age, life, 14.0)
	match s["kind"]:
		&"light_ring":
			var u := clampf(age / 8.0, 0.0, 1.0)
			var r := lerpf(r0, r1, 1.0 - (1.0 - u) * (1.0 - u))
			if s.get("look", &"") == &"nm_return":
				# The wave folds into the safe pocket and holds the inner boundary.
				r = lerpf(r1, r0, 1.0 - (1.0 - u) * (1.0 - u))
			# A darker wave on the floor with a thin bright edge: no standing walls of light, and no sparkling
			# light-ring texture (it read as neon over the flat floor); the pack's pulse rolls under it.
			_band(
				&"band_mix", c, r * 0.9, 0.12, Color(glow.darkened(0.65), fade * 0.5), 1.0, sd + 1
			)
			_band(&"band_add", c, r, 0.1, Color(glow, fade * 0.55), 1.2, sd)
		&"shock_ring":
			var u := clampf(age / 24.0, 0.0, 1.0)
			var r := lerpf(r0, r1, u)
			if s.get("look", &"") == &"se_shock":  # One ring of the floor's own dust, no glowing edge
				_dust_front(c, r, 0.5 * (1.0 - 0.4 * u), 0.7 * fade, sd, dust)
				return
			_dust_front(c, r, 0.7 * (1.0 - 0.4 * u), 0.85 * fade, sd)
			_band(&"band_add", c, r + 0.15, 0.25, Color(glow, 0.8 * (1.0 - u)), 1.8, sd + 1)
		_:  # steam_ring: a blast of steam and heat
			var u := clampf(age / 10.0, 0.0, 1.0)
			var r := lerpf(maxf(r0, 0.6), r1, 1.0 - (1.0 - u) * (1.0 - u))
			var rise := clampf(age / life, 0.0, 1.0)
			if not _steam_tex:  # With the owner's steam puffs the steam is BossStrikeFx's sprites
				_band(&"band_mix", c, r, 1.6 + 1.2 * rise, Color(STEAM, 0.8 * fade), 1.0, sd)
			if s.get("look", &"") == &"fd_vent":  # Its blast is stone thrown out (BossStrikeImpacts), no glowing ring
				return
			_band(&"band_add", c, r * 0.9, 0.4, Color(glow, 0.9 * (1.0 - u)), 2.0, sd + 1)
			_ground(
				c,
				Vector3.RIGHT,
				r1 * 2.0,
				r1 * 2.0,
				BossStrikeMeshes.G_CRATER,
				0.6 * (1.0 - rise),
				fade * 0.5,
				glow,
				sd
			)


func _arc(s: Dictionary, age: float, life: float, dens: float, still: bool) -> void:
	var g: Array = s["arc"]
	var c: Vector2 = g[0]
	var r0: float = g[1]
	var r1: float = g[2]
	var a0: float = g[3]
	var a1: float = g[4]
	var sd: int = s["seed"]
	var steel: bool = s["kind"] == &"steel_arc" and s.get("look", &"") != &"wl_bash"  # the Shield Bash scrapes dust
	var sweep := clampf(age / BossStrikeImpacts.SWEEP_TICKS, 0.0, 1.0)
	var fade := _fade(age, life, 12.0)
	var tail := smoothstep(BossStrikeImpacts.SWEEP_TICKS, life + 2.0, age) * 0.86
	var steps := 14 if dens <= 0.4 else 24
	var out: Array = arc_add if steel else arc_mix
	var col := Color(1.0, 0.54, 0.15) if steel else dust
	if s.get("look", &"") == &"nm_slash":
		col = Color(0.71, 0.19, 1.0)
	elif s.get("look", &"") == &"tm_sweep":
		col = Color(1.0, 0.72, 0.28)
	# Roll from heel to tip in lockstep with the kick-up. Keep a sharp
	# running edge and a narrowing tail, instead of an upright wall.
	var data := Vector2(age / life, _h(sd, 7))
	var prev_in: Array
	var prev_out: Array
	for k in steps + 1:
		var t := float(k) / steps
		var along := lerpf(tail, sweep, t)
		var b := lerpf(a0, a1, along)
		var d := Vector2(cos(b), sin(b))
		var belly := sin(t * PI)
		var reach := r1 - r0
		var tip := r1 - reach * (0.03 + 0.07 * (1.0 - t))
		var span := minf(1.45 if steel else 1.12, reach * 0.51)
		var base := tip - span * (0.12 + 0.88 * belly)
		var lift := 0.085 + (0.32 if steel else 0.16) * belly
		if not still:
			lift += (0.10 if steel else 0.22) * belly * (1.0 - fade)
		var ink := Color(col, fade * (0.98 if steel else 0.71) * lerpf(0.47, 1.0, t))
		var a := [SimPlane.to_3d(c + d * base, 0.067), ink, Vector2(t, 0.0), data]
		var z := [SimPlane.to_3d(c + d * tip, lift), ink, Vector2(t, 1.0), data]
		if k > 0:
			out.append_array([prev_in, a, z, prev_in, z, prev_out])
		prev_in = a
		prev_out = z
	if steel:
		return
	var n := int(round(6.0 * dens))
	for k in n:  # rocks kicked up along the swing
		var t := float(k + _h(sd, k)) / maxf(n, 1)
		var b := lerpf(a0, a1, t)
		var since := age - t * 7.0
		if since < 0.0:
			continue
		var u := clampf(since / 16.0, 0.0, 1.0)
		var rr := r1 * (0.9 + 0.25 * u)
		var p := SimPlane.to_3d(c + Vector2(cos(b), sin(b)) * rr, 0.1 + (2.0 * u - 2.0 * u * u))
		_rock(p, 0.2 * fade, STONE, 0.3 * (1.0 - u), sd, k, 0.0 if still else since * 0.3, 0.0)


func _spears(
	o: Obb, age: float, after: float, life: float, sd: int, still: bool, form: float
) -> void:
	var n := maxi(1, int(o.half.x * 2.0 / 0.55))
	var heat := clampf(1.0 - age / 40.0, 0.0, 1.0)
	var down := 0.0 if after < 0.0 else clampf(after / life, 0.0, 1.0)
	# Individual contact sockets share one pass per row. The stagger is
	# encoded in the same 0.55 m spacing and documented alternating order.
	if ArtLayers.has(ArtLayers.EFFECTS):
		var dye := Color(0.67, 0.25, 0.06) if form != 2.0 else Color(0.62, 0.065, 0.09)
		_ground(
			SimPlane.to_3d(o.center),
			_dir3(o.axis_u),
			o.half.x * 2.0,
			o.half.y * 2.0,
			BossStrikeMeshes.G_ANCHORS,
			minf(age / 6.0, 1.0),
			0.84 * (1.0 - down),
			dye,
			sd
		)
	for j in n:
		var s := -o.half.x + minf(0.55, o.half.x * 2.0) * (j + 0.5)
		var side := (1.0 if j % 2 == 0 else -1.0) * o.half.y * (0.2 + 0.35 * _h(sd, j))
		var at := o.center + o.axis_u * s + o.axis_v * side
		var delay := 6.0 * float(j) / n  # the thrust runs out from the boss
		var k := clampf((age - delay) / 4.0, 0.0, 1.0)
		if k <= 0.0:
			continue
		var e := sin(k * PI * 0.5)
		if not still:
			e *= 1.0 + 0.18 * sin(k * PI)
		e *= 1.0 - down * down
		if e <= 0.01:
			continue
		var hgt := (1.1 + 0.6 * _h(sd + 1, j)) * maxf(o.half.y / 0.5, 0.6)
		if form == 1.0:
			# The whole row shares a direction. Its spurs alternate heavy
			# and short, so a bramble doesn't read as a rack of spears.
			hgt = (0.63 + 0.82 * _h(sd + 6, j)) * (0.81 if j % 3 == 2 else 1.0)
		elif form == 2.0:
			hgt = minf(hgt, 1.11 + 0.4 * _h(sd + 6, j))
		var lean := (0.12 + 0.18 * _h(sd + 2, j)) * signf(side)
		var axis := _dir3(o.axis_u)
		var yaw := TAU * _h(sd + 3, j)
		if form > 0.0:
			# The plant grows out with the thrust. Hooks bend back toward
			# their mooring, instead of pointing randomly down each row.
			yaw = SimPlane.yaw_of(o.angle) + (PI if form == 2.0 else 0.0)
			yaw += (_h(sd + 3, j) - 0.5) * (1.38 if form == 1.0 else 0.68)
		var b := Basis(axis, lean) * Basis(Vector3.UP, yaw)
		var width := 0.83 + hgt * 0.36 if form == 1.0 else 1.3
		b = b * Basis.from_scale(Vector3(width, hgt, width))
		var base := SimPlane.to_3d(at) - Vector3.UP * hgt * (1.0 - e)
		put(&"blade", Transform3D(b, base), STEEL, Color(heat, _h(sd + 4, j), form, 0.0))


func _beam(s: Dictionary, o: Obb, age: float, after: float, life: float, sd: int) -> void:
	var rail: bool = s["kind"] == &"rail"
	var glow: Color = s["glow"]
	var a := SimPlane.to_3d(o.center - o.axis_u * o.half.x, 0.7)
	var b := SimPlane.to_3d(o.center + o.axis_u * o.half.x, 0.7)
	var fade := 1.0
	if rail:
		fade = clampf(1.0 - age / 10.0, 0.0, 1.0)
	elif after >= 0.0:
		fade = clampf(1.0 - after / life, 0.0, 1.0)
	if s.get("look", &"") == &"nm_cross":
		# Two instantaneous cuts, brightest at their intersection. Keep them low so bullets remain visible.
		var alpha := maxf(0.0, 1.0 - age / 12.0)
		if alpha <= 0.0:
			return
		var center := SimPlane.to_3d(o.center, 0.19)
		for side in [-1, 1]:
			var end: Vector3 = center + _dir3(o.axis_u) * o.half.x * side
			_tube(center, end, 0.16 * alpha, Color(glow, 0.6 * alpha), 1.4, sd)
			_tube(center, end, 0.045 * alpha, Color(1.0, 0.88, 1.0, alpha), 2.2, sd + 1)
		return
	var reach := clampf(age / 3.0, 0.0, 1.0)  # the beam ignites down the line
	var tip := a.lerp(b, reach)
	var flick := 0.85 + 0.15 * _h(sd, int(age))
	var focus: bool = s.get("look", &"") == &"hl_beam"
	if fade > 0.0 and rail and not rail_streak:
		_tube(a, tip, 0.12, Color(RAIL_CORE, fade), 1.3 * flick, sd)
		_tube(a, tip, 0.26, Color(RAIL_HAZE, 0.4 * fade), 0.9 * flick, sd + 1)
	elif fade > 0.0 and focus:
		var fc := o.half.y * 0.36
		_tube(a, tip, fc, Color(FOCUS_CORE, fade), 1.6 * flick, sd)
		_tube(a, tip, fc * 1.9, Color(FOCUS_GLOW, 0.3 * fade), 0.9 * flick, sd + 1)
	elif fade > 0.0:
		var core := o.half.y * 0.45
		_tube(a, tip, core, Color(1.0, 0.97, 0.9, fade), 2.6 * flick, sd, true)
		_tube(a, tip, core * 2.6, Color(glow, 0.55 * fade), 1.8 * flick, sd + 1, true)
	if rail and not rail_streak:  # its haze lingers longer than the streak
		var haze := clampf(1.0 - age / life, 0.0, 1.0)
		_tube(a, b, 0.4, Color(RAIL_HAZE, 0.16 * haze), 0.7, sd + 2)
	var heat := clampf(1.0 - age / (life + 20.0), 0.0, 1.0) if rail else fade
	# The hot seam starts at the same muzzle as the beam. A shorter
	# opening frame must not float halfway down the complete lane.
	var mid := a.lerp(tip, 0.5)
	_ground(
		mid,
		_dir3(o.axis_u),
		o.half.x * 2.0 * reach,
		o.half.y * 1.6,
		BossStrikeMeshes.G_SCORCH,
		heat * (0.2 if rail else 1.0),  # the rail scorches the floor dark, its cracks barely warm
		clampf(heat * 1.5, 0.0, 1.0),
		RAIL_HAZE if rail else glow,
		sd
	)


func _molten(
	s: Dictionary, o: Obb, age: float, after: float, life: float, sd: int, dens: float, still: bool
) -> void:
	var fire: bool = s["kind"] == &"fire_lanes"
	var glow: Color = s["glow"]
	var pour := clampf(age / 12.0, 0.0, 1.0)  # it pours down the lane from the boss's end
	var len := o.half.x * 2.0 * pour
	var heat := 1.0
	var alpha := 1.0
	if after >= 0.0:
		heat = clampf(1.0 - after / (life * 0.7), 0.0, 1.0)
		alpha = clampf((life - after) / 30.0, 0.0, 1.0)
	var back := o.center - o.axis_u * o.half.x
	var mid := SimPlane.to_3d(back + o.axis_u * (len * 0.5))
	_ground(
		mid,
		_dir3(o.axis_u),
		len,
		o.half.y * 2.0,
		BossStrikeMeshes.G_MOLTEN,
		heat if not fire else minf(1.0, heat * 1.2),
		alpha,
		glow,
		sd
	)
	if pour < 1.0:  # molten blobs splash at the pouring front
		var front := back + o.axis_u * len
		for k in int(round(3.0 * dens)):
			var t := fposmod(age + _h(sd, k) * 6.0, 6.0) / 6.0
			var off := o.axis_v * o.half.y * (_h(sd + 1, k) - 0.5) * 1.4
			var p := SimPlane.to_3d(front + off, 0.1 + 0.6 * (t - t * t) * 4.0 * 0.4)
			_rock(p, 0.18, Color(0.2, 0.1, 0.06), 1.0, sd, k, 0.0 if still else age * 0.4, 3.0)


func _skid(s: Dictionary, after: float, life: float, sd: int) -> void:
	var from: Vector2 = s["from"]
	var to: Vector2 = s["to"]
	var d := to - from
	if d.length() < 0.05:
		return
	var heat := 1.0 if after < 0.0 else clampf(1.0 - after / (life * 0.6), 0.0, 1.0)
	var alpha := 1.0 if after < 0.0 else clampf((life - after) / 30.0, 0.0, 1.0)
	var o: Obb = s["lane"]
	var w := o.half.y * 1.5
	if _skid_tex:  # The owner's skid grooves, repeated down the lunge's length
		_ground(
			SimPlane.to_3d((from + to) * 0.5),
			_dir3(d),
			d.length(),
			w,
			BossStrikeMeshes.G_SKID,
			heat,
			alpha,
			s["glow"],
			sd,
			maxi(1, roundi(d.length() / maxf(w * 1.6, 0.1)))
		)
		return
	_ground(
		SimPlane.to_3d((from + to) * 0.5),
		_dir3(d),
		d.length(),
		w,
		BossStrikeMeshes.G_SCORCH,
		heat,
		alpha,
		s["glow"],
		sd
	)


## An egg's or a shell's shadow growing on its locked circle as it falls; a shell (not lobbed by FireballViews)
## falls into it from the sky.
func falling(f: Array) -> void:
	var c := SimPlane.to_3d(f[1])
	var r: float = f[2]
	var t: float = f[3]
	var s := r * 2.0 * (0.25 + 0.75 * t)
	var shadow := BossStrikeMeshes.G_SHADOW
	_ground(c + Vector3.UP * 0.005, Vector3.RIGHT, s, s, shadow, 0.0, 0.4 + 0.6 * t, Color.BLACK, 0)
	if bool(f[4]) or BossStrikeLooks.strike_of(f[0]) != &"shell" or t < 0.4:
		return
	var y := 9.0 * pow((1.0 - t) / 0.6, 1.5)
	_rock(c + Vector3.UP * (y + 0.3), 0.42, METAL, 0.8, 7, int(c.x * 10.0), 0.0, 0.0)
