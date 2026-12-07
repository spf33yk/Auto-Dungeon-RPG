extends Control
const Core = preload("res://native/engine.gd")
const Store = preload("res://native/storage.gd")
const MapView = preload("res://native/map_view.gd")
const CardView = preload("res://native/card_view.gd")
const TrayView = preload("res://native/tray_view.gd")
const BookView = preload("res://native/book_view.gd")
const AugmentView = preload("res://native/augment_view.gd")
const TabButton = preload("res://native/tab_button.gd")
const Values = preload("res://native/values.gd")
const ART = "res://assets/art/ui/antique-gold-v1/"
const GOLD = Color("e2c887")
var engine = Core.new()
var store = Store.new()
var settings = Store.settings()
var root: VBoxContainer
var overlay: Control
var running: bool = false
var accumulator: float = 0.0
var tab: int = 0
var kind: String = "skill"
var selected_row: int = 0
var collapsed: Dictionary = {}
var map_view
var hud: Label
var log_view: RichTextLabel
var verify: bool = false
var audio: AudioStreamPlayer
var voices: Array = []
var sound_times: Dictionary = {}
var sound_paths = {}
var pending: Array = []
var forecast: Dictionary = {}
var forecasting: bool = false
var forecast_label: Label
var hp_header: Label
var stats_header: Label
var shards_header: Label
var undo: Array = []
var redo: Array = []
var resolving: bool = false
var preparation_background: TextureRect
var hp_bar: ProgressBar
var exp_bar: ProgressBar
func _ready() -> void:
	verify = "--verify" in OS.get_cmdline_user_args()
	if OS.has_feature("web"): verify = verify or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('verify') === '1'"))
	for sound in Values.read_json("res://config/sounds.json"): sound_paths[sound.id] = load(sound.path)
	audio = AudioStreamPlayer.new(); audio.bus = &"SFX"; add_child(audio)
	voices.append(audio)
	for i in 5:
		var voice = AudioStreamPlayer.new(); voice.bus = &"SFX"; add_child(voice); voices.append(voice)
	store.verification = verify
	apply_audio()
	build_theme()
	title_screen()
	print("GODOT_NATIVE_GAME_READY muted=",verify)
func apply_audio() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"),verify or bool(settings.muted))
func sound(id: String = "ui-confirm") -> void:
	if sound_paths.has(id) and not verify and not settings.muted:
		var now = Time.get_ticks_msec()
		if now-int(sound_times.get(id,-1000)) < 100: return
		sound_times[id] = now
		var available = voices.filter(func(v): return not v.playing)
		var voice = available[0] if not available.is_empty() else voices[now%voices.size()]
		voice.stream = sound_paths[id]; voice.play()
func build_theme() -> void:
	var skin = Theme.new()
	var font = FontVariation.new(); font.base_font = load("res://assets/art/fonts/noto-sans-jp/NotoSansJP.ttf"); font.variation_opentype = {2003265652:500}
	skin.default_font = font
	skin.default_font_size = 18
	for control in ["Label","Button","OptionButton","CheckButton","CheckBox","RichTextLabel","SpinBox"]:
		skin.set_color("font_color",control,GOLD)
		skin.set_color("font_hover_color",control,Color("fff1cb"))
	for control in ["Button","OptionButton"]:
		for state_name in ["normal","hover","pressed","focus","disabled"]:
			var box = StyleBoxTexture.new()
			var image = load(ART+"button-gray-dark.svg").get_image()
			image.resize(240,37,Image.INTERPOLATE_LANCZOS)
			box.texture = ImageTexture.create_from_image(image)
			for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
				box.set_texture_margin(side,12)
				box.set_content_margin(side,12 if side in [SIDE_LEFT,SIDE_RIGHT] else 6)
			box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			box.modulate_color = Color(1.25,1.25,1.25) if state_name in ["hover","focus"] else Color(0.5,0.5,0.5) if state_name == "disabled" else Color.WHITE
			skin.set_stylebox(state_name,control,box)
	var frame = StyleBoxTexture.new()
	var image = load(ART+"window.png").get_image()
	image.resize(240,146,Image.INTERPOLATE_LANCZOS)
	frame.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		frame.set_texture_margin(side,13); frame.set_content_margin(side,14)
	frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	skin.set_stylebox("panel","PanelContainer",frame)
	theme = skin
func clear_screen() -> void:
	running = false
	for child in get_children():
		if not voices.has(child): remove_child(child); child.queue_free()
	var background = ColorRect.new(); background.color = Color("07100e"); background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); background.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(background)
	var margin = MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_"+side,16)
	add_child(margin)
	root = VBoxContainer.new(); root.add_theme_constant_override("separation",10); margin.add_child(root)
	map_view = null; hud = null; log_view = null; forecast_label = null; overlay = null
func text(parent: Node,value: String,font_size: int = 18) -> Label:
	var label = Label.new(); label.text = value; label.add_theme_font_size_override("font_size",font_size); label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; parent.add_child(label); return label
func button(parent: Node,value: String,callback: Callable,disabled: bool = false) -> Button:
	var b = Button.new(); b.text = value; b.custom_minimum_size.y = 36; b.disabled = disabled; parent.add_child(b)
	b.pressed.connect(func(): sound(); callback.call())
	return b
func row(parent: Node) -> HBoxContainer:
	var b = HBoxContainer.new(); b.add_theme_constant_override("separation",8); parent.add_child(b); return b
func column(parent: Node) -> VBoxContainer:
	var b = VBoxContainer.new(); b.add_theme_constant_override("separation",8); parent.add_child(b); return b
func panel(parent: Node) -> VBoxContainer:
	var p = PanelContainer.new(); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; parent.add_child(p); return column(p)
func scroll(parent: Node) -> VBoxContainer:
	var sc = ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; parent.add_child(sc)
	var v = column(sc); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return v
func select(parent: Node,labels: Array,selected: int,callback: Callable) -> OptionButton:
	var o = OptionButton.new(); for label in labels: o.add_item(str(label))
	o.select(maxi(0,selected)); parent.add_child(o); o.item_selected.connect(callback); return o
func title_screen() -> void:
	clear_screen()
	text(root,"骸の旅路",42)
	text(root,"Godot版  本編移植",22)
	var menu = panel(root)
	var saved = store.restore()
	button(menu,"新しい旅を始める",func():
		var profile = saved.profile if not saved.is_empty() else engine.profile_default()
		start_new(profile))
	button(menu,"保存した旅を再開",func(): engine.state = saved; resume_screen(),saved.is_empty())
	button(menu,"設定",options)
	button(menu,"保存データの出力／読み込み",save_dialog)
	if verify: button(menu,"検証用：準備画面",verification_prepare)
	text(root,"ブラウザ版とは別の保存領域を使用します。",16)
func start_new(profile: Dictionary) -> void:
	engine.new_game(int(Time.get_unix_time_from_system())%10000000,profile)
	forecast = {}; undo.clear(); redo.clear(); collapsed.clear()
	var lines = engine.data.story.opening[1 if profile.normalClears > 0 else 0]
	show_story(lines,func():
		if profile.normalClears > 0:
			show_story(["初周クリア時の所持カード・指示枠・複数条件・『または』の解放を引き継ぎます。装備とオーグメントはリセットされます。","2周目の各ボスは固有スキルを使用します。次のフロア情報で発動条件と対処方法を確認できます。"],initial_augment)
		else: initial_augment())
func initial_augment() -> void:
	engine.begin(); running = false
	if engine.state.augmentOffer != null: reward_screen(true,func(): engine.state.phase = "prepare"; prepare_screen())
	else: engine.state.phase = "prepare"; prepare_screen()
func resume_screen() -> void:
	forecast = {}
	if engine.state.augmentOffer != null: reward_screen(true,resume_screen)
	elif engine.state.cardOffer != null: reward_screen(false,resume_screen)
	elif engine.state.phase == "awakening": initial_augment()
	elif engine.state.phase in ["prepare","cleared"]: prepare_screen() if engine.state.phase == "prepare" else clear_floor()
	elif engine.state.phase == "ending": ending()
	elif engine.state.phase == "dead": defeated()
	else: exploration_screen(false)
func save_now() -> void:
	if not engine.state.is_empty() and not store.save(engine): notice(store.error)
func header() -> void:
	var h = row(root)
	var s = engine.state
	var st = engine.stats()
	var name_label = text(h,engine.data.zones[engine.zone_index()].name+"・"+engine.floor_label(),23); name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var experience = str(s.experience)+" / "+str(5+s.level*5)
	var xp_column = column(h); xp_column.custom_minimum_size.x = 160
	stats_header = text(xp_column,"Lv.%d  %s" % [s.level,experience],18); stats_header.autowrap_mode = TextServer.AUTOWRAP_OFF
	exp_bar = meter(xp_column,s.experience,5+s.level*5,Color("c9aa59"))
	var hp_column = column(h); hp_column.custom_minimum_size.x = 200
	hp_header = text(hp_column,"HP %d / %d" % [s.hp,st.maxHp],18); hp_header.autowrap_mode = TextServer.AUTOWRAP_OFF
	hp_bar = meter(hp_column,s.hp,st.maxHp,Color("a1b88a"))
	button(h,"図鑑",codex)
	button(h,"記録",records)
	button(h,"設定",options)
	shards_header = text(h,"記憶の欠片 %d" % s.shards,19); shards_header.autowrap_mode = TextServer.AUTOWRAP_OFF
func next_floor_text() -> String:
	var s = engine.state
	var b = engine.boss_for(s.floor)
	var names = [b.name] if not b.is_empty() else [engine.floor_enemy(engine.zone_index(),0).name,engine.floor_enemy(engine.zone_index(),1).name]
	var skill = engine.data.bossSkills.get(b.get("id",""),{}) if s.profile.normalClears > 0 else {}
	return "次のフロア  %s %s\n異変  %s\n出現する魔物  %s\n発動スキル  %s\nスキル内容  %s" % [engine.floor_label(),engine.data.zones[engine.zone_index()].name,"なし" if s.gimmick.id == "none" else s.gimmick.name,"、".join(names),skill.get("name","なし"),skill.get("detail","なし")]
func prepare_screen() -> void:
	clear_screen(); header()
	var background = TextureRect.new(); background.texture = load("res://assets/art/ui/preparation-decor-v1/background.webp"); background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); background.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(background); move_child(background,get_child_count()-2)
	var section = column(root); section.size_flags_vertical = Control.SIZE_EXPAND_FILL; section.add_theme_constant_override("separation",-3)
	var tabs = row(section); tabs.add_theme_constant_override("separation",5)
	var chosen_tab: Button
	for i in 3:
		var b = TabButton.new(); b.text = ["探索指示","装備／ステータス","拡張機能"][i]; b.frame = theme.get_stylebox("panel","PanelContainer"); b.connected = tab == i; tabs.add_child(b); b.pressed.connect(func(): sound("ui-tab"); tab = i; prepare_screen())
		if tab == i: chosen_tab = b
	var main = PanelContainer.new(); main.size_flags_vertical = Control.SIZE_EXPAND_FILL; section.add_child(main)
	var contents = column(main); contents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body = row(contents); body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	connect_tab.call_deferred(main,chosen_tab)
	if tab == 0: orders_screen(body)
	elif tab == 1: equipment_screen(body)
	else: extensions_screen(body)
	var footer = column(contents); var line = row(footer)
	var hint = text(line,next_floor_text(),15); hint.custom_minimum_size.x = 410; hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var prediction = column(line); prediction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(prediction,"探索の予測（10回）",predict,forecasting)
	forecast_label = text(prediction,forecast_text(),16)
	if forecast.get("chance",100) <= 30 or forecast.get("reserve",100) <= 30: forecast_label.modulate = Color("f48473")
	var actions = column(line)
	var start = button(actions,"探索を始める",start_exploration); start.add_theme_font_size_override("font_size",23); start.custom_minimum_size = Vector2(190,46)
	button(actions,"保存してタイトルへ",func(): save_now(); title_screen())
	save_now()
	if settings.tutorial and not engine.state.get("nativeTutorialShown",false):
		engine.state.nativeTutorialShown = true
		save_now()
		var help = modal("探索指示の準備")
		text(help,"編集する行を選び、カードリストからクリックまたはドラッグしてカードを配置します。\nHP条件カード内の『自分／敵』で、行動する相手とは別にHPの判定対象を選べます。\n予測で装備と指示を確認し、『探索を始める』で自動探索に進みます。",20)
		button(help,"準備を続ける",close_modal)
func forecast_text() -> String:
	if forecasting: return "予測を計算しています…"
	if forecast.is_empty(): return "指示と装備を整えて予測を確認できます。"
	return "Clear見込み %d%%\n想定ターン 約%d ／ 回復余力 %d%%" % [forecast.chance,forecast.turns,forecast.reserve]
func mark_edit() -> void:
	undo.append(engine.state.orders.duplicate(true)); if undo.size() > 30: undo.pop_front()
	redo.clear(); forecast = {}
func rule_sentence(rule: Dictionary) -> String:
	var words = []
	for i in rule.conditions.size():
		var c = rule.conditions[i]; var d = engine.cards["condition:"+c.id]
		var name_text = d.name
		if c.id in ["hp-below","hp-above"]: name_text = ("自分" if c.get("subject",rule.target) == "self" else "敵")+"のHPが"+str(c.value)+("%以下" if c.id == "hp-below" else "%以上")
		elif d.has("param"): name_text += "（%s%s）" % [c.get("value",d.value),d.get("unit","")]
		words.append(("または " if c.get("or",false) else "かつ " if i > 0 else "")+name_text)
	return ("自分" if rule.target == "self" else "敵")+"が、"+("、".join(words)+"のとき、" if not words.is_empty() else "")+engine.cards[rule.effect.kind+":"+rule.effect.id].name
func orders_screen(body: Node) -> void:
	var palette = panel(body); palette.get_parent().custom_minimum_size.x = 270; palette.get_parent().size_flags_horizontal = Control.SIZE_FILL
	text(palette,"カードリスト",21)
	var types = GridContainer.new(); types.columns = 2; palette.add_child(types)
	for k in ["target","condition","action","skill"]:
		var type_button = button(types,{"target":"ターゲット","condition":"条件","action":"アクション","skill":"スキル"}[k],func(): kind = k; prepare_screen()); type_button.custom_minimum_size = Vector2(110,32); type_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		type_button.icon = load(ART+"kind-"+k+".png"); type_button.expand_icon = true; type_button.add_theme_constant_override("icon_max_width",20)
		var face = StyleBoxFlat.new(); face.bg_color = Color({"target":"29333a","condition":"544222","action":"482b22","skill":"34283f"}[k]); face.border_color = Color("a58748"); face.set_border_width_all(1); face.set_content_margin_all(5)
		for state_name in ["normal","pressed"]: type_button.add_theme_stylebox_override(state_name,face)
	palette.add_child(HSeparator.new())
	var list = scroll(palette)
	var placed = engine.state.orders.filter(func(r): return r.effect.kind == "skill").map(func(r): return r.effect.id)
	for key in engine.state.ownedCards:
		var c = engine.cards[key]
		if c.kind != kind: continue
		var used = kind == "skill" and placed.has(c.id)
		var card = card_control(list,c)
		card.unavailable = used; card.drag_enabled = true
		card.chosen.connect(func(): apply_card(c))
	var commands = panel(body)
	var toolbar = row(commands)
	text(toolbar,"探索指示 %d / %d" % [engine.active_orders(),2+engine.state.levels.commandSlots],21).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(toolbar,"プリセット",presets)
	button(toolbar,"元に戻す",func(): redo.append(engine.state.orders.duplicate(true)); engine.state.orders = undo.pop_back(); forecast = {}; prepare_screen(),undo.is_empty())
	button(toolbar,"やり直す",func(): undo.append(engine.state.orders.duplicate(true)); engine.state.orders = redo.pop_back(); forecast = {}; prepare_screen(),redo.is_empty())
	button(toolbar,"行追加",func(): mark_edit(); engine.add_rule(); prepare_screen(),engine.active_orders() >= 2+engine.state.levels.commandSlots)
	button(toolbar,"一括折りたたみ",func(): fold_all(true))
	button(toolbar,"一括展開",func(): fold_all(false))
	for control in toolbar.get_children():
		if control is Button: control.add_theme_font_size_override("font_size",12); control.custom_minimum_size.y = 28
	var rows = scroll(commands)
	for i in engine.state.orders.size():
		var rule = engine.state.orders[i]
		var box = column(rows)
		var control = row(box)
		button(control,"行%d" % (i+1),func(): selected_row = i; prepare_screen()).modulate = Color("fff0bd") if selected_row == i else Color.WHITE
		button(control,"無効" if rule.get("disabled",false) else "有効",func(): var r = rule.duplicate(true); r.disabled = not rule.get("disabled",false); edit_rule(i,r))
		button(control,"▶ 展開" if collapsed.get(i,false) else "▼ 折りたたむ",func(): collapsed[i] = not collapsed.get(i,false); prepare_screen()).custom_minimum_size = Vector2(125,30)
		var theme_name = "—"
		if rule.effect.kind == "skill":
			var theme_id = engine.cards["skill:"+rule.effect.id].themeId
			for t in engine.data.themes:
				if t.id == theme_id: theme_name = t.name
		var plaque = PanelContainer.new(); control.add_child(plaque); plaque.custom_minimum_size = Vector2(80,28)
		var plaque_style = StyleBoxFlat.new(); plaque_style.bg_color = Color("142522"); plaque_style.border_color = Color("9b8045"); plaque_style.set_border_width_all(1); plaque_style.set_content_margin_all(4); plaque.add_theme_stylebox_override("panel",plaque_style)
		var theme_label = text(plaque,theme_name,14); theme_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var summary = text(control,rule_sentence(rule),16); summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL; summary.custom_minimum_size.x = 160
		if not collapsed.get(i,false): rule_editor(box,i,rule)
		var moving = row(box)
		button(moving,"↑",func(): mark_edit(); var r = engine.state.orders.pop_at(i); engine.state.orders.insert(i-1,r); selected_row = i-1; prepare_screen(),i == 0)
		button(moving,"↓",func(): mark_edit(); var r = engine.state.orders.pop_at(i); engine.state.orders.insert(i+1,r); selected_row = i+1; prepare_screen(),i == engine.state.orders.size()-1)
		button(moving,"行を削除",func(): mark_edit(); engine.state.orders.remove_at(i); selected_row = mini(selected_row,engine.state.orders.size()-1); prepare_screen(),engine.state.orders.size() <= 1)
		rows.add_child(HSeparator.new())
	text(rows,"固定指示",21)
	fixed_orders(rows)
func apply_card(card: Dictionary) -> void:
	var index = clampi(selected_row,0,engine.state.orders.size()-1)
	var rule = engine.state.orders[index].duplicate(true)
	if card.kind == "target": rule.target = card.id
	elif card.kind == "condition":
		var c = {"id":card.id}
		if card.has("param"): c.value = card.value
		if card.id in ["hp-below","hp-above"]: c.subject = "self"
		rule.conditions.append(c)
	else: rule.effect = {"kind":card.kind,"id":card.id}
	if engine.valid_rule(rule):
		mark_edit()
		if engine.set_rule(index,rule): sound("card-seat")
		else: notice("同じスキルは複数の行に配置できません。")
	else: notice("このカードは配置できません。指示枠・複数条件の解放や対象を確認してください。")
	prepare_screen()
func rule_editor(parent: Node,index: int,rule: Dictionary) -> void:
	var visual = TrayView.new(); visual.priority = index+1; visual.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; parent.add_child(visual)
	var card_width = minf(194,(get_viewport_rect().size.x-495+8*(rule.conditions.size()+3))/(rule.conditions.size()+2))
	visual.card_dropped.connect(func(key): selected_row = index; apply_card(engine.cards[key]))
	var padding = Control.new(); padding.custom_minimum_size.x = 55; visual.add_child(padding)
	var target_card = card_control(visual,engine.cards["target:"+rule.target]); target_card.custom_minimum_size.x = card_width
	for ci in rule.conditions.size():
		var condition = rule.conditions[ci]
		var card = card_control(visual,engine.cards["condition:"+condition.id]); card.custom_minimum_size.x = card_width
		card.alternative = condition.get("or",false)
		if card.definition.has("param"): inline_condition(card,index,ci,rule)
		card.alternate.connect(func():
			if ci > 0 and engine.state.extensions.unlocked.has("condition-or"):
				var edited = rule.duplicate(true); edited.conditions[ci]["or"] = not condition.get("or",false); edit_rule(index,edited))
	var effect_card = card_control(visual,engine.cards[rule.effect.kind+":"+rule.effect.id]); effect_card.custom_minimum_size.x = card_width
	var end_padding = Control.new(); end_padding.custom_minimum_size.x = 40; visual.add_child(end_padding)
func edit_rule(index: int,rule: Dictionary) -> void:
	if engine.valid_rule(rule): mark_edit(); engine.set_rule(index,rule)
	prepare_screen()
func equipment_screen(body: Node) -> void:
	var equipment = panel(body); var st = engine.stats()
	text(equipment,"HP %d / %d   攻撃 %s   防御 %s" % [engine.state.hp,st.maxHp,st.attack,st.defense],23)
	for slot in ["weapon","armor"]: text(equipment,("武器：" if slot == "weapon" else "防具：")+engine.gear_name(engine.state.gear[slot]))
	button(equipment,"強い装備に更新",func(): engine.equip_best(); forecast = {}; prepare_screen())
	var list = scroll(equipment)
	for i in engine.state.inventory.size():
		button(list,engine.gear_name(engine.state.inventory[i]),func(): engine.equip(i); forecast = {}; prepare_screen())
	var augments = panel(body); text(augments,"所持オーグメント",23)
	var entries = scroll(augments)
	for id in engine.state.augments:
		text(entries,engine.augments[id].name+" "+"★".repeat(engine.stars(id)),20)
		text(entries,augment_description(id),16)
func extensions_screen(body: Node) -> void:
	var list = scroll(panel(body))
	text(list,"成長・指示の拡張",23)
	for upgrade in engine.data.upgrades:
		var cost = upgrade.cost+engine.state.levels[upgrade.id]*upgrade.get("costStep",4)
		button(list,"%s Lv.%d / %d  欠片%d" % [upgrade.name,engine.state.levels[upgrade.id],upgrade.max,cost],func(): engine.upgrade(upgrade.id); forecast = {}; prepare_screen(),engine.state.floor == 6 or engine.state.shards < cost or engine.state.levels[upgrade.id] >= upgrade.max)
	for id in ["condition-or","chest","augment","potion"]:
		var names = {"condition-or":"『または』条件を解放 12","chest":"カードリロール権 +1 10","augment":"オーグメントリロール権 +1 20","potion":"回復ポーション +1 10"}
		button(list,names[id],func(): engine.extension(id); prepare_screen())
	button(list,"カードを再抽選",exchange,engine.state.floor == 6)
func augment_description(id: String) -> String:
	return engine.data.augmentDescriptions[id][engine.stars(id)]
func reward_screen(augment: bool,after: Callable) -> void:
	clear_screen(); header(); text(root,"旅に宿す記憶を選ぶ" if augment else "持ち帰る記憶を選ぶ",28)
	var offer = engine.state.augmentOffer if augment else engine.state.cardOffer
	if not augment:
		var categories = row(root)
		for id in ["action","condition","skill"]:
			button(categories,{"action":"アクション","condition":"条件","skill":"スキル"}[id],func(): offer.choices = offer.categories[id]; offer.selectedKind = id; reward_screen(false,after))
	var candidates = row(root); candidates.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for id in offer.choices:
		var entry = panel(candidates)
		if augment:
			var art = AugmentView.new(); art.definition = engine.augments[id]; art.description = augment_description(id); art.size_flags_vertical = Control.SIZE_EXPAND_FILL; entry.add_child(art)
		else:
			card_control(entry,engine.cards[id]); text(entry,str(engine.cards[id].get("detail","")),18)
		var spacer = Control.new(); spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL; entry.add_child(spacer)
		button(entry,"この記憶を選ぶ",func():
			if augment: engine.choose_augment(id)
			else: engine.choose_card(id)
			save_now()
			if not augment and engine.state.cardOffer != null: reward_screen(false,after)
			else: after.call())
	var controls = row(root); var spacer = Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; controls.add_child(spacer)
	var remaining = engine.state.extensions.augmentRerolls if augment else engine.state.extensions.cardRerolls
	button(controls,"リロール（残り%d回）" % remaining,func(): engine.reroll_offer(augment); reward_screen(augment,after),remaining <= 0)
	var right = Control.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; controls.add_child(right)
func start_exploration() -> void:
	if forecast.get("chance",100) <= 30 or forecast.get("reserve",100) <= 30:
		confirm("クリア見込みまたは回復余力が30%以下です。装備の更新と探索指示の更新を確認してください。探索を始めますか？",func(): engine.begin(); exploration_screen(true))
	else: engine.begin(); exploration_screen(true)
func exploration_screen(auto: bool = true) -> void:
	clear_screen(); header()
	map_view = MapView.new(); map_view.engine = engine; map_view.zoom = clampf(float(settings.zoom),0.6,1.5); map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(map_view)
	hud = text(root,"",18)
	var controls = row(root)
	button(controls,"再生／一時停止",func(): running = not running)
	button(controls,"1ターン",func(): running = false; take_turn())
	select(controls,["1倍速","2倍速","4倍速"],int(settings.speed),func(n): settings.speed = n; Store.save_settings(settings))
	button(controls,"ポーション（%d）" % engine.state.potionStock,func(): engine.use_potion(not running); update_exploration())
	button(controls,"保存してタイトルへ",func(): save_now(); title_screen())
	log_view = RichTextLabel.new(); log_view.custom_minimum_size.y = 96; log_view.scroll_following = false; root.add_child(log_view)
	running = auto; update_exploration()
func update_exploration() -> void:
	if is_instance_valid(stats_header): stats_header.text = "Lv.%d  %d / %d" % [engine.state.level,engine.state.experience,5+engine.state.level*5]
	if is_instance_valid(hp_header): hp_header.text = "HP %d / %d" % [engine.state.hp,engine.max_hp()]
	if is_instance_valid(hp_bar): hp_bar.max_value = engine.max_hp(); hp_bar.value = engine.state.hp
	if is_instance_valid(exp_bar): exp_bar.max_value = 5+engine.state.level*5; exp_bar.value = engine.state.experience
	if is_instance_valid(shards_header): shards_header.text = "記憶の欠片 %d" % engine.state.shards
	if hud != null:
		hud.text = "%s  %dターン  HP %d / %d  %s" % [engine.floor_label(),engine.state.steps,engine.state.hp,engine.max_hp(),engine.state.get("intent","")]
	if log_view != null:
		var lines = []
		for entry in engine.state.logs.slice(0,4): lines.append(str(entry.text))
		log_view.text = "\n".join(lines)
func _process(delta: float) -> void:
	if not running or engine.state.is_empty() or engine.state.phase != "explore" or overlay != null: return
	accumulator += delta
	var interval = 0.55/pow(2,int(settings.speed))
	if accumulator >= interval:
		accumulator = 0.0; take_turn()
func take_turn() -> void:
	if engine.state.phase != "explore" or resolving: return
	engine.tick()
	var hold = 0.0
	for detail in engine.events:
		if detail.kind == "sound": sound(detail.id)
		elif detail.kind in ["skill","boss-skill","boss-charge","trap"] and map_view != null:
			map_view.add_effect(detail)
			hold = maxf(hold,2.4 if detail.kind == "trap" else 2.8)
		elif detail.kind in ["story","will"] and detail.get("text","") != "": pending.append(detail.text)
	engine.events.clear()
	if map_view != null:
		for damage in engine.state.damageEvents:
			var detail = damage.duplicate(); detail.kind = "damage"; map_view.add_effect(detail)
	update_exploration()
	if hold > 0:
		resolving = true
		var screen = map_view
		await get_tree().create_timer(hold,true,false,true).timeout
		resolving = false
		if map_view != screen: return
	if engine.state.phase == "dead": save_now(); defeated(); return
	if engine.state.augmentOffer != null:
		save_now(); reward_screen(true,func(): exploration_screen(true)); return
	if engine.state.cardOffer != null:
		save_now(); reward_screen(false,func(): exploration_screen(true)); return
	if engine.state.phase == "cleared": save_now(); clear_floor(); return
	if not pending.is_empty():
		var lines = pending.duplicate(); pending.clear(); running = false
		show_story(lines,func(): exploration_screen(true))
	if engine.state.steps%20 == 0: save_now()
func clear_floor() -> void:
	clear_screen(); header(); text(root,engine.floor_label()+" Clear",34)
	var info = panel(root)
	text(info,"この階を踏破しました。",23)
	var copy = Core.new(); copy.state = engine.state.duplicate(true); copy.ascend()
	if copy.state.phase == "ending": text(info,"地上への道が開かれた。",23)
	else:
		var original = engine; engine = copy; text(info,next_floor_text(),18); engine = original
	button(root,"地上へ" if engine.state.floor == 30 else "次の階の準備へ",func():
		engine.ascend(); forecast = {}; save_now()
		if engine.state.phase == "ending": ending()
		else: prepare_screen())
func defeated() -> void:
	clear_screen(); text(root,"旅はここで途絶えた",34)
	text(root,"初周クリア時に保存したカードと指示の拡張は、2周目の再出発時に復元されます。" if engine.state.profile.normalClears > 0 else "記憶を頼りに、もう一度地上を目指す。",21)
	button(root,"B25から再出発",func(): start_new(engine.state.profile))
	button(root,"タイトルへ",title_screen)
func ending() -> void:
	var id = engine.state.get("runEnding","first")
	show_story(engine.data.story.ending[id],func():
		clear_screen(); text(root,"TRUE END" if id == "will" else "旅の終わり",34)
		button(root,"新しい旅へ",func(): start_new(engine.state.profile))
		button(root,"タイトルへ",title_screen))
func show_story(lines,after: Callable,index: int = 0) -> void:
	if not lines is Array: lines = [str(lines)]
	if index >= lines.size(): after.call(); return
	clear_screen()
	var space = Control.new(); space.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(space)
	var box = panel(root)
	text(box,str(lines[index]),24)
	button(box,"次へ" if index < lines.size()-1 else "進む",func(): show_story(lines,after,index+1))
	var bottom = Control.new(); bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(bottom)
func modal(title_text: String) -> VBoxContainer:
	running = false
	if overlay != null: overlay.queue_free()
	overlay = ColorRect.new(); overlay.color = Color(0,0,0,0.88); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(overlay)
	var margin = MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_"+side,40)
	overlay.add_child(margin)
	var box = panel(margin)
	var head = row(box); text(head,title_text,27).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(head,"×",close_modal).custom_minimum_size = Vector2(42,42)
	return box
func close_modal() -> void:
	if overlay != null: overlay.queue_free(); overlay = null
func notice(message: String) -> void:
	var box = modal("お知らせ"); text(box,message,22); button(box,"閉じる",close_modal)
func confirm(message: String,action: Callable) -> void:
	var box = modal("確認"); text(box,message,22)
	var choices = row(box); button(choices,"キャンセル",close_modal); button(choices,"進む",func(): close_modal(); action.call())
func options() -> void:
	var box = modal("設定")
	var mute = CheckButton.new(); mute.text = "効果音をミュート"; mute.button_pressed = settings.muted; box.add_child(mute)
	mute.toggled.connect(func(value): settings.muted = value; apply_audio(); Store.save_settings(settings))
	var tutorial = CheckButton.new(); tutorial.text = "チュートリアルを表示"; tutorial.button_pressed = settings.tutorial; box.add_child(tutorial)
	tutorial.toggled.connect(func(value): settings.tutorial = value; Store.save_settings(settings))
	var zoom = row(box); text(zoom,"カメラのズーム")
	select(zoom,["75%","100%","125%","150%"],[0.75,1.0,1.25,1.5].find(float(settings.zoom)),func(n): settings.zoom = [0.75,1.0,1.25,1.5][n]; Store.save_settings(settings); if map_view != null: map_view.zoom = settings.zoom)
	button(box,"保存データの出力／読み込み",save_dialog)
	if not engine.state.is_empty() and engine.state.phase in ["prepare","explore"]:
		button(box,"この旅をあきらめる",func(): confirm("現在の旅を終え、B25から再出発します。2周目では初周クリア時のカードと指示の拡張を復元します。",func(): start_new(engine.state.profile)))
func records() -> void:
	var box = modal("この旅の記録"); var list = scroll(box)
	for entry in engine.state.logs: text(list,"%d  %s" % [entry.turn,entry.text],16)
func save_dialog() -> void:
	var box = modal("Godot版の保存データ")
	text(box,"出力した文字列を保管すると、別の環境でも旅を再開できます。",17)
	var editor = TextEdit.new(); editor.size_flags_vertical = Control.SIZE_EXPAND_FILL; editor.custom_minimum_size.y = 260; editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY; box.add_child(editor)
	if not engine.state.is_empty(): editor.text = store.encode(engine)
	button(box,"読み込む",func():
		var parsed = store.decode(editor.text)
		if parsed.is_empty(): notice(store.error)
		else: engine.state = parsed; save_now(); resume_screen())
func codex(section: String = "",page: int = 0,selected: int = 0) -> void:
	var box = modal("目次" if section == "" else {"monsters":"モンスター図鑑","equipment":"装備図鑑","cards":"カード図鑑","augments":"オーグメント図鑑"}.get(section,"図鑑"))
	var page_theme = theme.duplicate(); page_theme.set_color("font_color","Label",Color("362719")); box.theme = page_theme
	var book_panel = box.get_parent(); book_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var paper = BookView.new(); paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); paper.mouse_filter = Control.MOUSE_FILTER_IGNORE; book_panel.add_child(paper); book_panel.move_child(paper,0)
	var spread = row(box); spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left = panel(spread); var right = panel(spread)
	box.get_child(0).get_child(0).self_modulate.a = 0
	text(left,"目次" if section == "" else {"monsters":"モンスター図鑑","equipment":"装備図鑑","cards":"カード図鑑","augments":"オーグメント図鑑"}[section],23).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for page_panel in [left,right]:
		var margin = StyleBoxEmpty.new(); margin.set_content_margin_all(20); margin.set_content_margin(SIDE_LEFT,65); margin.set_content_margin(SIDE_RIGHT,65); page_panel.get_parent().add_theme_stylebox_override("panel",margin)
	if section == "":
		for id in ["monsters","equipment","cards","augments"]:
			button(left,{"monsters":"モンスター","equipment":"装備","cards":"カード","augments":"オーグメント"}[id],func(): codex(id))
		text(right,"旅で出会ったものを記録する。",22); return
	var entries = engine.data.monsters if section == "monsters" else engine.data.equipment if section == "equipment" else engine.data.cards if section == "cards" else engine.data.augments
	var known = entries.map(func(a): return a.id) if section == "augments" else engine.state.profile.get(section,[])
	var list = scroll(left)
	var start = page*10
	var chosen = clampi(selected,start,mini(entries.size()-1,start+9))
	for i in range(start,mini(entries.size(),start+10)):
		var item = entries[i]; var id = item.get("key",item.id)
		button(list,item.name if known.has(id) else "？ 未登録",func(): codex(section,page,i),not known.has(id))
	var paging = row(left)
	button(paging,"◀",func(): codex(section,page-1,(page-1)*10),page == 0)
	text(paging,"%d / %d" % [page+1,int(ceil(entries.size()/10.0))]).autowrap_mode = TextServer.AUTOWRAP_OFF
	button(paging,"▶",func(): codex(section,page+1,(page+1)*10),start+10 >= entries.size())
	button(left,"目次へ戻る",func(): codex())
	var item = entries[chosen]; var id = item.get("key",item.id)
	if known.has(id):
		text(right,item.name,28)
		if section == "augments":
			var art = AugmentView.new(); art.definition = item; art.description = augment_description(item.id); art.size_flags_vertical = Control.SIZE_EXPAND_FILL; right.add_child(art)
		elif section in ["monsters","equipment"]:
			for key in ["hp","attack","defense","period"]:
				if item.has(key): text(right,{"hp":"HP","attack":"攻撃","defense":"防御","period":"行動間隔"}[key]+"  "+str(item[key]),21)
		else: text(right,str(item.get("detail","")),20)
	else: text(right,"まだ記録がありません。",22)
func predict() -> void:
	if forecasting: return
	forecasting = true
	if forecast_label != null: forecast_label.text = "予測を計算しています…"
	var original = engine.state.duplicate(true)
	var wins = 0; var turn_counts = []; var reserves = []
	for index in 10:
		var simulation = Core.new(); simulation.state = original.duplicate(true)
		simulation.state.rngState = (int(original.rngState)+index*7919)&0xffffffff
		simulation.state.phase = "explore"
		var initial_steps = simulation.state.steps
		for i in 1500:
			if simulation.state.cardOffer != null: simulation.choose_card(simulation.state.cardOffer.choices[0])
			if simulation.state.augmentOffer != null: simulation.choose_augment(simulation.state.augmentOffer.choices[0])
			if simulation.state.phase != "explore": break
			simulation.tick(); simulation.events.clear()
			if i%100 == 0: await get_tree().process_frame
		if simulation.state.phase == "cleared": wins += 1
		turn_counts.append(simulation.state.steps-initial_steps)
		reserves.append(100.0*simulation.state.hp/simulation.max_hp())
		await get_tree().process_frame
	turn_counts.sort()
	forecasting = false
	if engine.state != original: return
	forecast = {"chance":wins*10,"turns":turn_counts[5],"reserve":int(reserves.reduce(func(a,b): return a+b,0.0)/10)}
	if engine.state.phase == "prepare": prepare_screen()
func card_control(parent: Node,definition: Dictionary):
	var card = CardView.new(); card.definition = definition; card.custom_minimum_size = Vector2(150,86); parent.add_child(card)
	return card
func verification_prepare() -> void:
	engine.new_game(808); engine.state.phase = "prepare"; engine.state.augmentStarted = true
	engine.state.nativeTutorialShown = true
	for card in engine.data.cards: engine.grant_card(card.key)
	engine.state.extensions.unlocked.append("condition-or")
	engine.state.orders = [Core.make_rule("self",[{"id":"hp-below","value":40,"subject":"self"},{"id":"hp-above","value":50,"subject":"enemy","or":true}],"skill","scout"),Core.make_rule()]
	engine.state.augments = ["map-reader"]
	prepare_screen()
func presets() -> void:
	var file = "user://verification-presets.json" if verify else "user://native-presets.json"
	var entries = Values.read_json(file) if FileAccess.file_exists(file) else []
	if not entries is Array: entries = []
	var box = modal("探索指示のプリセット")
	var name_field = LineEdit.new(); name_field.placeholder_text = "登録する名前（32文字以内）"; name_field.max_length = 32; box.add_child(name_field)
	button(box,"現在の指示を登録",func():
		var name_text = name_field.text.strip_edges()
		if name_text == "": return
		var matching = entries.filter(func(e): return e.name == name_text)
		if matching.is_empty() and entries.size() >= 10: notice("登録できるプリセットは10件までです。"); return
		if not matching.is_empty(): entries.erase(matching[0])
		entries.append({"name":name_text,"orders":engine.state.orders.duplicate(true)})
		FileAccess.open(file,FileAccess.WRITE).store_string(JSON.stringify(entries)); presets())
	var list = scroll(box)
	for entry in entries:
		button(list,entry.name,func():
			var active = entry.orders.filter(func(r): return not r.get("disabled",false)).size()
			if active > 2+engine.state.levels.commandSlots or not entry.orders.all(func(r): return engine.valid_rule(r)):
				notice("指示枠または所持カードが不足しています。"); return
			var skills = []; var duplicate = false
			for r in entry.orders:
				if r.effect.kind == "skill":
					if skills.has(r.effect.id): duplicate = true
					skills.append(r.effect.id)
			if duplicate: notice("同じスキルを複数行に配置するプリセットは読み込めません。"); return
			mark_edit(); engine.state.orders = entry.orders.duplicate(true); prepare_screen())
func exchange() -> void:
	var box = modal("カードを再抽選")
	if engine.state.get("exchangeOffer") != null:
		for key in engine.state.exchangeOffer.choices:
			button(box,engine.cards[key].name,func(): engine.choose_exchange(key); prepare_screen())
		return
	text(box,"同じ種類の未配置カードを2枚選び、記憶の欠片10個で再抽選します。",18)
	var placed = []
	for rule in engine.state.orders:
		placed.append(rule.effect.kind+":"+rule.effect.id)
		for c in rule.conditions: placed.append("condition:"+c.id)
	var chosen = []
	var list = scroll(box)
	for key in engine.state.ownedCards:
		if engine.data.initialCards.has(key) or key == "action:letter" or placed.has(key): continue
		var choice = CheckBox.new(); choice.text = engine.cards[key].name; list.add_child(choice)
		choice.toggled.connect(func(value):
			if value: chosen.append(key)
			else: chosen.erase(key))
	button(box,"再抽選する",func():
		if engine.start_exchange(chosen): save_now(); exchange()
		else: notice("同じ種類の未配置カード2枚と、記憶の欠片10個が必要です。"))

func connect_tab(main: Control,selected: Control) -> void:
	if not is_instance_valid(main) or not is_instance_valid(selected): return
	var shader = Shader.new(); shader.code = "shader_type canvas_item; varying vec2 local_position; uniform vec2 opening; void vertex(){local_position=VERTEX;} void fragment(){COLOR=texture(TEXTURE,UV)*COLOR;if(local_position.y<5.0 && local_position.x>opening.x && local_position.x<opening.y){COLOR.a=0.0;}}"
	var material = ShaderMaterial.new(); material.shader = shader
	material.set_shader_parameter("opening",Vector2(selected.global_position.x-main.global_position.x+3,selected.global_position.x-main.global_position.x+selected.size.x-3)); main.material = material
func meter(parent: Node,value: float,maximum: float,color: Color) -> ProgressBar:
	var bar = ProgressBar.new(); bar.custom_minimum_size.y = 13; bar.show_percentage = false; bar.max_value = maximum; bar.value = value; parent.add_child(bar)
	var image = load(ART+"hp.png").get_image(); image.resize(int(image.get_width()*14.0/image.get_height()),14,Image.INTERPOLATE_LANCZOS)
	var frame = StyleBoxTexture.new(); frame.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: frame.set_texture_margin(side,3)
	frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE; bar.add_theme_stylebox_override("background",frame)
	var fill = StyleBoxFlat.new(); fill.bg_color = color; fill.set_expand_margin_all(-3); bar.add_theme_stylebox_override("fill",fill)
	return bar
func inline_condition(card: Control,row_index: int,condition_index: int,rule: Dictionary) -> void:
	var c = rule.conditions[condition_index]; var d = card.definition
	var line = HBoxContainer.new(); line.add_theme_constant_override("separation",1); line.alignment = BoxContainer.ALIGNMENT_CENTER; card.add_child(line); card.inline_editor = line
	var plain = StyleBoxEmpty.new(); plain.set_content_margin_all(1)
	if c.id in ["hp-below","hp-above"]:
		var subject = OptionButton.new(); subject.name = "HPSubject"; subject.add_item("自分"); subject.add_item("敵"); subject.select(0 if c.get("subject",rule.target) == "self" else 1); line.add_child(subject)
		for state_name in ["normal","hover","pressed","focus"]: subject.add_theme_stylebox_override(state_name,plain)
		subject.fit_to_longest_item = false; subject.add_theme_font_size_override("font_size",11); compact_arrow(subject); subject.add_theme_constant_override("arrow_margin",0)
		subject.tooltip_text = "HPを判定する相手。行動する者は変わりません。"
		subject.item_selected.connect(func(n): var edited = rule.duplicate(true); edited.conditions[condition_index].subject = "self" if n == 0 else "enemy"; edit_rule(row_index,edited))
		var label = text(line,"HP",11); label.autowrap_mode = TextServer.AUTOWRAP_OFF
	else:
		var prefix = d.name.split("指定")[0]; var label = text(line,prefix,12); label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var value = OptionButton.new(); value.name = "ConditionValue"; var values = []
	for n in range(int(d.min),int(d.max)+1,int(d.step)): values.append(n); value.add_item(str(n))
	value.fit_to_longest_item = false; value.select(values.find(int(c.value))); compact_arrow(value); line.add_child(value)
	var input = LineEdit.new(); input.name = "NumericInput"; input.text = str(c.value); input.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); input.offset_right = -10; input.add_theme_stylebox_override("normal",plain); input.add_theme_stylebox_override("focus",plain); input.add_theme_font_size_override("font_size",11); input.alignment = HORIZONTAL_ALIGNMENT_CENTER; input.tooltip_text = "数値を入力してEnterで確定"; value.add_child(input)
	input.text_submitted.connect(func(raw):
		if not raw.is_valid_int(): input.text = str(c.value); return
		var amount = int(raw)
		if amount < d.min or amount > d.max or (amount-int(d.min))%int(d.step) != 0: input.text = str(c.value); return
		var edited = rule.duplicate(true); edited.conditions[condition_index].value = amount; edit_rule(row_index,edited))
	value.add_theme_font_size_override("font_size",11)
	for state_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: value.add_theme_color_override(state_name,Color.TRANSPARENT)
	for state_name in ["normal","hover","pressed","focus"]: value.add_theme_stylebox_override(state_name,plain)
	value.item_selected.connect(func(n): var edited = rule.duplicate(true); edited.conditions[condition_index].value = values[n]; edit_rule(row_index,edited))
	var suffix = text(line,d.get("unit",""),11); suffix.autowrap_mode = TextServer.AUTOWRAP_OFF
func fold_all(folded: bool) -> void:
	for n in engine.state.orders.size(): collapsed[n] = folded
	for n in range(3 if engine.state.profile.normalClears > 0 else 2): collapsed["fixed-"+str(n)] = folded
	prepare_screen()
func fixed_orders(parent: Node) -> void:
	var labels = ["隣接する敵を攻撃する","階段を探して上る"]
	if engine.state.profile.normalClears > 0: labels.append("宝箱を取得する")
	for i in labels.size():
		var key = "fixed-"+str(i); var box = column(parent); var controls = row(box)
		button(controls,"有効（固定）",func(): pass,true)
		button(controls,"▶ 展開" if collapsed.get(key,true) else "▼ 折りたたむ",func(): collapsed[key] = not collapsed.get(key,true); prepare_screen()).custom_minimum_size.x = 125
		text(controls,"固定%d  自分は%s" % [i+1,labels[i]],15).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not collapsed.get(key,true):
			var tray = TrayView.new(); tray.priority = i+1; tray.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; box.add_child(tray)
			var pad = Control.new(); pad.custom_minimum_size.x = 55; tray.add_child(pad)
			card_control(tray,engine.cards["target:self"]).custom_minimum_size.x = 194
			card_control(tray,{"kind":"action","id":"fixed","name":labels[i],"rarity":"NORMAL"}).custom_minimum_size.x = 194
			var end = Control.new(); end.custom_minimum_size.x = 40; tray.add_child(end)
func compact_arrow(control: OptionButton) -> void:
	var image = control.get_theme_icon("arrow","OptionButton").get_image(); image.resize(8,4,Image.INTERPOLATE_LANCZOS)
	control.add_theme_icon_override("arrow",ImageTexture.create_from_image(image)); control.add_theme_constant_override("h_separation",1); control.add_theme_constant_override("arrow_margin",0)
