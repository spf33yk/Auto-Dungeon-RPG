extends SceneTree
const E = preload("res://native/engine.gd")
const S = preload("res://native/storage.gd")
func require_true(value: bool,label: String) -> void:
	if not value: push_error(label); quit(1)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var e = E.new(); e.new_game(808); e.state.phase = "prepare"
	var storage = S.new()
	require_true(storage.validate(e.state),"initial save validation")
	var restored = storage.decode(storage.encode(e))
	require_true(E.Values.normalize(restored) == E.Values.normalize(e.state),"save roundtrip")
	var copy = E.new(); copy.state = restored
	e.begin(); copy.begin()
	e.choose_augment(e.state.augmentOffer.choices[0]); copy.choose_augment(copy.state.augmentOffer.choices[0])
	e.begin(); copy.begin()
	for i in 20: e.tick(); copy.tick()
	require_true(E.Values.normalize(e.state) == E.Values.normalize(copy.state),"resumed simulation")
	var game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.engine.new_game(808); game.engine.state.phase = "prepare"
	for tab in 3: game.tab = tab; game.prepare_screen(); await process_frame
	game.options(); await process_frame; game.close_modal()
	for section in ["","monsters","equipment","cards","augments"]: game.codex(section); await process_frame; game.close_modal()
	game.engine.begin(); game.reward_screen(true,func(): pass); await process_frame
	game.engine.choose_augment(game.engine.state.augmentOffer.choices[0]); game.engine.begin()
	game.exploration_screen(false); game.take_turn(); await process_frame
	game.queue_free(); await process_frame
	print("NATIVE_SAVE_AND_UI_PASS")
	quit(0)

