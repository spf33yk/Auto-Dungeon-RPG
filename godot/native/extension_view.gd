extends HBoxContainer
signal purchased
signal exchange_requested
var game
var selected_key: String = "upgrade:scout"
var entries: Dictionary = {}
var list: Tree
var heading: Label
var description: Label
var progress: Label
var price: Label
var reason: Label
var buy_button: Button
var purchase_pending: bool = false
func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_EXPAND_FILL; add_theme_constant_override("separation",12)
	var left = game.panel(self); game.text(left,"記憶の欠片  所持数 %d" % game.engine.state.shards,21)
	list = game.selection_tree(left,["拡張機能","費用","状態"],[80,100]); list.name = "ExtensionChoices"
	var right = game.panel(self); right.get_parent().custom_minimum_size.x = 310; right.get_parent().size_flags_horizontal = Control.SIZE_FILL
	heading = game.text(right,"拡張機能",22); description = game.text(right,"",17); progress = game.text(right,"",17)
	right.add_child(HSeparator.new()); price = game.text(right,"",18); reason = game.text(right,"",16)
	var space = Control.new(); space.size_flags_vertical = Control.SIZE_EXPAND_FILL; right.add_child(space)
	buy_button = game.button(right,"購入する",buy_selected,true)
	game.text(right,"↑↓で項目を選択。内容を確認してから購入してください。",13)
	list.item_selected.connect(func():
		var selected = list.get_selected()
		if selected == null: return
		selected_key = str(selected.get_metadata(0)); game.extension_selected = selected_key; game.sound("ui-focus"); update_detail())
	list.item_activated.connect(func(): if not buy_button.disabled: buy_button.grab_focus())
	rebuild()
func rebuild() -> void:
	list.clear(); entries.clear(); var root = list.create_item(); var chosen: TreeItem; var first: TreeItem
	for group in ["成長・指示の拡張","条件の解放・リロール・消耗品"]:
		var title = list.create_item(root); title.set_text(0,group); title.set_custom_minimum_height(34)
		for column in 3: title.set_selectable(column,false)
		var definitions = game.engine.data.upgrades if group == "成長・指示の拡張" else game.engine.data.extensions
		for definition in definitions:
			var kind = "upgrade" if group == "成長・指示の拡張" else "extension"; var key = kind+":"+definition.id; entries[key] = {"kind":kind,"definition":definition}
			var item = list.create_item(title); var info = purchase_info(key); item.set_metadata(0,key); item.set_text(0,definition.name); item.set_text(1,"—" if info.complete else str(info.cost)+"個"); item.set_text(2,info.state); item.set_custom_minimum_height(38)
			for column in 3: item.set_tooltip_text(column,definition.name+"\n"+definition.detail+"\n"+info.reason)
			if not info.reason.is_empty(): item.set_custom_color(2,Color("aaa38b"))
			if first == null: first = item
			if key == selected_key: chosen = item
	if chosen == null: chosen = first
	if chosen != null: chosen.select(0); list.ensure_cursor_is_visible.call_deferred()
	update_detail()
func purchase_info(key: String) -> Dictionary:
	var entry = entries[key]; var definition = entry.definition; var state = game.engine.state
	var level = int(state.levels.get(definition.id,0)) if entry.kind == "upgrade" else 0
	var cost = int(definition.cost+level*definition.get("costStep",4)) if entry.kind == "upgrade" else int(definition.cost)
	var full = entry.kind == "upgrade" and level >= definition.max
	var owned = entry.kind == "extension" and definition.id == "condition-or" and state.extensions.unlocked.has(definition.id)
	var why = ""
	if state.phase != "prepare": why = "購入できるのは準備中だけです。"
	elif state.floor == 6: why = "B25では購入できません。次の階から利用できます。"
	elif full: why = "上限まで取得済みです。"
	elif owned: why = "すでに解放済みです。"
	elif definition.has("requires") and state.levels.get(definition.requires,0) <= 0: why = "前提の拡張が必要です。"
	elif definition.get("event",false) and state.profile.normalClears <= 0: why = "通常エンドの達成後に利用できます。"
	elif state.shards < cost: why = "あと%d個の記憶の欠片が必要です。" % (cost-state.shards)
	return {"cost":cost,"level":level,"reason":why,"complete":full or owned,"state":"最大" if full else "解放済み" if owned else "Lv.%d / %d" % [level,definition.max] if entry.kind == "upgrade" else "購入可" if why.is_empty() else "購入不可"}
func update_detail() -> void:
	if not entries.has(selected_key): buy_button.disabled = true; return
	var entry = entries[selected_key]; var definition = entry.definition; var info = purchase_info(selected_key); var state = game.engine.state
	heading.text = definition.name; description.text = definition.detail
	progress.text = "現在 Lv.%d / %d" % [info.level,definition.max] if entry.kind == "upgrade" else "カード用 %d回 ／ オーグメント用 %d回" % [state.extensions.cardRerolls,state.extensions.augmentRerolls] if definition.id in ["chest","augment"] else "所持 %d個" % state.potionStock if definition.id == "potion" else ""
	if entry.kind == "upgrade" and definition.id in ["commandSlots","cardSlots","scout","vitality"]:
		var metric = {"commandSlots":["指示行",2+info.level,"行",1],"cardSlots":["1行のカード",4+info.level,"枚",1],"scout":["基本視界",3+info.level,"マス",1],"vitality":["最大HP",game.engine.max_hp(),"",12]}[definition.id]
		progress.text = "%s：%d%s" % [metric[0],metric[1],metric[2]]+("（上限）" if info.level >= definition.max else " → %d%s" % [metric[1]+metric[3],metric[2]])
	price.text = "費用：記憶の欠片 %d個\n購入後の残高：%d個" % [info.cost,state.shards-info.cost] if info.reason.is_empty() else "費用：記憶の欠片 %d個" % info.cost
	reason.text = info.reason; buy_button.disabled = not info.reason.is_empty(); buy_button.text = "カードを選ぶ" if definition.id == "exchange" else "%d個で購入" % info.cost
	if info.complete: price.text = "費用：—"; buy_button.text = "最大まで取得済み" if info.state == "最大" else "解放済み"
func buy_selected() -> void:
	if purchase_pending or is_queued_for_deletion() or not entries.has(selected_key): return
	if not purchase_info(selected_key).reason.is_empty(): update_detail(); return
	var entry = entries[selected_key]
	if entry.kind == "extension" and entry.definition.id == "exchange": exchange_requested.emit(); return
	var success = game.engine.upgrade(entry.definition.id) if entry.kind == "upgrade" else game.engine.extension(entry.definition.id)
	if success: purchase_pending = true; game.sound("ui-confirm"); purchased.emit()
