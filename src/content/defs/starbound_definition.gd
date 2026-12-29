class_name StarboundDefinition
extends ContentDef
## Starbound cards stack and appear at regular altars from Loop 2. A capped
## Echo Cast and a permanently capped Rising Edge leave the offer pool.
## Arc Jump adds an enemy per stack and carries a share of the previous hit.
## Rising Edge adds crit damage per crit, with a 3 s window renewed by crits.
## Fervour adds haste per kill, with a separate 3 s window renewed by kills.
## Echo Cast adds repeat chance up to the configured number of repeats.
## Detonation scales with victim HP and uses a separate share against bosses and elites.

## The cards in the sim's order (Starbound's indices). Appended, never renumbered.
const CARDS: Array[StringName] = [
	&"starbound_arc_jump",
	&"starbound_rising_edge",
	&"starbound_echo_cast",
	&"starbound_fervour",
	&"starbound_detonation",
]
## The cards with a cap, a reach and a share.
const CAPPED: Array[StringName] = [
	&"starbound_rising_edge", &"starbound_echo_cast", &"starbound_fervour"
]
const REACHED: Array[StringName] = [&"starbound_arc_jump", &"starbound_detonation"]

@export var name_key: StringName
@export var desc_key: StringName
## Draw weight against the other Starbound cards (when an offer gets one).
@export var weight := 10
## Per stack: Arc Jump's jumps; the others percent.
@export var amount := 0.0
## Per stack, percent (Rising Edge, Fervour); Echo Cast: the most repeats. 0 for the others.
@export var cap := 0.0
## Arc Jump's jump reach, Detonation's burst radius (m). 0 for the others.
@export var reach_m := 0.0
## Percent: Arc Jump's share of the hit before, Detonation's share on bosses and elites. 0 for the others.
@export var share := 0.0


func category() -> StringName:
	return &"starbound"


func validate() -> Array[ValidationIssue]:
	var issues := super.validate()
	if not CARDS.has(id):
		issues.append(
			ValidationIssue.new(&"unknown", resource_path, "unknown Starbound card %s" % id)
		)
	if String(name_key).is_empty() or String(desc_key).is_empty():
		issues.append(
			ValidationIssue.new(&"missing", resource_path, "name_key and desc_key are required")
		)
	if weight < 0:
		issues.append(ValidationIssue.new(&"negative", resource_path, "weight is negative"))
	check_positive(issues, "amount", amount)
	if CAPPED.has(id):
		check_positive(issues, "cap", cap)
	elif cap != 0.0:
		issues.append(ValidationIssue.new(&"range", resource_path, "cap is only for %s" % [CAPPED]))
	if REACHED.has(id):
		check_positive(issues, "reach_m", reach_m)
		if share <= 0.0 or share > 100.0:
			issues.append(ValidationIssue.new(&"range", resource_path, "share is 0..100 percent"))
	elif reach_m != 0.0 or share != 0.0:
		issues.append(
			ValidationIssue.new(
				&"range", resource_path, "reach_m and share are only for %s" % [REACHED]
			)
		)
	return issues
