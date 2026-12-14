extends RefCounted
# UI-only snapshot: never serialized into the journey or used by its RNG.
var input: Dictionary = {}
var result: Dictionary = {}
var results: Dictionary = {}
var baseline_cache: Dictionary = {}
var edited_cache: Dictionary = {}
var context: String = ""
var generation: int = 0
func reset() -> void:
	baseline_cache = {}; edited_cache = {}
	input = {}; result = {}; results = {}; context = ""; generation += 1
func capture(state: Dictionary) -> bool:
	var key = str(state.seed)+":"+str(state.floor)+":"+str(state.profile.runs)
	if key == context: return false
	reset(); context = key; input = state.duplicate(true)
	return true
func compare(current: Dictionary) -> Array:
	if result.is_empty() or current.is_empty(): return []
	var comparisons = []
	for key in ["chance","turns","reserve"]:
		if key == "turns" and (current[key] == null or result[key] == null):
			comparisons.append({"text":"変化なし" if current[key] == result[key] else "到達できる見込みへ" if result[key] == null else "到達なしへ","direction":0 if current[key] == result[key] else 1 if result[key] == null else -1})
			continue
		var diff = int(current[key])-int(result[key])
		var label = "変化なし"
		if diff != 0:
			label = str(absi(diff))+"ターン"+("短縮" if diff < 0 else "増加") if key == "turns" else ("+" if diff > 0 else "")+str(diff)+"pt"
		comparisons.append({"text":label,"direction":-signi(diff) if key == "turns" else signi(diff)})
	return comparisons
