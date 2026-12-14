extends Control
const Core = preload("res://native/engine.gd")
const Store = preload("res://native/storage.gd")
const MapView = preload("res://native/map_view.gd")
class FeedbackButton extends Button:
	var fade: Tween
	func _ready() -> void:
		mouse_entered.connect(feedback.bind(false))
		mouse_exited.connect(feedback.bind(false))
		button_down.connect(feedback.bind(true))
		button_up.connect(feedback.bind(false))
	func feedback(down: bool) -> void:
		if fade: fade.kill()
		if disabled:
			self_modulate = Color.WHITE
			return
		var tint = Color(.78,.75,.72) if down else Color(1.16,1.10,1.02) if is_hovered() else Color.WHITE
		fade = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fade.tween_property(self,"self_modulate",tint,.045 if down else .12)

const Placement = preload("res://native/card_placement.gd")
const ReturnZone = preload("res://native/card_return.gd")
const CardView = preload("res://native/card_view.gd")
const TrayView = preload("res://native/tray_view.gd")
const BookScreen = preload("res://native/book_screen.gd")
const AugmentView = preload("res://native/augment_view.gd")
const TabButton = preload("res://native/tab_button.gd")
const EndTransition = preload("res://native/end_transition.gd")
const Subtitle = preload("res://native/subtitle.gd")
const Values = preload("res://native/values.gd")
const ART = "res://assets/art/ui/antique-gold-v1/"
const GOLD = Color("e2c887")
var engine = Core.new()
var store = Store.new()
var settings = Store.settings()
var field_controls: HBoxContainer
var settings_help: Label
const SPEEDS = [1.0,2.0,4.0,0.5]
var root: VBoxContainer
var overlay: Control
var running: bool = false
var animation_paused: bool = false
var overlay_was_running: bool = false
var accumulator: float = 0.0
var tab: int = 0
var kind: String = "skill"
var gear_slot: String = "weapon"
var gear_sort: int = 0
var extension_selected: String = "upgrade:scout"
var title_menu: Control
var selected_row: int = 0
var selected_placed: Dictionary = {}
var selected_card_view: Control
var collapsed: Dictionary = {}
var map_view
var hud: Label
var log_view: RichTextLabel
var log_timeout: Timer
var log_count := -1
var log_held := false
var field_copy = Core.Values.read_json("res://data/field-thoughts.json")
var field_memory: Label
var field_thought: Label
var field_stock: Label
var field_level: Label
var rest_panel: Control
var rest_actions: HBoxContainer
var verify: bool = false
var music: AudioStreamPlayer
var music_scene: String = ""
var will_pending: bool = false
var audio: AudioStreamPlayer
var voices: Array = []
var sound_times: Dictionary = {}
var sound_paths = {}
var pending: Array = []
var forecast: Dictionary = {}
var forecast_input: Dictionary = {}
var category_styles: Dictionary = {}
var forecast_baseline = preload("res://native/forecast_baseline.gd").new()
var forecasting: bool = false
var forecast_label: Label
var forecast_samples: int = 10
var forecast_progress: int = 0
var forecast_selector: OptionButton
var forecast_button: Button
var forecast_values: Array = []
var forecast_deltas: Array = []
var hp_header: Label
var stats_header: Label
var shards_header: Label
var undo: Array = []
var redo: Array = []
var resolving: bool = false
var presentation_preview: bool = false
var preparation_background: TextureRect
var hp_bar: ProgressBar
var display_guard
var touch_controls: bool = false
var exp_bar: ProgressBar
var reward_skills_open: bool = false
func _ready() -> void:
	# Keep the render target at Full HD. Scale the controls independently.
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	size = Vector2(1440,810)
	scale = Vector2.ONE * (4.0/3.0)
	# Rasterize glyphs at the final canvas scale, including custom card text.
	get_viewport().oversampling_override = scale.x
	verify = "--verify" in OS.get_cmdline_user_args()
	if OS.has_feature("web"): verify = verify or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('verify') === '1'"))
	for sound in Values.read_json("res://config/sounds.json"): sound_paths[sound.id] = load(sound.path)
	audio = AudioStreamPlayer.new(); audio.bus = &"SFX"; add_child(audio)
	voices.append(audio)
	for i in 5:
		var voice = AudioStreamPlayer.new(); voice.bus = &"SFX"; add_child(voice); voices.append(voice)
	music = AudioStreamPlayer.new(); add_child(music)
	store.verification = verify
	apply_audio()
	build_theme()
	settings.speed = clampi(int(settings.speed),0,SPEEDS.size()-1)
	touch_controls = DisplayServer.is_touchscreen_available()
	if OS.has_feature("web"): touch_controls = touch_controls or bool(JavaScriptBridge.eval("matchMedia('(any-pointer: coarse)').matches || (new URLSearchParams(location.search).get('verify') === '1' && new URLSearchParams(location.search).get('touch') === '1')"))
	display_guard = preload("res://native/display_guard.gd").new(); display_guard.game = self; add_child(display_guard)
	title_screen()
	print("GODOT_NATIVE_GAME_READY muted=",verify)
	if verify and OS.has_feature("web"):
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('extensions') === '1'")): extension_preview(bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('start') === '1'")))
		elif bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('forecast') === '1'")): forecast_preview(bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('critical') === '1'")),bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('details') === '1'")))
		elif bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('rewards') === '1'")): reward_preview(bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('augment') === '1'")))
		elif bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('equipment') === '1'")): equipment_preview()
		elif bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('tempo') === '1'")): tempo_preview()
		elif bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('effects') === '1'")): effect_preview()
		elif bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('combat') === '1'")): combat_preview()
func apply_audio() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"),verify or bool(settings.muted))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"),linear_to_db(maxf(.0001,settings.get("sfxVolume",30)/300.0)))
	if music != null: music.volume_db = linear_to_db(maxf(.0001,settings.get("musicVolume",5)/100.0)); music.stream_paused = verify or not settings.get("musicEnabled",true)
	if music != null and music.stream != null and not verify and settings.get("musicEnabled",true) and not music.playing: music.play()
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
		skin.set_color("font_color",control,Color.WHITE if settings.contrast else GOLD)
		skin.set_color("font_hover_color",control,Color("fff1cb"))
		if settings.contrast:
			skin.set_color("font_outline_color",control,Color.BLACK)
			skin.set_constant("outline_size",control,2)
	var face = load(ART+"button-gray-dark.svg").get_image()
	face.resize(240,37,Image.INTERPOLATE_LANCZOS)
	var face_texture = ImageTexture.create_from_image(face)
	var ring = StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color.WHITE if settings.contrast else Color("ffe5a1")
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(7)
	for control in ["Button","OptionButton"]:
		skin.set_stylebox("focus",control,ring)
		skin.set_color("font_focus_color",control,Color("fff5d6"))
		skin.set_color("font_pressed_color",control,Color.WHITE)
		for state_name in ["normal","hover","pressed","hover_pressed","disabled"]:
			var box = StyleBoxTexture.new()
			box.texture = face_texture
			for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
				box.set_texture_margin(side,12)
				box.set_content_margin(side,12 if side in [SIDE_LEFT,SIDE_RIGHT] else 6)
			box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			box.modulate_color = Color(1.14,1.14,1.14) if state_name == "hover" else Color(1.25,1.10,.86) if state_name in ["pressed","hover_pressed"] else Color(0.5,0.5,0.5) if state_name == "disabled" else Color.WHITE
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
	var separator = StyleBoxFlat.new(); separator.bg_color = Color("78663d"); separator.content_margin_top = 1; skin.set_stylebox("separator","HSeparator",separator); skin.set_constant("separation","HSeparator",9)
	for state_name in ["scroll","scroll_focus","grabber","grabber_highlight","grabber_pressed"]:
		var box = StyleBoxTexture.new(); var scroll_image = load(ART+("scroll-track.png" if state_name.begins_with("scroll") else "scroll-thumb.png")).get_image(); scroll_image.resize(12,roundi(scroll_image.get_height()*12.0/scroll_image.get_width()),Image.INTERPOLATE_LANCZOS); box.texture = ImageTexture.create_from_image(scroll_image); box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: box.set_texture_margin(side,3); box.set_content_margin(side,3)
		skin.set_stylebox(state_name,"VScrollBar",box)
	for arrow in ["increment","increment_highlight","increment_pressed","decrement","decrement_highlight","decrement_pressed"]:
		var arrow_image = Image.create(1,1,false,Image.FORMAT_RGBA8); skin.set_icon(arrow,"VScrollBar",ImageTexture.create_from_image(arrow_image))
	theme = skin
func clear_screen(inset: int = 16) -> void:
	field_controls = null
	forecast_selector = null; forecast_button = null; forecast_values = []; forecast_deltas = []
	running = false; animation_paused = false; overlay_was_running = false; resolving = false; accumulator = 0.0
	for child in get_children():
		if not voices.has(child) and child != music and child != display_guard: remove_child(child); child.queue_free()
	var background = ColorRect.new(); background.color = Color("07100e"); background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); background.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(background)
	var margin = MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_"+side,inset)
	add_child(margin)
	root = VBoxContainer.new(); root.add_theme_constant_override("separation",10); margin.add_child(root)
	map_view = null; hud = null; log_view = null; forecast_label = null; overlay = null
func text(parent: Node,value: String,font_size: int = 18) -> Label:
	var label = Label.new(); label.text = value; label.add_theme_font_size_override("font_size",font_size); label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; parent.add_child(label); return label
func button(parent: Node,value: String,callback: Callable,disabled: bool = false) -> Button:
	var b = FeedbackButton.new(); b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; b.text = value; b.custom_minimum_size.y = 36; b.disabled = disabled; parent.add_child(b)
	b.pressed.connect(func(): sound(); callback.call())
	b.mouse_entered.connect(func(): if not b.disabled: sound("ui-focus"))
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
	forecast_baseline.reset(); forecast = {}
	presentation_preview = false
	clear_screen(0); play_music("opening")
	var saved = store.restore(); var later = not saved.is_empty() and saved.profile.get("trueEnding",false)
	var aspect = AspectRatioContainer.new(); aspect.ratio = 16.0/9; aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT; aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(aspect)
	var stage = Control.new(); aspect.add_child(stage)
	var background = TextureRect.new(); background.texture = load("res://assets/art/"+("opening-son-journey.png" if later else "opening-awakening.png")); background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); background.mouse_filter = Control.MOUSE_FILTER_IGNORE; stage.add_child(background)
	var shade = ColorRect.new(); shade.color = Color(0.015,.025,.025,.30); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; stage.add_child(shade)
	var logo = TextureRect.new(); logo.texture = load("res://assets/art/"+("logo-segare-journey.png" if later else "logo-mukuro-journey.png")); logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; logo.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT); logo.anchor_left = .45; logo.anchor_right = .96; logo.anchor_top = .17; logo.anchor_bottom = .48; logo.mouse_filter = Control.MOUSE_FILTER_IGNORE; stage.add_child(logo)
	var movie = video_player(stage,"title-segare" if later else "title-mukuro",true); var effect_shader = Shader.new(); effect_shader.code = "shader_type canvas_item; render_mode blend_add; void fragment(){COLOR=texture(TEXTURE,UV)*COLOR;}"; var effect_material = ShaderMaterial.new(); effect_material.shader = effect_shader; movie.material = effect_material
	var menu = VBoxContainer.new(); title_menu = menu; menu.anchor_left = .59; menu.anchor_right = .83; menu.anchor_top = .56; menu.anchor_bottom = .94; menu.add_theme_constant_override("separation",12); stage.add_child(menu)
	var begin = button(menu,"NewGame",func():
		if later: notice("倅の旅路の本編は未実装です。"); return
		var profile = saved.profile if not saved.is_empty() else engine.profile_default()
		if not saved.is_empty() and not saved.phase in ["ending","dead"]: confirm("現在の旅は上書きされます。図鑑と通常エンド・TRUE ENDの達成記録は引き継ぎます。",func(): start_new(profile),"新しい旅を始めますか？","新しい旅を始める")
		else: start_new(profile))
	button(menu,"LoadGame",func(): confirm(("%s ・ Lv.%d ・ 保存された旅の続きから" % ["地上 1F" if saved.phase == "ending" else "B%d" % (31-saved.floor),saved.level]),func(): engine.state = saved; resume_screen(),"保存された旅を再開しますか？","旅を再開する"),saved.is_empty())
	button(menu,"Option",options)
	for b in menu.get_children():
		b.add_theme_font_size_override("font_size",26); b.custom_minimum_size.y = 44
		for state_name in ["normal","hover","pressed","focus","disabled"]:
			var face = StyleBoxFlat.new(); face.bg_color = Color(.07,.09,.09,.50 if state_name == "normal" else .85); face.border_color = Color(.80,.72,.54,.55); face.set_border_width_all(1); face.set_corner_radius_all(2); b.add_theme_stylebox_override(state_name,face)
	if verify:
		button(menu,"検証用：準備画面",verification_prepare).add_theme_font_size_override("font_size",13)
		button(menu,"検証用：忘却の霧",atmosphere_preview).add_theme_font_size_override("font_size",13)
func start_new(profile: Dictionary) -> void:
	presentation_preview = false
	engine.new_game(int(Time.get_unix_time_from_system())%10000000,profile)
	forecast_baseline.reset(); forecast = {}; undo.clear(); redo.clear(); collapsed.clear()
	var lines = engine.data.story.opening[1 if profile.normalClears > 0 else 0]
	var finish_intro = func():
		if profile.normalClears > 0:
			var box = modal("2周目の旅について")
			text(box,"初周クリア時の所持カード・指示枠・複数条件・『または』の解放を引き継ぎます。装備とオーグメントはリセットされます。\n\n2周目の各ボスは固有スキルを使用します。次のフロア情報で発動条件と対処方法を確認できます。",20)
			button(box,"オーグメントを選ぶ",initial_augment)
		else: initial_augment()
	var intro = func(): show_story(lines,finish_intro)
	if settings.get("skipOpening",false): intro.call()
	else: play_film("opening",intro)
func initial_augment() -> void:
	engine.begin(); running = false
	if engine.state.augmentOffer != null: reward_screen(true,func(): engine.state.phase = "prepare"; prepare_screen())
	else: engine.state.phase = "prepare"; prepare_screen()
func resume_screen() -> void:
	forecast_baseline.reset(); forecast = {}
	if engine.state.augmentOffer != null: reward_screen(true,resume_screen)
	elif engine.state.cardOffer != null: reward_screen(false,resume_screen)
	elif engine.state.get("exchangeOffer") != null: prepare_screen(); exchange()
	elif engine.state.phase == "awakening": initial_augment()
	elif engine.state.phase in ["prepare","cleared"]: prepare_screen() if engine.state.phase == "prepare" else clear_floor()
	elif engine.state.phase == "ending": ending()
	elif engine.state.phase == "dead": defeated()
	else: exploration_screen(false)
func save_now() -> void:
	if verify and presentation_preview: return
	if not engine.state.is_empty() and not store.save(engine): notice(store.error)
func field_heading(parent: Control,caption: String) -> Label:
	parent.custom_minimum_size.x = 247
	parent.add_theme_constant_override("separation",5)
	var line = row(parent)
	var title = text(line,caption,18)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color",Color.WHITE)
	return title

func header(field: bool = false) -> void:
	var h = row(root)
	var s = engine.state
	var st = engine.stats()
	var name_label = text(h,engine.data.zones[engine.zone_index()].name+"・"+engine.floor_label(),23); name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if field:
		name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_theme_constant_override("separation",15)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var experience = str(s.experience)+" / "+str(5+s.level*5)
	var xp_column = column(h); xp_column.custom_minimum_size.x = 160
	var xp_parent = xp_column
	if field:
		field_level = field_heading(xp_column,"Lv.%d" % s.level)
		xp_parent = field_level.get_parent()
	stats_header = text(xp_parent,"Lv.%d  %s" % [s.level,experience],18); stats_header.autowrap_mode = TextServer.AUTOWRAP_OFF
	exp_bar = meter(xp_column,s.experience,5+s.level*5,Color("c9aa59"))
	var hp_column = column(h); hp_column.custom_minimum_size.x = 200
	var hp_parent = field_heading(hp_column,"HP").get_parent() if field else hp_column
	hp_header = text(hp_parent,"HP %d / %d" % [s.hp,st.maxHp],18); hp_header.autowrap_mode = TextServer.AUTOWRAP_OFF
	hp_bar = meter(hp_column,s.hp,st.maxHp,Color("a1b88a"))
	if field:
		for label in [name_label,stats_header,hp_header]:
			label.add_theme_color_override("font_color",Color.WHITE)
			label.add_theme_color_override("font_shadow_color",Color.BLACK)
			label.add_theme_constant_override("shadow_offset_y",2)
		var stock = row(h)
		stock.name = "Stock"
		stock.add_theme_constant_override("separation",1)
		var icon = TextureRect.new()
		var atlas = AtlasTexture.new()
		atlas.atlas = map_view.props
		atlas.region = Rect2(0,0,64,64)
		icon.texture = atlas
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.x = 36
		stock.add_child(icon)
		field_stock = text(stock,"",19)
		field_stock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		field_stock.autowrap_mode = TextServer.AUTOWRAP_OFF
		var spacer = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(spacer)
	header_icon(h,"図鑑","M12 6C9 4 5 4 3 5v14c3-1 6-1 9 1 3-2 6-2 9-1V5c-2-1-6-1-9 1Zm0 0v14",codex)
	header_icon(h,"旅の記録","M6 3h12v18H6zM9 7h6M9 11h6M9 15h4",records)
	header_icon(h,"オプション","m9 3 1-1h4l1 3 3 1 3 3-1 3 1 3-3 3-3 1-1 3h-4l-1-3-3-1-3-3 1-3-1-3 3-3 3-1z",options)
	shards_header = text(h,"記憶の欠片 %d" % s.shards,19); shards_header.autowrap_mode = TextServer.AUTOWRAP_OFF
	if not s.augments.is_empty():
		var collection = row(root); collection.add_theme_constant_override("separation",6)
		for id in s.augments:
			var chip = button(collection,"",func(): notice(engine.augments[id].name+"\n"+augment_description(id))); chip.custom_minimum_size = Vector2(49,54); chip.tooltip_text = engine.augments[id].name+"\n"+augment_description(id)
			var icon = small_icon(chip,"../build-themes-v2/"+id+".webp",32); icon.position = Vector2(8,2); icon.size = Vector2(32,32); icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var stars = text(chip,"★".repeat(engine.stars(id))+"☆".repeat(3-engine.stars(id)),11); stars.position = Vector2(4,34); stars.size = Vector2(42,16); stars.autowrap_mode = TextServer.AUTOWRAP_OFF; stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
func floor_summary(parent: Node,engine_view,font_size: int) -> GridContainer:
	var s = engine_view.state
	var b = engine_view.boss_for(s.floor)
	var names = [b.name] if not b.is_empty() else [engine_view.floor_enemy(engine_view.zone_index(),0).name,engine_view.floor_enemy(engine_view.zone_index(),1).name]
	var skill = engine_view.data.bossSkills.get(b.get("id",""),{}) if s.profile.normalClears > 0 else {}
	var grid = GridContainer.new(); grid.columns = 2; grid.name = "FloorSummary"
	grid.add_theme_constant_override("h_separation",10); grid.add_theme_constant_override("v_separation",1)
	parent.add_child(grid)
	var fields = ["次のフロア","異変","出現する魔物","発動スキル","スキル内容"]
	var values = [engine_view.floor_label()+" "+engine_view.data.zones[engine_view.zone_index()].name,"なし" if s.gimmick.id == "none" else s.gimmick.name,"、".join(names),skill.get("name","なし"),skill.get("detail","なし")]
	for i in fields.size():
		var key = text(grid,fields[i],font_size)
		key.autowrap_mode = TextServer.AUTOWRAP_OFF; key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var value = text(grid,values[i],font_size)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.add_theme_color_override("font_color",Color("fff0cf"))
	return grid
func prepare_screen() -> void:
	forecast_baseline.capture(engine.state)
	forecast_values = []; forecast_deltas = []
	selected_placed = {}; selected_card_view = null
	clear_screen(); play_music("boss" if not engine.boss_for(engine.state.floor).is_empty() else "dungeon"); header()

	var section = column(root); section.size_flags_vertical = Control.SIZE_EXPAND_FILL; section.add_theme_constant_override("separation",-3)
	var tabs = row(section); tabs.add_theme_constant_override("separation",5)
	var chosen_tab: Button
	for i in 3:
		var b = TabButton.new(); b.text = ["探索指示","装備／ステータス","拡張機能"][i]; b.frame = theme.get_stylebox("panel","PanelContainer"); b.connected = tab == i; tabs.add_child(b); b.pressed.connect(func(): sound("ui-tab"); tab = i; prepare_screen())
		if tab == i: chosen_tab = b
	var main = PanelContainer.new(); main.size_flags_vertical = Control.SIZE_EXPAND_FILL; section.add_child(main)
	var background = TextureRect.new(); background.texture = load("res://assets/art/ui/preparation-decor-v1/background.webp"); background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); background.mouse_filter = Control.MOUSE_FILTER_IGNORE; main.add_child(background); background.show_behind_parent = true; background.self_modulate = Color(.55,.55,.55)
	var contents = column(main); contents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body = row(contents); body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	connect_tab.call_deferred(main,chosen_tab)
	if tab == 0: orders_screen(body)
	elif tab == 1: equipment_screen(body)
	else: extensions_screen(body)
	contents.add_child(HSeparator.new())
	var footer = row(contents); footer.alignment = BoxContainer.ALIGNMENT_CENTER
	var hint = floor_summary(footer,engine,13); hint.custom_minimum_size.x = 325; hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var prediction_controls = column(footer); prediction_controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER; prediction_controls.add_theme_constant_override("separation",3)
	forecast_button = button(prediction_controls,"探索の予測",show_forecast); forecast_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER; forecast_button.add_theme_font_size_override("font_size",14)
	forecast_selector = select(prediction_controls,["10試行","20試行","30試行"],[10,20,30].find(forecast_samples),change_forecast_samples); forecast_selector.name = "ForecastSamples"; forecast_selector.add_theme_font_size_override("font_size",13)
	forecast_selector.tooltip_text = "試行数を増やすと計算に時間がかかります。各試行は1200ターンまで。"
	var metrics = row(footer); metrics.size_flags_vertical = Control.SIZE_SHRINK_CENTER; metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in 3:
		var metric = column(metrics); metric.size_flags_horizontal = Control.SIZE_EXPAND_FILL; metric.custom_minimum_size.x = 145
		text(metric,[engine.floor_label()+"のClear見込み","想定ターン数（中央値）","回復余力・終了時HP平均"][i],11)
		var value = text(metric,"",17); value.name = "ForecastValue"+str(i); forecast_values.append(value)
		var delta = text(metric,"",10); delta.name = "ForecastDelta"+str(i); forecast_deltas.append(delta)
	refresh_forecast_display()
	var abandon = button(footer,"あきらめる",abandon_dialog); abandon.add_theme_font_size_override("font_size",13); abandon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var start = button(footer,"探索を始める",start_exploration); start.add_theme_font_size_override("font_size",23); start.custom_minimum_size = Vector2(190,46); start.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	save_now()
	if settings.tutorial and not engine.state.get("nativeTutorialShown",false):
		engine.state.nativeTutorialShown = true
		save_now()
		var help = modal("探索指示の準備")
		text(help,"編集する行を選び、カードリストからクリックまたはドラッグしてカードを配置します。\nHP条件カード内の『自分／敵』で、行動する相手とは別にHPの判定対象を選べます。\n予測で装備と指示を確認し、『探索を始める』で自動探索に進みます。",20)
		button(help,"準備を続ける",close_modal)
func refresh_forecast_display() -> void:
	if not forecast.is_empty() and forecast_input != engine.state: forecast = {}
	if overlay != null and is_instance_valid(overlay):
		var details = overlay.find_child("ForecastDetails",true,false)
		if details != null: details.refresh()
	var comparison = forecast_baseline.compare(forecast)
	for i in forecast_values.size():
		if not is_instance_valid(forecast_values[i]): continue
		var value = forecast_values[i]
		value.text = ("計算中 %d/%d" % [forecast_progress,forecast_samples]) if forecasting else [str(forecast.get("chance","—"))+"%",("到達なし" if forecast.get("turns") == null else "約"+str(forecast.turns)) if not forecast.is_empty() else "—",str(forecast.get("reserve","—"))+"%"][i]
		value.modulate = Color("f48473") if not forecasting and ((i == 0 and forecast.get("chance",100) <= 30) or (i == 2 and forecast.get("reserve",100) <= 30)) else GOLD
		var delta = forecast_deltas[i]; delta.visible = not forecasting and not comparison.is_empty()
		if delta.visible:
			delta.text = "準備開始時比 "+comparison[i].text
			delta.modulate = Color("a8d4ad") if comparison[i].direction > 0 else Color("f48473") if comparison[i].direction < 0 else GOLD
func forecast_text() -> String:
	if forecasting: return "予測を計算しています…"
	if forecast.is_empty(): return "指示と装備を整えて予測を確認できます。"
	return "Clear見込み %d%%\n想定ターン %s ／ 回復余力 %d%%" % [forecast.chance,"到達なし" if forecast.turns == null else "約"+str(forecast.turns),forecast.reserve]
func mark_edit() -> void:
	undo.append(engine.state.orders.duplicate(true)); if undo.size() > 30: undo.pop_front()
	redo.clear(); forecast = {}
func rule_sentence(rule: Dictionary) -> String:
	var words = []
	for i in rule.conditions.size():
		var c = rule.conditions[i]; var d = engine.cards["condition:"+c.id]
		var name_text = d.name
		if c.id in ["hp-below","hp-above"]: name_text = ("自分" if c.get("subject",rule.target) == "self" else "敵")+"のHPが"+str(c.value)+("%以下" if c.id == "hp-below" else "%以上")
		elif d.has("param"): name_text = d.name.replace("指定%",str(c.value)+"%").replace("指定距離",str(c.value)+"マス").replace("指定ターン",str(c.value)+"ターン").replace("指定数",str(c.value))
		words.append(("または " if i > 0 and c.get("or",false) else "かつ " if i > 0 else "")+name_text)
	return ("自分" if rule.target == "self" else "敵")+"が、"+("、".join(words)+"のとき、" if not words.is_empty() else "")+engine.cards[rule.effect.kind+":"+rule.effect.id].name
func orders_screen(body: Node) -> void:
	var palette = panel(body); palette.set_script(ReturnZone); palette.returned.connect(return_card); palette.get_parent().custom_minimum_size.x = 270; palette.get_parent().size_flags_horizontal = Control.SIZE_FILL
	text(palette,"カードリスト",21)
	var types = GridContainer.new(); types.columns = 2; palette.add_child(types)
	for k in ["target","condition","action","skill"]:
		var type_button = button(types,{"target":"ターゲット","condition":"条件","action":"アクション","skill":"スキル"}[k],func():
			if not selected_placed.is_empty(): return_card(selected_placed)
			kind = k; prepare_screen()); type_button.custom_minimum_size = Vector2(110,32); type_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		type_button.icon = load(ART+"kind-"+k+".png"); type_button.expand_icon = true; type_button.add_theme_constant_override("icon_max_width",20)
		for state_name in ["normal","pressed","hover","focus"]:
			var surface = category_style(k).duplicate(); surface.modulate_color = Color(1.14,1.14,1.14) if state_name in ["hover","focus"] else Color.WHITE; type_button.add_theme_stylebox_override(state_name,surface)
	palette.add_child(HSeparator.new())
	var list = scroll(palette)
	var placed = engine.state.orders.filter(func(r): return r.effect.kind == "skill").map(func(r): return r.effect.id)
	for key in engine.state.ownedCards:
		var c = engine.cards[key]
		if c.kind != kind: continue
		var used = kind == "skill" and placed.has(c.id)
		var card = card_control(list,c)
		card.unavailable = used; card.drag_enabled = true
		card.chosen.connect(func():
			if not selected_placed.is_empty(): return_card(selected_placed)
			else: apply_card(c))
		card.lifted.connect(func(): sound("card-lift"))
	var commands = panel(body)
	var toolbar = row(commands)
	text(toolbar,"探索指示 %d / %d" % [engine.active_orders(),2+engine.state.levels.commandSlots],21).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(toolbar,"プリセット登録",presets)
	button(toolbar,"前に戻す",func(): redo.append(engine.state.orders.duplicate(true)); engine.state.orders = undo.pop_back(); forecast = {}; prepare_screen(),undo.is_empty())
	button(toolbar,"次に進む",func(): undo.append(engine.state.orders.duplicate(true)); engine.state.orders = redo.pop_back(); forecast = {}; prepare_screen(),redo.is_empty())
	button(toolbar,"行追加",func(): mark_edit(); engine.add_rule(); prepare_screen(),engine.active_orders() >= 2+engine.state.levels.commandSlots)
	button(toolbar,"一括折りたたみ",func(): fold_all(true))
	button(toolbar,"一括展開",func(): fold_all(false))
	for control in toolbar.get_children():
		if control is Button: control.add_theme_font_size_override("font_size",12); control.custom_minimum_size.y = 28
	var rows = scroll(commands)
	for i in engine.state.orders.size():
		var rule = engine.state.orders[i]
		var box = column(rows); box.name = "PreparationRule"+str(i)
		var control = row(box)
		button(control,"無効" if rule.get("disabled",false) else "有効",func(): var r = rule.duplicate(true); r.disabled = not rule.get("disabled",false); edit_rule(i,r))
		button(control,"▶ 展開" if collapsed.get(i,false) else "▼ 折りたたむ",func(): collapsed[i] = not collapsed.get(i,false); prepare_screen()).custom_minimum_size = Vector2(125,30)
		live_theme_plaque(control,rule)
		var summary = button(control,"優先度 %d  %s" % [i+1,rule_sentence(rule)],func(): selected_row = i); summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL; summary.custom_minimum_size.x = 160; summary.alignment = HORIZONTAL_ALIGNMENT_LEFT; summary.add_theme_font_size_override("font_size",14); summary.clip_text = true
		style_summary(summary); summary.name = "RuleSummary"+str(i)
		if touch_controls: button(control,"⋯",func(): rule_menu(i)).tooltip_text = "行の移動・削除"
		summary.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT: rule_menu(i))
		if not collapsed.get(i,false): rule_editor(box,i,rule)
	rows.add_child(HSeparator.new())
	text(rows,"固定指示",21)
	fixed_orders(rows)
func apply_card(card: Dictionary) -> void:
	if engine.state.orders.is_empty(): engine.add_rule()
	var index = clampi(selected_row,0,engine.state.orders.size()-1)
	var destination = {"row":index,"slot":"target" if card.kind == "target" else "condition" if card.kind == "condition" else "effect","index":engine.state.orders[index].conditions.size()}
	place_card({"origin":"palette","card":card.key},destination)
func place_card(source: Dictionary,destination: Dictionary) -> void:
	var before = engine.state.orders.duplicate(true)
	if Placement.place(engine,source,destination):
		undo.append(before); if undo.size() > 30: undo.pop_front()
		redo.clear(); forecast = {}; sound("card-seat"); prepare_screen()
	else: sound("card-reject"); notice("このカードは配置できません。所持カード・条件の重複・指示枠・同じスキルの配置を確認してください。")
func return_card(source: Dictionary) -> void:
	var before = engine.state.orders.duplicate(true)
	if Placement.remove(engine,source): undo.append(before); redo.clear(); forecast = {}; sound("card-seat"); prepare_screen()
func select_placed(card: Control,source: Dictionary) -> void:
	if is_instance_valid(selected_card_view): selected_card_view.selected = false; selected_card_view.queue_redraw()
	selected_placed = source; selected_row = source.row; selected_card_view = card; card.selected = true; card.queue_redraw()
func configure_placed(card: Control,index: int,slot: String,condition_index: int = 0) -> void:
	var source = {"origin":"slot","row":index,"slot":slot,"index":condition_index}
	card.drag_source = source
	if slot == "condition":
		var condition = engine.state.orders[index].conditions[condition_index]
		if condition.id in ["hp-below","hp-above"]: card.drag_caption = ("自分" if condition.get("subject","self") == "self" else "敵")+" HP "+str(condition.value)+card.definition.unit
		elif card.definition.has("param"): card.drag_caption = card.definition.name.split("指定")[0]+str(condition.value)+card.definition.unit
	card.drag_enabled = true; card.drop_enabled = true
	card.accepts_card = func(data): return Placement.place(engine,data,source,true)
	card.chosen.connect(func():
		select_placed(card,source)
		if touch_controls: placed_touch_menu(card,source))
	card.lifted.connect(func(): sound("card-lift"))
	card.card_dropped.connect(func(data): place_card(data,source))
	if slot == "condition": forward_alternate(card,card)
func toggle_condition_join(row_index: int,condition_index: int) -> void:
	var rule = engine.state.orders[row_index]
	if condition_index <= 0 or not engine.state.extensions.unlocked.has("condition-or"): return
	var edited = rule.duplicate(true); edited.conditions[condition_index]["or"] = not edited.conditions[condition_index].get("or",false); edit_rule(row_index,edited)
func placed_touch_menu(card: Control,source: Dictionary) -> void:
	var menu = PopupMenu.new(); menu.theme = theme; menu.name = "PlacedCardMenu"; add_child(menu)
	menu.add_item("カードリストへ戻す",0)
	if source.slot == "condition" and source.index > 0 and engine.state.extensions.unlocked.has("condition-or"):
		var alternative = engine.state.orders[source.row].conditions[source.index].get("or",false)
		menu.add_item("かつ に切り替える" if alternative else "または に切り替える",1)
	menu.id_pressed.connect(func(id):
		if id == 0: return_card(source)
		elif id == 1: toggle_condition_join(source.row,source.index))
	menu.popup_hide.connect(menu.queue_free); menu.position = Vector2i(card.get_global_rect().position+Vector2(0,card.get_global_rect().size.y)); menu.popup()
func forward_alternate(node: Node,card: Control) -> void:
	for child in node.get_children():
		if child is LineEdit: child.context_menu_enabled = false
		if child is Control:
			child.gui_input.connect(func(event):
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT: card.alternate.emit(); child.accept_event())
		forward_alternate(child,card)
func rule_editor(parent: Node,index: int,rule: Dictionary) -> void:
	var visual = TrayView.new(); visual.priority = index+1; visual.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; parent.add_child(visual)
	var card_width = minf(194,(self.size.x-495+8*(rule.conditions.size()+3))/(rule.conditions.size()+2))
	var destination = func(data):
		var kind = str(data.card).split(":")[0]
		return {"row":index,"slot":"target" if kind == "target" else "condition" if kind == "condition" else "effect","index":rule.conditions.size()}
	visual.accepts_card = func(data): return Placement.place(engine,data,destination.call(data),true)
	visual.card_dropped.connect(func(data): place_card(data,destination.call(data)))
	visual.row_dropped.connect(func(from):
		var before = engine.state.orders.duplicate(true)
		if Placement.move_row(engine,from,index): undo.append(before); redo.clear(); forecast = {}; prepare_screen())
	var padding = Control.new(); padding.custom_minimum_size.x = 55; visual.add_child(padding)
	var target_card = card_control(visual,engine.cards["target:"+rule.target]); target_card.custom_minimum_size.x = card_width; configure_placed(target_card,index,"target")
	for ci in rule.conditions.size():
		var condition = rule.conditions[ci]
		var card = card_control(visual,engine.cards["condition:"+condition.id]); card.custom_minimum_size.x = card_width
		card.alternative = ci > 0 and condition.get("or",false)
		if card.definition.has("param"): inline_condition(card,index,ci,rule)
		configure_placed(card,index,"condition",ci)
		card.alternate.connect(func(): toggle_condition_join(index,ci))
	var effect_card = card_control(visual,engine.cards[rule.effect.kind+":"+rule.effect.id]); effect_card.custom_minimum_size.x = card_width; configure_placed(effect_card,index,"effect")
	var end_padding = Control.new(); end_padding.custom_minimum_size.x = 40; visual.add_child(end_padding)
func edit_rule(index: int,rule: Dictionary) -> void:
	if engine.valid_rule(rule): mark_edit(); engine.set_rule(index,rule)
	prepare_screen()
func equipment_screen(body: Node,read_only: bool = false) -> void:
	var equipment = panel(body)
	var view = preload("res://native/equipment_view.gd").new(); view.game = self; view.read_only = read_only; view.slot = gear_slot; view.sort_mode = gear_sort; equipment.add_child(view)
	view.equipment_changed.connect(func(): forecast = {}; prepare_screen())
	var augments = panel(body); augments.get_parent().custom_minimum_size.x = 300; text(augments,"所持オーグメント",22); var entries = scroll(augments)
	if engine.state.augments.is_empty(): text(entries,"まだ所持していません。",16)
	for id in engine.state.augments: augment_chip(entries,id)
func extensions_screen(body: Node) -> void:
	var view = preload("res://native/extension_view.gd").new(); view.game = self; view.selected_key = extension_selected; body.add_child(view)
	view.purchased.connect(func(): forecast = {}; prepare_screen())
	view.exchange_requested.connect(exchange)
func selection_tree(parent: Node,titles: Array,tail_widths: Array) -> Tree:
	var tree = Tree.new(); tree.columns = titles.size(); tree.hide_root = true; tree.column_titles_visible = true; tree.select_mode = Tree.SELECT_ROW; tree.size_flags_vertical = Control.SIZE_EXPAND_FILL; tree.custom_minimum_size.y = 140; parent.add_child(tree)
	for index in titles.size(): tree.set_column_title(index,titles[index])
	for index in tail_widths.size():
		var column = titles.size()-tail_widths.size()+index; tree.set_column_expand(column,false); tree.set_column_custom_minimum_width(column,tail_widths[index])
	tree.add_theme_font_size_override("font_size",15); tree.add_theme_stylebox_override("panel",StyleBoxEmpty.new()); tree.add_theme_color_override("font_color",GOLD); tree.add_theme_color_override("font_selected_color",Color("fff0c2"))
	var selected = StyleBoxFlat.new(); selected.bg_color = Color("273531"); selected.border_color = GOLD; selected.set_border_width_all(1)
	tree.add_theme_stylebox_override("selected",selected); tree.add_theme_stylebox_override("selected_focus",selected)
	return tree
func augment_description(id: String) -> String:
	return engine.data.augmentDescriptions[id][engine.stars(id)]
func reward_screen(augment: bool,after: Callable) -> void:
	preload("res://native/reward_view.gd").build(self,augment,after)
func reward_preview(augment: bool = false) -> void:
	if not verify: return
	presentation_preview = true; engine.new_game(808); engine.state.augmentStarted = true
	for c in engine.data.cards:
		if c.kind == "skill": engine.grant_card(c.key)
	if augment:
		engine.state.augmentOffer = {"source":"start","choices":["map-reader","leech","ripen"]}
		reward_skills_open = true
	else:
		engine.state.phase = "explore"; engine.state.augments = engine.augments.keys()
		var choices = engine.data.cards.filter(func(c): return c.kind == "action" and c.key != "action:letter" and not engine.data.initialCards.has(c.key)).slice(0,8).map(func(c): return c.key)
		engine.state.cardOffer = {"categories":{"action":choices.duplicate()},"selectedKind":"action","choices":choices,"remaining":1}
	reward_screen(augment,func(): reward_preview(augment))
func start_exploration() -> void:
	if forecast.get("chance",100) <= 30 or forecast.get("reserve",100) <= 30:
		confirm("クリア見込みまたは回復余力が30%以下です。装備の更新と探索指示の更新を確認してください。探索を始めますか？",func(): engine.begin(); exploration_screen(true))
	else: engine.begin(); exploration_screen(true)
func exploration_screen(auto: bool = true) -> void:
	clear_screen(); play_music(exploration_music())
	map_view = MapView.new(); map_view.engine = engine; map_view.zoom = settings.zoom; map_view.brightness = settings.get("brightness",50); map_view.minimap_size = settings.get("minimap","medium"); map_view.shake_enabled = settings.get("shake",true); map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(map_view); move_child(map_view,root.get_parent().get_index())
	map_view.hit_fired.connect(func(event):
		if event.hero and not event.trap: sound("hurt"))
	header(true)
	if engine.state.gimmick.id != "none":
		var alert = text(root,"異変："+engine.state.gimmick.name,17)
		alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var space = Control.new(); space.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(space)
	log_count = -1
	log_held = false
	log_view = RichTextLabel.new()
	log_view.name = "FieldLog"
	log_view.size_flags_horizontal = Control.SIZE_SHRINK_END
	log_view.custom_minimum_size = Vector2(690,84)
	log_view.add_theme_font_size_override("normal_font_size",17)
	log_view.add_theme_constant_override("line_separation",3)
	log_view.add_theme_color_override("font_shadow_color",Color.BLACK)
	log_view.get_v_scroll_bar().modulate.a = 0
	root.add_child(log_view)
	log_timeout = Timer.new()
	log_timeout.one_shot = true
	log_timeout.wait_time = 5
	log_view.add_child(log_timeout)
	log_timeout.timeout.connect(func(): if not log_held: log_view.modulate.a = 0)
	log_view.mouse_entered.connect(func(): hold_field_log(true))
	log_view.mouse_exited.connect(func(): hold_field_log(false))
	log_view.gui_input.connect(func(event):
		if event is InputEventScreenTouch: hold_field_log(event.pressed))
	var footer = row(root)
	footer.add_theme_constant_override("separation",16)
	var words = column(footer)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",3)
	field_memory = text(words,"",17)
	field_memory.add_theme_color_override("font_color",Color("e0d5bd"))
	field_thought = text(words,"",19)
	field_thought.add_theme_color_override("font_color",Color.WHITE)
	hud = text(footer,"",16)
	hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for label in [field_memory,field_thought,hud]:
		label.add_theme_color_override("font_shadow_color",Color.BLACK)
		label.add_theme_constant_override("shadow_offset_y",2)
	hud.add_theme_color_override("font_color",Color.WHITE)
	var controls = row(footer)
	controls.add_theme_constant_override("separation",3)
	controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	field_controls = controls
	for speed in [3,0,1,2]:
		var rate = button(controls,str(SPEEDS[speed]).trim_suffix(".0")+"×",func():
			settings.speed = speed; persist_settings(); refresh_field_controls())
		rate.name = "Rate%d" % speed
		rate.custom_minimum_size = Vector2(55,40)
		rate.toggle_mode = true
		rate.add_theme_color_override("font_pressed_color",Color("fff2b5"))
	button(controls,"",toggle_pause).name = "Pause"
	create_rest_panel()
	button(controls,"あきらめる",abandon_dialog).name = "Abandon"
	for b in controls.get_children(): b.add_theme_font_size_override("font_size",16)
	running = auto; animation_paused = not auto; update_exploration()
func hold_field_log(held: bool) -> void:
	log_held = held
	log_view.modulate.a = 1
	if held: log_timeout.stop()
	else: log_timeout.start()

func create_rest_panel() -> void:
	rest_panel = CenterContainer.new()
	rest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rest_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rest_panel)
	var panel_bg = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color("161a1cef")
	style.border_color = Color("90774c")
	style.set_border_width_all(1)
	style.set_content_margin_all(20)
	panel_bg.add_theme_stylebox_override("panel",style)
	rest_panel.add_child(panel_bg)
	var body = column(panel_bg)
	text(body,"ひとやすみ",24).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text(body,"少し骨を休めよう。下の「探索を再開」で旅を続けられます。",17).autowrap_mode = TextServer.AUTOWRAP_OFF
	rest_actions = row(body)
	rest_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	button(rest_actions,"",drink_potion).name = "Potion"
	button(rest_actions,"1ターン",single_turn).name = "Step"
	button(rest_actions,"探索指示",orders_dialog)

func abandon_dialog() -> void:
	confirm("現在の旅を終えB25から再出発します。2周目では初周クリア時のカードと指示の拡張を復元します。",func(): start_new(engine.state.profile),"旅をあきらめますか？","B25から再出発")
func toggle_pause() -> void:
	if resolving: return
	running = not running; animation_paused = not running
	refresh_field_controls()
func drink_potion() -> void:
	if resolving or not engine.use_potion(not running): return
	sound(engine.events.pop_back().id); update_exploration(); save_now()
func refresh_field_controls() -> void:
	if not is_instance_valid(field_controls): return
	var s = engine.state
	for i in SPEEDS.size():
		var b = field_controls.get_node("Rate%d" % i)
		b.set_pressed_no_signal(i == int(settings.speed))
		b.modulate = Color(1.4,1.4,1.4) if b.button_pressed else Color.WHITE
		b.text = str(SPEEDS[i]).trim_suffix(".0")+"×"
	var pause = field_controls.get_node("Pause")
	pause.text = "ひとやすみ" if running else "探索を再開"
	rest_panel.visible = not running and not resolving and overlay == null and s.phase == "explore"
	rest_actions.get_node("Step").disabled = resolving
	for key in ["Pause","Abandon"]: field_controls.get_node(key).disabled = resolving
	var potion = rest_actions.get_node("Potion")
	potion.visible = s.potionStock > 0
	potion.text = "回復ポーション（%d）" % s.potionStock
	potion.disabled = running or resolving or s.potionStock <= 0 or s.hp >= engine.max_hp() or s.hp <= 0
	potion.tooltip_text = "休止中にHPを10回復します"
func update_exploration() -> void:
	refresh_field_controls()
	if is_instance_valid(field_level): field_level.text = "Lv.%d" % engine.state.level
	if is_instance_valid(stats_header): stats_header.text = "%d / %d" % [engine.state.experience,5+engine.state.level*5]
	if is_instance_valid(hp_header): hp_header.text = "%d / %d" % [engine.state.hp,engine.max_hp()]
	if is_instance_valid(hp_bar): hp_bar.max_value = engine.max_hp(); hp_bar.value = engine.state.hp
	if is_instance_valid(exp_bar): exp_bar.max_value = 5+engine.state.level*5; exp_bar.value = engine.state.experience
	if is_instance_valid(shards_header): shards_header.text = "記憶の欠片 %d" % engine.state.shards
	if hud != null:
		var st = engine.stats()
		var s = engine.state
		hud.text = "ATK %s   DEF %s   視界範囲 %dマス   TURN %03d" % [str(st.attack).trim_suffix(".0"),str(st.defense).trim_suffix(".0"),engine.radius(),s.turn]
		field_stock.text = str(s.potionStock)
		field_stock.get_parent().visible = s.potionStock > 0
		field_memory.text = str(s.memories.back()) if not s.memories.is_empty() else field_copy.opening[1 if s.profile.normalClears > 0 else 0]
		var intent = str(s.get("intent","")).replace("階段は封印中。門番","階段は封印中。中ボス")
		field_thought.text = "▶ "+str(field_copy.lines.get(intent,field_copy.lines[""]))
	if log_view != null and log_count != engine.state.logs.size():
		log_count = engine.state.logs.size()
		log_view.clear()
		for entry in engine.state.logs.slice(0,100):
			log_view.push_color(Color({"good":"d2e6bc","bad":"f0b4a7","story":"f1dfbd"}.get(entry.type,"ffffff")))
			log_view.add_text(entry.text+"\n")
			log_view.pop()
		log_view.scroll_to_line(0)
		hold_field_log(log_held)
func _process(delta: float) -> void:
	if display_guard != null: display_guard.update_layout()
	if is_instance_valid(map_view): map_view.pause_effects = animation_paused or overlay != null or (display_guard != null and display_guard.blocked)
	if display_guard != null and display_guard.blocked: return
	if not running or resolving or engine.state.is_empty() or engine.state.phase != "explore" or overlay != null: return
	accumulator += delta
	var interval = MapView.Presentation.turn_seconds(SPEEDS[int(settings.speed)])
	if accumulator >= interval:
		accumulator = 0.0; take_turn()
func take_turn() -> void:
	if display_guard != null and display_guard.blocked: return
	if engine.state.phase != "explore" or resolving: return
	var before_roster = engine.state.enemies.duplicate()
	var before_effect_actors = engine.state.enemies.map(func(actor): return {"actor":actor,"x":actor.x,"y":actor.y})
	var before_position = Vector2(engine.state.player.x,engine.state.player.y)
	engine.tick(); play_music(exploration_music())
	if map_view != null:
		map_view.speed = SPEEDS[int(settings.speed)]; map_view.move_duration = MapView.Presentation.move_seconds(map_view.speed); map_view.begin_motion(before_position)
	var hold = .78 if engine.state.phase == "dead" else maxf(map_view.move_duration,.3) if not running and map_view != null else 0.0
	var visual_hits = engine.state.damageEvents.duplicate()
	var visual_casts = []
	for detail in engine.events:
		if detail.kind == "sound":
			if detail.id != "hurt": sound(detail.id)
		elif detail.kind == "damage" and detail.get("impact","") == "trap": visual_hits.append(detail)
		elif detail.kind in ["skill","boss-skill","boss-charge","trap"] and map_view != null:
			if detail.kind == "skill": visual_casts.append(detail)
			else: map_view.add_effect(detail)
		elif detail.kind == "will": will_pending = true
		elif detail.kind == "story" and detail.get("text","") != "": pending.append(detail.text)
	engine.events.clear()
	if map_view != null:
		map_view.attack_duration = MapView.Character.attack_seconds(map_view.hero_definition,map_view.speed)
		map_view.receive_damage(visual_hits,before_roster)
		var boss_notices = engine.state.logs.filter(func(entry): return entry.turn == engine.state.turn and ("boss-warning" in entry.type or "boss-skill" in entry.type or "boss-cancel" in entry.type))
		boss_notices.reverse()
		for entry in boss_notices: map_view.notices.push(entry.text)
		for cast in visual_casts: map_view.add_skill_effect(cast,before_effect_actors)
		if not running or engine.state.phase != "explore" or engine.state.augmentOffer != null or engine.state.cardOffer != null or will_pending or not pending.is_empty():
			hold = maxf(hold,map_view.effects_remaining())
		if engine.state.phase == "dead": hold = maxf(hold,map_view.mark_hero_death())
		if engine.state.phase == "cleared": hold = maxf(hold,map_view.feedback_remaining())
	update_exploration()
	if hold > 0:
		resolving = true; refresh_field_controls()
		var screen = map_view
		var until = screen.elapsed+hold
		while is_instance_valid(screen) and map_view == screen and screen.elapsed < until: await get_tree().process_frame
		if map_view != screen: return
		resolving = false; refresh_field_controls()
	if engine.state.phase == "dead": save_now(); defeated(); return
	if engine.state.augmentOffer != null:
		save_now(); reward_screen(true,func(): exploration_screen(true)); return
	if engine.state.cardOffer != null:
		save_now(); reward_screen(false,func(): exploration_screen(true)); return
	if engine.state.phase == "cleared": save_now(); clear_floor(); return
	if will_pending:
		will_pending = false; running = false; letter_document(func(): exploration_screen(true)); return
	if not pending.is_empty():
		var lines = pending.duplicate(); pending.clear(); running = false
		show_story(lines,func(): exploration_screen(true))
	if engine.state.steps%20 == 0: save_now()
func clear_floor() -> void:
	exploration_screen(false); var box = modal(engine.floor_label()+" Clear"); overlay.color.a = .48; box.get_child(0).get_child(1).hide()
	text(box,"この階を踏破しました。",23)
	var copy = Core.new(); copy.state = engine.state.duplicate(true); copy.ascend()
	if copy.state.phase == "ending": text(box,"地上への道が開かれた。",23)
	else:
		floor_summary(box,copy,18)
	button(box,"地上へ" if engine.state.floor == 30 else "次の階の準備へ",func():
		engine.ascend(); forecast = {}; save_now()
		if engine.state.phase == "ending": ending()
		else: prepare_screen())
func defeated() -> void:
	exploration_screen(false); play_music(""); var box = modal("旅はここで途絶えた"); box.get_child(0).get_child(1).hide()
	text(box,"初周クリア時に保存したカードと指示の拡張は、2周目の再出発時に復元されます。" if engine.state.profile.normalClears > 0 else "記憶を頼りに、もう一度地上を目指す。",21)
	var choices = row(box); button(choices,"B25から再出発",func(): start_new(engine.state.profile)); button(choices,"タイトルへ",title_screen)
func ending() -> void:
	var id = engine.state.get("runEnding","first"); play_music("opening" if id == "will" else "ending")
	show_story(engine.data.story.ending[id],func():
		clear_screen(); var plate = TextureRect.new(); plate.texture = load("res://assets/art/ending/"+("true-end-will-at-dawn.png" if id == "will" else "normal-end-son-strike-v6.webp")); plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); plate.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(plate); move_child(plate,root.get_parent().get_index())
		var box = modal("TRUE END" if id == "will" else "旅の終わり"); box.get_child(0).get_child(1).hide()
		if id == "first": text(box,engine.data.story.willUnlock,20)
		text(box,"踏破した旅の記録  %dターン" % engine.state.turn,17)
		var controls = row(box)
		if id != "will": button(controls,"新しい旅へ",func(): start_new(engine.state.profile))
		button(controls,"タイトルへ",func():
			save_now(); title_screen()
			if id == "will":
				title_menu.hide(); var transition = EndTransition.new(); transition.game = self; add_child(transition)))
func setup_reading_input(area: Button) -> void:
	for state_name in ["normal","hover","pressed","focus","hover_pressed"]:
		area.add_theme_stylebox_override(state_name,StyleBoxEmpty.new())
	area.grab_focus()
func show_story(lines,after: Callable,index: int = 0) -> void:
	if not lines is Array: lines = [str(lines)]
	if index >= lines.size(): after.call(); return
	var ending_scene = not engine.state.is_empty() and engine.state.phase == "ending"
	if not ending_scene and is_instance_valid(map_view):
		var box = modal("記憶の断片"); text(box,str(lines[index]),22); button(box,"続ける",func(): close_modal(); show_story(lines,after,index+1)); return
	clear_screen()
	var background_path = "ending/normal-end-son-strike-v6.webp" if ending_scene and engine.state.get("runEnding","") == "first" else "ending/true-end-will-at-dawn.png" if ending_scene and engine.state.get("runEnding","") == "will" and index >= 3 else "ending/true-end-collapse.png" if ending_scene else "opening-awakening.png"
	var plate = TextureRect.new(); plate.texture = load("res://assets/art/"+background_path); plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); plate.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(plate); move_child(plate,root.get_parent().get_index())
	var shade = ColorRect.new(); shade.color = Color(0,0,0,.45); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(shade)
	var advance = Button.new(); advance.flat = true; advance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(advance)
	setup_reading_input(advance)
	var subtitle = Subtitle.new(); subtitle.full_text = str(lines[index]); subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; subtitle.add_theme_font_size_override("font_size",26); subtitle.add_theme_color_override("font_color",Color("eee3cc")); subtitle.add_theme_color_override("font_shadow_color",Color.BLACK); subtitle.add_theme_constant_override("shadow_offset_x",2); subtitle.add_theme_constant_override("shadow_offset_y",2); subtitle.anchor_left = .08; subtitle.anchor_right = .92; subtitle.anchor_top = .75 if ending_scene else .38; subtitle.anchor_bottom = .94 if ending_scene else .65; add_child(subtitle)
	advance.pressed.connect(func():
		if not subtitle.is_complete(): subtitle.finish()
		else: show_story(lines,after,index+1))
	var hint = text(self,"クリック・タップ・Enterで進む",13)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -34; hint.offset_bottom = -8
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

func modal(title_text: String) -> VBoxContainer:
	if overlay == null: overlay_was_running = running
	running = false; animation_paused = true
	if overlay != null: remove_child(overlay); overlay.queue_free()
	overlay = ColorRect.new(); overlay.color = Color(0,0,0,.84); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(overlay)
	var center = CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.add_child(center)
	var frame = PanelContainer.new(); frame.custom_minimum_size = Vector2(minf(860,self.size.x-64),0); center.add_child(frame)
	var dark = ColorRect.new(); dark.color = Color(.025,.04,.035,.96); dark.mouse_filter = Control.MOUSE_FILTER_IGNORE; frame.add_child(dark)
	var box = column(frame); var head = row(box); text(head,title_text,27).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(head,"×",close_modal).custom_minimum_size = Vector2(42,42)
	return box
func close_modal() -> void:
	if overlay is BookScreen: overlay.close_book(); return
	if overlay != null: remove_child(overlay); overlay.queue_free(); overlay = null; resume_after_dialog()
func notice(message: String) -> void:
	var box = modal("お知らせ"); text(box,message,22); button(box,"閉じる",close_modal)
func confirm(message: String,action: Callable,title: String = "確認",accept: String = "進む") -> void:
	var box = modal(title)
	box.get_parent().custom_minimum_size.x = minf(620,size.x-64)
	box.add_theme_constant_override("separation",16)
	text(box,message,18)
	var choices = row(box)
	var cancel = button(choices,"キャンセル",close_modal)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(choices,accept,func(): close_modal(); action.call()).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.grab_focus()
	overlay.set_meta("cancelable",true)
func options(category: int = 0) -> void:
	var box = modal("オプション"); overlay.set_meta("cancelable",true); box.get_parent().custom_minimum_size = Vector2(minf(1040,self.size.x-50),minf(570,self.size.y-50))
	var content = row(box); content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var nav = column(content); nav.custom_minimum_size.x = 190
	for i in 5: button(nav,["画面","音声","遊び方","セーブ","終了"][i],func(): options(i)).alignment = HORIZONTAL_ALIGNMENT_LEFT
	button(nav,"デバッグモード",debug_tools).alignment = HORIZONTAL_ALIGNMENT_LEFT
	var settings_panel = panel(content); text(settings_panel,["画面","音声","遊び方","セーブ","終了"][category],20)
	if category == 0:
		settings_slider(settings_panel,"探索画面の明るさ","brightness",0,100,5)
		var zoom = settings_row(settings_panel,"カメラのズーム"); select(zoom,["80%","90%","100%（標準）","110%","120%"],[.8,.9,1.0,1.1,1.2].find(float(settings.zoom)),func(n): settings.zoom = [.8,.9,1.0,1.1,1.2][n]; persist_settings(); if map_view != null: map_view.zoom = settings.zoom)
		var minimap = settings_row(settings_panel,"ミニマップの大きさ"); select(minimap,["小","中（標準）","大"],["small","medium","large"].find(settings.get("minimap","medium")),func(n): settings.minimap = ["small","medium","large"][n]; persist_settings(); update_map_settings())
		settings_check(settings_panel,"戦闘時に画面を揺らす","shake")
		settings_check(settings_panel,"メニューの高コントラスト","contrast")
		settings_check(settings_panel,"オープニング映像を自動スキップ","skipOpening")
		button(settings_row(settings_panel,"全画面表示"),"横向きで全画面表示",func(): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN))
	elif category == 1:
		settings_check(settings_panel,"BGM","musicEnabled"); settings_slider(settings_panel,"BGMの音量","musicVolume",0,100,1)
		var mute = CheckBox.new(); mute.button_pressed = not settings.muted
		settings_row(settings_panel,"効果音").add_child(mute)
		mute.toggled.connect(func(v): settings.muted = not v; apply_audio(); persist_settings())
		settings_slider(settings_panel,"効果音の音量","sfxVolume",0,100,1)
	elif category == 2:
		settings_check(settings_panel,"チュートリアルを表示","tutorial")
		if not engine.state.is_empty():
			button(settings_row(settings_panel,"この旅の状態"),"確認する",func(): close_modal(); status_dialog())
			button(settings_row(settings_panel,"探索指示"),"開く",func(): close_modal(); orders_dialog())
		button(settings_panel,"遊び方",func(): notice("カードを組み合わせて探索指示を作ります。優先度の高い行から条件を確認し、実行できる行動を選びます。\nHP条件の『自分／敵』はHPの判定対象です。\n準備では装備・指示を整え、探索の予測を確認して進みましょう。"))
	elif category == 3:
		text(settings_panel,"セーブ方式    自動セーブ",18)
		if not engine.state.is_empty(): button(settings_panel,"今すぐ保存",func(): save_now(); notice("現在の旅を保存しました。"))
		else: text(settings_panel,"旅の途中で利用できます。",16)
		button(settings_panel,"保存データの出力／読み込み",save_dialog)
	else:
		if engine.state.is_empty(): text(settings_panel,"旅の途中で利用できます。",16)
		else: button(settings_panel,"タイトルへ戻る",func(): save_now(); title_screen())
	var footer = row(box)
	settings_help = text(footer,["探索画面の明るさを調整します。50%が標準です。","BGMと効果音は個別に調整できます。","準備画面の案内を表示するか選べます。","旅の途中で自動的に保存されます。","旅を保存してタイトルへ戻ります。"][category],14)
	settings_help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if category < 3: button(footer,"このカテゴリを初期化",func(): reset_settings(category); options(category))
	button(footer,"戻る",close_modal)
func settings_row(parent: Node,title_text: String) -> HBoxContainer:
	var r = row(parent); r.custom_minimum_size.y = 38
	var l = text(r,title_text,15); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hints = {
		"探索画面の明るさ":"探索画面の明るさを調整します。50%が標準です。",
		"カメラのズーム":"倍率を下げると広い範囲を見渡せます。視界の能力値は変わりません。",
		"ミニマップの大きさ":"探索中の右上の地図の大きさを変更します。",
		"戦闘時に画面を揺らす":"攻撃時の画面の揺れを切り替えます。",
		"メニューの高コントラスト":"メニューの文字を白くし、暗い縁を付けます。",
		"オープニング映像を自動スキップ":"新しい旅を始めるときに冒頭の映像を省略します。",
		"全画面表示":"全画面表示とウィンドウ表示を切り替えます。"
	}
	if hints.has(title_text):
		var explain = func():
			if is_instance_valid(settings_help): settings_help.text = hints[title_text]
		r.mouse_entered.connect(explain)
		r.child_entered_tree.connect(func(control):
			if control is Control:
				control.focus_entered.connect(explain)
				control.mouse_entered.connect(explain))
	return r
func settings_check(parent: Node,title_text: String,key: String) -> void:
	var r = settings_row(parent,title_text); var check = CheckBox.new(); check.button_pressed = settings.get(key,false); r.add_child(check)
	check.toggled.connect(func(v): settings[key] = v; apply_audio(); persist_settings(); update_map_settings(); if key == "contrast": build_theme())
func settings_slider(parent: Node,title_text: String,key: String,minimum: float,maximum: float,step: float) -> void:
	var r = settings_row(parent,title_text); var slider = HSlider.new(); slider.custom_minimum_size = Vector2(190,24); slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER; slider.min_value = minimum; slider.max_value = maximum; slider.step = step; slider.value = settings.get(key,50); r.add_child(slider)
	var value = text(r,str(int(slider.value))+"%",15); value.custom_minimum_size.x = 55; value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slider.value_changed.connect(func(v): settings[key] = v; value.text = str(int(v))+"%"; apply_audio(); persist_settings(); update_map_settings())
func reset_settings(category: int) -> void:
	var defaults = {"brightness":50,"zoom":1.0,"minimap":"medium","shake":true,"contrast":false,"skipOpening":false} if category == 0 else {"musicEnabled":true,"musicVolume":5,"muted":false,"sfxVolume":30} if category == 1 else {"tutorial":true} if category == 2 else {}
	settings.merge(defaults,true)
	if category == 0: build_theme()
	apply_audio(); update_map_settings(); persist_settings()
func update_map_settings() -> void:
	if map_view != null:
		map_view.zoom = settings.zoom; map_view.brightness = settings.get("brightness",50); map_view.minimap_size = settings.get("minimap","medium"); map_view.shake_enabled = settings.get("shake",true)
func status_dialog() -> void:
	var box = modal("この旅の状態"); box.get_parent().custom_minimum_size = Vector2(minf(1120,self.size.x-64),minf(640,self.size.y-64)); var body = row(box); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; equipment_screen(body,true)
	overlay.set_meta("status_view",true)
func orders_dialog() -> void:
	var box = modal("探索指示")
	overlay.set_meta("live_orders",true)
	var width = minf(1120,self.size.x-64)
	box.get_parent().custom_minimum_size = Vector2(width,minf(640,self.size.y-64))
	text(box,"探索中は閲覧のみ。変更は準備中に行えます。",15)
	var list = scroll(box); list.name = "LiveOrders"
	for i in engine.state.orders.size():
		var rule = engine.state.orders[i]
		live_order_row(list,rule,i+1,"優先度 %d  %s" % [i+1,rule_sentence(rule)],width-72,collapsed.get(i,false))
	list.add_child(HSeparator.new()); text(list,"固定指示",21)
	var labels = ["隣接する敵を攻撃する","階段を探して上る"]
	if engine.state.profile.normalClears > 0: labels.append("宝箱を取得する")
	for i in labels.size():
		var rule = {"target":"self","conditions":[],"effect":{"kind":"action","id":"fixed","name":labels[i]}}
		live_order_row(list,rule,i+1,"固定%d  自分は%s" % [i+1,labels[i]],width-72,collapsed.get("fixed-"+str(i),true),true)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE and is_instance_valid(field_controls) and not resolving and overlay == null and not display_guard.blocked and engine.state.phase == "explore":
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and is_instance_valid(overlay) and (overlay.get_meta("cancelable",false) or overlay.get_meta("live_orders",false) or overlay.get_meta("status_view",false)):
		close_modal(); get_viewport().set_input_as_handled()

func live_order_row(parent: Node,rule: Dictionary,priority: int,sentence: String,available: float,folded: bool,fixed: bool = false) -> void:
	var block = column(parent); var controls = row(block)
	var status = text(controls,"有効（固定）" if fixed else "無効" if rule.get("disabled",false) else "有効",14); status.custom_minimum_size.x = 84; status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fold = button(controls,"▶ 展開" if folded else "▼ 折りたたむ",func(): pass); fold.custom_minimum_size = Vector2(125,30)
	fold.add_theme_font_size_override("font_size",14)
	live_theme_plaque(controls,rule)
	var summary = PanelContainer.new(); summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL; summary.add_theme_stylebox_override("panel",texture_style("field.png",10)); controls.add_child(summary)
	text(summary,sentence,14)
	var tray = TrayView.new(); tray.interactive = false; tray.priority = priority; tray.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; tray.visible = not folded; block.add_child(tray)
	fold.pressed.connect(func(): tray.visible = not tray.visible; fold.text = "▼ 折りたたむ" if tray.visible else "▶ 展開")
	if rule.get("disabled",false): status.modulate = Color("9b978d"); tray.modulate = Color(.62,.62,.62)
	var count = rule.conditions.size()+2
	var card_width = minf(194,(available-95+8*(count+1))/count)
	var pad = Control.new(); pad.custom_minimum_size.x = 55; tray.add_child(pad)
	var target = card_control(tray,engine.cards["target:"+rule.target]); target.custom_minimum_size.x = card_width; ignore_pointer(target)
	for ci in rule.conditions.size():
		var condition = rule.conditions[ci]; var definition = engine.cards["condition:"+condition.id]
		var card = card_control(tray,definition); card.custom_minimum_size.x = card_width; card.alternative = ci > 0 and condition.get("or",false)
		if condition.id in ["hp-below","hp-above"]:
			card.label_text = ("自分" if condition.get("subject",rule.target) == "self" else "敵")+" HP "+str(condition.value)+("%以下" if condition.id == "hp-below" else "%以上")
		elif definition.has("param"):
			card.label_text = definition.name.replace("指定%",str(condition.value)+"%").replace("指定距離",str(condition.value)+"マス").replace("指定ターン",str(condition.value)+"ターン").replace("指定数",str(condition.value))
		ignore_pointer(card)
	var definition = {"kind":"action","id":"fixed","name":rule.effect.name,"rarity":"NORMAL"} if fixed else engine.cards[rule.effect.kind+":"+rule.effect.id]
	var effect = card_control(tray,definition); effect.custom_minimum_size.x = card_width; ignore_pointer(effect)
	var end = Control.new(); end.custom_minimum_size.x = 40; tray.add_child(end)

func live_theme_plaque(parent: Node,rule: Dictionary) -> void:
	var key = engine.cards["skill:"+rule.effect.id].themeId if rule.effect.kind == "skill" else ""
	var plaque = PanelContainer.new(); plaque.custom_minimum_size = Vector2(80,28); parent.add_child(plaque)
	var style = StyleBoxTexture.new(); style.texture = load(ART+"theme-plaque.svg"); style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: style.set_texture_margin(side,5); style.set_content_margin(side,4)
	plaque.add_theme_stylebox_override("panel",style)
	var content = row(plaque); content.alignment = BoxContainer.ALIGNMENT_CENTER
	if key != "": small_icon(content,"../build-themes-v2/theme-"+key+".webp",18)
	var name_text = "—"
	for item in engine.data.themes:
		if item.id == key: name_text = item.name
	text(content,name_text,13).autowrap_mode = TextServer.AUTOWRAP_OFF
func debug_tools() -> void:
	var box = modal("デバッグモード"); var list = scroll(box); list.get_parent().custom_minimum_size.y = 380
	text(list,"操作はGodot版の現在の旅に反映されます。",16)
	button(list,"準備画面・全カード",verification_prepare)
	if engine.state.is_empty(): return
	button(list,"古びた遺書の演出",func(): letter_document(prepare_screen))
	button(list,"図鑑",codex)
	button(list,"骸・倅の描画を確認",character_preview)
	button(list,"オーグメント選択",func(): close_modal(); engine.state.augmentOffer = {"choices":["map-reader","leech","ripen"]}; reward_screen(true,prepare_screen))
	button(list,"HP全回復・記憶の欠片+100",func(): engine.state.hp = engine.max_hp(); engine.state.shards += 100; prepare_screen())

func records() -> void:
	var box = modal("この旅の記録"); var list = scroll(box)
	list.get_parent().custom_minimum_size.y = minf(390,size.y-310)
	overlay.set_meta("cancelable",true)
	if engine.state.logs.is_empty(): text(list,"まだ記録がありません。",16)
	for entry in engine.state.logs:
		var line = row(list)
		var stamp = text(line,"TURN %03d" % entry.turn,14)
		stamp.custom_minimum_size.x = 98; stamp.autowrap_mode = TextServer.AUTOWRAP_OFF
		var detail = text(line,entry.text,16); detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.add_theme_color_override("font_color",Color("ffb29c") if entry.type == "bad" else Color("f2e6cd"))
func save_dialog(content: String = "") -> void:
	var box = modal("保存データの出力／読み込み")
	text(box,"Godot版の出力、または既存ブラウザ版の最新版で書き出したv16のJSONを貼り付けてください。読み込み前に内容を確認します。",17)
	var editor = TextEdit.new(); editor.size_flags_vertical = Control.SIZE_EXPAND_FILL; editor.custom_minimum_size.y = 260; editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY; box.add_child(editor)
	if content != "": editor.text = content
	elif not engine.state.is_empty() and not presentation_preview: editor.text = store.encode(engine)
	var feedback = text(box,"",16); feedback.hide()
	button(box,"読み込む",func():
		var parsed = store.decode(editor.text)
		if parsed.is_empty(): feedback.text = store.error; feedback.show()
		else: import_review(parsed,editor.text))
	button(box,"読み込み前の旅に戻す",func():
		var parsed = store.import_backup()
		if parsed.is_empty(): notice("復元できる読み込み前の旅がありません。" if store.error == "" else store.error)
		else: import_review(parsed,"",true),not FileAccess.file_exists(store.filename()+".before-import"))
func import_review(proposed: Dictionary,content: String,restoring: bool = false) -> void:
	var source_name = store.source
	var box = modal("読み込み前の旅を復元" if restoring else "保存データの読み込み確認")
	var phases = {"awakening":"旅の開始","prepare":"準備中","explore":"探索中（休止して再開）","cleared":"探索クリア","dead":"敗北","ending":"エンディング"}
	text(box,"%s\nB%d・Lv.%d・%s\nHP %d・記憶の欠片 %d\n所持カード %d種・初周クリア %d回" % [source_name,31-proposed.floor,proposed.level,phases[proposed.phase],proposed.hp,proposed.shards,proposed.ownedCards.size(),proposed.profile.normalClears],19)
	text(box,"現在のGodot版の旅を置き換えます。既存ブラウザ版の保存には触れません。" if restoring else "現在のGodot版の旅は、読み込み前の旅として1件退避します。既存ブラウザ版の保存には触れません。",17)
	var actions = row(box); var completed = [false]
	button(actions,"キャンセル",func(): save_dialog(content))
	button(actions,"復元する" if restoring else "この旅を読み込む",func():
		if completed[0]: return
		completed[0] = true
		if not store.apply_import(engine,proposed,not restoring,presentation_preview): notice(store.error); return
		presentation_preview = false; forecast = {}; running = false
		close_modal(); resume_screen())
func codex(section: String = "",page: int = 0,selected: int = 0) -> void:
	if overlay is BookScreen:
		overlay.navigate(section,page,selected); return
	if overlay == null: overlay_was_running = running
	running = false; animation_paused = true
	if overlay != null: overlay.queue_free()
	var book = BookScreen.new(); book.game = self; overlay = book; add_child(book)
	if section != "": book.navigate(section,page,selected)
func show_forecast() -> void:
	refresh_forecast_display()
	preload("res://native/forecast_view.gd").open(self)
	if forecast.is_empty() and not forecasting: predict()
func reveal_forecast_order(index: int) -> void:
	if index < 0 or index >= engine.state.orders.size(): return
	close_modal(); selected_row = index; collapsed[index] = false; tab = 0; prepare_screen()
	await get_tree().process_frame; await get_tree().process_frame
	var box = root.find_child("PreparationRule"+str(index),true,false)
	if box != null and box.get_parent().get_parent() is ScrollContainer:
		box.get_parent().get_parent().ensure_control_visible(box)
	var summary = root.find_child("RuleSummary"+str(index),true,false)
	if summary != null: summary.grab_focus()
func change_forecast_samples(index: int) -> void:
	if index < 0 or index >= 3: return
	forecast_samples = [10,20,30][index]; forecast = {}
	if is_instance_valid(forecast_selector): forecast_selector.select(index)
	forecast_baseline.result = forecast_baseline.results.get(forecast_samples,{})
	refresh_forecast_display()
	if not forecasting: predict()
func forecast_yield() -> void:
	await get_tree().process_frame
func predict() -> void:
	if forecasting or engine.state.phase != "prepare": return
	forecast_baseline.capture(engine.state)
	forecasting = true; forecast_progress = 0
	var original = engine.state.duplicate(true)
	var generation = forecast_baseline.generation; var samples = forecast_samples
	var cancelled = func(): return generation != forecast_baseline.generation or engine.state.get("phase") != "prepare" or forecast_samples != samples
	var progress = func(done,_total):
		if not cancelled.call(): forecast_progress = done; refresh_forecast_display()
	refresh_forecast_display()
	forecast_baseline.result = forecast_baseline.results.get(samples,{})
	if forecast_baseline.result.is_empty():
		var baseline_result = await preload("res://native/exploration_forecast.gd").simulate(forecast_baseline.input,samples,cancelled,forecast_yield,progress,forecast_baseline.baseline_cache)
		if not cancelled.call() and not baseline_result.is_empty():
			forecast_baseline.result = baseline_result; forecast_baseline.results[samples] = baseline_result
	var current_result = {}
	if not cancelled.call() and engine.state == original:
		if original == forecast_baseline.input: current_result = forecast_baseline.result.duplicate(true)
		else:
			var current_cancelled = func(): return cancelled.call() or engine.state != original
			current_result = await preload("res://native/exploration_forecast.gd").simulate(original,samples,current_cancelled,forecast_yield,progress,forecast_baseline.edited_cache)
	forecasting = false
	if not cancelled.call() and engine.state == original:
		forecast = current_result; forecast_input = original
	if engine.state.get("phase") == "prepare": refresh_forecast_display()
	if generation == forecast_baseline.generation and forecast_samples != samples: predict.call_deferred()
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
func atmosphere_preview() -> void:
	engine.new_game(808); engine.state.phase = "explore"; engine.state.augmentStarted = true; engine.state.gimmick = engine.data.fieldEvents.fog.duplicate(true); engine.reveal(); exploration_screen(false)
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
	list.get_parent().custom_minimum_size.y = minf(390,size.y-310)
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
	list.get_parent().custom_minimum_size.y = minf(390,size.y-310)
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
	material.set_shader_parameter("opening",Vector2((selected.global_position.x-main.global_position.x)/scale.x+3,(selected.global_position.x-main.global_position.x)/scale.x+selected.size.x-3)); main.material = material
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
	var point_size = clampi(roundi(card.custom_minimum_size.x/194*11),9,11)
	var pieces = d.name.replace("指定%","|%").replace("指定距離","|マス").replace("指定ターン","|ターン").replace("指定数","|").split("|")
	var line = HBoxContainer.new(); line.add_theme_constant_override("separation",1); line.alignment = BoxContainer.ALIGNMENT_CENTER; card.add_child(line); card.inline_editor = line
	var plain = StyleBoxEmpty.new(); plain.set_content_margin_all(1)
	if c.id in ["hp-below","hp-above"]:
		var subject = OptionButton.new(); subject.name = "HPSubject"; subject.add_item("自分"); subject.add_item("敵"); subject.select(0 if c.get("subject",rule.target) == "self" else 1); line.add_child(subject)
		for state_name in ["normal","hover","pressed","focus"]: subject.add_theme_stylebox_override(state_name,plain)
		subject.fit_to_longest_item = false; subject.add_theme_font_size_override("font_size",point_size); compact_arrow(subject); subject.add_theme_constant_override("arrow_margin",0)
		subject.tooltip_text = "HPを判定する相手。行動する者は変わりません。"
		subject.item_selected.connect(func(n): var edited = rule.duplicate(true); edited.conditions[condition_index].subject = "self" if n == 0 else "enemy"; edit_rule(row_index,edited))
		var label = text(line,"HP",point_size); label.autowrap_mode = TextServer.AUTOWRAP_OFF
	else:
		var prefix = pieces[0]; var label = text(line,prefix,point_size); label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var value = OptionButton.new(); value.name = "ConditionValue"; var values = []
	for n in range(int(d.min),int(d.max)+1,int(d.step)): values.append(n); value.add_item(str(n))
	value.fit_to_longest_item = false; value.select(values.find(int(c.value))); compact_arrow(value); line.add_child(value)
	var input = LineEdit.new(); input.name = "NumericInput"; input.text = str(c.value); input.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); input.offset_right = -10; input.add_theme_stylebox_override("normal",plain); input.add_theme_stylebox_override("focus",plain); input.add_theme_font_size_override("font_size",point_size); input.alignment = HORIZONTAL_ALIGNMENT_CENTER; input.tooltip_text = "数値を入力してEnterで確定"; value.add_child(input)
	input.text_submitted.connect(func(raw):
		if not raw.is_valid_int(): input.text = str(c.value); return
		var amount = int(raw)
		if amount < d.min or amount > d.max or (amount-int(d.min))%int(d.step) != 0: input.text = str(c.value); return
		var edited = rule.duplicate(true); edited.conditions[condition_index].value = amount; edit_rule(row_index,edited))
	value.add_theme_font_size_override("font_size",point_size)
	for state_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: value.add_theme_color_override(state_name,Color.TRANSPARENT)
	for state_name in ["normal","hover","pressed","focus"]: value.add_theme_stylebox_override(state_name,plain)
	value.item_selected.connect(func(n): var edited = rule.duplicate(true); edited.conditions[condition_index].value = values[n]; edit_rule(row_index,edited))
	var suffix = text(line,pieces[1] if pieces.size() > 1 else d.get("unit",""),point_size); suffix.autowrap_mode = TextServer.AUTOWRAP_OFF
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
		var summary = button(controls,"固定%d  自分は%s" % [i+1,labels[i]],func(): pass); summary.alignment = HORIZONTAL_ALIGNMENT_LEFT; summary.add_theme_font_size_override("font_size",14); summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL; style_summary(summary); summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not collapsed.get(key,true):
			var tray = TrayView.new(); tray.interactive = false; tray.priority = i+1; tray.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; box.add_child(tray)
			var pad = Control.new(); pad.custom_minimum_size.x = 55; tray.add_child(pad)
			card_control(tray,engine.cards["target:self"]).custom_minimum_size.x = 194
			card_control(tray,{"kind":"action","id":"fixed","name":labels[i],"rarity":"NORMAL"}).custom_minimum_size.x = 194
			var end = Control.new(); end.custom_minimum_size.x = 40; tray.add_child(end)
func compact_arrow(control: OptionButton) -> void:
	var image = control.get_theme_icon("arrow","OptionButton").get_image(); image.resize(8,4,Image.INTERPOLATE_LANCZOS)
	control.add_theme_icon_override("arrow",ImageTexture.create_from_image(image)); control.add_theme_constant_override("h_separation",1); control.add_theme_constant_override("arrow_margin",0)
func texture_style(path: String,edge: int = 10) -> StyleBoxTexture:
	var box = StyleBoxTexture.new(); var image = load(ART+path).get_image(); var target_height = 32 if path == "field.png" else 38; image.resize(roundi(image.get_width()*target_height/float(image.get_height())),target_height,Image.INTERPOLATE_LANCZOS); box.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: box.set_texture_margin(side,edge); box.set_content_margin(side,8)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE; box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return box
func style_summary(b: Button) -> void:
	for state_name in ["normal","hover","pressed","focus"]:
		var box = texture_style("field.png",10); box.modulate_color = Color(1.15,1.15,1.15) if state_name in ["hover","focus"] else Color.WHITE; b.add_theme_stylebox_override(state_name,box)
	b.custom_minimum_size.y = 32
func rule_menu(index: int) -> void:
	var menu = PopupMenu.new(); menu.theme = theme; add_child(menu); menu.add_item("上へ移動",0); menu.add_item("下へ移動",1); menu.add_item("行を削除",2)
	menu.set_item_disabled(0,index == 0); menu.set_item_disabled(1,index == engine.state.orders.size()-1); menu.set_item_disabled(2,false)
	menu.id_pressed.connect(func(id):
		mark_edit()
		if id == 2: engine.state.orders.remove_at(index)
		else: var order = engine.state.orders.pop_at(index); engine.state.orders.insert(index-1 if id == 0 else index+1,order)
		selected_row = clampi(index,0,engine.state.orders.size()-1); prepare_screen())
	menu.position = Vector2i(get_global_mouse_position()); menu.popup(); menu.popup_hide.connect(menu.queue_free)
func persist_settings() -> void:
	if not verify: Store.save_settings(settings)
func play_music(scene: String) -> void:
	if music == null or scene == music_scene: return
	music_scene = scene; var tracks = Values.read_json("res://config/music.json")
	if not tracks.has(scene): music.stop(); return
	var stream = load("res://assets/"+tracks[scene]); stream.loop = true; music.stream = stream
	apply_audio()
	if not verify and settings.get("musicEnabled",true): music.play()
func letter_document(after: Callable,index: int = 0) -> void:
	var lines = Values.read_json("res://data/will.json")
	if index >= lines.size(): close_modal(); after.call(); return
	running = false
	if overlay != null: remove_child(overlay); overlay.queue_free()
	overlay = ColorRect.new(); overlay.color = Color(0,0,0,.86); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(overlay)
	var heading = text(overlay,"古びた遺書を手に入れた",25)
	heading.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); heading.offset_top = 22
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center = CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.add_child(center)
	var paper = AspectRatioContainer.new(); paper.ratio = .66; paper.custom_minimum_size = Vector2(minf(430,self.size.y*.60),minf(650,self.size.y-70)); center.add_child(paper)
	var image = TextureRect.new(); image.texture = load("res://assets/art/ui/will-document-v1/parchment.png"); image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; paper.add_child(image)
	var page = Button.new(); page.flat = true; page.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); image.add_child(page)
	setup_reading_input(page)
	var caption = Subtitle.new(); caption.full_text = lines[index]; caption.add_theme_constant_override("outline_size",0); caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; caption.add_theme_color_override("font_color",Color("3e2b1d")); caption.add_theme_font_size_override("font_size",20); caption.anchor_left = .13; caption.anchor_right = .87; caption.anchor_top = .20; caption.anchor_bottom = .82; caption.mouse_filter = Control.MOUSE_FILTER_IGNORE; image.add_child(caption)
	page.pressed.connect(func():
		if caption.is_complete(): letter_document(after,index+1)
		else: caption.finish())
	var close = button(overlay,"×",func(): close_modal(); after.call()); close.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); close.position = Vector2(self.size.x-58,14); close.size = Vector2(44,44)

func small_icon(parent: Node,path: String,pixels: int) -> TextureRect:
	var icon = TextureRect.new(); icon.texture = load(ART+path); icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.custom_minimum_size = Vector2.ONE*pixels; parent.add_child(icon); return icon
func augment_chip(parent: Node,id: String) -> void:
	var frame = PanelContainer.new(); var face = StyleBoxFlat.new(); face.bg_color = Color("131d1a"); face.border_color = Color("807044"); face.set_border_width_all(1); face.set_corner_radius_all(3); face.set_content_margin_all(8); frame.add_theme_stylebox_override("panel",face); parent.add_child(frame)
	var line = row(frame); var icon = TextureRect.new(); icon.texture = load("res://assets/art/ui/build-themes-v2/"+id+".webp"); icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.custom_minimum_size = Vector2(48,48); line.add_child(icon)
	var copy = column(line); copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL; text(copy,engine.augments[id].name+" "+"★".repeat(engine.stars(id))+"☆".repeat(3-engine.stars(id)),16); text(copy,augment_description(id),13)
func ignore_pointer(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in control.get_children():
		if child is Control: ignore_pointer(child)
func header_icon(parent: Node,title_text: String,path: String,callback: Callable) -> void:
	var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="'+path+'" stroke="#e2c887" fill="none" stroke-width="1.5"/></svg>'
	var image = Image.new(); image.load_svg_from_string(svg); var b = button(parent,"",callback); b.icon = ImageTexture.create_from_image(image); b.custom_minimum_size = Vector2(44,44); b.tooltip_text = title_text
	if title_text == "旅の記録" and is_instance_valid(map_view):
		b.mouse_entered.connect(hold_field_log.bind(true))
		b.mouse_exited.connect(hold_field_log.bind(false))

func confirm_augment(id: String,acquire: Callable,after: Callable) -> void:
	var box = modal("オーグメントの確認"); text(box,engine.augments[id].name+"をこの旅のオーグメントに選びますか？",21); var choices = row(box); button(choices,"選び直す",func(): reward_screen(true,after)); button(choices,"この記憶を選ぶ",func(): close_modal(); acquire.call())

func video_player(parent: Node,id: String,looping: bool = false) -> VideoStreamPlayer:
	var movie = VideoStreamPlayer.new(); movie.expand = true; movie.stream = load("res://assets/art/godot-media-v1/"+id+".ogv"); movie.loop = looping; movie.volume_db = -80; movie.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); movie.mouse_filter = Control.MOUSE_FILTER_IGNORE; parent.add_child(movie); movie.play(); return movie
func play_film(id: String,after: Callable) -> void:
	clear_screen(0); var center = AspectRatioContainer.new(); center.ratio = 16.0/9; center.stretch_mode = AspectRatioContainer.STRETCH_FIT; center.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(center)
	var stage = Control.new(); center.add_child(stage); var movie = video_player(stage,id)
	var advance = func():
		if movie.get_meta("finished",false): return
		movie.set_meta("finished",true); after.call()
	movie.finished.connect(advance)
	var skip = button(stage,"スキップ",advance); skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); skip.position.x = -120; skip.position.y = 16; skip.size = Vector2(105,38)
func category_style(kind_id: String) -> StyleBoxTexture:
	if category_styles.has(kind_id): return category_styles[kind_id]
	var image = load(ART+"button-gray-dark.svg").get_image(); image.resize(240,37,Image.INTERPOLATE_LANCZOS)
	var tint = Color({"target":"29333a","condition":"544222","action":"482b22","skill":"34283f"}[kind_id])
	for y in image.get_height():
		for x in image.get_width():
			var pixel = image.get_pixel(x,y)
			if pixel.a > .1 and maxf(pixel.r,maxf(pixel.g,pixel.b))-minf(pixel.r,minf(pixel.g,pixel.b)) < .11 and maxf(pixel.r,maxf(pixel.g,pixel.b)) < .48:
				var color = tint*clampf((pixel.r+pixel.g+pixel.b)/.30,.65,1.25); color.a = pixel.a; image.set_pixel(x,y,color)
	var style = StyleBoxTexture.new(); style.texture = ImageTexture.create_from_image(image); style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: style.set_texture_margin(side,12); style.set_content_margin(side,5)
	category_styles[kind_id] = style; return style

func exploration_music() -> String:
	if not engine.boss_for(engine.state.floor).is_empty(): return "boss"
	if engine.state.gimmick.id == "fog": return "fog"
	if engine.state.gimmick.id in ["traps","monsters"] and engine.state.gimmick.get("triggered",false): return engine.state.gimmick.id
	return "dungeon"

func resume_after_dialog() -> void:
	if is_instance_valid(map_view) and not engine.state.is_empty():
		running = overlay_was_running and engine.state.phase == "explore"
		animation_paused = not running and not resolving
	overlay_was_running = false
	refresh_field_controls()
func single_turn() -> void:
	if resolving or overlay != null or not is_instance_valid(map_view): return
	running = false; animation_paused = false
	await take_turn()
	if not running: animation_paused = true
func character_preview() -> void:
	var box = modal("主人公の描画確認"); var body = row(box); var views = []
	for actor in ["mukuro","segare"]:
		var column = column(body); column.size_flags_horizontal = Control.SIZE_EXPAND_FILL; text(column,"骸" if actor == "mukuro" else "倅（本編未実装）",20)
		var view = MapView.new(); view.engine = engine; view.custom_minimum_size = Vector2(330,300); view.show_minimap = false; column.add_child(view); view.set_actor(actor); views.append(view)
	var controls = row(box)
	for i in 4: button(controls,["下","左","右","上"][i],func(): for view in views: view.facing = i)
	button(controls,"攻撃",func(): for view in views: view.attack_started = view.actor_elapsed)

func combat_preview(actor: String = "mukuro",scenario: String = "enemy") -> void:
	if not verify: return
	presentation_preview = true
	engine.new_game(808); var s = engine.state; s.phase = "explore"; s.augmentStarted = true; s.player = {"x":5,"y":5}; s.gimmick = {"id":"none"}; s.items.clear(); s.traps.clear(); s.obstacles.clear(); s.enemies.clear()
	for y in 35:
		for x in 47: s.grid[y][x] = 1 if x > 0 and y > 0 and x < 46 and y < 34 else 0; s.seen[y][x] = true
	engine.spawn_enemy(engine.data.monsters[0],{"x":6,"y":5}); engine.spawn_enemy(engine.enemies_by_id["boss-b20"],{"x":8,"y":5}); s.enemies[1].boss = true
	exploration_screen(false); rest_panel.hide(); map_view.set_actor(actor); map_view.set_process(false)
	var hits = [{"x":6,"y":5,"hero":false,"damage":7,"impact":"melee","source":{"x":5,"y":5}}]; var roster = s.enemies.duplicate()
	if scenario == "hero": hits = [{"x":5,"y":5,"hero":true,"damage":4,"impact":"melee","source":{"x":6,"y":5}}]
	elif scenario == "boss":
		s.enemies[1].hp = 0; s.enemies.remove_at(1); hits = [{"x":8,"y":5,"hero":false,"damage":30,"critical":true,"impact":"skill","skillId":"sweep","source":{"x":5,"y":5}}]
	map_view.receive_damage(hits,roster)
	var controls = GridContainer.new(); controls.columns = 4; root.add_child(controls)
	button(controls,"通常攻撃",func(): combat_preview(actor,"enemy"))
	button(controls,"主人公被弾",func(): combat_preview(actor,"hero"))
	button(controls,"ボス撃破",func(): combat_preview(actor,"boss"))
	button(controls,"倅へ" if actor == "mukuro" else "骸へ",func(): combat_preview("segare" if actor == "mukuro" else "mukuro",scenario))
	button(controls,"次の1/60秒",func(): map_view.pause_effects = false; map_view._process(1.0/60); map_view.pause_effects = true)
	button(controls,"接触まで進める",func(): map_view.pause_effects = false; map_view._process(maxf(0,(.45 if scenario == "hero" else .35)*.3-map_view.actor_elapsed)); map_view.pause_effects = true)
	button(controls,"再生／停止",func(): animation_paused = not animation_paused; map_view.set_process(not animation_paused))
	button(controls,"最初へ",func(): combat_preview(actor,scenario))

func effect_preview(actor: String = "mukuro",mode: int = 0,id: String = "palm") -> void:
	if not verify: return
	combat_preview(actor); var old = root.get_child(root.get_child_count()-1); root.remove_child(old); old.queue_free()
	var view = map_view; view.effects.clear(); view.combat = MapView.Feedback.new(); view.enemy_attacks.clear(); view.attack_started = -10
	var s = engine.state; engine.spawn_enemy(engine.data.monsters[1],{"x":5,"y":6})
	var roster = s.enemies.map(func(enemy): return {"actor":enemy,"x":enemy.x,"y":enemy.y})
	if mode < 2:
		var caster = s.player if mode == 0 else s.enemies[0]; var targets = ([{"x":6,"y":5},{"x":5,"y":6}] if id == "sweep" else [{"x":6,"y":5}]) if mode == 0 else [{"x":5,"y":5}]
		if view.fx_data.skills[id].placement != "hit": targets = []
		view.add_skill_effect({"id":id,"kind":"skill","side":"hero" if mode == 0 else "enemy","actor":"self" if mode == 0 else "enemy","actorName":"骸" if mode == 0 else caster.name,"caster":engine.point(engine.pos(caster)),"from":engine.point(engine.pos(caster)),"targets":targets},roster)
	elif mode == 2:
		view.add_effect({"kind":"trap","type":id,"x":5,"y":5,"hero":true,"destination":{"x":8,"y":6} if id == "teleport" else null})
	else:
		var boss = s.enemies[1]; var definition = engine.enemies_by_id[id]; boss.baseId = id; boss.name = definition.name
		boss.bossCast = {"origin":engine.point(engine.pos(boss)),"target":s.player.duplicate(),"releaseAt":engine.data.bossSkills[id].chargeTurns}
	var controls = GridContainer.new(); controls.columns = 4; root.add_child(controls)
	select(controls,["骸／倅のスキル","敵のスキル","罠／デバフ","ボス予告"],mode,func(n): effect_preview(actor,n,"palm" if n < 2 else "spike" if n == 2 else "boss-b20"))
	var ids = view.fx_data.skills.keys().filter(func(key): return mode == 1 or not key.begins_with("boss-")) if mode < 2 else MapView.Effect.TRAPS if mode == 2 else ["boss-b20","boss-b10","boss-b1"]
	var labels = ids.map(func(key): return engine.cards.get("skill:"+key,{}).get("name",engine.data.bossSkills.get(key,{}).get("name",key)))
	if mode == 2: labels = ids.map(func(key): return engine.data.traps.filter(func(trap): return trap.id == key)[0].name)
	select(controls,labels,ids.find(id),func(n): effect_preview(actor,mode,ids[n]))
	button(controls,"倅へ" if actor == "mukuro" else "骸へ",func(): effect_preview("segare" if actor == "mukuro" else "mukuro",mode,id))
	button(controls,"対象を1マス移動",func():
		var target = s.enemies[0] if mode == 0 and view.fx_data.skills[id].placement == "hit" or mode == 1 and view.fx_data.skills[id].placement == "caster" else s.player
		target.x += 1; view.queue_redraw(); view.foreground.queue_redraw())
	button(controls,"次の1/60秒",func(): view.pause_effects = false; view._process(1.0/60); view.pause_effects = true)
	button(controls,"次の0.4秒",func(): view.pause_effects = false; view._process(.4); view.pause_effects = true)
	button(controls,"再生／停止",func(): animation_paused = not animation_paused; view.set_process(not animation_paused))
	button(controls,"最初へ",func(): effect_preview(actor,mode,id))

func tempo_preview(actor: String = "mukuro") -> void:
	if not verify: return
	combat_preview(actor); engine.state.enemies.remove_at(1)
	var s = engine.state; s.levels.commandSlots = 1; s.mode = "custom"
	s.orders = []
	for id in ["scout","focus"]:
		engine.grant_card("skill:"+id)
		s.orders.append({"target":"self","conditions":[],"effect":{"kind":"skill","id":id}})
	s.orders.append({"target":"self","conditions":[],"effect":{"kind":"action","id":"wait"}})
	engine.events.clear()
	exploration_screen(false); map_view.set_actor(actor)
	text(root,"連続発動の検証：周辺偵察 → 静寂の構え。演出中もターンは進み、通知は順番に表示します。",14)
	var controls = row(root)
	button(controls,"最初へ",func(): tempo_preview(actor))
	button(controls,"倅へ" if actor == "mukuro" else "骸へ",func(): tempo_preview("segare" if actor == "mukuro" else "mukuro"))

func forecast_preview(critical: bool = false,details: bool = false) -> void:
	if not verify: return
	presentation_preview = true; engine.new_game(808); engine.begin()
	engine.choose_augment(engine.state.augmentOffer.choices[0])
	engine.state.phase = "prepare"; engine.state.nativeTutorialShown = true
	if critical: engine.state.hp = 1
	if details:
		for key in ["condition:hp-below","action:chests"]: engine.grant_card(key)
		engine.state.levels.commandSlots = 4
		engine.state.orders = [Core.make_rule("self",[{"id":"hp-below","value":50,"subject":"self"}],"skill","first-aid"),Core.make_rule(),Core.make_rule("self",[],"action","chests"),Core.make_rule(),Core.make_rule(),Core.make_rule()]
		engine.state.orders[3].disabled = true
	forecast_baseline.reset(); forecast = {}; tab = 0; prepare_screen()
	predict.call_deferred()
func equipment_preview() -> void:
	if not verify: return
	presentation_preview = true; engine.new_game(808); engine.state.phase = "prepare"; engine.state.augmentStarted = true; engine.state.nativeTutorialShown = true
	engine.state.inventory.clear()
	for slot in ["weapon","armor"]:
		var definitions = engine.data.equipment.filter(func(item): return item.slot == slot)
		for i in mini(4,definitions.size()): engine.state.inventory.append(engine.make_gear(definitions[i].id,i%3))
	tab = 1; gear_slot = "weapon"; gear_sort = 0; prepare_screen()

func extension_preview(at_start: bool = false) -> void:
	if not verify: return
	presentation_preview = true; engine.new_game(808); engine.state.floor = 6 if at_start else 7; engine.make_floor(); engine.state.phase = "prepare"; engine.state.augmentStarted = true; engine.state.nativeTutorialShown = true; engine.state.shards = 60
	tab = 2; extension_selected = "upgrade:scout"; prepare_screen()
