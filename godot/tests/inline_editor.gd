extends SceneTree
func find_named(node: Node,wanted: String) -> Node:
	if node.name == wanted: return node
	for child in node.get_children():
		var found = find_named(child,wanted)
		if found != null: return found
	return null
func check(value: bool,message: String) -> void:
	if not value: push_error(message); quit(1)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game)
	game.verification_prepare(); await process_frame; await process_frame
	var subject = find_named(game,"HPSubject")
	check(subject != null,"HP selector is inside card")
	subject.item_selected.emit(1); await process_frame
	check(game.engine.state.orders[0].conditions[0].subject == "enemy","subject change applied")
	check(game.engine.state.orders[0].target == "self","actor unchanged")
	var input = find_named(game,"NumericInput"); input.text = "55"; input.text_submitted.emit("55"); await process_frame
	check(game.engine.state.orders[0].conditions[0].value == 55,"direct entry applied")
	input = find_named(game,"NumericInput"); input.text_submitted.emit("53"); await process_frame
	check(game.engine.state.orders[0].conditions[0].value == 55,"invalid step rejected")
	check(game.overlay == null,"no edit dialog")
	game.fold_all(false); await process_frame
	check(not game.collapsed["fixed-0"] and not game.collapsed["fixed-1"],"fixed orders expand together")
	check(not game.collapsed[0],"editable order expands together")
	game.fold_all(true); await process_frame
	check(game.collapsed["fixed-0"] and game.collapsed[0],"all orders collapse together")
	game.queue_free(); await process_frame
	print("NATIVE_INLINE_EDITOR_PASS")
	quit(0)
