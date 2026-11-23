class_name UtilityDefinition
extends ContentDef
## A utility skill for a forced loadout (PD-01; CONTENT_SCHEMA §8): the tests' and the bots' worlds. Kind BUBBLE uses
## the bubble fields, kind BLINK the blink fields. Values are starting values. In a run the utility is an owned
## Blink or Aegis ability card instead (AbilityDefinition).

enum Kind { BUBBLE, BLINK }

@export var kind := Kind.BUBBLE
@export var name_key: StringName
@export var desc_key: StringName
## Bubble: the damage it absorbs, how long it lasts, its cooldown, and the pulse it ends in (damage, radius, push).
@export var bubble_absorb := 30
@export var bubble_seconds := 1.5
@export var bubble_cooldown_seconds := 10.0
@export var bubble_pulse_damage := 20
@export var bubble_pulse_radius_m := 2.5
@export var bubble_push_m := 1.5
## Blink: the longest jump, the cooldown, the invulnerable time.
@export var blink_range_m := 5.0
@export var blink_cooldown_seconds := 2.5
@export var blink_iframes_seconds := 0.1


func category() -> StringName:
	return &"utility"


func validate() -> Array[ValidationIssue]:
	var issues := super.validate()
	if String(name_key).is_empty() or String(desc_key).is_empty():
		issues.append(
			ValidationIssue.new(&"missing", resource_path, "name_key and desc_key are required")
		)
	match kind:
		Kind.BUBBLE:
			check_positive(issues, "bubble_absorb", bubble_absorb)
			check_positive(issues, "bubble_seconds", bubble_seconds)
			check_duration(issues, "bubble_cooldown_seconds", bubble_cooldown_seconds)
			check_positive(issues, "bubble_pulse_radius_m", bubble_pulse_radius_m)
		Kind.BLINK:
			check_positive(issues, "blink_range_m", blink_range_m)
			check_duration(issues, "blink_cooldown_seconds", blink_cooldown_seconds)
			check_duration(issues, "blink_iframes_seconds", blink_iframes_seconds)
	return issues
