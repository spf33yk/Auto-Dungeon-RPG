extends SceneTree
const Forecast = preload("res://native/exploration_forecast.gd")
const Store = preload("res://native/storage.gd")
const Values = preload("res://native/values.gd")
var failures = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var artifact = Values.read_json("res://tests/forecast-reference.json")
	var raw = Marshalls.base64_to_raw(artifact.data).decompress_dynamic(128*1024*1024,FileAccess.COMPRESSION_GZIP)
	var reference = Values.normalize(JSON.parse_string(raw.get_string_from_utf8()))
	var cache = {}
	for c in reference.cases:
		var input = Store.new().decode(JSON.stringify(c.state)) if not c.get("synthetic",false) else c.state.duplicate(true)
		check(not input.is_empty(),"Forecast fixture imported "+c.name)
		if input.is_empty(): continue
		var before = input.duplicate(true)
		var actual = await Forecast.simulate(input,c.samples)
		check(Values.normalize(actual) == c.expected,c.name+" / "+str(c.samples)+" actual="+JSON.stringify(actual)+" expected="+JSON.stringify(c.expected))
		check(input == before,"Forecast input/RNG unchanged "+c.name)
		var starts = []
		var reuse = mini(c.samples,cache.trials.size()) if cache.get("input") == input else 0
		var cached = await Forecast.simulate(input,c.samples,Callable(),Callable(),func(n,_total): starts.append(n),cache)
		check(cached == actual and starts.front() == reuse,"Cached forecast "+c.name)
		var smaller = await Forecast.simulate(input,10,Callable(),Callable(),Callable(),cache)
		if reuse > 0: check(smaller == cache.first,"Prefix result "+c.name)
		else: cache.first = smaller
		print("FORECAST_PARITY ",c.name," ",c.samples)
	for c in reference.summaries:
		check(Values.normalize(Forecast.summarize(c.runs)) == c.expected,"JS summary: rounding, clear-only median, incomplete, zero clears")
	check((await Forecast.simulate(reference.cases[0].state,10,func(): return true)).is_empty(),"Cancellation never returns partial statistics")
	print("NATIVE_FORECAST_PARITY_PASS failures=",failures)
	quit(1 if failures else 0)
