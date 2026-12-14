extends Control
signal chosen
signal alternate
signal card_dropped(data: Dictionary)
signal lifted
const DROP_OUTLINE = preload("res://assets/art/ui/antique-gold-v1/card-drop-outline.svg")
const ROOT = "res://assets/art/ui/antique-gold-v1/"
var definition: Dictionary = {}
var inline_editor: HBoxContainer
var placed_badge: Label
var label_text: String = ""
var unavailable: bool = false
var initialized_unavailable: bool = false
var alternative: bool = false
var initialized_alternative: bool = false
var drag_enabled: bool = false
var drag_source: Dictionary = {}
var drag_caption: String = ""
var selected: bool = false
var drop_hover: bool = false
var drop_enabled: bool = false
var accepts_card: Callable
var light := 0.0:
	set(value):
		light = value
		queue_redraw()
var fade: Tween
func highlight(active: bool) -> void:
	if fade: fade.kill()
	fade = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_property(self,"light",1.0 if active and not unavailable else 0.0,.12)
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and drop_hover:
		drop_hover = false
		queue_redraw()
var texture: Texture2D
var icon: Texture2D
func _ready() -> void:
	custom_minimum_size.y = 86
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture = load(ROOT+"card-"+("alternative" if alternative else str(definition.get("kind","target")))+".png")
	icon = load(ROOT+"kind-"+str(definition.get("kind","target"))+".png")
	mouse_entered.connect(func(): highlight(true))
	mouse_exited.connect(func(): highlight(false); drop_hover = false; queue_redraw())
	placed_badge = Label.new(); placed_badge.text = "配置中"; placed_badge.add_theme_color_override("font_color",Color("ffefad")); placed_badge.add_theme_font_size_override("font_size",12); placed_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; placed_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; placed_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE; var badge_style = StyleBoxFlat.new(); badge_style.bg_color = Color("123d35"); badge_style.border_color = Color("c5a95d"); badge_style.set_border_width_all(1); placed_badge.add_theme_stylebox_override("normal",badge_style); add_child(placed_badge)
	if unavailable:
		var shader = Shader.new(); shader.code = "shader_type canvas_item; void fragment(){ vec4 c=texture(TEXTURE,UV)*COLOR; float g=dot(c.rgb,vec3(.299,.587,.114)); COLOR=vec4(vec3(g)*.65,c.a); }"
		var gray = ShaderMaterial.new(); gray.shader = shader; material = gray
func _process(_delta: float) -> void:
	if placed_badge != null and texture != null:
		var dimensions = texture.get_size()*minf(size.x/texture.get_width(),size.y/texture.get_height()); placed_badge.visible = unavailable; placed_badge.position = (size-dimensions)*.5+dimensions*Vector2(.67,.66); placed_badge.size = Vector2(dimensions.x*.25,dimensions.y*.25)
	if inline_editor != null and texture != null:
		var dimensions = texture.get_size()*minf(size.x/texture.get_width(),size.y/texture.get_height())
		inline_editor.position = (size-dimensions)*0.5+dimensions*Vector2(.28,.36)
		inline_editor.size = Vector2(dimensions.x*.65,dimensions.y*.32)
	if unavailable != initialized_unavailable:
		initialized_unavailable = unavailable
		var shader = Shader.new(); shader.code = "shader_type canvas_item; void fragment(){ vec4 c=texture(TEXTURE,UV)*COLOR; float g=dot(c.rgb,vec3(.299,.587,.114)); COLOR=vec4(vec3(g)*.65,c.a); }"
		var gray = ShaderMaterial.new(); gray.shader = shader; material = gray if unavailable else null
		queue_redraw()
	if alternative != initialized_alternative:
		initialized_alternative = alternative
		texture = load(ROOT+"card-"+("alternative" if alternative else str(definition.kind))+".png")
		queue_redraw()
func _draw() -> void:
	if texture == null: return
	var bounds = Rect2(Vector2.ZERO,size)
	var ratio = minf(size.x/texture.get_width(),size.y/texture.get_height())
	var dimensions = texture.get_size()*ratio
	var origin = (size-dimensions)*0.5
	draw_texture_rect(texture,Rect2(origin,dimensions),false,Color(1.35,1.35,1.35) if drop_hover else Color.WHITE.lerp(Color(1.22,1.22,1.22),light))
	if selected or drop_hover:
		draw_texture_rect(DROP_OUTLINE,Rect2(origin,dimensions),false)
	var font = get_theme_default_font()
	var color = Color("f1dfb4")
	var kind_name = {"target":"ターゲットカード","condition":"条件カード","action":"アクションカード","skill":"スキルカード"}.get(definition.get("kind","target"),"")
	var title_size = 9
	var body_size = 13
	var label = label_text if label_text != "" else str(definition.get("name",""))
	var center = origin+Vector2(dimensions.x*0.59,0)
	draw_string(font,center+Vector2(-font.get_string_size(kind_name,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x*0.5,dimensions.y*0.17),kind_name,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size,color)
	while font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x > dimensions.x*0.67 and body_size > 10: body_size -= 1
	if inline_editor == null: draw_string(font,center+Vector2(-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x*0.5,dimensions.y*0.58),label,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size,color)
	var rarity = str(definition.get("rarity","NORMAL")); var rarity_size = 8
	draw_string(font,center+Vector2(-font.get_string_size(rarity,HORIZONTAL_ALIGNMENT_LEFT,-1,rarity_size).x*0.5,dimensions.y*0.91),rarity,HORIZONTAL_ALIGNMENT_LEFT,-1,rarity_size,color)
	if icon != null:
		var icon_size = dimensions.y*0.4
		draw_texture_rect(icon,Rect2(origin+Vector2(dimensions.x*0.115-icon_size/2,dimensions.y*0.5-icon_size/2),Vector2.ONE*icon_size),false)
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not unavailable and not get_viewport().gui_is_dragging(): chosen.emit(); accept_event()
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed: alternate.emit(); accept_event()
func _get_drag_data(_at_position: Vector2):
	if not drag_enabled or unavailable: return null
	lifted.emit()
	var preview = get_script().new(); preview.definition = definition.duplicate(true); preview.label_text = drag_caption if drag_caption != "" else label_text; preview.alternative = alternative; preview.custom_minimum_size = Vector2(220,86); preview.size = Vector2(220,86); preview.mouse_filter = Control.MOUSE_FILTER_IGNORE; set_drag_preview(preview)
	var source = drag_source.duplicate(true); source.card = definition.get("key",""); return source
func _can_drop_data(_at_position: Vector2,data) -> bool:
	var compatible = drop_enabled and data is Dictionary and data.has("card")
	if compatible:
		var kind = str(data.card).split(":")[0]; compatible = kind == definition.kind or (kind in ["skill","action"] and definition.kind in ["skill","action"])
	if compatible and accepts_card.is_valid(): compatible = accepts_card.call(data)
	if drop_hover != compatible:
		drop_hover = compatible
		queue_redraw()
	return compatible
func _drop_data(_at_position: Vector2,data) -> void:
	drop_hover = false; queue_redraw(); card_dropped.emit(data)
