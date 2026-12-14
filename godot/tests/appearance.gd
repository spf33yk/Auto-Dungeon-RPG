extends SceneTree
const Core = preload("res://native/engine.gd")
var failures: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func clipped_by_scroll(node: Node) -> bool:
	var parent = node.get_parent()
	while parent != null:
		if parent is ScrollContainer: return true
		parent = parent.get_parent()
	return false
func check_screen(node: Node,viewport_size: Vector2) -> void:
	if node is Control and node.is_visible_in_tree() and not clipped_by_scroll(node):
		if node is Button:
			var bounds = node.get_global_rect(); check(bounds.end.x <= viewport_size.x+2 and bounds.end.y <= viewport_size.y+2,"Button outside viewport: "+str(node.text)+" "+str(bounds))
		if node is Label and node.text.length() >= 6: check(node.size.x >= 25,"Label too narrow: "+node.text)
	for child in node.get_children(): check_screen(child,viewport_size)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	check(is_equal_approx(root.oversampling_override,game.scale.x),"Glyphs rasterized at full canvas scale")
	check(root.content_scale_size == Vector2i(1920,1080),"Full HD base resolution")
	check(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP,"Preserve 16:9")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT and root.content_scale_factor == 1.0,"Fixed rendering resolution")
	check(game.get_global_rect().size.is_equal_approx(Vector2(1920,1080)),"Full HD game bounds")
	await process_frame
	check(game.title_menu.get_parent().get_global_rect().size.is_equal_approx(Vector2(1920,1080)),"Title fills game")
	check(is_equal_approx(game.size.y,810.0) and absf(game.size.x/game.size.y-16.0/9.0)<.001,"Readable 16:9 layout")
	check(game.verify and not game.music.playing,"Verification is silent")
	game.verification_prepare(); await process_frame; await process_frame
	for tab in 3:
		game.tab = tab; game.prepare_screen(); await process_frame; await process_frame; check_screen(game,game.get_global_rect().size)
	for category in 5:
		game.options(category); await process_frame; await process_frame; check_screen(game.overlay,game.get_global_rect().size); game.close_modal()
	for open_list in [game.records,game.presets,game.exchange]:
		open_list.call(); await process_frame; await process_frame
		var sc = game.overlay.find_children("*","ScrollContainer",true,false)[0]
		check(sc.size.y >= 260,"List has usable height: "+str(open_list))
		check_screen(game.overlay,game.get_global_rect().size); game.close_modal()
	game.settings.contrast = true; game.build_theme()
	check(game.theme.get_color("font_color","Label") == Color.WHITE,"High contrast applied")
	game.reset_settings(0)
	check(game.theme.get_color("font_color","Label") == game.GOLD,"Display reset restores gold")
	game.codex(); await process_frame
	var book = game.overlay; book.motion.playing = false; check(book.motion.frames.size() == 121,"All registered opening frames loaded")
	for i in book.turn.poses.size(): check(not Geometry2D.triangulate_polygon(book.turn.outline_points(book.turn.registered_pose(i))).is_empty(),"Page pose triangulates: "+str(i))
	var rear = book.motion.frames[0]["7"].p.slice(0,18)
	for i in 121:
		check(book.motion.frames[i]["7"].p.slice(0,18) == rear,"Rear cover moved at frame "+str(i)); book.motion.show_frame(i)
	for section in ["","monsters","equipment","cards","augments"]:
		book.navigate(section); book.motion.playing = false; book.turn.active = false; book.turn.hide(); book.pages.show(); book.busy = false; await process_frame; await process_frame; check_screen(book,game.get_global_rect().size)
	book.close_book(); book.motion._process(2.1); await process_frame; check(game.overlay == null,"Closing releases overlay")
	for i in 5:
		game.letter_document(func(): pass,i); await process_frame; await process_frame; check_screen(game.overlay,game.get_global_rect().size); game.close_modal()
	game.engine.state.augmentOffer = {"choices":["map-reader","leech","ripen"],"source":"opening"}; game.reward_screen(true,func(): pass); await process_frame; await process_frame; check_screen(game.overlay,game.get_global_rect().size)
	game.confirm_augment("map-reader",func(): pass,func(): pass); await process_frame; check_screen(game.overlay,game.get_global_rect().size)
	game.engine.state.cardOffer = {"categories":{"action":["action:stairs"]},"choices":["action:stairs"]}; game.reward_screen(false,func(): pass); await process_frame; await process_frame; check_screen(game.overlay,game.get_global_rect().size)
	game.engine.state.cardOffer.selectedKind = "action"; game.reward_screen(false,func(): pass); await process_frame; await process_frame; check_screen(game.overlay,game.get_global_rect().size)
	game.engine.state.cardOffer = null; game.engine.state.augmentOffer = null; game.engine.state.phase = "explore"; game.exploration_screen(false); await process_frame; check(game.map_view.size == game.size,"Map fills viewport"); check(game.map_view.get_index() == game.root.get_parent().get_index()-1,"Map is above solid backdrop and below HUD"); check_screen(game,game.get_global_rect().size)
	var controls = game.field_controls
	check(game.rest_panel.visible and game.field_thought.text.begins_with("▶ ") and game.field_memory.text != "","Rest and field thoughts")
	game.hold_field_log(false)
	game.log_timeout.timeout.emit()
	check(game.log_view.modulate.a == 0,"Timed field log")
	game.hold_field_log(true)
	check(game.log_view.modulate.a == 1,"Hover restores log")
	game.hold_field_log(false)
	check(controls.get_node("Pause").text == "探索を再開","Paused label")
	game.engine.state.hp = 1; game.engine.state.potionStock = 1; game.update_exploration()
	game.rest_actions.get_node("Potion").pressed.emit()
	check(game.engine.state.hp == 11 and game.rest_actions.get_node("Potion").disabled and "（0）" in game.rest_actions.get_node("Potion").text,"Potion count updates immediately")
	controls.get_node("Rate3").pressed.emit()
	check(game.settings.speed == 3 and controls.get_node("Rate3").button_pressed,"Half speed selected")
	game.toggle_pause(); check(not game.rest_panel.visible and controls.get_node("Pause").text == "ひとやすみ","Running label")
	game.toggle_pause()
	var key = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	game._unhandled_key_input(key)
	check(game.running and not game.rest_panel.visible,"Space resumes")
	key.echo = true
	game._unhandled_key_input(key)
	check(game.running,"Space autorepeat ignored")
	key.echo = false
	game._unhandled_key_input(key)
	check(not game.running and game.rest_panel.visible,"Space rests")
	check(game.hp_bar.size.x == game.exp_bar.size.x,"Same-width field meters")
	var view = game.map_view; var before_render = JSON.stringify(game.engine.state)
	view.pause_effects = true; view._process(.05)
	check(view.lighting.get_index() < view.mist.get_index() and view.mist.get_index() < view.foreground.get_index(),"World light and mist precede readable foreground")
	check(not view.mist.visible,"Ordinary floor has no mist")
	check(JSON.stringify(game.engine.state) == before_render,"Rendering does not mutate game or RNG")
	game.atmosphere_preview(); await process_frame; await process_frame
	view = game.map_view; view.pause_effects = true; before_render = JSON.stringify(game.engine.state); view._process(.05)
	check(view.mist.visible,"Fog preview enables mist")
	check(view.lighting.material.get_shader_parameter("shade_stops") == load("res://native/atmosphere.gd").shade_stops(view.brightness),"Brightness drives lighting shader")
	check(JSON.stringify(game.engine.state) == before_render,"Fog rendering preserves discovery and RNG")
	game.engine.state.phase = "cleared"; game.clear_floor(); await process_frame; await process_frame; check_screen(game.overlay,game.get_global_rect().size)
	game.engine.grant_card("action:avoid-traps"); check(game.engine.state.unlockedOrders.has("avoid-traps"),"Special action unlock follows ownership")
	game.character_preview(); await process_frame; await process_frame; check_screen(game.overlay,game.get_global_rect().size); game.close_modal()
	game.title_screen(); game.title_menu.hide(); var transition = load("res://native/end_transition.gd").new(); transition.game = game; game.add_child(transition); await process_frame
	transition._process(7.1); check(transition.burned and not transition.black.visible,"TRUE END burn starts at 7 seconds")
	transition._process(3.6); check(not transition.flame.visible and not transition.outgoing.visible,"TRUE END overlay clears")
	transition._process(2.1); await process_frame; check(game.title_menu.visible and game.title_menu.modulate.a == 1,"TRUE END menu revealed")
	game.show_story(["開始字幕の表示確認"],func(): pass); await process_frame; await process_frame
	var caption = game.find_children("*","Label",true,false).filter(func(l): return l.get_script() == game.Subtitle)[0]
	var final_text = caption.text
	caption._process(.1)
	check(caption.text == final_text and caption.visible_characters >= 2,"Subtitle reveals characters without reflow")
	caption.finish()
	check(caption.visible_characters == -1 and caption.is_complete(),"Subtitle completes with last character")
	var hint_found = false
	for child in game.get_children():
		if child is Label and child.text == "クリック・タップ・Enterで進む":
			hint_found = true
			check(child.size.x >= game.size.x*.9 and child.autowrap_mode == TextServer.AUTOWRAP_OFF,"Story advance hint stays on one centered line")
			check(child.get_global_rect().end.y <= game.get_global_rect().size.y and child.size.y <= 30,"Story advance hint stays inside viewport")
	check(hint_found,"Story advance hint exists")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_APPEARANCE_PASS all tabs, 5 settings, 121 cover frames, 5 codices, 5 letter pages, rewards, full map, clear")
	quit(1 if failures > 0 else 0)
