extends SceneTree
const Storage = preload("res://native/storage.gd")
const Values = preload("res://native/values.gd")
class TestStore extends Storage:
	func filename() -> String: return "user://verification-save-import-ui-test.json"
var failures = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func find_button(node: Node,value: String):
	if node is Button and node.text == value: return node
	for child in node.get_children():
		var found = find_button(child,value)
		if found != null: return found
	return null
func editor(node: Node):
	if node is TextEdit: return node
	for child in node.get_children():
		var found = editor(child)
		if found != null: return found
	return null
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	var store = TestStore.new(); store.verification = true; game.store = store
	game.verification_prepare(); game.presentation_preview = false
	game.engine.state = store.decode(store.encode(game.engine))
	var original = game.engine.state.duplicate(true); store.save(game.engine)
	var artifact = Values.read_json("res://tests/save-import-reference.json")
	var cases = Values.normalize(JSON.parse_string(Marshalls.base64_to_raw(artifact.data).decompress_dynamic(128*1024*1024,FileAccess.COMPRESSION_GZIP).get_string_from_utf8()))
	var imported = cases.filter(func(c): return c.state.phase == "explore" and c.state.cardOffer == null and c.state.augmentOffer == null)[0]
	var input = JSON.stringify(imported.state)
	game.save_dialog(input); await process_frame; await process_frame
	find_button(game.overlay,"読み込む").pressed.emit(); await process_frame; await process_frame
	check(game.engine.state == original and store.restore() == original,"Review must not apply import")
	check(find_button(game.overlay,"この旅を読み込む") != null,"Review shows explicit confirmation")
	find_button(game.overlay,"キャンセル").pressed.emit(); await process_frame; await process_frame
	check(editor(game.overlay).text == input and game.engine.state == original,"Cancel keeps pasted data and current journey")
	find_button(game.overlay,"読み込む").pressed.emit(); await process_frame
	find_button(game.overlay,"この旅を読み込む").pressed.emit(); await process_frame; await process_frame
	check(not game.running and game.engine.state.phase == "explore","Imported exploration resumes paused")
	check(game.engine.state.seed == imported.state.seed and game.engine.state.rngState == imported.state.rngState,"UI import preserves RNG")
	game.save_dialog(); await process_frame
	find_button(game.overlay,"読み込み前の旅に戻す").pressed.emit(); await process_frame
	find_button(game.overlay,"復元する").pressed.emit(); await process_frame; await process_frame
	check(game.engine.state == original,"UI backup restore")
	game.save_dialog("{broken"); await process_frame
	find_button(game.overlay,"読み込む").pressed.emit(); await process_frame
	check(find_button(game.overlay,"この旅を読み込む") == null and game.engine.state == original,"Invalid input never reaches confirmation")
	game.close_modal(); game.queue_free(); await process_frame
	for suffix in ["",".tmp",".before-import",".before-import.tmp"]:
		var path = ProjectSettings.globalize_path(store.filename()+suffix)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if failures == 0: print("SAVE_IMPORT_UI_PASS review, cancel, paused resume, backup restore, invalid input")
	quit(0 if failures == 0 else 1)
