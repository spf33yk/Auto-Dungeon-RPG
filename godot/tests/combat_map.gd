extends SceneTree
var failures: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	for actor in ["mukuro","segare"]:
		game.combat_preview(actor,"enemy"); await process_frame; await process_frame
		var view = game.map_view; var before = JSON.stringify(game.engine.state)
		view.pause_effects = false; view._process(.104)
		check(view.effects.is_empty(),"Melee number waits for contact: "+actor)
		view._process(.001); check(view.effects.size() == 1 and view.combat.presentation(game.engine.state.enemies[0]).flash,"Enemy flashes and number appears at contact")
		var held = view.actor_elapsed; view._process(.02); check(view.actor_elapsed == held and view.elapsed > held,"Hit stop freezes actor clock only")
		view.pause_effects = true; var elapsed = view.elapsed; view._process(.2); check(view.elapsed == elapsed and view.actor_elapsed == held,"Dialog pause freezes combat")
		check(JSON.stringify(game.engine.state) == before,"Rendered feedback leaves HP, RNG and cells unchanged")
		var source = view.foes.get_image(); var white = view.enemy_flash.get_image(); var visible = false
		for y in source.get_height():
			for x in source.get_width():
				var pixel = source.get_pixel(x,y); var flash = white.get_pixel(x,y)
				if pixel.a > 0: visible = true; check(flash.r == 1 and flash.g == 1 and flash.b == 1 and flash.a == pixel.a,"White atlas preserves sprite alpha")
		check(visible,"Atlas contains visible pixels")
		game.combat_preview(actor,"hero"); await process_frame; view = game.map_view; view.pause_effects = false; view._process(.135)
		check(view.effects.size() == 1 and not view.combat.presentation(null,true).flash,"Hero contact does not create enemy flash")
		game.combat_preview(actor,"boss"); await process_frame; view = game.map_view
		check(view.combat.ghosts(game.engine.state.enemies).size() == 1,"Boss retained after removal from live enemies")
		check(view.feedback_remaining() >= .54,"Clear waits for retained boss fade")
		view.pause_effects = false; view._process(.54); check(view.combat.ghosts(game.engine.state.enemies).is_empty(),"Defeated boss disappears after fade")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_COMBAT_MAP_PASS both actors; contact, flash alpha, pause, state unchanged, boss fade")
	quit(1 if failures > 0 else 0)
