extends Control
signal chosen
signal alternate
signal card_dropped(key: String)
const ROOT = "res://assets/art/ui/antique-gold-v1/"
var definition: Dictionary = {}
var inline_editor: HBoxContainer
var label_text: String = ""
var unavailable: bool = false
var initialized_unavailable: bool = false
var alternative: bool = false
var initialized_alternative: bool = false
var drag_enabled: bool = false
var drop_enabled: bool = false
var hovered: bool = false
var texture: Texture2D
var icon: Texture2D
func _ready() -> void:
	custom_minimum_size.y = 86
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture = load(ROOT+"card-"+("alternative" if alternative else str(definition.get("kind","target")))+".png")
	icon = load(ROOT+"kind-"+str(definition.get("kind","target"))+".png")
	mouse_entered.connect(func(): hovered = true; queue_redraw())
	mouse_exited.connect(func(): hovered = false; queue_redraw())
	if unavailable:
		var shader = Shader.new(); shader.code = "shader_type canvas_item; void fragment(){ vec4 c=texture(TEXTURE,UV)*COLOR; float g=dot(c.rgb,vec3(.299,.587,.114)); COLOR=vec4(vec3(g)*.65,c.a); }"
		var gray = ShaderMaterial.new(); gray.shader = shader; material = gray
func _process(_delta: float) -> void:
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
	draw_texture_rect(texture,Rect2(origin,dimensions),false,Color(1.2,1.2,1.2) if hovered and not unavailable else Color.WHITE)
	var font = get_theme_default_font()
	var color = Color("f1dfb4")
	var kind_name = {"target":"ターゲットカード","condition":"条件カード","action":"アクションカード","skill":"スキルカード"}.get(definition.get("kind","target"),"")
	var title_size = clampi(int(dimensions.y*0.115),9,14)
	var body_size = clampi(int(dimensions.y*0.18),13,20)
	var label = label_text if label_text != "" else str(definition.get("name",""))
	var center = origin+Vector2(dimensions.x*0.59,0)
	draw_string(font,center+Vector2(-font.get_string_size(kind_name,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x*0.5,dimensions.y*0.17),kind_name,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size,color)
	while font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x > dimensions.x*0.67 and body_size > 10: body_size -= 1
	if inline_editor == null: draw_string(font,center+Vector2(-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x*0.5,dimensions.y*0.58),label,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size,color)
	var rarity = str(definition.get("rarity","NORMAL")); var rarity_size = clampi(int(dimensions.y*0.105),8,12)
	draw_string(font,center+Vector2(-font.get_string_size(rarity,HORIZONTAL_ALIGNMENT_LEFT,-1,rarity_size).x*0.5,dimensions.y*0.91),rarity,HORIZONTAL_ALIGNMENT_LEFT,-1,rarity_size,color)
	if icon != null:
		var icon_size = dimensions.y*0.4
		draw_texture_rect(icon,Rect2(origin+Vector2(dimensions.x*0.115-icon_size/2,dimensions.y*0.5-icon_size/2),Vector2.ONE*icon_size),false)
	if unavailable:
		var mark = "配置中"; var position = origin+Vector2(dimensions.x*0.68,dimensions.y*0.63)
		draw_rect(Rect2(position,Vector2(dimensions.x*0.23,dimensions.y*0.23)),Color("123d35"))
		draw_string(font,position+Vector2(5,dimensions.y*0.17),mark,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("fff0b5"))
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not unavailable: chosen.emit(); accept_event()
		if event.button_index == MOUSE_BUTTON_RIGHT: alternate.emit(); accept_event()
func _get_drag_data(_at_position: Vector2):
	if not drag_enabled or unavailable: return null
	var preview = TextureRect.new(); preview.texture = texture; preview.custom_minimum_size = Vector2(220,86); preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	set_drag_preview(preview)
	return {"card":definition.get("key","")}
func _can_drop_data(_at_position: Vector2,data) -> bool:
	return drop_enabled and data is Dictionary and data.has("card")
func _drop_data(_at_position: Vector2,data) -> void:
	card_dropped.emit(str(data.card))
