# gdlint: disable=max-file-lines
class_name FireballViews
extends Node3D
## Hostile fireballs and the blue Needle's white plasma bolts.
## Three MultiMeshes per look draw the core, a larger inverted outline and a trailing streak.
## Positions are blended between the last two ticks each frame (physics interpolation by hand:
## MultiMesh instances aren't nodes). Looks only: nothing here decides an outcome (EI-07).
## - Each boss and enemy has its own look (LOOKS, by the pattern's look key; an unknown key gets DEFAULT_LOOK, so a
##   new pattern draws before its look is made): colour, size, a spear tip (a longer core) and a trail.
## - Hostile fireballs never use the hero's attack colours (the cyan core, the heat tiers; a test pins the distance).
## - Effects density (ViewPrefs.effects_density): Low thins the trails (every other ball, narrower); the balls stay.
## - v0.7.5 EF: the enemies' looks (Arc Caster, Lens Drone, Bomb Drone), and the Bomb Drone's lobbed
##   fireball in the air (its telegraph's "lob", drawn as a bigger ball of its look on an arc; no ground circle).
## - v0.7.5 BF3: a look with "smoke" draws its trail as unlit smoke (no glow; the Siege Engine's cannon embers), and
##   a raining pattern's drops in the air (WorldReader.boss_rain: the Foundry's Slag Fountain) are drawn in their
##   pattern's look on an arc up from the boss and down to where they land (they hurt only once landed).
## - v0.8.0 AV (owner O8: "the orbs that they throw, they're 2D shit looking … actual 3D objects in the game"): every
##   look is a lit 3D body from ProjectileMeshes (stone chunks, spear heads, gems, plasma orbs, wobbling globs, molten
##   drops) with FireballShaders' noise swirl, veins, fresnel rim to the dark edge and its own turn; the trail is a
##   tapered strip facing the camera (glowing, smoke, or drips). The big ones (a lobbed fireball, a raining drop, a
##   boss's signature shots) ask VfxCore for a small light within its budget (draw_lights, a VfxCore drawer).
##   Reduced motion stills the swirl, the turning and the wobble.

## The darkest a hostile ball's core may be and still read as bright; the hero's heat colours stay 0.2 colour
## distance from every core (tests read it).
const MIN_CORE_LUMINANCE := 0.4
const CompactVolley := preload("compact_volley.gd")
const VioletVolley := preload("violet_volley.gd")

## Each look is a real 3D body (FireballShaders, ProjectileMeshes): "mesh" its shape, "body"
## its lit surface, "energy" its glow, "crack" how much of it glows only in veins (stone, crust) rather than all
## over (plasma), "swirl" the noise speed inside, "spin" / "tumble" its own turn, "wobble" (a glob), "facets" (a gem's
## glints), "opacity" (< 1: translucent), and its trail: "trail_style" &"glow" (additive), &"smoke" (unlit, mixed,
## widening) or &"drips" (broken into drops), "tail" the strip's width at its end.
const LOOKS := {
	## Gatekeeper (and the Colossus's thrown shards): a thrown rock, not a fireball. A dark faceted chunk of stone
	## tumbling, hot ember veins and a bright heart inside so it still reads as danger, a short dark streak behind (no
	## flame, no smoke).
	&"ember_stone":
	{
		"core": Color("#FFBE85"),
		"edge": Color("#140E0A"),
		"trail": Color("#2A211C"),
		"size": 1.25,
		"tip": 1.0,
		"trail_m": 0.45,
		"mesh": &"rock",
		"body": Color("#3A302A"),
		"energy": 3.0,
		"crack": 1.0,
		"swirl": 0.6,
		"spin": 2.2,
		"tumble": 1.6,
		"trail_style": &"streak",
		"tail": 0.15,
	},
	## Warlord: red spear-tipped embers, long four-sided heads turning about their flight.
	&"spear_ember":
	{
		"core": Color("#FF7A6B"),
		"edge": Color("#3A0A10"),
		"trail": Color("#C2283A"),
		"size": 0.9,
		"tip": 1.9,
		"trail_m": 0.7,
		"mesh": &"spear",
		"body": Color("#5A1A20"),
		"energy": 2.8,
		"crack": 0.35,
		"swirl": 1.2,
		"spin": 5.0,
		"trail_style": &"glow",
		"tail": 0.15,
	},
	## v0.7.5 EF. Arc Caster: blue-white plasma balls, a long cold trail.
	&"arc_plasma":
	{
		"core": Color("#C8DCFF"),
		"edge": Color("#0C1830"),
		"trail": Color("#6E9CFF"),
		"size": 1.0,
		"tip": 1.15,
		"trail_m": 0.65,
		"mesh": &"orb",
		"energy": 3.6,
		"swirl": 3.0,
		"trail_style": &"glow",
		"tail": 0.2,
	},
	## v0.7.5 EF. Lens Drone: small red orbs, a rose-white core and a short crimson trail.
	&"lens_orb":
	{
		"core": Color("#FFA0A8"),
		"edge": Color("#2A0008"),
		"trail": Color("#D0102A"),
		"size": 0.8,
		"tip": 1.0,
		"trail_m": 0.3,
		"mesh": &"orb",
		"energy": 3.0,
		"swirl": 1.2,
		"trail_style": &"glow",
		"tail": 0.35,
	},
	## v0.7.5 EF. Bomb Drone: violet fuse-fire cinders (and the lobbed fireball they burst from).
	&"bomb_cinder":
	{
		"core": Color("#E9B8FF"),
		"edge": Color("#1E0A2A"),
		"trail": Color("#9A4AE0"),
		"size": 1.05,
		"tip": 1.0,
		"trail_m": 0.45,
		"mesh": &"orb",
		"body": Color("#3A1A4A"),
		"energy": 3.0,
		"crack": 0.3,
		"swirl": 2.2,
		"trail_style": &"glow",
		"tail": 0.3,
	},
	## Brood Mother: sickly olive acid globs (fat, wobbly, see-through; a few short drips).
	&"acid_glob":
	{
		"core": Color("#BCCC5C"),
		"edge": Color("#1A2008"),
		"trail": Color("#7A8A2E"),
		"size": 1.1,
		"tip": 1.0,
		"trail_m": 0.22,
		"mesh": &"glob",
		"body": Color("#4A5418"),
		"energy": 1.7,
		"swirl": 0.8,
		"wobble": 0.12,
		"opacity": 0.72,
		"trail_style": &"drips",
		"tail": 0.6,
	},
	## Hive Lens: magenta-red prism orbs (faceted gems with glints; a long bright trail).
	&"prism_orb":
	{
		"core": Color("#FF78D0"),
		"edge": Color("#3A0626"),
		"trail": Color("#C02A78"),
		"size": 0.9,
		"tip": 1.0,
		"trail_m": 0.75,
		"mesh": &"gem",
		"body": Color("#6A1048"),
		"energy": 2.6,
		"crack": 0.2,
		"swirl": 0.8,
		"spin": 3.5,
		"facets": 0.6,
		"trail_style": &"glow",
		"tail": 0.1,
	},
	## The Prism (the final boss's second body): her shards' orbs, deep red crystal gems turning as they
	## drift, a crimson trail (redder and darker than the Hive Lens's magenta prism orbs). The core is a hot rose
	## (a bright core, apart from the spear embers and the lens orbs), the glow low enough that the gem stays red.
	&"crown_orb":
	{
		"core": Color("#FF729E"),
		"edge": Color("#2A0610"),
		"trail": Color("#B81C38"),
		"size": 1.45,
		"tip": 1.0,
		"trail_m": 0.6,
		"mesh": &"gem",
		"body": Color("#6A0E22"),
		"energy": 2.0,
		"crack": 0.2,
		"swirl": 0.7,
		"spin": 2.6,
		"facets": 0.8,
		"trail_style": &"glow",
		"tail": 0.15,
	},
	## The Prism's fast bolts: long pale-rose crystal spears with a long red streak behind (pinker than
	## the hero's white-hot; v0.8.0 fix).
	&"crown_bolt":
	{
		"core": Color("#FFBCCC"),
		"edge": Color("#3A0814"),
		"trail": Color("#FF3A58"),
		"size": 0.95,
		"tip": 2.4,
		"trail_m": 1.6,
		"mesh": &"spear",
		"body": Color("#7A1A2A"),
		"energy": 3.6,
		"crack": 0.3,
		"swirl": 1.6,
		"spin": 6.0,
		"trail_style": &"glow",
		"tail": 0.1,
	},
	## The Nemesis's copies of the hero's shots: the hero's bolt as a pale violet spear on a black body (never
	## the hero's cyan), and the hero's flying slash as a black crescent with a hot magenta-violet core.
	&"nemesis_bolt":
	{
		"core": Color("#B4A0FF"),
		"edge": Color("#12061E"),
		"trail": Color("#5A1AB0"),
		"size": 0.9,
		"tip": 1.8,
		"trail_m": 0.9,
		"mesh": &"spear",
		"body": Color("#22102E"),
		"energy": 3.0,
		"crack": 0.3,
		"swirl": 1.2,
		"spin": 4.0,
		"trail_style": &"glow",
		"tail": 0.1,
	},
	&"nemesis_crescent":
	{
		"core": Color("#E07CFF"),
		"edge": Color("#0E0414"),
		"trail": Color("#7A0AA0"),
		"size": 1.6,
		"tip": 1.0,
		"trail_m": 0.6,
		"mesh": &"crescent",
		"body": Color("#1A0A24"),
		"energy": 2.6,
		"crack": 0.6,
		"swirl": 0.9,
		"spin": 0.0,
		"trail_style": &"glow",
		"tail": 0.4,
	},
	## Siege Engine: orange cannon embers with a smoke trail.
	&"cannon_ember":
	{
		"core": Color("#D79000"),
		"edge": Color("#2E1A0E"),
		"trail": Color("#5A524C"),
		"size": 1.2,
		"tip": 1.15,
		"trail_m": 0.9,
		"smoke": true,
		"mesh": &"rock",
		"body": Color("#5A4C40"),
		"energy": 3.0,
		"crack": 0.6,
		"swirl": 1.4,
		"spin": 1.2,
		"tumble": 0.8,
		"trail_style": &"smoke",
		"tail": 1.8,
	},
	## Foundry: molten drops in one orange-red (the pack's fire ball and the MultiMesh core under it share these
	## colours; the glow stays low enough that the bloom never whitens it), a crust over the glow, drips behind.
	&"molten_drop":
	{
		"core": Color("#C85A1A"),
		"edge": Color("#2A1006"),
		"trail": Color("#E0431A"),
		"size": 1.05,
		"tip": 1.3,
		"trail_m": 0.3,
		"mesh": &"drop",
		"body": Color("#5A2A10"),
		"energy": 2.4,
		"crack": 0.4,
		"swirl": 1.0,
		"trail_style": &"drips",
		"tail": 0.5,
	},
	## The Tidecaller: sea-green bubbles (a translucent wobbling skin round a bright core, a dark teal
	## rim, a trail of droplets; greener than the hero's cyan).
	&"tide_bubble":
	{
		"core": Color("#46D6B0"),
		"edge": Color("#082624"),
		"trail": Color("#3FA88A"),
		"size": 1.05,
		"tip": 1.0,
		"trail_m": 0.4,
		"mesh": &"glob",
		"body": Color("#1E5A50"),
		"energy": 2.0,
		"swirl": 1.2,
		"wobble": 0.16,
		"opacity": 0.7,
		"trail_style": &"drips",
		"tail": 0.45,
	},
	## The Twin Wardens' Crossfire: cracked stone embers glowing from inside, gold-amber from the boss, pale
	## violet from its twin (a rock skin over a hot core, a trail in each body's colour; cores clear of the hero's
	## colours and of the other bosses' looks).
	&"warden_amber_ember":
	{
		"core": Color("#FFDD00"),
		"edge": Color("#2A1606"),
		"trail": Color("#E07A1E"),
		"size": 1.1,
		"tip": 1.1,
		"trail_m": 0.6,
		"mesh": &"rock",
		"body": Color("#4A3826"),
		"energy": 3.0,
		"crack": 0.7,
		"swirl": 1.1,
		"spin": 1.0,
		"tumble": 0.6,
		"trail_style": &"glow",
		"tail": 0.5,
	},
	## The Clockwork Judge's Gear Spiral: hot brass gear-sparks, a bright brass core in a dark bronze rim
	## (the rock skin cut like a cog), spinning fast, a short bright trail of filings.
	&"gear_spark":
	{
		"core": Color("#FFEF40"),
		"edge": Color("#2A1A04"),
		"trail": Color("#D99A20"),
		"size": 1.0,
		"tip": 1.0,
		"trail_m": 0.5,
		"mesh": &"rock",
		"body": Color("#5A4416"),
		"energy": 3.2,
		"crack": 0.9,
		"swirl": 0.8,
		"spin": 2.4,
		"tumble": 0.3,
		"trail_style": &"glow",
		"tail": 0.45,
	},
	## The Lantern Shade's wisps: dim violet will-o'-wisps (BOSSES_4_5 N4), small faceted crystals with a dim glow
	## and the dark edge, a thin dark smoke trail (they glow only inside light: ShadeViews' dark covers them; their
	## outline is ShadeViews').
	## The core is a pale ghost-violet (was #C38CFF, near the Nemesis' bolt and crescent): bright, 0.18 from every look.
	&"shade_wisp":
	{
		"core": Color("#948CE4"),
		"edge": Color("#10061E"),
		"trail": Color("#2C1A46"),
		"size": 1.3,
		"tip": 1.0,
		"trail_m": 0.4,
		"mesh": &"gem",
		"body": Color("#2A1648"),
		"energy": 1.2,
		"crack": 0.2,
		"swirl": 1.6,
		"spin": 2.0,
		"facets": 0.4,
		"trail_style": &"smoke",
		"tail": 0.4,
	},
	&"warden_violet_ember":
	{
		"core": Color("#BB99CC"),
		"edge": Color("#160A26"),
		"trail": Color("#7A3ADB"),
		"size": 0.95,
		"tip": 1.1,
		"trail_m": 0.6,
		"mesh": &"rock",
		"body": Color("#3A3046"),
		"energy": 3.0,
		"crack": 0.7,
		"swirl": 1.1,
		"spin": 1.0,
		"tumble": 0.6,
		"trail_style": &"glow",
		"tail": 0.5,
	},
	## ENEMIES.md V2: the Dim Needle's shot once lit (within its dark distance of the hero): a foxfire
	## green (clear of the hero's colours and the other shots), the pack's mprojectile_basic_vfx_01 recoloured
	## (shot_dim_needle). Dark (farther), it draws DIM_DARK.
	&"dim_needle":
	{
		"core": Color("#00FF66"),
		"edge": Color("#04140A"),
		"trail": Color("#0A8A3A"),
		"size": 0.9,
		"tip": 1.0,
		"trail_m": 0.45,
		"mesh": &"orb",
		"energy": 2.8,
		"trail_style": &"glow",
		"tail": 0.3,
		"edge_scale": 1.35,
	},
}
const DEFAULT_LOOK := {
	"core": Color("#F0A890"),
	"edge": Color("#2A1416"),
	"trail": Color("#A04048"),
	"size": 1.0,
	"tip": 1.0,
	"trail_m": 0.5,
	"mesh": &"orb",
	"energy": 2.6,
	"trail_style": &"glow",
	"tail": 0.3,
}
## The owner's painted cores (FxTextures; docs/art/requests/v0.8.0_textures.md): look -> [sheet, cell (0
## top left .. 3 bottom right), turn (radians: a spear-shaped painting, its tip down-left, turned to point along the
## flight)]. Tinted by the look's own colours. A look not listed (the Lens Drone's orbs, DEFAULT_LOOK) or a sheet not
## installed keeps the code noise. The Colossus's boulder shards share the Gatekeeper's ember_stone look (its data), so
## they draw its ember rock.
const SPEAR_TURN := 2.356
const TEX_CORES := {
	&"acid_glob": ["fx_orb_cores", 1, 0.0],
	&"prism_orb": ["fx_orb_cores", 2, 0.0],
	&"molten_drop": ["fx_orb_cores", 3, 0.0],
	&"tide_bubble": ["fx_orb_cores", 1, 0.0],  # The glob painting, tinted seafoam
	&"spear_ember": ["fx_orb_cores_2", 0, SPEAR_TURN],
	&"cannon_ember": ["fx_orb_cores_2", 1, 0.0],
	&"warden_amber_ember": ["fx_orb_cores_2", 1, 0.0],  # The cannon ember painting, tinted
	&"warden_violet_ember": ["fx_orb_cores_2", 1, 0.0],
	&"gear_spark": ["fx_orb_cores_2", 1, 0.0],  # The cannon ember painting, tinted brass
	&"arc_plasma": ["fx_orb_cores_2", 2, 0.0],
	&"bomb_cinder": ["fx_orb_cores_2", 3, 0.0],
	&"crown_orb": ["fx_orb_cores_final", 1, 0.0],
	&"crown_bolt": ["fx_orb_cores_final", 2, SPEAR_TURN],
	&"nemesis_bolt": ["fx_orb_cores_final", 3, 0.0],
	&"nemesis_crescent": ["fx_orb_cores_final", 3, 0.0],
}
## The fx_trails rows: flame, smoke, acid drips, crystal sparkle (a "streak" trail takes none: a plain dark strip).
const TRAIL_FLAME := 0
const TRAIL_SMOKE := 1
const TRAIL_DRIPS := 2
const TRAIL_CRYSTAL := 3
## Trail length and share by Effects density (low: every other ball, shorter).
const TRAIL_SCALE := {"low": 0.45, "medium": 0.75, "high": 1.0}
## The trail strip's width by Effects density (low: thin; the balls stay).
const TRAIL_WIDTH := {"low": 0.55, "medium": 0.8, "high": 1.0}
## The lights the big ones ask VfxCore for (its budget; the brightest requests win): a lobbed fireball or a
## raining drop each (merged within LIGHT_MERGE m), and a boss's signature shots (merged clusters, at most
## SIGNATURE_LIGHTS of them).
const LIGHT_ENERGY := 1.6
const LIGHT_RANGE := 3.5
const LIGHT_MERGE := 2.5
const SIGNATURE_LIGHTS := 3
const SIGNATURE_ENERGY := 0.9
## VFX_PACK R31-R35: each look's core and trail are a held pack effect (PackFx, family enemy_shot, id
## "shot_<look>", data/vfx/pack_fx_vx4.tres) that follows its shot, faces its way and goes back to its pool when the
## shot ends. The dark edge stays under it to mark a shot hostile. Overflow shots use a shared copy of the
## same meshes from launch to impact. Only particles need a slot. The nemesis_crescent
## draws the MultiMesh with the pack's rim material (VX7, PACK_CRESCENT).
const PACK_SHOTS := true
const PACK_FAMILY := &"enemy_shot"
## The radius (m) a pack scene's table scale is made for; a shot of radius r draws the scene at r / PACK_REF_RADIUS.
const PACK_REF_RADIUS := 0.18
## Parts of a pack scene a look leaves out: the big orbs' Flare is a star-shaped burst that draws at a fixed size (it
## ignores the node's scale), some 7 times a gem's; it would drown the shots around it.
## The Foundry's molten drop keeps its fire ball (the core and its flame) without the flame wisps and sparks.
const PACK_HIDE := {
	&"prism_orb": ["Flare"],
	&"molten_drop": ["GPUParticles3D", "sparks"],
}
## The look a Dim Needle's shot draws with while it is dark (sync; look_of): the same foxfire green as its lit shot,
## dimmer, with a faint short trail and its dark edge, so it reads as a shot on any floor and brightens as it nears
## the hero. The MultiMesh only (PACK_SKIP).
const DIM_DARK_LOOK := &"dim_needle_dark"
const DIM_DARK := {
	"core": Color("#1E8C48"),
	"edge": Color("#04140A"),
	"trail": Color("#145E30"),
	"size": 0.8,
	"tip": 1.0,
	"trail_m": 0.25,
	"mesh": &"orb",
	"energy": 1.2,
	"trail_style": &"glow",
	"tail": 0.15,
	"edge_scale": 1.35,
}
## Looks without a pack effect (they stay the MultiMesh). the Shade's wisp stays the MultiMesh so the
## Shade's dark covers it (only its 4 m outline shows over the dark). a dark Dim Needle shot too. A thrown rock is
## stone, not fire (the faceted rock, no flame), and the Prism's crown orbs are her faceted red gems, not the pack's
## flat glowing discs.
const PACK_SKIP: Array[StringName] = [
	&"nemesis_crescent", &"shade_wisp", DIM_DARK_LOOK, &"ember_stone", &"crown_orb"
]
## VFX_PACK N4: the nemesis_crescent keeps its shape and takes a copy of the pack's rim_area_04 glow
## material in its own colours (a sheet of UVs cut from where each point lies); false: the shader core as before.
const PACK_CRESCENT := true

const CRESCENT_KEY := &"nemesis_crescent"
## The crescent mesh's reach along its flight (x, m): what its UV's v runs over.
const CRESCENT_X0 := -0.05
const CRESCENT_X1 := 0.5
## The dark shell's size over the core's (a look's "edge_scale" sets its own: the Dim Needle's wider rim).
const EDGE_SCALE := 1.15
const HEIGHT := 0.55
## A lobbed fireball's radius (metres) and how high its arc rises over HEIGHT at the middle of its flight.
const LOB_RADIUS := 0.3
const LOB_RISE := 1.4

## A raining drop leaves the boss this high and peaks this much above its straight path.
const RAIN_FROM_Y := 2.6
const RAIN_ARC_Y := 2.2

## The effects layer the big ones ask for light from (WorldViewRoot sets it with the new look; null: none).
var vfx: VfxCore
## The pack effects (the effects layer's, or set directly: tests, the shot tool); none: the old look.
var pack_fx: PackFx = null
## IDs tagged by ShotViews when the Needle fires. Expire with the other shot data.
var needle_ids := {}
## A Heart arena draws its own posed projectile meshes, without a second generic ball.
var abyss_owned := false
## False (WorldViewRoot): one draw a frame, by draw_lights (in VfxLayer.finish: the lights are this
## frame's) or _process, not in sync at fraction 1.0 as well; true (tests, the shot tool) draws in sync too.
var draw_on_sync := true
var draws := 0  # (tests)
## Per look: {"core", "edge", "trail": MultiMeshInstance3D}.
var _sets := {}
## This tick's and the last tick's positions by projectile id, and the order drawn this tick (per look).
var _now := {}
var _before := {}
var _drawn := {}
var _radius := {}
var _vel := {}
## Balls and trails drawn per look in the last draw (kept here: a headless renderer keeps no MultiMesh state).
var _balls := {}
var _edges := {}
var _cores := {}
var _trails := {}
## The lobbed fireballs in the air this tick, per look (3D positions).
var _lobs := {}

## The raining drops this tick, per look: [from, to, progress, progress a tick, radius] each.
var _rain := {}
## The light requests of the last draw: [position, colour, energy, range, merge] each.
var _light_wants: Array = []
## The look of the boss's signature pattern while it fires (its shots get lights), else &"".
var _signature := &""
var _motion := -1.0
## The trail strips' width factor in the last draw (tests: Low narrows them).
var _trail_width := 1.0
## Shot (a projectile id, or "lob:<look>:n" / "rain:<look>:n") -> {"node": Node3D, "s": float}; and the shots seen in
## the draw in progress.
var _compact := {}  # pack id -> mesh-only CompactVolley
var _packed := {}
var _packed_seen := {}
var _volley: VioletVolley
var _row_writer: Object = (
	ClassDB.instantiate(&"ZdEffects") if ClassDB.class_exists(&"ZdEffects") else null
)
var _lob_ids := {}  # look -> the lobbing drones' actor ids, in _lobs' order
var _drawn_at := -1  # the frame last drawn; -1: a sync since (its last balls may need clearing)


func _exit_tree() -> void:
	for token in _packed.keys():
		_unpack(token)


## Every
## look's three MultiMeshes and their materials, made at the floor's load (WorldViewRoot, behind the cover; then
## ShaderWarmup draws each once), so a look's first shot builds nothing. Hidden until drawn (0 instances shown).
func prepare() -> void:
	for key: StringName in LOOKS:
		prepare_look(key)


func prepare_violet() -> void:
	if _volley != null or not PACK_SHOTS or _row_writer == null or not PackFx.available():
		return
	if not _row_writer.has_method(&"ember_rows"):
		return
	if CandidateLooks.bolt_id(VioletVolley.KEY) != VioletVolley.PACK_ID:
		return
	var volley := VioletVolley.new()
	if volley.prepare(self, _pack_colors(look_of(VioletVolley.KEY))):
		_volley = volley


func prepare_look(key: StringName) -> void:
	if not _sets.has(key):
		_sets[key] = _make_set(key, false)


## The prepared sets of the looks
## not drawn yet wait outside the tree (ShaderWarmup draws them once at the load); a look joins it at its first draw.
func idle_pieces() -> Array[Node]:
	return FireballPack.detached(_sets)


## How many set nodes wait outside the tree (tests, scripts/checks/pool_node_count.gd).
func idle_outside() -> int:
	return idle_pieces().size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:  # (the sets outside the tree go with the view)
		for n in idle_pieces():
			n.free()


func sync(reader: WorldReader) -> void:
	_before = _now
	var latched := reader as LatchedReader  # The places a tick before (a frame of several ticks)
	_now = {}
	_drawn = {}
	var ids := reader.projectile_ids_column()
	var looks := reader.projectile_look_column()
	var xs := reader.projectile_pos_x_column()
	var ys := reader.projectile_pos_y_column()
	var vx := reader.projectile_vel_x_column()
	var vy := reader.projectile_vel_y_column()
	var radii := reader.projectile_radius_column()
	var dark := reader.shade_dark()
	for i in ids.size():
		var key := StringName(looks[i]) if i < looks.size() else &""
		if key == &"":
			if needle_ids.is_empty() or not needle_ids.has(ids[i]):
				continue
			key = &"arc_plasma"
		if abyss_owned and preload("abyss/salvo.gd").LOOKS.has(key):
			continue
		if key == WorldReader.DIM_LOOK and reader.projectile_dark(i):  # Dark until near
			key = DIM_DARK_LOOK
		var id := ids[i]
		var p := Vector2(xs[i], ys[i])
		var masked := dark and reader.projectile_team(i) == WorldReader.TEAM_ENEMY
		if masked and not reader.shade_lit(p):
			continue  # Exclude the whole effect before native batching, trails and lights.
		_now[id] = p
		_vel[id] = Vector2(vx[i], vy[i])
		_radius[id] = radii[i]
		var was: Variant = latched.projectile_pos_before(id) if latched != null else null
		if masked and not reader.shade_lit(_before.get(id, p) if was == null else was):
			_before[id] = p  # Never interpolate a newly revealed shot from the dark.
		elif was != null:
			_before[id] = was  # Drawn between the last two ticks, not from the last sync
		elif not _before.has(id):
			_before[id] = p  # a new ball appears where it spawned
		# A shared list grows once per look without detaching a packed copy per shot.
		if not _drawn.has(key):
			_drawn[key] = []
		(_drawn[key] as Array).append(id)
	for id in _vel.keys():
		if not _now.has(id):
			_vel.erase(id)
			_radius.erase(id)
			needle_ids.erase(id)
	_sync_lobs(reader)
	_rain = {}
	var b := reader.boss_index()
	if b >= 0:
		var pat := reader.boss_pattern(b)
		var drops := reader.boss_rain(b)
		if not drops.is_empty():
			var rkey := StringName(pat.get("look", &""))
			_rain[rkey] = drops
			if not _drawn.has(rkey):
				_drawn[rkey] = []
		if pat.get("shielded", false) and not pat.get("winding", true):
			_signature = StringName(pat.get("look", &""))
	if _signature != &"" and not _drawn.has(_signature):
		_signature = &""  # its shots are gone
	for key in _sets.keys():
		if not _drawn.has(key):
			_drawn[key] = []
	for key in _drawn:
		if not _sets.has(key):
			_sets[key] = _make_set(key)
	_drawn_at = -1
	if draw_on_sync:
		_draw(1.0)


func _process(_delta: float) -> void:
	var frame := Engine.get_process_frames()
	if frame == _drawn_at and not draw_on_sync:
		return  # (draw_lights drew this frame)
	if _drawn_at < 0 or not _now.is_empty() or not _lobs.is_empty() or not _rain.is_empty():
		_drawn_at = frame
		_draw(Engine.get_physics_interpolation_fraction())


## How many fireballs are drawn now (tests and the tour).
func count() -> int:
	return _now.size()


## How many lobbed fireballs are in the air now (tests).
func lob_count() -> int:
	var n := 0
	for key in _lobs:
		n += (_lobs[key] as Array).size()
	return n


## The Bomb Drones' fireballs in the air (their telegraph's "lob": from the drone to where it lands, on an
## arc), each a bigger ball of its look.
func _sync_lobs(reader: WorldReader) -> void:
	_lobs = {}
	_lob_ids = {}
	for i in reader.indices_of_kinds([WorldReader.KIND_BOMB_DRONE]):
		var tg := reader.telegraph(i)
		if tg.get("shape", &"") != &"lob":
			continue
		var key := StringName(tg.get("look", &""))
		var p := float(tg["progress"]) / 1000.0
		var at := (tg["from"] as Vector2).lerp(tg["to"], p)
		if reader.shade_dark() and not reader.shade_lit(at):
			continue
		var list: Array = _lobs.get(key, [])
		list.append(SimPlane.to_3d(at, HEIGHT + LOB_RISE * 4.0 * p * (1.0 - p)))
		_lobs[key] = list
		var ids: Array = _lob_ids.get(key, [])
		ids.append(reader.actor_id(i))  # The drone's id names its lob's effect (not its place in the list)
		_lob_ids[key] = ids
		if not _drawn.has(key):
			_drawn[key] = []


## The look a key draws with: LOOKS[key], a dark Dim Needle shot's DIM_DARK, or DEFAULT_LOOK.
static func look_of(key: StringName) -> Dictionary:
	return DIM_DARK if key == DIM_DARK_LOOK else LOOKS.get(key, DEFAULT_LOOK)


## The instances the trails of a look draw now (tests: Effects density Low thins them).
func trail_count(key: StringName) -> int:
	return _trails.get(key, 0)


## The dark edges drawn for a look in the last draw (one a shot, pack effect or not).
func edge_count(key: StringName) -> int:
	return _edges.get(key, 0)


## The MultiMesh cores drawn (the shots without a pack effect).
func core_count(key: StringName) -> int:
	return _cores.get(key, 0)


## Shots drawn for a look (pack effect or MultiMesh core).
func ball_count(key: StringName) -> int:
	return _balls.get(key, 0)


## Raining drops drawn in the air now (tests and the tour).
func rain_count() -> int:
	var n := 0
	for key in _rain:
		n += (_rain[key] as Array).size()
	return n


## The trail strips' width factor in the last draw (TRAIL_WIDTH by density; tests).
func trail_width() -> float:
	return _trail_width


## The lights the big ones asked for in the last draw (tests).
func light_requests() -> int:
	return _light_wants.size()


## A VfxCore drawer (WorldViewRoot adds it): the big ones' lights, into the layer's light budget.
func draw_lights(layer: VfxCore) -> void:
	if not draw_on_sync:
		_process(0.0)  # The frame's draw first (this view's _process comes after the layer's finish)
	for w: Array in _light_wants:
		layer.light_merged(w[0], w[1], w[2], w[3], w[4])


## Where a raining drop is drawn at progress f (0 leaving the boss, 1 landing): along the ground from
## `from` to `to`, from RAIN_FROM_Y down to the fireballs' height, on an arc RAIN_ARC_Y high.
static func rain_point(from: Vector2, to: Vector2, f: float) -> Vector3:
	var g := clampf(f, 0.0, 1.0)
	var y := lerpf(RAIN_FROM_Y, HEIGHT, g) + 4.0 * RAIN_ARC_Y * g * (1.0 - g)
	return SimPlane.to_3d(from.lerp(to, g), y)


func _draw(f: float) -> void:
	draws += 1
	var trail_scale: float = TRAIL_SCALE.get(ViewPrefs.effects_density, 1.0)
	var width: float = TRAIL_WIDTH.get(ViewPrefs.effects_density, 1.0)
	var thin := ViewPrefs.effects_density == "low"
	_trail_width = width
	_update_motion()
	_light_wants.clear()
	_packed_seen.clear()
	if pack_fx == null and vfx is VfxLayer:  # (WorldViewRoot hands the layer over, which holds the pack effects)
		pack_fx = (vfx as VfxLayer).pack_fx
	for key in _drawn:
		var ids: Array = _drawn[key]
		# A look with nothing in the air now and nothing drawn last time has nothing to write (its three
		# MultiMeshes already show 0 instances)
		if (
			ids.is_empty()
			and not _lobs.has(key)
			and not _rain.has(key)
			and int(_balls.get(key, 0)) == 0
			and int(_trails.get(key, 0)) == 0
		):
			continue
		var look := look_of(key)
		var cores := PackedFloat32Array()
		var edges := PackedFloat32Array()
		var trails := PackedFloat32Array()
		var size: float = look["size"]
		var edge_s: float = look.get("edge_scale", EDGE_SCALE)
		var glow: Color = look["core"]
		var signature: bool = key == _signature
		var native := _row_writer != null and ids.size() >= 4
		var can_pack := PACK_SHOTS and pack_fx != null and not PACK_SKIP.has(key)
		var batch := _volley if key == VioletVolley.KEY else null
		var grouped := 0
		if batch != null and can_pack and ViewPrefs.effects_density == "high":
			if (
				CandidateLooks.bolt_id(key) == VioletVolley.PACK_ID
				and pack_fx.has_id(VioletVolley.PACK_ID)
			):
				grouped = ids.size()
				native = not ids.is_empty()
				can_pack = false  # Native rows cap decorative plumes, never the body.
		var lit := 0
		for n in ids.size():
			var needs_light := signature and lit < SIGNATURE_LIGHTS and n % 6 == 0
			if native and not can_pack and not needs_light:
				if not signature or lit == SIGNATURE_LIGHTS:
					break
				continue
			var id: int = ids[n]
			var p: Vector2 = (_before.get(id, _now[id]) as Vector2).lerp(_now[id], f)
			var r: float = _radius.get(id, PACK_REF_RADIUS) * size
			var v: Vector2 = _vel.get(id, Vector2.RIGHT)
			var dir := v.normalized() if v.length() > 0.00001 else Vector2.RIGHT
			var at := SimPlane.to_3d(p, HEIGHT)
			var packed := can_pack and _pack_shot(id, key, look, at, dir, r / PACK_REF_RADIUS)
			if needs_light:
				lit += 1
				_light_wants.append([at, glow, SIGNATURE_ENERGY, LIGHT_RANGE, LIGHT_MERGE * 1.6])
			if native:
				continue
			var basis := _along(dir)
			# Keep the plasma core at a fast Needle shot's centre, even on a packed shot.
			var dimensions := Vector3(r * float(look["tip"]), r, r)
			if not packed or needle_ids.has(id):
				cores.append_array(_row(Transform3D(_scaled(basis, dimensions), at)))
			edges.append_array(_row(Transform3D(_scaled(basis, dimensions * edge_s), at)))
			if packed or (thin and n % 2 == 1):
				continue
			var len: float = look["trail_m"] * trail_scale
			var back := SimPlane.to_3d(p - dir * (len * 0.5 + r * 0.6), HEIGHT)
			var breadth := r * 1.7 * width
			trails.append_array(
				_row(Transform3D(_scaled(basis, Vector3(len, breadth, breadth)), back))
			)
		if native:
			# Keep live pack ownership and light requests on the main thread. The three
			# compact instance buffers share the same ordering and interpolation fraction.
			var args := PackedFloat64Array(
				[
					f,
					size,
					look["tip"],
					edge_s,
					look["trail_m"] * trail_scale,
					width,
					float(thin),
					HEIGHT,
					PACK_REF_RADIUS,
					grouped
				]
			)
			var rows: Array = _row_writer.projectile_rows(
				ids, _before, _now, _vel, _radius, _packed_seen, needle_ids, args
			)
			cores = rows[0]
			edges = rows[1]
			trails = rows[2]
		if batch != null:
			var held := pack_fx != null and pack_fx.is_held()
			var dt := 0.0 if held else get_process_delta_time()
			batch.draw(_row_writer, ids, edges, grouped, look["tip"], edge_s * PACK_REF_RADIUS, dt)
		var lob_n := 0
		var lob_ids: Array = _lob_ids.get(key, [])
		for at: Vector3 in _lobs.get(key, []):
			var lr := LOB_RADIUS * size
			var lid: int = lob_ids[lob_n] if lob_n < lob_ids.size() else -1 - lob_n
			var lob_token := "lob:%s:%d" % [key, lid]  # By the drone, not the list index
			lob_n += 1
			if not _pack_shot(lob_token, key, look, at, Vector2.RIGHT, lr / PACK_REF_RADIUS):
				cores.append_array(_row(Transform3D(Basis().scaled(Vector3.ONE * lr), at)))
			edges.append_array(_row(Transform3D(Basis().scaled(Vector3.ONE * lr * EDGE_SCALE), at)))
			_light_wants.append([at, glow, LIGHT_ENERGY, LIGHT_RANGE, LIGHT_MERGE])
		for d: Array in _rain.get(key, []):  # The drops in the air, on their arc
			var r: float = 0.22 * size
			var at := rain_point(d[0], d[1], d[2] + d[3] * f)
			var rain_token := "rain:%s:%s:%s" % [key, d[0], d[1]]  # By the drop, as the lobs
			if not _pack_shot(rain_token, key, look, at, Vector2.RIGHT, r / PACK_REF_RADIUS):
				cores.append_array(_row(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r), at)))
			edges.append_array(
				_row(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r * EDGE_SCALE), at))
			)
			_light_wants.append([at, glow, LIGHT_ENERGY, LIGHT_RANGE, LIGHT_MERGE])
		_balls[key] = edges.size() / 12  # (one a shot, pack effect or MultiMesh core)
		_cores[key] = cores.size() / 12
		_edges[key] = edges.size() / 12
		_trails[key] = trails.size() / 12
		FireballPack.attach(self, _sets[key])  # A prepared look's first draw puts its set in the tree
		_fill(_sets[key]["core"], cores)
		_fill(_sets[key]["edge"], edges)
		_fill(_sets[key]["trail"], trails)
	for volley: CompactVolley in _compact.values():
		volley.finish(pack_fx != null and pack_fx.is_held())
	for token in _packed.keys():  # The shots that ended give their effect back
		if not _packed_seen.has(token):
			_unpack(token)


## The pack effect that draws the shot `token` of look `key` at `at`, facing `dir`, `scale_f` times its
## table scale. It spawns when the shot first draws (held), follows it and is released when the shot stops drawing
## (_draw). A packed shot never downgrades to a generic dart to make room for a different shot.
func _pack_shot(
	token: Variant, key: StringName, look: Dictionary, at: Vector3, dir: Vector2, scale_f: float
) -> bool:
	if not PACK_SHOTS or pack_fx == null or PACK_SKIP.has(key):
		return false
	var slot: Dictionary = _packed.get(token, {})
	if slot.has("volley"):
		var batch: CompactVolley = slot["volley"]
		batch.put(Transform3D(_scaled(_along(dir), Vector3.ONE * scale_f), at))
		_packed_seen[token] = true
		return true
	if not slot.is_empty() and not (slot["node"] as Node3D).visible:
		_packed.erase(token)  # (PackFx took it back: its pool may hand it to another shot)
		slot = {}
	var fresh_colors: Variant
	if slot.is_empty():
		var pid := CandidateLooks.bolt_id(key)  # "shot_<key>", or a G2 candidate's
		if not pack_fx.has_id(pid):
			return false
		var node: Node3D
		if pack_fx.has_room(PACK_FAMILY):
			fresh_colors = _pack_colors(look)
			node = pack_fx.spawn(pid, at, scale_f, fresh_colors, 0.0)
		if node == null:
			var batch: CompactVolley = _compact.get(pid)
			if batch == null:
				batch = CompactVolley.new()
				var hide := CandidateLooks.bolt_hide(key, PACK_HIDE.get(key, []))
				if not batch.prepare(pack_fx, pid, _pack_colors(look), hide):
					batch.free()
					return false  # A missing/damaged scene must still have a danger marker.
				add_child(batch)
				_compact[pid] = batch
			_packed[token] = {"volley": batch}
			batch.put(Transform3D(_scaled(_along(dir), Vector3.ONE * scale_f), at))
			_packed_seen[token] = true
			return true
		FireballPack.keep_playing(node, node.scale.x, FireballPack.TRAIL_LIFE.get(key, 1.0))
		for part: String in CandidateLooks.bolt_hide(key, PACK_HIDE.get(key, [])):
			var child := node.get_node_or_null(part) as Node3D
			if child != null:
				child.visible = false
		slot = {"node": node, "s": node.scale.x, "fx": pack_fx}  # (PackFx set scale_f times the table's)
		_packed[token] = slot
	var n := slot["node"] as Node3D
	var s: float = float(slot["s"])
	var t := Transform3D(_scaled(_along(dir), Vector3.ONE * s), at)
	var was := n.global_position if n.is_inside_tree() else n.position
	if n.is_inside_tree():
		n.global_transform = t
	else:
		n.transform = t
	# The fast Needle's outline already uses the interpolated position.
	# Keep its white core on that point when the pack is drawn in a batch.
	if needle_ids.has(token) and n.is_physics_interpolated_and_enabled():
		n.reset_physics_interpolation()
	PackFx.settle(n, was, at)  # A jump starts its trail again
	if fresh_colors != null:
		PackFx.group_projectile(n, fresh_colors)
	_packed_seen[token] = true
	return true


## The look's own colours for the pack scene's three (a scene without them, the fire balls, keeps its own).
static func _pack_colors(look: Dictionary) -> Dictionary:
	var trail: Color = look["trail"]
	return {
		&"primary": look["core"],
		&"secondary": trail,
		&"tertiary": trail.darkened(0.25),
	}


func _unpack(token: Variant) -> void:
	var slot: Dictionary = _packed.get(token, {})
	_packed.erase(token)
	if slot.has("fx") and is_instance_valid(slot["fx"]):
		(slot["fx"] as PackFx).release(slot["node"] as Node3D)


## Reduced motion stills the swirl, the turning and the wobble (set on every look when it changes).
func _update_motion() -> void:
	var m := 0.0 if ViewPrefs.reduced_motion else 1.0
	if m == _motion:
		return
	_motion = m
	for key in _sets:
		for part in ["core", "edge", "trail"]:
			var mat := (_sets[key][part] as MultiMeshInstance3D).material_override as ShaderMaterial
			mat.set_shader_parameter("motion", m)


## A basis whose x axis runs along the sim-plane direction `d`.
static func _along(d: Vector2) -> Basis:
	var x := SimPlane.to_3d(d) - SimPlane.to_3d(Vector2.ZERO)
	x = x.normalized()
	var y := Vector3.UP
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


## The basis with its own axes scaled (x along the shot).
static func _scaled(b: Basis, s: Vector3) -> Basis:
	return Basis(b.x * s.x, b.y * s.y, b.z * s.z)


static func _row(t: Transform3D) -> PackedFloat32Array:
	var b := t.basis
	return PackedFloat32Array(
		[
			b.x.x,
			b.y.x,
			b.z.x,
			t.origin.x,
			b.x.y,
			b.y.y,
			b.z.y,
			t.origin.y,
			b.x.z,
			b.y.z,
			b.z.z,
			t.origin.z
		]
	)


static func _fill(mi: MultiMeshInstance3D, buf: PackedFloat32Array) -> void:
	var mm := mi.multimesh
	var n := buf.size() / 12
	if mm.instance_count < n:
		mm.instance_count = maxi(maxi(n, mm.instance_count * 2), 32)
	if n > 0:
		buf.resize(mm.instance_count * 12)  # the hidden tail is zeros
		mm.buffer = buf
	mm.visible_instance_count = n


func _make_set(key: StringName, attach := true) -> Dictionary:
	var look := look_of(key).duplicate()
	look["key"] = key  # The materials pick the owner's textures by the look's key
	var mesh := ProjectileMeshes.get_mesh(look.get("mesh", &"orb"))
	var core_mesh: Mesh = mesh
	var core_mat: Material = core_material(look)
	if key == CRESCENT_KEY and PACK_CRESCENT and PackFx.available():
		var worn := GapPack.material_copy(
			GapPack.RIM_MAT,
			{&"primary": look["core"], &"secondary": look["trail"], &"tertiary": look["edge"]}
		)
		if worn != null:
			core_mat = worn
			core_mesh = GapPack.planar_uv(mesh, CRESCENT_X0, CRESCENT_X1)
	var specs := [
		["core", core_mesh, core_mat],
		["edge", mesh, edge_material(look)],
		["trail", ProjectileMeshes.get_mesh(&"ribbon"), trail_material(look)],
	]
	var out := {}
	for s: Array in specs:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = s[1]
		mm.instance_count = 32
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "%s_%s" % [key, s[0]]
		mi.multimesh = mm
		mi.material_override = s[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.extra_cull_margin = 2.0  # the shaders turn and stretch the pieces past their boxes
		if attach:
			add_child(mi)
		out[s[0]] = mi
	_motion = -1.0  # the new set takes the current motion on the next draw
	return out


## A look's lit 3D core (FireballShaders.core).
static func core_material(look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FireballShaders.core(float(look.get("opacity", 1.0)) < 1.0)
	var core: Color = look["core"]
	m.set_shader_parameter("core_color", core)
	m.set_shader_parameter("edge_color", look["edge"])
	m.set_shader_parameter("body_color", look.get("body", core.darkened(0.6)))
	m.set_shader_parameter("energy", look.get("energy", 2.6))
	m.set_shader_parameter("crack", look.get("crack", 0.0))
	m.set_shader_parameter("swirl", look.get("swirl", 1.0))
	m.set_shader_parameter("spin", look.get("spin", 0.0))
	m.set_shader_parameter("tumble", look.get("tumble", 0.0))
	m.set_shader_parameter("wobble", look.get("wobble", 0.0))
	m.set_shader_parameter("facets", look.get("facets", 0.0))
	m.set_shader_parameter("opacity", look.get("opacity", 1.0))
	m.set_shader_parameter("noise_tex", ProjectileMeshes.noise())
	var key: StringName = look.get("key", &"")
	if TEX_CORES.has(key):
		var spec: Array = TEX_CORES[key]
		var t := FxTextures.get_tex(spec[0])
		if t != null:
			m.set_shader_parameter("core_tex", t)
			m.set_shader_parameter("tex_on", 1.0)
			m.set_shader_parameter("tex_cell", Vector2(int(spec[1]) % 2, int(spec[1]) / 2))
			m.set_shader_parameter("tex_turn", spec[2])
	return m


## The fx_trails row a look's trail draws with: smoke, drips, crystal (gems and the Prism's bolts), else
## flame.
static func trail_row(look: Dictionary) -> int:
	var style: StringName = look.get("trail_style", &"glow")
	if style == &"smoke" or bool(look.get("smoke", false)):
		return TRAIL_SMOKE
	if style == &"drips":
		return TRAIL_DRIPS
	if look.get("mesh", &"orb") == &"gem" or look.get("key", &"") == &"crown_bolt":
		return TRAIL_CRYSTAL
	return TRAIL_FLAME


## The dark shell, turning with the core (FireballShaders.edge).
static func edge_material(look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FireballShaders.edge()
	m.set_shader_parameter("edge_color", look["edge"])
	m.set_shader_parameter("spin", look.get("spin", 0.0))
	m.set_shader_parameter("tumble", look.get("tumble", 0.0))
	m.set_shader_parameter("wobble", look.get("wobble", 0.0))
	return m


## The trail strip (FireballShaders.trail): glowing and additive, or smoke (mixed, no glow, widening), or
## drips, or a streak (mixed, no glow and no painted strip: a short dark smear behind a thrown rock).
static func trail_material(look: Dictionary) -> ShaderMaterial:
	var style: StringName = look.get("trail_style", &"glow")
	var smoke: bool = style == &"smoke" or style == &"streak" or bool(look.get("smoke", false))
	var translucent := float(look.get("opacity", 1.0)) < 1.0
	var m := ShaderMaterial.new()
	m.shader = FireballShaders.trail(not smoke and not translucent)
	var tint: Color = look["trail"]
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("head", tint if smoke else (look["core"] as Color).lerp(tint, 0.4))
	m.set_shader_parameter("glow", 1.0 if smoke or translucent else 1.6)
	m.set_shader_parameter("tail_width", look.get("tail", 0.3))
	m.set_shader_parameter("drips", 1.0 if style == &"drips" else 0.0)
	m.set_shader_parameter("scroll", 0.8 if smoke else 2.2)
	m.set_shader_parameter("opacity", 0.6 if smoke else 0.85)
	m.set_shader_parameter("noise_tex", ProjectileMeshes.noise())
	var strip := FxTextures.get_tex("fx_trails")  # The owner's trail strip
	if strip != null and style != &"streak":
		m.set_shader_parameter("trail_tex", strip)
		m.set_shader_parameter("tex_on", 1.0)
		m.set_shader_parameter("tex_row", float(trail_row(look)))
	return m
