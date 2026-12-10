extends SceneTree
const View = preload("res://native/equipment_view.gd")
var failures: int = 0
var changes: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame; game.set_process(false)
	game.engine.new_game(808); game.engine.state.phase = "prepare"
	var weapons = game.engine.data.equipment.filter(func(item): return item.slot == "weapon")
	var armor = game.engine.data.equipment.filter(func(item): return item.slot == "armor")
	game.engine.state.inventory = [game.engine.make_gear(weapons[0].id,1),game.engine.make_gear(armor[0].id,2),game.engine.make_gear(weapons[1].id,5),game.engine.make_gear(weapons[0].id,3)]
	var view = View.new(); view.game = game; view.equipment_changed.connect(func(): changes += 1); root.add_child(view); await process_frame
	var before = JSON.stringify(game.engine.state)
	check(view.inventory_indices() == [0,2,3],"Weapon filter preserves original inventory indices")
	view.sort_mode = 1; view.rebuild(); check(view.inventory_indices()[0] == 2,"Power sorting selects strongest weapon")
	check(view.selected_index() == 2 and view.comparison.text.contains("選択中：") and not view.equip_button.disabled,"Comparison and action follow selected item")
	view.sort_mode = 2; view.rebuild(); check(JSON.stringify(game.engine.state) == before,"Sorting and comparing cannot reorder inventory, change RNG or logs")
	view.sort_mode = 0; view.rebuild(); view.inventory_tree.grab_focus(); await process_frame
	var down = InputEventKey.new(); down.keycode = KEY_DOWN; down.pressed = true; Input.parse_input_event(down); await process_frame
	check(view.selected_index() == 2,"Native keyboard Down selects next visible row")
	down.pressed = false; Input.parse_input_event(down)
	var expected = game.engine.state.inventory[2].duplicate(true); view.equip_selected()
	check(game.engine.state.gear.weapon == expected and changes == 1,"Activation equips original metadata index after filtering")
	view.slot = "armor"; view.rebuild(); check(view.inventory_indices() == [1],"Armor tab is independent of weapon list")
	view.slot = "weapon"; view.sort_mode = 1; view.rebuild(); before = JSON.stringify(game.engine.state)
	game.engine.state.phase = "explore"; before = JSON.stringify(game.engine.state); view.equip_selected(); view.equip_best()
	check(JSON.stringify(game.engine.state) == before and changes == 1,"Stale preparation action cannot equip or navigate during exploration")
	view.read_only = true; view.rebuild(); check(view.equip_button.disabled and view.best_button.disabled,"Read-only status disables equipment actions")
	view.inventory_tree.item_activated.emit(); check(JSON.stringify(game.engine.state) == before,"Enter/double-click in status cannot change state")
	game.engine.state.phase = "prepare"; view.read_only = false; game.engine.state.gear.weapon.cursed = true; view.rebuild()
	before = JSON.stringify(game.engine.state); view.equip_selected(); check(view.equip_button.disabled and view.comparison.text.contains("呪い") and JSON.stringify(game.engine.state) == before,"Cursed equipped item is explained and protected")
	game.engine.state.inventory.clear(); view.rebuild(); check(view.selected_index() == -1 and view.equip_button.disabled and view.comparison.text.contains("ありません"),"Empty list remains usable")
	view.queue_free(); await process_frame
	game.engine.state.phase = "explore"; game.exploration_screen(true); game.status_dialog(); await process_frame
	check(not game.running and game.animation_paused,"Status pauses exploration")
	var escape = InputEventKey.new(); escape.keycode = KEY_ESCAPE; escape.pressed = true; game._unhandled_key_input(escape)
	check(game.overlay == null and game.running and not game.animation_paused,"Escape restores previous exploration state")
	game.running = false; game.animation_paused = true; game.status_dialog(); game.close_modal(); check(not game.running,"Resting before status remains resting")
	game.equipment_preview(); await process_frame
	check(game.presentation_preview and game.engine.state.inventory.size() == 8 and game.tab == 1,"Equipment fixture is isolated from normal and verification saves")
	game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_EQUIPMENT_UI_PASS native keyboard, filtering, sorting, metadata equip, comparison, curse, empty, read-only and pause restoration")
	quit(1 if failures else 0)
