extends Control
var definition: Dictionary
var description: String
var frame = preload("res://assets/art/ui/augments-v1/frame.png")
var icon: Texture2D
func _ready() -> void:
	custom_minimum_size = Vector2(240,390)
	icon = load("res://assets/art/ui/build-themes-v2/"+definition.id+".webp")
	resized.connect(queue_redraw)
func _draw() -> void:
	var factor = minf(size.x/frame.get_width(),size.y/frame.get_height())
	var dimensions = frame.get_size()*factor; var origin = (size-dimensions)*0.5
	var polygon = PackedVector2Array()
	for i in 25:
		var angle = PI+PI*i/24.0
		polygon.append(origin+Vector2(.5+.37*cos(angle),.29+.14*sin(angle))*dimensions)
	for p in [Vector2(.87,.90),Vector2(.77,.95),Vector2(.23,.95),Vector2(.13,.90)]: polygon.append(origin+p*dimensions)
	draw_colored_polygon(polygon,Color.BLACK)
	draw_texture_rect(frame,Rect2(origin,dimensions),false)
	if icon != null:
		var icon_size = minf(dimensions.x*.22,dimensions.y*.18)
		draw_texture_rect(icon,Rect2(origin+Vector2((dimensions.x-icon_size)/2,dimensions.y*.23),Vector2.ONE*icon_size),false)
	var font = get_theme_default_font(); var width = dimensions.x*.66
	var name_text = definition.name; var font_size = 19
	draw_string(font,origin+Vector2(dimensions.x*.5-font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x/2,dimensions.y*.46),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("f0dfb6"))
	var wrapped = ""; var line = ""
	for c in description:
		if c == "\n": wrapped += line+"\n"; line = ""; continue
		if font.get_string_size(line+c,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x > width: wrapped += line+"\n"; line = ""
		line += c
	wrapped += line
	draw_multiline_string(font,origin+Vector2(dimensions.x*.17,dimensions.y*.53),wrapped,HORIZONTAL_ALIGNMENT_CENTER,width,15,10,Color("e7d6ad"))
