extends SceneTree
const Card = preload("res://native/card_view.gd")
var failures: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func nodes(node: Node) -> Array:
	var result: Array = [node]
	for child in node.get_children(): result.append_array(nodes(child))
	return result
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	var guard = game.display_guard; var original_size = root.size; var original_scale = root.content_scale_size
	check(not guard.needs_landscape(Vector2i(540,960),false),"Desktop portrait is not blocked")
	check(guard.needs_landscape(Vector2i(540,960),true) and not guard.needs_landscape(Vector2i(960,540),true),"Touch portrait matches original sceneLayout")
	game.touch_controls = true; game.verification_prepare(); await process_frame; await process_frame
	var card = nodes(game).filter(func(n): return n is Card and n.drag_source.get("slot","") == "condition" and n.drag_source.index == 1)[0]
	var target = game.engine.state.orders[0].target; var condition_value = game.engine.state.orders[0].conditions[1].value
	card.chosen.emit(); var menu = game.get_node("PlacedCardMenu")
	check(menu.item_count == 2,"Touch menu exposes return and AND/OR")
	menu.id_pressed.emit(1); await process_frame
	check(not game.engine.state.orders[0].conditions[1].get("or",false),"Touch changes OR to AND")
	check(game.engine.state.orders[0].target == target and game.engine.state.orders[0].conditions[1].value == condition_value,"Join change keeps actor and threshold")
	card = nodes(game).filter(func(n): return n is Card and n.drag_source.get("slot","") == "condition" and n.drag_source.index == 0)[0]
	card.chosen.emit(); menu = game.get_node("PlacedCardMenu"); check(menu.item_count == 1,"First condition cannot be OR")
	menu.id_pressed.emit(0); await process_frame
	check(game.engine.state.orders[0].conditions.size() == 1,"Touch can return a condition")
	check(nodes(game).any(func(n): return n is Button and n.text == "⋯"),"Touch row operations visible")
	game.atmosphere_preview(); game.running = true; var before = JSON.stringify(game.engine.state)
	root.size = Vector2i(540,960); guard.update_layout(); await process_frame; await process_frame
	check(guard.blocked and guard.shade.visible,"Portrait gate is visible")
	game._process(2); game.take_turn(); check(JSON.stringify(game.engine.state) == before,"Portrait gate stops automatic and manual turns")
	check(game.running,"Gate preserves running preference")
	check(root.content_scale_size == root.size,"Portrait guide fills portrait viewport")
	root.size = Vector2i(960,540); guard.update_layout()
	check(not guard.blocked and not guard.shade.visible and root.content_scale_size == original_scale,"Landscape restores viewport and dismisses guide")
	game.running = false; game.options(); await process_frame; root.size = Vector2i(540,960); guard.update_layout(); root.size = original_size; guard.update_layout()
	check(game.overlay != null and not game.running,"Rotation preserves existing dialog and paused state")
	var outline = load("res://assets/art/ui/antique-gold-v1/card-drop-outline.svg").get_image()
	check(outline.get_pixel(228,88).a == 0 and Card.DROP_OUTLINE != null,"Selection outline keeps transparent center and retained texture")
	check(guard.shade.theme == game.theme,"Portrait guide uses approved font and buttons")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_TOUCH_PASS join, return, row actions, portrait pause, rotation, dialog preservation")
	quit(1 if failures > 0 else 0)
