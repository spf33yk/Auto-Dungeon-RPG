extends RefCounted
var value: int
func _init(seed_value: int = 1) -> void:
	value = seed_value & 0xffffffff
func next() -> float:
	value = (value + 0x6d2b79f5) & 0xffffffff
	var t = ((value ^ (value >> 15)) * (1 | value)) & 0xffffffff
	t = (t ^ ((t + (((t ^ (t >> 7)) * (61 | t)) & 0xffffffff)) & 0xffffffff)) & 0xffffffff
	return float((t ^ (t >> 14)) & 0xffffffff) / 4294967296.0
func pick(n: int) -> int:
	return int(floor(next() * n))
