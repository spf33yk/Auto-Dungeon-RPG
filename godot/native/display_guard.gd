extends CanvasLayer
var game
var blocked: bool = false
var shade: ColorRect
var stage: VBoxContainer
var action: Button
var previous_scale: Vector2i
static func needs_landscape(dimensions: Vector2i,touch: bool) -> bool:
	return touch and dimensions.y > dimensions.x
func _ready() -> void:
	layer = 90
	shade = ColorRect.new(); shade.theme = game.theme; shade.color = Color("07100e"); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(shade)
	stage = VBoxContainer.new(); stage.custom_minimum_size = Vector2(600,280); stage.add_theme_constant_override("separation",20); shade.add_child(stage)
	var heading = game.text(stage,"横向きでプレイしてください",30); heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint = game.text(stage,"端末を横向きにしてください。",22); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action = game.button(stage,"横向きで全画面表示",request_landscape); action.custom_minimum_size.y = 54
	var foot = game.text(stage,"PCと同じ配置で表示します。",18); foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shade.hide(); update_layout()
func _process(_delta: float) -> void: update_layout()
func update_layout() -> void:
	var needed = needs_landscape(get_tree().root.size,game.touch_controls)
	if needed != blocked:
		blocked = needed
		if blocked:
			for child in game.get_children():
				if child is PopupMenu: child.hide()
			action.grab_focus()
			previous_scale = get_tree().root.content_scale_size
		else: get_tree().root.content_scale_size = previous_scale
	shade.visible = blocked
	if not blocked: return
	if get_tree().root.content_scale_size != get_tree().root.size: get_tree().root.content_scale_size = get_tree().root.size
	var dimensions = get_viewport().get_visible_rect().size
	shade.size = dimensions
	var factor = maxf(.1,minf(dimensions.x/680,dimensions.y/380)); stage.scale = Vector2.ONE*factor; stage.size = Vector2(600,280); stage.position = (dimensions-stage.size*factor)*.5
func request_landscape() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(async()=>{try{if(!document.fullscreenElement)await document.documentElement.requestFullscreen({navigationUI:'hide'});try{await screen.orientation.lock('landscape')}catch{}}catch{}})()")
	else: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
