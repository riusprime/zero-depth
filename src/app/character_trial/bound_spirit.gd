class_name BoundSpirit
extends RefCounted
## State of a single summoned companion, including an assigned guard point.

var pos := Vector2.ZERO
var target := -1
var charge := 0
var sent := -1
var next_bite := 0
var fresh := false
var hit := -100
var homeward := Vector2.ZERO
var posted := false
var anchor := Vector2.ZERO
var ripple := 0.0
var wave_root := 0
var wave_hits := {}
