extends Control
const Motion = preload("res://native/book_motion.gd")
const Turn = preload("res://native/page_turn.gd")
const Card = preload("res://native/card_view.gd")
const Augment = preload("res://native/augment_view.gd")
const TITLES = {"monsters":"モンスター図鑑","equipment":"装備図鑑","cards":"カード図鑑","augments":"オーグメント図鑑"}
var game
var stage: Control
var motion
var turn
var pages: Control
var section: String = ""
var page: int = 0
var selected: int = 0
var filter_value: String = "all"
var sort_value: String = "acquired"
var busy: bool = false
var closing: bool = false
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade = ColorRect.new(); shade.color = Color(0.01,.025,.02,.94); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(shade)
	stage = Control.new(); add_child(stage); stage.size = Vector2(1200,798)
	motion = Motion.new(); motion.size = stage.size; stage.add_child(motion)
	pages = Control.new(); pages.size = stage.size; stage.add_child(pages)
	turn = Turn.new(); turn.size = stage.size; turn.paper = motion.make_textures().paper; stage.add_child(turn); turn.hide()
	turn.finished.connect(func(): busy = false; pages.show())
	var close = game.button(stage,"×",close_book); close.position = Vector2(1154,-7); close.size = Vector2(44,44)
	motion.animation_finished.connect(func():
		busy = false
		if closing:
			game.overlay = null; game.resume_after_dialog(); queue_free()
		else: pages.show())
	resized.connect(fit); fit(); render_pages(); pages.hide(); busy = true; motion.animate(); game.sound("book-open")
func fit() -> void:
	if stage == null: return
	var factor = minf(1,minf((size.x-50)/1200.0,(size.y-24)/1000.0)); stage.scale = Vector2.ONE*factor; stage.position = (size-Vector2(1200,1000)*factor)*.5+Vector2(0,170*factor)
func close_book() -> void:
	if closing: return
	closing = true; busy = true; pages.hide(); turn.hide(); motion.animate(true); game.sound("book-close")
func navigate(next: String = "",next_page: int = 0,next_selected: int = 0) -> void:
	var animate = next != section or next_page != page
	var backward = next == "" or (next == section and next_page < page)
	if next != section: filter_value = "all"
	section = next; page = next_page; selected = next_selected; render_pages()
	if animate and not motion.playing:
		busy = true; pages.hide(); game.sound("book-page"); turn.start(backward)
func page_column(x: float) -> VBoxContainer:
	var col = VBoxContainer.new(); col.position = Vector2(x,64); col.size = Vector2(430,650); col.add_theme_constant_override("separation",6); pages.add_child(col); return col
func paper_button(parent: Node,value: String,callback: Callable,chosen: bool = false,disabled: bool = false) -> Button:
	var b = game.button(parent,value,callback,disabled); b.add_theme_constant_override("outline_size",0); b.custom_minimum_size.y = 39; b.add_theme_font_size_override("font_size",20); b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state_name in ["normal","hover","pressed","focus","disabled"]:
		var box = StyleBoxFlat.new(); box.bg_color = Color("583824") if chosen or state_name in ["hover","pressed","focus"] else Color(.34,.23,.12,.06); box.border_color = Color(.42,.29,.15,.35); box.set_border_width_all(1); box.set_content_margin_all(7); b.add_theme_stylebox_override(state_name,box)
	b.add_theme_color_override("font_color",Color("fff0ce") if chosen else Color("352316")); b.add_theme_color_override("font_hover_color",Color("fff0ce")); b.add_theme_color_override("font_focus_color",Color("fff0ce")); b.add_theme_color_override("font_pressed_color",Color("fff0ce")); return b
func label(parent: Node,value: String,font_size: int = 22) -> Label:
	var l = game.text(parent,value,font_size); l.add_theme_constant_override("outline_size",0); l.add_theme_color_override("font_color",Color("352316")); return l
func render_pages() -> void:
	for c in pages.get_children(): pages.remove_child(c); c.queue_free()
	var left = page_column(100); var right = page_column(670)
	label(left,"目 次" if section == "" else TITLES[section],27).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if section == "":
		var gap = Control.new(); gap.custom_minimum_size.y = 36; left.add_child(gap)
		for id in TITLES:
			var b = paper_button(left,TITLES[id]+"                 0"+str(TITLES.keys().find(id)+1),func(): navigate(id)); b.custom_minimum_size.y = 72
		label(right,"旅の記録",28).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var intro = label(right,"\n\n見つけた魔物や装備、\n手にしたカードと記憶を\n読み返す。\n\n左の目次から\n図鑑を選んでください。",24); intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var entries = game.engine.data.monsters if section == "monsters" else game.engine.data.equipment if section == "equipment" else game.engine.data.cards if section == "cards" else game.engine.data.augments
	if section == "cards":
		var filters = game.row(left); label(filters,"種類",17).custom_minimum_size.x = 50; book_select(filters,["すべて","ターゲット","条件","アクション","スキル"],["all","target","condition","action","skill"].find(filter_value),func(n): filter_value = ["all","target","condition","action","skill"][n]; page = 0; selected = 0; render_pages())
		entries = entries.filter(func(e): return filter_value == "all" or e.kind == filter_value)
	elif section == "equipment":
		var filters = game.row(left); label(filters,"装備",17).custom_minimum_size.x = 50; book_select(filters,["武器","防具"],1 if filter_value == "armor" else 0,func(n): filter_value = "weapon" if n == 0 else "armor"; page = 0; selected = 0; render_pages())
		book_select(filters,["入手順","攻撃力順","防御力順"],["acquired","attack","defense"].find(sort_value),func(n): sort_value = ["acquired","attack","defense"][n]; page = 0; selected = 0; render_pages())
		entries = entries.filter(func(e): return e.slot == ("armor" if filter_value == "armor" else "weapon"))
		var acquired = game.engine.state.profile.equipment
		entries.sort_custom(func(a,b):
			if acquired.has(a.id) != acquired.has(b.id): return acquired.has(a.id)
			return a[sort_value] > b[sort_value] if sort_value != "acquired" else acquired.find(a.id) < acquired.find(b.id))
	elif section == "augments":
		var filters = game.row(left); label(filters,"順序",17).custom_minimum_size.x = 50; book_select(filters,["テーマ順","レアリティ順"],1 if filter_value == "rarity" else 0,func(n): filter_value = "rarity" if n == 1 else "all"; page = 0; selected = 0; render_pages())
		var themes = game.engine.data.themes.map(func(t): return t.id)
		entries = entries.duplicate(); entries.sort_custom(func(a,b):
			var rank_a = ["NORMAL","EPIC","LEGENDARY"].find(a.rarity) if filter_value == "rarity" else themes.find(a.themeId)
			var rank_b = ["NORMAL","EPIC","LEGENDARY"].find(b.rarity) if filter_value == "rarity" else themes.find(b.themeId)
			return game.engine.data.augments.find(a) < game.engine.data.augments.find(b) if rank_a == rank_b else rank_a < rank_b)
	var known = game.engine.state.profile.get(section,[])
	var start = page*10; selected = clampi(selected,start,mini(entries.size()-1,start+9))
	var list = game.scroll(left); list.add_theme_constant_override("separation",3)
	for i in range(start,mini(entries.size(),start+10)):
		var item = entries[i]; var id = item.get("key",item.id); var revealed = section in ["cards","augments"] or known.has(id)
		var b = paper_button(list,(item.name if revealed else "？ 未登録")+("    選択中" if i == selected else ""),func(): navigate(section,page,i),i == selected); b.custom_minimum_size.y = 35; b.add_theme_font_size_override("font_size",19)
		b.set_meta("codex_id",id)
	var paging = game.row(left); paging.alignment = BoxContainer.ALIGNMENT_CENTER
	paper_button(paging,"◀",func(): navigate(section,page-1,(page-1)*10),false,page == 0)
	var page_label = label(paging,"%d / %d" % [page+1,maxi(1,int(ceil(entries.size()/10.0)))],19); page_label.custom_minimum_size.x = 90; page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; page_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	paper_button(paging,"▶",func(): navigate(section,page+1,(page+1)*10),false,start+10 >= entries.size())
	paper_button(left,"目次へ戻る",func(): navigate(),true).alignment = HORIZONTAL_ALIGNMENT_CENTER
	if entries.is_empty(): return
	var item = entries[selected]; var id = item.get("key",item.id)
	if not section in ["cards","augments"] and not known.has(id): label(right,"未登録\n\n旅で見つけると、名前と詳しい情報が記録されます。",24); return
	if section == "augments":
		var art = Augment.new(); art.definition = item; art.description = game.augment_description(item.id); art.stars = game.engine.stars(item.id); art.status = "所持中" if game.engine.state.augments.has(item.id) else "過去に取得" if known.has(item.id) else "未取得"; art.size_flags_vertical = Control.SIZE_EXPAND_FILL; right.add_child(art); return
	right = game.scroll(right)
	right.get_parent().name = "CodexDetailScroll"
	if section == "monsters": monster_art(right,item)
	elif section == "equipment":
		var icon = TextureRect.new(); icon.texture = load("res://assets/art/ui/antique-gold-v1/ability-"+("attack" if item.slot == "weapon" else "defense")+".png"); icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.custom_minimum_size.y = 120; right.add_child(icon)
	elif section == "cards":
		var card = Card.new(); card.definition = item; right.add_child(card); card.custom_minimum_size = Vector2(400,150)
	label(right,item.name,28).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if section in ["monsters","equipment"]:
		var zone = item.get("zone",-1)
		label(right,str(game.engine.data.zones[zone].name) if zone is int and zone >= 0 and zone < game.engine.data.zones.size() else "武器" if item.get("slot","") == "weapon" else "防具",18)
		var stats = GridContainer.new(); stats.columns = 2; stats.add_theme_constant_override("h_separation",45); stats.add_theme_constant_override("v_separation",20); right.add_child(stats)
		for key in ["hp","attack","defense","period"]:
			if item.has(key): label(stats,{"hp":"HP","attack":"攻撃","defense":"防御","period":"行動間隔"}[key]+"  "+str(item[key])+("ターン" if key == "period" else ""),22)
		label(right,"\n基礎能力の記録です。長期滞在の増援は強化されます。" if section == "monsters" else "\n入手した装備の基礎能力。取得記録は周回後も保持します。",18)
	else:
		label(right,{"target":"ターゲット","condition":"条件","action":"アクション","skill":"スキル"}[item.kind]+" · "+("所持中" if game.engine.state.ownedCards.has(id) else "過去に取得／現在未所持" if known.has(id) else "未取得"),18)
		label(right,str(item.get("detail","")),22)
		label(right,"入手："+("旧セーブから引き継ぎ" if id == "action:letter" else "旅の開始時" if game.engine.data.initialCards.has(id) else "宝箱"),18)
func monster_art(parent: Node,item: Dictionary) -> void:
	var boss = ["boss-b20","boss-b10","boss-b1"].find(item.id); var atlas = AtlasTexture.new()
	atlas.atlas = load("res://assets/art/enemies/bosses-v1/atlas-128.png" if boss >= 0 else "res://assets/art/enemies/v2/atlas-64.png")
	var index = game.engine.data.monsters.find(item); atlas.region = Rect2(boss*128,0,128,128) if boss >= 0 else Rect2((index%5)*64,int(index/5)*64,64,64)
	var image = TextureRect.new(); image.texture = atlas; image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; image.custom_minimum_size.y = 145; parent.add_child(image)
func book_select(parent: Node,labels: Array,index: int,callback: Callable) -> OptionButton:
	var select = game.select(parent,labels,index,callback); select.add_theme_font_size_override("font_size",18)
	for state_name in ["normal","hover","pressed","focus"]:
		var face = StyleBoxFlat.new(); face.bg_color = Color("e4bd8d"); face.border_color = Color("987347"); face.set_border_width_all(1); face.set_content_margin_all(5); select.add_theme_stylebox_override(state_name,face)
	for state_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: select.add_theme_color_override(state_name,Color("352316"))
	return select
