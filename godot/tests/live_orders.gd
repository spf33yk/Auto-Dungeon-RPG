extends SceneTree
const Card = preload("res://native/card_view.gd")
const Tray = preload("res://native/tray_view.gd")
var failures = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func nodes(parent: Node,script) -> Array:
	var found = []
	for child in parent.get_children():
		if child.get_script() == script: found.append(child)
		found.append_array(nodes(child,script))
	return found
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	game.verification_prepare(); game.engine.state.phase = "explore"; game.exploration_screen(true)
	game.engine.state.orders[1].disabled = true
	var before = JSON.stringify(game.engine.state); var folds = game.collapsed.duplicate(true)
	for clears in [0,1]:
		game.engine.state.profile.normalClears = clears; before = JSON.stringify(game.engine.state)
		game.orders_dialog(); await process_frame; await process_frame
		check(not game.running and game.animation_paused,"Reading pauses exploration")
		var trays = nodes(game.overlay,Tray); var cards = nodes(game.overlay,Card)
		check(trays.size() == game.engine.state.orders.size()+2+clears,"Custom and all unlocked fixed rules are present")
		check(cards.size() == 10+2*clears,"Every condition, target and effect has its adopted card")
		for tray in trays: check(not tray.interactive,"Read-only tray cannot move rules")
		for card in cards: check(not card.drag_enabled and not card.drop_enabled and card.mouse_filter == Control.MOUSE_FILTER_IGNORE and card.inline_editor == null,"Cards cannot drag, drop, edit HP or switch OR")
		check(cards[1].label_text == "自分 HP 40%以下" and cards[2].label_text == "敵 HP 50%以上" and cards[2].alternative,"HP subjects, thresholds and OR remain visible")
		var list = game.overlay.find_child("LiveOrders",true,false)
		var fold = list.get_child(0).get_child(0).get_child(1)
		var summary_x = list.get_child(0).get_child(0).get_child(3).global_position.x
		fold.pressed.emit(); check(not trays[0].visible,"Collapse hides tray only")
		await process_frame; await process_frame
		check(is_equal_approx(list.get_child(0).get_child(0).get_child(3).global_position.x,summary_x),"Summary stays aligned after collapse")
		fold.pressed.emit(); check(trays[0].visible,"Expand restores same tray")
		check(JSON.stringify(game.engine.state) == before and game.collapsed == folds,"Reading and folding cannot change orders, RNG or prepare folds")
		game.close_modal(); check(game.running and not game.animation_paused,"Close restores running exploration")
	# Six cards must fit the frame, with no clipped summary or horizontal scrolling.
	game.engine.state.levels.cardSlots = 2
	var rule = game.engine.state.orders[0]; rule.conditions.append({"id":"visible"}); rule.conditions.append({"id":"adjacent"})
	game.orders_dialog(); await process_frame; await process_frame
	var list = game.overlay.find_child("LiveOrders",true,false); var scroller = list.get_parent()
	check(list.size.x <= scroller.size.x+1,"Longest tray fits scroll width")
	for tray in nodes(game.overlay,Tray): check(tray.size.x <= list.size.x+1,"Tray ends remain within frame")
	game.close_modal(); game.running = false; game.animation_paused = true; game.orders_dialog()
	var escape = InputEventKey.new(); escape.keycode = KEY_ESCAPE; escape.pressed = true; game._unhandled_key_input(escape)
	check(game.overlay == null,"Escape closes the read-only orders")
	check(not game.running and game.animation_paused,"Reading from rest stays at rest")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_LIVE_ORDERS_PASS cards, HP subjects, OR, fixed unlocks, folding, read-only state/RNG, pause restoration, six-card width")
	quit(1 if failures else 0)
