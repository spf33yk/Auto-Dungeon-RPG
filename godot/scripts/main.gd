extends Control

const ConditionDemo = preload("res://scripts/condition_demo.gd")
const ART = "res://assets/art/ui/antique-gold-v1/"
var verified: bool = false
var subject: String = "self"
var threshold: int = 50
var own_hp: int = 70
var enemy_hp: int = 40
var direction: int = 0
var elapsed: float = 0.0
var animate: bool = true
var sprite: Sprite2D
var audio: AudioStreamPlayer
var sentence: Label
var result: Label
var status: Label
var audio_button: Button
var sounds: Array = []
var sound_choice: OptionButton

func _ready() -> void:
	verified = "--verify" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		verified = verified or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('verify') === '1'"))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), verified)
	_build_theme()
	sounds = JSON.parse_string(FileAccess.get_file_as_string("res://config/sounds.json"))
	audio = AudioStreamPlayer.new()
	audio.bus = &"SFX"
	add_child(audio)
	_build_ui()
	_update_condition()
	get_viewport().size_changed.connect(_resize)
	_resize()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.getElementById('canvas').setAttribute('aria-label','Godot連携確認：起動完了・33音・骸4方向4姿勢')")
	print("GODOT_INTEGRATION_READY assets=33 audio_muted=", verified)

func _build_theme() -> void:
	var ui := Theme.new()
	ui.default_font = load("res://assets/art/fonts/pixel-game-font-jp-futogo/PixelGameFontJP-Futogo.ttf")
	ui.default_font_size = 19
	ui.set_color("font_color", "Label", Color("e9ddbd"))
	for control in ["Button", "OptionButton"]:
		for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var box := StyleBoxTexture.new()
			var image: Image = load(ART + "button-gray.png").get_image()
			image.resize(240, 37, Image.INTERPOLATE_LANCZOS)
			box.texture = ImageTexture.create_from_image(image)
			for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				box.set_texture_margin(edge, 12)
				box.set_expand_margin(edge, 0)
				box.set_content_margin(edge, 12 if edge == SIDE_LEFT or edge == SIDE_RIGHT else 8)
			box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			box.modulate_color = Color(1.2, 1.2, 1.2) if state_name == "hover" or state_name == "focus" else Color.WHITE
			ui.set_stylebox(state_name, control, box)
		ui.set_color("font_color", control, Color("e9ddbd"))
		ui.set_color("font_hover_color", control, Color("fff0c4"))
	var panel := StyleBoxTexture.new()
	var panel_image: Image = load(ART + "window.png").get_image()
	panel_image.resize(240, 146, Image.INTERPOLATE_LANCZOS)
	panel.texture = ImageTexture.create_from_image(panel_image)
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_texture_margin(edge, 13)
		panel.set_content_margin(edge, 22)
	panel.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	panel.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	ui.set_stylebox("panel", "PanelContainer", panel)
	theme = ui

func _label(text: String, size: int = 19) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	return button

func _play(id: String) -> void:
	if status == null:
		return
	if verified:
		status.text = "検証モード：無音 / " + id
		return
	for item in sounds:
		if item.id == id:
			audio.stream = load(item.path)
			audio.play()
			status.text = "効果音：" + item.label
			return

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	column.add_child(_label("骸の旅路  —  Godot連携確認", 30))
	column.add_child(_label("古金UI・承認済みキャラクター・Lumina効果音をGodotで表示します。本編は移植前です。", 17))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.tab_changed.connect(func(_index: int): _play("ui-tab"))
	column.add_child(tabs)
	var materials := HBoxContainer.new()
	materials.name = "素材・演出"
	materials.add_theme_constant_override("separation", 20)
	tabs.add_child(materials)
	var portrait := PanelContainer.new()
	portrait.custom_minimum_size.x = 410
	portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	materials.add_child(portrait)
	var visual := VBoxContainer.new()
	visual.add_theme_constant_override("separation", 12)
	portrait.add_child(visual)
	visual.add_child(_label("骸  4方向・4姿勢", 23))
	visual.add_child(_label("身体64px基準 / 128pxセル / 800ms", 16))
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(340, 260)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visual.add_child(stage)
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/art/characters/mukuro-march64-v1/sprites.png")
	sprite.hframes = 4
	sprite.vframes = 4
	sprite.centered = false
	sprite.offset = Vector2(-64, -96)
	sprite.scale = Vector2.ONE * 1.71875
	stage.add_child(sprite)
	stage.resized.connect(func(): sprite.position = Vector2(stage.size.x / 2, stage.size.y * 0.75))
	var directions := HBoxContainer.new()
	directions.add_theme_constant_override("separation", 8)
	visual.add_child(directions)
	for i in range(4):
		var dir_index: int = i
		directions.add_child(_button(["正面", "左", "右", "背面"][i], func(): direction = dir_index; _play("ui-tab")))
	visual.add_child(_button("アニメーション 停止 / 再開", func(): animate = not animate; _play("ui-confirm")))
	var sound_panel := PanelContainer.new()
	sound_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	materials.add_child(sound_panel)
	var sound_column := VBoxContainer.new()
	sound_column.add_theme_constant_override("separation", 16)
	sound_panel.add_child(sound_column)
	sound_column.add_child(_label("効果音  33種類", 23))
	sound_column.add_child(_label("既存のLumina SFX素材を共用します。", 17))
	sound_choice = OptionButton.new()
	sound_choice.custom_minimum_size.y = 46
	for item in sounds:
		sound_choice.add_item(item.label)
	sound_column.add_child(sound_choice)
	sound_column.add_child(_button("選んだ効果音を再生", func(): _play(sounds[sound_choice.selected].id)))
	audio_button = _button("効果音を停止", func(): audio.stop(); status.text = "停止しました")
	sound_column.add_child(audio_button)
	sound_column.add_child(_label("音量  10%", 17))
	var volume := HSlider.new()
	volume.min_value = 0
	volume.max_value = 100
	volume.value = 10
	volume.value_changed.connect(func(value: float): AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(value / 100.0) if value > 0 else -80.0))
	sound_column.add_child(volume)
	sound_column.add_child(_label("Web出力：Compatibility / シングルスレッド\nGitHub Actionsで同じGodotソースを検査・書き出しします。", 17))
	var cards := PanelContainer.new()
	cards.name = "カードUI確認"
	tabs.add_child(cards)
	var card_column := VBoxContainer.new()
	card_column.add_theme_constant_override("separation", 16)
	cards.add_child(card_column)
	card_column.add_child(_label("HP条件の判定対象", 24))
	card_column.add_child(_label("実行者は「自分」のまま、HPを読む相手だけ切り替えます。ここは独立したUI確認です。", 17))
	var card_row := HBoxContainer.new()
	card_column.add_child(card_row)
	for kind in ["target", "condition", "action"]:
		var texture := TextureRect.new()
		texture.texture = load(ART + "card-" + kind + ".png")
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.custom_minimum_size = Vector2(280, 110)
		texture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_row.add_child(texture)
		var label := _label({"target":"自分", "condition":"HP条件", "action":"相手から離れる"}[kind], 21)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture.add_child(label)
	var choose := HBoxContainer.new()
	choose.add_theme_constant_override("separation", 16)
	card_column.add_child(choose)
	var owner_label := _label("HPを判定する相手")
	owner_label.custom_minimum_size.x = 240
	choose.add_child(owner_label)
	var owner := OptionButton.new()
	owner.custom_minimum_size = Vector2(160, 44)
	owner.add_item("自分")
	owner.add_item("敵")
	owner.item_selected.connect(func(index: int): subject = "self" if index == 0 else "enemy"; _update_condition(); _play("ui-tab"))
	choose.add_child(owner)
	var threshold_label := _label("しきい値")
	threshold_label.custom_minimum_size.x = 120
	choose.add_child(threshold_label)
	var percent := SpinBox.new()
	percent.custom_minimum_size = Vector2(140, 44)
	percent.min_value = 5
	percent.max_value = 100
	percent.step = 5
	percent.value = 50
	percent.value_changed.connect(func(value: float): threshold = int(value); _update_condition())
	choose.add_child(percent)
	sentence = _label("", 23)
	card_column.add_child(sentence)
	card_column.add_child(_label("確認値：自分HP 70% / 敵HP 40%（本編の保存・予測とは独立）", 18))
	result = _label("", 22)
	card_column.add_child(result)
	status = _label("検証モード：無音" if verified else "準備完了。ブラウザではボタン操作後に音が有効になります。", 17)
	column.add_child(status)
	column.add_child(_label("既存の完成版は / 、Godot版は /godot/ に併設。セーブは共有しません。", 15))

func _update_condition() -> void:
	if sentence == null:
		return
	sentence.text = ConditionDemo.describe(subject, threshold)
	var active: bool = ConditionDemo.matches(subject, threshold, own_hp, enemy_hp)
	result.text = "条件成立" if active else "条件不成立"
	result.modulate = Color("a7d4af") if active else Color("e9ddbd")

func _resize() -> void:
	pass

func _process(delta: float) -> void:
	if animate:
		elapsed = fmod(elapsed + delta, 0.8)
	var frame: int = 0 if elapsed < 0.12 else 1 if elapsed < 0.4 else 2 if elapsed < 0.52 else 3
	if sprite != null:
		sprite.frame = direction * 4 + frame
