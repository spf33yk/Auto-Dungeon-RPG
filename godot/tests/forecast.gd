extends SceneTree
const Baseline = preload("res://native/forecast_baseline.gd")
var failures = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	game.presentation_preview = true; game.verification_prepare()
	var baseline = game.forecast_baseline
	var initial = baseline.input.duplicate(true)
	check(baseline.compare({}).is_empty(),"No invented unchanged comparison before calculation")
	baseline.result = {"chance":50,"turns":100,"reserve":45}
	var delta = baseline.compare({"chance":80,"turns":82,"reserve":30})
	check(delta[0] == {"text":"+30pt","direction":1},"Chance uses percentage points")
	check(delta[1] == {"text":"18ターン短縮","direction":1},"Shorter turns are better")
	check(delta[2] == {"text":"-15pt","direction":-1},"Reserve decrease is worse")
	check(baseline.compare(baseline.result).all(func(d): return d.text == "変化なし" and d.direction == 0),"Unchanged results")
	check(baseline.compare({"chance":0,"turns":null,"reserve":0})[1] == {"text":"到達なしへ","direction":-1},"Losing reachability")
	baseline.result.turns = null
	check(baseline.compare({"chance":100,"turns":40,"reserve":100})[1] == {"text":"到達できる見込みへ","direction":1},"Gaining reachability")
	check(baseline.compare({"chance":0,"turns":null,"reserve":0})[1].text == "変化なし","No invented turns when neither clears")
	baseline.result.turns = 100
	game.mark_edit(); game.engine.state.orders[0].conditions[0].value = 20; game.prepare_screen()
	check(baseline.input == initial and baseline.result.chance == 50,"Editing preserves frozen baseline")
	game.engine.state.hp = 1; game.tab = 1; game.prepare_screen()
	check(baseline.input == initial,"Gear tab and HP changes cannot rewrite entry baseline")
	game.engine.state.floor += 1; game.prepare_screen()
	check(baseline.input.floor != initial.floor and baseline.result.is_empty(),"Next floor captures new baseline")
	baseline.result = {"chance":100,"turns":1,"reserve":100}
	game.resume_screen()
	check(baseline.result.is_empty() and baseline.input == game.engine.state,"Resume takes fresh baseline without serializing old one")
	# Normal engine prediction: deterministic copies, actual state/RNG untouched.
	game.engine.new_game(808); game.engine.state.phase = "prepare"; game.engine.state.nativeTutorialShown = true
	game.engine.state.augmentStarted = true; baseline.reset(); game.prepare_screen()
	var original = game.engine.state.duplicate(true)
	await game.predict()
	check(not game.forecast.is_empty() and game.forecast == baseline.result,"Unedited prediction reuses identical baseline result")
	check(game.engine.state == original,"Prediction never mutates journey or RNG")
	var frozen_result = baseline.result.duplicate(true)
	game.mark_edit(); game.engine.state.hp = 1; game.prepare_screen(); await game.predict()
	check(baseline.result == frozen_result and game.forecast.reserve <= frozen_result.reserve,"Recalculation compares edited state against entry")
	check(game.engine.state.hp == 1,"Forecast does not heal real hero")
	check(game.forecast.turns == null and game.forecast_values[1].text == "到達なし","Failed trials do not invent a turn estimate")
	check(game.forecast_values[0].modulate == Color("f48473"),"Low success chance stays red")
	var shown_deltas = game.forecast_baseline.compare(game.forecast)
	for i in 3:
		check(game.forecast_deltas[i].text == "準備開始時比 "+shown_deltas[i].text,"Displayed comparison matches actual results")
	# HP or other state changes outside order/gear callbacks must also invalidate.
	game.engine.state.hp = 2; game.prepare_screen()
	check(game.forecast.is_empty(),"Full input comparison rejects stale display after direct state changes")
	game.engine.state.hp = 1; game.prepare_screen(); await game.predict()
	game.predict(); await process_frame; game.options()
	var options = game.overlay
	while game.forecasting: await process_frame
	check(game.overlay == options and is_instance_valid(options),"Forecast completion preserves open modal")
	game.close_modal()
	# Selector remains usable during work; old sample counts cannot publish results.
	game.change_forecast_samples(2); await process_frame
	game.change_forecast_samples(1)
	for frame in 2600:
		if not game.forecasting and game.forecast.get("samples") == 20: break
		await process_frame
	check(game.forecast.get("samples") == 20 and baseline.result.samples == 20,"Changing sample count replaces in-flight work")
	check(baseline.results.has(10) and baseline.results.has(20),"Baseline caches each sample count separately")
	check(game.forecast_selector.get_item_text(game.forecast_selector.selected) == "20試行","Selector reflects requested count")
	var result_20 = baseline.result.duplicate(true)
	game.change_forecast_samples(0)
	while game.forecasting: await process_frame
	check(baseline.result == frozen_result and baseline.results[20] == result_20,"Returning to ten trials reuses original baseline")
	# Interrupt a running simulation with an edit, then with a title transition.
	game.mark_edit(); game.engine.state.hp = 2; game.prepare_screen()
	game.predict(); await process_frame
	game.mark_edit(); game.engine.state.hp = 3; game.prepare_screen()
	while game.forecasting: await process_frame
	check(game.forecast.is_empty() and baseline.result == frozen_result,"Stale current results discarded while baseline survives")
	game.predict(); await process_frame; game.title_screen()
	while game.forecasting: await process_frame
	check(game.forecast.is_empty() and baseline.input.is_empty(),"Title cancels pending prediction without rebuilding preparation")
	game.queue_free(); await process_frame
	print("NATIVE_FORECAST_BASELINE_PASS failures=",failures)
	quit(1 if failures else 0)
