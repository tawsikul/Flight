class_name Rng
extends RefCounted
## Repeatable random numbers, the very same as the browser game's rng(seed), so trees and hills stand in the same places for everyone.
var seed := 0
func _init(s: int) -> void: seed = s & 0xFFFFFFFF
static func imul(a: int, b: int) -> int:
	a &= 0xFFFFFFFF; b &= 0xFFFFFFFF
	return ((a & 0xFFFF) * b + ((((a >> 16) * b) & 0xFFFF) << 16)) & 0xFFFFFFFF
func next() -> float:
	seed = (seed + 0x6D2B79F5) & 0xFFFFFFFF
	var t := imul(seed ^ (seed >> 15), 1 | seed)
	t = ((t + imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
	return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0
