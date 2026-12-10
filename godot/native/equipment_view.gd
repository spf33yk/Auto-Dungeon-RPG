extends VBoxContainer
signal equipment_changed
var game
var read_only: bool = false
var slot: String = "weapon"
var sort_mode: int = 0
var inventory_tree: Tree
var comparison: Label
var equip_button: Button
var best_button: Button
func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
	game.text(self,"装備／ステータス",22)
	var stats = game.engine.stats(); var metrics = game.row(self)
	for entry in [["hp","HP",str(game.engine.state.hp)+" / "+str(stats.maxHp)],["attack","攻撃",str(stats.attack)],["defense","防御",str(stats.defense)]]:
		var metric = game.row(metrics); metric.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		game.small_icon(metric,"ability-"+entry[0]+".png",28); var label = game.text(metric,entry[1]+"  "+entry[2],16); label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var controls = game.row(self)
	var tabs = TabBar.new(); tabs.add_tab("武器"); tabs.add_tab("防具"); tabs.current_tab = 0 if slot == "weapon" else 1; tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL; controls.add_child(tabs)
	for name in ["tab_selected","tab_unselected","tab_hovered","tab_focus"]: tabs.add_theme_stylebox_override(name,game.texture_style("field.png",10))
	tabs.tab_changed.connect(func(index): slot = "weapon" if index == 0 else "armor"; game.gear_slot = slot; rebuild())
	var sort = game.select(controls,["入手順","能力の高い順","名前順"],sort_mode,func(index): sort_mode = index; game.gear_sort = index; rebuild())
	sort.tooltip_text = "所持品の順序を変えず、一覧の表示順だけを変えます。"
	best_button = game.button(controls,"強い装備に更新",equip_best,not editable())
	best_button.add_theme_font_size_override("font_size",14)
	inventory_tree = Tree.new(); inventory_tree.name = "EquipmentInventory"; inventory_tree.columns = 3; inventory_tree.hide_root = true; inventory_tree.column_titles_visible = true; inventory_tree.select_mode = Tree.SELECT_ROW; inventory_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL; inventory_tree.custom_minimum_size.y = 140; add_child(inventory_tree)
	inventory_tree.set_column_title(0,"所持装備"); inventory_tree.set_column_title(1,"能力"); inventory_tree.set_column_title(2,"差分")
	for column in [1,2]: inventory_tree.set_column_expand(column,false); inventory_tree.set_column_custom_minimum_width(column,100)
	inventory_tree.add_theme_font_size_override("font_size",15); inventory_tree.add_theme_stylebox_override("panel",StyleBoxEmpty.new()); inventory_tree.add_theme_color_override("font_color",game.GOLD); inventory_tree.add_theme_color_override("font_selected_color",Color("fff0c2"))
	var selected = StyleBoxFlat.new(); selected.bg_color = Color("273531"); selected.border_color = game.GOLD; selected.set_border_width_all(1)
	inventory_tree.add_theme_stylebox_override("selected",selected); inventory_tree.add_theme_stylebox_override("selected_focus",selected)
	inventory_tree.item_selected.connect(func(): game.sound("ui-focus"); update_comparison()); inventory_tree.item_activated.connect(equip_selected)
	comparison = game.text(self,"",15); comparison.custom_minimum_size.y = 76
	var actions = game.row(self)
	var hint = game.text(actions,"↑↓で選択・Enter／ダブルクリックで装備" if editable() else "探索中は閲覧のみ。装備変更は準備中に行えます。",13); hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equip_button = game.button(actions,"選んだ装備に変更",equip_selected,not editable()); equip_button.add_theme_font_size_override("font_size",14)
	rebuild()
func editable() -> bool:
	return not read_only and game.engine.state.phase == "prepare"
func inventory_indices() -> Array:
	var indices = []
	for i in game.engine.state.inventory.size():
		if game.engine.gear_defs[game.engine.state.inventory[i].baseId].slot == slot: indices.append(i)
	if sort_mode == 1:
		var attribute = "attack" if slot == "weapon" else "defense"
		indices.sort_custom(func(a,b):
			var av = game.engine.gear_stats(game.engine.state.inventory[a])[attribute]; var bv = game.engine.gear_stats(game.engine.state.inventory[b])[attribute]
			return av > bv if av != bv else a < b)
	elif sort_mode == 2:
		indices.sort_custom(func(a,b):
			var av = game.engine.gear_name(game.engine.state.inventory[a]); var bv = game.engine.gear_name(game.engine.state.inventory[b])
			return av.naturalnocasecmp_to(bv) < 0 if av != bv else a < b)
	return indices
func rebuild() -> void:
	inventory_tree.clear(); var root = inventory_tree.create_item(); var attribute = "attack" if slot == "weapon" else "defense"; var current = game.engine.gear_stats(game.engine.state.gear[slot])[attribute]
	for index in inventory_indices():
		var gear = game.engine.state.inventory[index]; var value = game.engine.gear_stats(gear)[attribute]; var item = inventory_tree.create_item(root)
		item.set_metadata(0,index); item.set_text(0,game.engine.gear_name(gear)); item.set_text(1,("攻撃 " if slot == "weapon" else "防御 ")+str(value)); item.set_text(2,"%+d" % (value-current)); item.set_custom_color(2,Color("a9cc91") if value > current else Color("d99783") if value < current else game.GOLD); item.set_custom_minimum_height(38)
		for column in 3: item.set_tooltip_text(column,game.engine.gear_name(gear)+"\n"+("攻撃 " if slot == "weapon" else "防御 ")+str(value)+" / 装備中との差 %+d" % (value-current))
	best_button.disabled = not editable()
	if root.get_first_child() != null: root.get_first_child().select(0)
	update_comparison()
func selected_index() -> int:
	var selected = inventory_tree.get_selected()
	return int(selected.get_metadata(0)) if selected != null else -1
func update_comparison() -> void:
	var engine = game.engine; var current = engine.state.gear[slot]; var attribute = "attack" if slot == "weapon" else "defense"; var label = "攻撃" if slot == "weapon" else "防御"
	var description = "装備中："+engine.gear_name(current)+"　"+label+" "+str(engine.gear_stats(current)[attribute])
	var index = selected_index()
	if index >= 0:
		var selected = engine.state.inventory[index]; var value = engine.gear_stats(selected)[attribute]; var change = value-engine.gear_stats(current)[attribute]
		description += "\n選択中："+engine.gear_name(selected)+"　"+label+" "+str(value)+"（%+d）" % change
	else: description += "\nこの種類の所持装備はありません。"
	if current.get("cursed",false): description += "\n呪いで装備を外せません。"
	comparison.text = description
	equip_button.disabled = not editable() or index < 0 or current.get("cursed",false)
func equip_selected() -> void:
	if not editable() or selected_index() < 0: return
	if game.engine.equip(selected_index()): game.sound("ui-confirm"); equipment_changed.emit()
func equip_best() -> void:
	if not editable(): return
	var before = game.engine.state.gear.duplicate(true); game.engine.equip_best()
	if before != game.engine.state.gear: game.sound("ui-confirm"); equipment_changed.emit()
