extends SceneTree
const Core = preload("res://native/engine.gd")
var failures: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; if failures <= 6: push_error(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	var count = 0
	for mode in 4:
		var ids = game.engine.data.skills.map(func(skill): return skill.id) if mode == 0 else game.engine.data.skills.map(func(skill): return skill.id)+["boss-b20","boss-b10","boss-b1"] if mode == 1 else ["spike","teleport","snare","weaken","alarm","mist"] if mode == 2 else ["boss-b20","boss-b10","boss-b1"]
		for id in ids:
			game.effect_preview("segare" if count%2 else "mukuro",mode,id); await process_frame; await process_frame; count += 1
			var view = game.map_view; var before = JSON.stringify(game.engine.state)
			if mode < 2:
				check(view.effects.size() == (2 if id == "sweep" and mode == 0 else 1),"All hit targets represented: "+id)
				for effect in view.effects: check(effect.has("target") and near(effect.duration,2.8),"Binding and duration exist: "+id)
			elif mode == 2: check(view.effects.size() == 1 and view.effects[0].duration == 2.4,"Trap duration")
			else: check(not view.Effect.warning_tiles(game.engine.state,game.engine.state.enemies[1],game.engine.data.bossSkills).is_empty(),"Boss warning cells exist")
			view.speed = 4; view.pause_effects = false; view._process(.4); check(near(view.elapsed,.4),"Effect time is independent of 4x speed")
			view.pause_effects = true; view._process(.5); check(near(view.elapsed,.4),"Pause retains effect frame")
			view.pause_effects = false; view._process(2.41); check(view.effects.is_empty(),"One-shots expire")
			check(JSON.stringify(game.engine.state) == before,"Effect playback must not change game or RNG")
	var engine = Core.new(); engine.new_game(808); engine.state.player = {"x":10,"y":10}; engine.state.traps = [{"type":"teleport","x":10,"y":10,"spent":false,"revealed":true}]; engine.trigger_trap()
	var events = engine.events.filter(func(event): return event.kind == "trap"); check(events.size() == 1 and events[0].at == {"x":10,"y":10} and events[0].destination == engine.state.player and events[0].hero,"Teleport retains origin and destination in display event")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_EFFECT_MAP_PASS ",count," previews, speed/pause/expiry, state unchanged, teleport metadata")
	quit(1 if failures > 0 else 0)
func near(a: float,b: float) -> bool: return absf(a-b) < .00001
