extends SceneTree
const Core = preload("res://native/engine.gd")
const Notice = preload("res://native/field_notice.gd")
var failures: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var notices = Notice.new(); notices.push("first"); notices.push("second")
	notices.advance(3.199); check(notices.current_text() == "first","First notification keeps its own 3200ms")
	notices.advance(.00101); check(notices.current_text() == "second" and notices.remaining > 3.199,"Second notification receives full duration")
	notices.advance(3.2); check(notices.current_text().is_empty(),"Notification queue expires independently")
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame; game.set_process(false)
	for actor in ["mukuro","segare"]:
		game.tempo_preview(actor); await process_frame; game.map_view.set_process(false)
		game.settings.speed = 3; game.running = true; game.animation_paused = false
		game._process(.839); check(game.engine.state.steps == 0,"Half speed waits 840 ms")
		game._process(.002); check(game.engine.state.steps == 1 and game.map_view.speed == .5,"Half speed starts motion")
		for speed in 3:
			game.tempo_preview(actor); await process_frame; game.map_view.set_process(false)
			game.settings.speed = speed; game.running = true; game.animation_paused = false
			var view = game.map_view; var reference = Core.new(); reference.state = game.engine.state.duplicate(true)
			for step in 3:
				var interval = .420/pow(2,speed)+.00001
				game._process(interval); reference.tick()
				check(game.engine.state.steps == step+1 and not game.resolving,"Skill does not block following turn: "+actor+" speed "+str(speed))
				check(Core.Values.normalize(game.engine.state) == Core.Values.normalize(reference.state),"Pacing leaves engine decisions and RNG unchanged")
				view.pause_effects = false; view._process(interval)
			check(view.notices.messages.size() == 2,"Consecutive skill announcements queue once per cast")
			check(view.effects.filter(func(f): return f.kind == "skill").size() == 2,"Two skill atlases coexist while exploration continues")
			var text_before = view.notices.current_text(); var time_before = view.notices.remaining
			view.pause_effects = true; view._process(1)
			check(view.notices.current_text() == text_before and view.notices.remaining == time_before,"Rest freezes notification lifetime")
			view.pause_effects = false; view._process(time_before+.001)
			check(view.notices.messages.size() == 1 and view.notices.remaining > 3.199,"Next notice receives full lifetime independently of atlas expiry")
			view._process(.43)
			check(view.effects.filter(func(f): return f.kind == "skill").is_empty(),"Atlases expire independently of queued announcements")
	# Manual stepping must finish its presentation and ignore repeated clicks.
	game.tempo_preview(); await process_frame; game.map_view.set_process(false)
	game.save_now(); check(game.overlay == null,"Synthetic preview is excluded from all saves")
	game.single_turn(); check(game.resolving and game.engine.state.steps == 1,"Single turn waits for its visual completion")
	game.single_turn(); check(game.engine.state.steps == 1 and not game.animation_paused,"Repeated single-turn click cannot freeze or double-step")
	game.records(); game._process(.01)
	check(game.map_view.pause_effects,"Record dialog freezes pending visual")
	game.close_modal(); game._process(.01)
	check(not game.map_view.pause_effects and not game.running,"Closing dialog resumes only pending visual")
	game.map_view._process(3); await process_frame
	check(not game.resolving and game.animation_paused,"Single turn returns to rest after effect")
	game.tempo_preview(); await process_frame; game.map_view.set_process(false)
	var view = game.map_view
	view.add_effect({"kind":"trap","type":"spike","x":5,"y":5,"hero":true})
	check(is_equal_approx(view.effects[0].time,view.elapsed+view.move_duration),"Hero trap waits for arrival at its tile")
	view.add_effect({"kind":"trap","type":"teleport","x":5,"y":5,"hero":true,"destination":{"x":8,"y":6}})
	check(view.effects[1].time == view.elapsed,"Teleport starts immediately")
	# Changing floor must not cut off a skill such as Homeward Mark.
	game.tempo_preview(); await process_frame; game.map_view.set_process(false)
	game.engine.state.enemies.clear(); game.engine.grant_card("skill:homeward")
	game.engine.state.orders = [{"target":"self","conditions":[],"effect":{"kind":"skill","id":"homeward"}}]
	game.running = true; game.animation_paused = false; game.take_turn(); view = game.map_view
	check(game.resolving and game.engine.state.phase == "cleared","Floor clear retains active skill")
	view.pause_effects = false; view._process(2.7); await process_frame
	check(game.map_view == view and game.overlay == null,"Clear presentation stays until atlas ends")
	view._process(.11); await process_frame
	check(game.map_view != view and game.overlay != null and not game.resolving,"Clear dialog appears after skill completion")
	# Boss warning, release and cancellation must use real log text, without duplicates.
	for id in ["boss-b20","boss-b10","boss-b1"]:
		game.tempo_preview(); await process_frame; game.map_view.set_process(false)
		var s = game.engine.state; s.profile.normalClears = 1; s.enemies.clear()
		game.engine.spawn_enemy(game.engine.enemies_by_id[id],{"x":6,"y":5})
		var boss = s.enemies[0]; boss.boss = true; boss.hp = floori(boss.maxHp*.2)
		game.engine.grant_card("action:wait"); s.orders = [{"target":"self","conditions":[],"effect":{"kind":"action","id":"wait"}}]
		game.running = true; game.animation_paused = false
		for step in int(game.engine.data.bossSkills[id].chargeTurns)+int(boss.period):
			game.take_turn(); check(not game.resolving,"Boss notice does not block response turn: "+id)
		var expected = s.logs.filter(func(entry): return "boss-warning" in entry.type or "boss-skill" in entry.type or "boss-cancel" in entry.type)
		expected.reverse()
		check(expected.size() == 2 and game.map_view.notices.messages == expected.map(func(entry): return entry.text),"Boss notices match chronological warning and release/cancel logs: "+id)
	game.clear_screen(); game.save_now(); check(game.overlay == null,"Synthetic journey remains isolated after changing screens")
	game.title_screen(); check(not game.presentation_preview,"Returning to title restores ordinary verification saving")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_TEMPO_PASS both actors at 0.5/1/2/4x, consecutive casts, queue/pause, manual stepping, trap arrival; engine and RNG unchanged")
	quit(1 if failures else 0)
