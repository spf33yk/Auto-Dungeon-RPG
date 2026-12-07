extends Control
var case_texture = preload("res://assets/art/ui/codex-case-v1/continuous-case.png")
var paper_texture = preload("res://assets/art/ui/antique-gold-v1/book.png")
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
func _draw() -> void:
	var factor = minf(size.x/1200.0,size.y/798.0)
	var origin = (size-Vector2(1200,798)*factor)*0.5
	draw_set_transform(origin,0,Vector2.ONE*factor)
	draw_texture_rect_region(case_texture,Rect2(8,0,585,798),Rect2(40,16,704,960))
	draw_texture_rect_region(case_texture,Rect2(607,0,585,798),Rect2(844,16,704,960))
	draw_texture_rect_region(case_texture,Rect2(584,0,32,798),Rect2(744,16,100,960))
	var source = Rect2(250,270,320,420)
	for x in [58,600]:
		draw_texture_rect_region(paper_texture,Rect2(x,29,542,710),source,Color(1.08,1.06,1.02))
	draw_line(Vector2(600,30),Vector2(600,740),Color("695039"),3)
	draw_set_transform(Vector2.ZERO)
