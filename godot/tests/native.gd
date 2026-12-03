extends SceneTree
const R = preload("res://native/random.gd")
const L = preload("res://native/layout.gd")
func _initialize() -> void:
	var cases = preload("res://native/values.gd").read_json("res://tests/layout-reference.json")
	for c in cases:
		var actual = L.generate(int(c.floor),R.new(int(c.seed)))
		if actual.grid != c.grid or actual.rooms != c.rooms or actual.start != c.start or actual.end != c.end:
			var f = FileAccess.open("res://../output/native-layout-actual.json",FileAccess.WRITE)
			f.store_string(JSON.stringify(actual))
			push_error("Layout mismatch seed %s floor %s / grid %s rooms %s start %s end %s" % [c.seed,c.floor,actual.grid == c.grid,actual.rooms == c.rooms,actual.start == c.start,actual.end == c.end])
			quit(1)
			return
	print("NATIVE_LAYOUT_PARITY_PASS ", cases.size())
	quit(0)
