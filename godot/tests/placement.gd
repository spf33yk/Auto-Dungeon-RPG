extends SceneTree
const Core = preload("res://native/engine.gd")
const Placement = preload("res://native/card_placement.gd")
func _initialize() -> void:
	var e = Core.new(); e.new_game(31); var reference = Core.Values.read_json("res://tests/placement-reference.json")
	e.state.merge(reference.initial,true)
	for i in reference.ops.size():
		var op = reference.ops[i]; var result: bool
		if op.has("unlock"): e.state.abilities.append(op.unlock); result = true
		elif op.has("remove"): result = Placement.remove(e,op.remove)
		elif op.has("move"): result = Placement.move_row(e,op.move[0],op.move[1])
		else:
			var before = e.state.duplicate(true)
			var preview = Placement.place(e,op.source,op.destination,true)
			if preview != op.result or before != e.state: push_error("Preview differs at "+str(i)); quit(1); return
			result = Placement.place(e,op.source,op.destination)
		if result != op.result or e.state.orders != op.orders: push_error("Placement differs at "+str(i)); quit(1); return
	print("NATIVE_PLACEMENT_PARITY_PASS ",reference.ops.size()); quit(0)
