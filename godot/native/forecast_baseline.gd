extends RefCounted
# UI-only snapshot: never serialized into the journey or used by its RNG.
var input: Dictionary = {}
var result: Dictionary = {}
var context: String = ""
var generation: int = 0
func reset() -> void:
	input = {}; result = {}; context = ""; generation += 1
func capture(state: Dictionary) -> bool:
	var key = str(state.seed)+":"+str(state.floor)+":"+str(state.profile.runs)
	if key == context: return false
	reset(); context = key; input = state.duplicate(true)
	return true
func compare(current: Dictionary) -> Array:
	if result.is_empty() or current.is_empty(): return []
	var comparisons = []
	for key in ["chance","turns","reserve"]:
		var diff = int(current[key])-int(result[key])
		var label = "変化なし"
		if diff != 0:
			label = str(absi(diff))+"ターン"+("短縮" if diff < 0 else "増加") if key == "turns" else ("+" if diff > 0 else "")+str(diff)+"pt"
		comparisons.append({"text":label,"direction":-signi(diff) if key == "turns" else signi(diff)})
	return comparisons
