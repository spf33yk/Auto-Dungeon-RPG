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
	for c in V.read_json("res://tests/turn-reference.json"):
		var e = E.new()
		e.new_game(c.seed); e.begin(); e.choose_augment(c.augment); e.begin()
		for i in c.frames.size():
			if e.state.cardOffer != null: e.choose_card(e.state.cardOffer.choices[0])
			if e.state.augmentOffer != null: e.choose_augment(e.state.augmentOffer.choices[0])
			e.tick()
			for key in c.frames[i]:
				if not matches(e.state[key],c.frames[i][key]):
					FileAccess.open("res://../output/native-turn-diff.json",FileAccess.WRITE).store_string(JSON.stringify({"seed":c.seed,"turn":i+1,"key":key,"actual":e.state[key],"expected":c.frames[i][key]}))
					push_error("TURN MISMATCH %s %s %s" % [c.seed,i+1,key]); quit(1); return
	print("NATIVE_TURN_PARITY_PASS")
	quit(0)
