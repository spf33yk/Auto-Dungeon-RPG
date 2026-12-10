extends SceneTree
const View = preload("res://native/extension_view.gd")
var failures: int = 0
var purchases: int = 0
var exchanges: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("run")
func choose(view,key: String) -> void:
	var root = view.list.get_root()
	for group in root.get_children():
		for item in group.get_children():
			if item.get_metadata(0) == key: item.select(0); return
func fixture(game,key: String):
	var view = View.new(); view.game = game; view.selected_key = key; view.purchased.connect(func(): purchases += 1); view.exchange_requested.connect(func(): exchanges += 1); root.add_child(view); return view
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame; game.set_process(false)
	game.engine.new_game(808); game.engine.state.phase = "prepare"; game.engine.state.shards = 100
	var view = fixture(game,"upgrade:scout"); await process_frame
	var before = JSON.stringify(game.engine.state)
	check(view.buy_button.disabled and view.reason.text.contains("B25"),"B25 explains purchase restriction")
	choose(view,"upgrade:power"); check(view.heading.text == "剣技の記憶" and JSON.stringify(game.engine.state) == before,"Selecting a locked item still shows its description without purchasing")
	game.engine.state.floor = 7; before = JSON.stringify(game.engine.state); view.update_detail(); check(not view.buy_button.disabled and view.price.text.contains("94個"),"Detail shows exact post-purchase balance")
	view.list.grab_focus(); var enter = InputEventKey.new(); enter.keycode = KEY_ENTER; enter.pressed = true; Input.parse_input_event(enter); await process_frame
	check(purchases == 0 and JSON.stringify(game.engine.state) == before and view.buy_button.has_focus(),"Native Enter focuses purchase without spending")
	enter.pressed = false; Input.parse_input_event(enter)
	view.buy_selected(); var after = JSON.stringify(game.engine.state)
	check(purchases == 1 and game.engine.state.shards == 94 and game.engine.state.levels.power == 1,"Explicit purchase uses unchanged engine price and benefit")
	view.buy_selected(); check(JSON.stringify(game.engine.state) == after and purchases == 1,"Old button cannot make an unreviewed second purchase")
	view.queue_free(); await process_frame
	view = fixture(game,"upgrade:power"); await process_frame
	check(view.purchase_info("upgrade:power").cost == 10 and view.progress.text.contains("1 / 5"),"Next level and next price refresh")
	game.engine.state.shards = 1; view.update_detail(); before = JSON.stringify(game.engine.state); view.buy_selected()
	check(view.buy_button.disabled and view.reason.text.contains("あと9個") and JSON.stringify(game.engine.state) == before,"Stale balance cannot be spent")
	game.engine.state.shards = 100; game.engine.state.levels.power = 5; view.update_detail(); check(view.buy_button.disabled and view.reason.text.contains("上限") and view.price.text == "費用：—","Max level remains inspectable without a fictional next cost")
	choose(view,"extension:condition-or"); view.buy_selected(); check(game.engine.state.extensions.unlocked.has("condition-or") and purchases == 2,"One-time unlock uses core transaction")
	view.queue_free(); await process_frame
	view = fixture(game,"extension:condition-or"); await process_frame; check(view.buy_button.disabled and view.reason.text.contains("解放済み"),"Owned unlock is explained")
	for key in ["extension:chest","extension:augment","extension:potion"]:
		view.queue_free(); await process_frame; view = fixture(game,key); await process_frame
		var id = key.split(":")[1]; var old = game.engine.state.extensions.cardRerolls if id == "chest" else game.engine.state.extensions.augmentRerolls if id == "augment" else game.engine.state.potionStock
		view.buy_selected()
		var value = game.engine.state.extensions.cardRerolls if id == "chest" else game.engine.state.extensions.augmentRerolls if id == "augment" else game.engine.state.potionStock
		check(value == old+1,"Consumable is connected to actual core: "+id)
	view.queue_free(); await process_frame; view = fixture(game,"extension:exchange"); await process_frame
	before = JSON.stringify(game.engine.state); view.buy_selected(); check(exchanges == 1 and JSON.stringify(game.engine.state) == before,"Exchange opens card selection without early charge")
	game.engine.state.phase = "explore"; before = JSON.stringify(game.engine.state); view.buy_selected(); check(exchanges == 1 and JSON.stringify(game.engine.state) == before and view.reason.text.contains("準備中"),"Stale phase cannot purchase or open exchange")
	game.engine.state.phase = "prepare"; view.queue_free(); await process_frame; view = fixture(game,"upgrade:vitality"); await process_frame
	before = JSON.stringify(game.engine.state); view.list.grab_focus(); var down = InputEventKey.new(); down.keycode = KEY_DOWN; down.pressed = true; Input.parse_input_event(down); await process_frame
	check(view.selected_key == "upgrade:power" and JSON.stringify(game.engine.state) == before,"Native keyboard selection previews only")
	down.pressed = false; Input.parse_input_event(down)
	view.queue_free(); game.extension_preview(); await process_frame
	check(game.presentation_preview and game.engine.state.floor == 7 and game.tab == 2,"Shop preview is isolated and starts at B24")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_EXTENSIONS_UI_PASS selection, keyboard, B25, balance, max, unlock, all consumables, exchange, stale phase and duplicate input")
	quit(1 if failures else 0)
