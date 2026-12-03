extends SceneTree
const E = preload("res://native/engine.gd")
const V = preload("res://native/values.gd")
func matches(actual, expected) -> bool:
	if expected is Dictionary:
		if not actual is Dictionary: return false
		for key in expected:
			if not actual.has(key) or not matches(actual[key],expected[key]): return false
		return true
	if expected is Array:
		if not actual is Array or actual.size() != expected.size(): return false
		for i in expected.size():
			if not matches(actual[i],expected[i]): return false
		return true
	return actual == expected
func _initialize() -> void:
	var engine = E.new()
	for c in V.read_json("res://tests/initial-reference.json"):
		engine.new_game(c.seed)
		for key in c.state:
			if not matches(engine.state[key],c.state[key]):
				var f = FileAccess.open("res://../output/native-initial-diff.json",FileAccess.WRITE)
				f.store_string(JSON.stringify({"key":key,"actual":engine.state[key],"expected":c.state[key]}))
				push_error("INITIAL MISMATCH "+str(c.seed)+" "+key)
				quit(1)
				return
	print("NATIVE_INITIAL_PARITY_PASS 3 seeds")
	quit(0)
