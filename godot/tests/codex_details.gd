extends SceneTree
var failures = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func labels(node: Node) -> Array:
	var found = [node.text] if node is Label else []
	for child in node.get_children(): found.append_array(labels(child))
	return found
func rows(node: Node) -> Array:
	var found = [node.get_meta("codex_id")] if node.has_meta("codex_id") else []
	for child in node.get_children(): found.append_array(rows(child))
	return found
func card_size(node: Node) -> Vector2:
	if node.get_script() == preload("res://native/card_view.gd"): return node.size
	for child in node.get_children():
		var found = card_size(child)
		if found != Vector2.ZERO: return found
	return Vector2.ZERO
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	game.verification_prepare(); game.engine.new_game(808)
	game.engine.state.profile.monsters.append(game.engine.data.monsters[0].id)
	game.codex("monsters"); var book = game.overlay; book.motion.playing = false; book.pages.show(); await process_frame; await process_frame
	check(labels(book.pages).has(game.engine.data.zones[0].name),"Monster zone uses its name instead of internal index")
	book.navigate("cards"); await process_frame; await process_frame
	check(labels(book.pages).has("ターゲット · 所持中"),"Card ownership is visible")
	check(labels(book.pages).has("入手：旅の開始時"),"Card source is visible")
	check(card_size(book.pages).y >= 150,"Card illustration keeps its configured height after ready")
	book.navigate("augments"); await process_frame
	var expected = []
	for theme in game.engine.data.themes:
		for item in game.engine.data.augments:
			if item.themeId == theme.id: expected.append(item.id)
	check(rows(book.pages) == expected.slice(0,10),"Theme ordering preserves original order within each theme")
	check(labels(book.pages).has("未取得"),"Augment not acquired status")
	game.engine.state.profile.augments.append(expected[0]); book.render_pages(); await process_frame
	check(labels(book.pages).has("過去に取得"),"Augment previously acquired status")
	game.engine.state.augments.append(expected[0]); book.render_pages(); await process_frame
	check(labels(book.pages).has("所持中"),"Augment currently owned status")
	var before = game.engine.state.duplicate(true); book.navigate("cards"); await process_frame
	check(game.engine.state == before,"Codex detail rendering preserves progression and RNG")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_CODEX_DETAILS_PASS zone names, stable theme order, ownership/source, rendering unchanged")
	quit(0 if failures == 0 else 1)
