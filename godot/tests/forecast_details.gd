extends SceneTree
const E = preload("res://native/engine.gd")
var failures = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	# Observers may inspect lower rows but must not affect any real turn or RNG.
	var live = E.new(); live.new_game(808); live.state.augmentStarted = true; live.begin()
	# Once a wait wins, inspecting a lower enemy move must leave control absent.
	var probe = E.new(); probe.state = live.state.duplicate(true)
	probe.state.items = []
	var foe = probe.state.enemies[0]
	foe.x = probe.state.player.x; foe.y = probe.state.player.y; foe.period = 1
	foe.erase("control"); probe.state.enemies = [foe]
	for key in ["target:self","target:enemy","action:wait","action:explore-all"]: probe.grant_card(key)
	probe.state.orders = [E.make_rule("self",[],"action","wait"),E.make_rule("enemy",[],"action","explore-all")]
	var seen = []
	var plan = probe.choose_plan(func(i,event): seen.append([i,event]))
	check(plan.get("wait",false) and seen.has([1,"matched"]) and not foe.has("control"),"Lower enemy diagnostic leaves control absent")
	probe.state.orders.reverse()
	probe.choose_plan(func(_i,_event): pass)
	check(foe.has("control") and not foe.control.visited.is_empty(),"First enemy plan records movement history")
	var observed = E.new(); observed.state = live.state.duplicate(true)
	var checks = [0]; observed.rule_check = func(_i,_reason): checks[0] += 1
	observed.rule_action = func(_i): pass; observed.chest_pickup = func(): pass
	for turn in 140:
		if live.state.phase != "explore": break
		live.tick(); observed.tick()
		check(live.state == observed.state,"Observers preserve turn state/RNG at "+str(turn))
		if live.state.cardOffer != null:
			live.choose_card(live.state.cardOffer.choices[0]); observed.choose_card(observed.state.cardOffer.choices[0])
		live.state.augmentOffer = null; observed.state.augmentOffer = null
	check(checks[0] > 0,"Real observer callbacks reached")
	observed.rule_check = Callable(); observed.rule_action = Callable(); observed.chest_pickup = Callable()
	var artifact = E.Values.read_json("res://tests/forecast-reference.json")
	var raw = Marshalls.base64_to_raw(artifact.data).decompress_dynamic(128*1024*1024,FileAccess.COMPRESSION_GZIP)
	var cases = E.Values.normalize(JSON.parse_string(raw.get_string_from_utf8())).cases
	var control_case = cases.filter(func(c): return c.name == "control/1/11/prepare")[0]
	live.state = preload("res://native/storage.gd").new().decode(JSON.stringify(control_case.state)); live.state.phase = "explore"
	observed.state = live.state.duplicate(true)
	observed.rule_check = func(_i,_reason): pass; observed.rule_action = func(_i): pass
	for turn in 60:
		if live.state.phase != "explore": break
		live.tick(); observed.tick()
		check(live.state == observed.state,"Enemy command observations preserve control flags and position "+str(turn))
		while live.state.cardOffer != null:
			live.choose_card(live.state.cardOffer.choices[0]); observed.choose_card(observed.state.cardOffer.choices[0])
		live.state.augmentOffer = null; observed.state.augmentOffer = null
	observed.rule_check = Callable(); observed.rule_action = Callable()
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	game.presentation_preview = true; game.verification_prepare()
	for i in 6: game.engine.state.orders.append(E.make_rule())
	game.engine.state.orders[1].disabled = true
	var input = game.engine.state.duplicate(true)
	var rows = []
	for i in input.orders.size(): rows.append({"index":i,"disabled":i == 1,"matched":10,"executed":1,"lowerPriority":8,"noTarget":2,"used":3})
	game.forecast = {"samples":10,"chance":30,"turns":null,"reserve":25,"chests":1.5,"incomplete":2,"rows":rows}
	game.forecast_input = input; game.forecast_baseline.result = game.forecast.duplicate(true)
	game.forecast_baseline.result.chests = 0.5
	game.show_forecast(); await process_frame; await process_frame
	var view = game.overlay.find_child("ForecastDetails",true,false)
	check(view != null,"Forecast comparison dialog opened")
	check(view.find_child("ComparisonCurrent3",true,false).text == "1.5個","Chest mean displayed to one decimal")
	check(view.find_child("ComparisonCurrent0",true,false).modulate == Color("f48473"),"Risk color remains at thirty percent")
	check(view.find_child("ComparisonCurrent1",true,false).text == "到達なし","No success turn estimate")
	check(view.find_child("ForecastRow1",true,false) == null,"Disabled rows excluded")
	check(view.find_child("ForecastRow0",true,false) != null and view.find_child("ForecastRow2",true,false) != null,"Two enabled rows on first page")
	check(view.find_child("ForecastPage",true,false).size.y < 35 and view.samples.size.y < 50,"Inline labels cannot wrap into tall controls")
	var rows_scroll = view.find_child("ForecastRowsScroll",true,false)
	check(rows_scroll.get_v_scroll_bar().max_value <= rows_scroll.size.y+1,"Two normal rows fit without unnecessary scrolling")
	view.find_child("ForecastNext",true,false).pressed.emit(); await process_frame; await process_frame
	check(view.page == 1 and view.find_child("ForecastRow3",true,false) != null,"Next page preserves original row indices")
	check(game.engine.state == input,"Comparison and paging never change game/RNG")
	var frame = view.get_parent().get_parent().get_global_rect()
	check(frame.position.x >= -1 and frame.position.y >= -1 and frame.end.x <= game.get_global_rect().size.x+1 and frame.end.y <= game.get_global_rect().size.y+1,"Forecast frame fits viewport")
	view.find_child("RevealForecastRow3",true,false).pressed.emit(); await process_frame; await process_frame; await process_frame
	check(game.overlay == null and game.selected_row == 3 and not game.collapsed[3] and game.tab == 0,"Confirm button opens matching preparation row")
	check(game.engine.state == input,"Revealing an order preserves state/RNG")
	game.queue_free(); await process_frame
	print("NATIVE_FORECAST_DETAILS_PASS failures=",failures)
	quit(1 if failures else 0)
