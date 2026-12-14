extends HBoxContainer
signal card_dropped(data: Dictionary)
signal row_dropped(from: int)
var accepts_card: Callable
var highlighted := false
func set_highlight(active: bool) -> void:
	if highlighted == active: return
	highlighted = active
	queue_redraw()
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT_SELF: set_highlight(false)
var interactive: bool = true
const ROOT = "res://assets/art/ui/antique-gold-v1/"
var priority: int = 1
var left = preload("res://assets/art/ui/antique-gold-v1/tray-left.png")
var right = preload("res://assets/art/ui/antique-gold-v1/tray-right.png")
var middle = preload("res://assets/art/ui/antique-gold-v1/tray-middle.png")
func _ready() -> void:
	add_theme_constant_override("separation",-8)
	add_theme_constant_override("margin_left",60)
	custom_minimum_size.y = 110
	queue_redraw()
func _draw() -> void:
	var h = size.y
	var tint = Color(1.5,1.35,1.1) if highlighted else Color.WHITE
	var ratio = h/323.0
	var lw = left.get_width()*ratio; var rw = right.get_width()*ratio
	var cursor = lw
	while cursor < size.x-rw:
		var width = minf(middle.get_width()*ratio,size.x-rw-cursor)
		draw_texture_rect_region(middle,Rect2(Vector2(cursor,0),Vector2(width,h)),Rect2(Vector2.ZERO,Vector2(width/ratio,323)),tint)
		cursor += width
	draw_texture_rect(left,Rect2(Vector2.ZERO,Vector2(lw,h)),false,tint)
	draw_texture_rect(right,Rect2(Vector2(size.x-rw,0),Vector2(rw,h)),false,tint)
	var font = get_theme_default_font(); var value = str(priority)
	draw_string(font,Vector2(lw*0.5-font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x*0.5,h*0.57),value,HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("f1dfb4"))
func _can_drop_data(_at_position: Vector2,data) -> bool:
	var allowed: bool = interactive and data is Dictionary and (data.has("card") or data.get("origin","") == "row")
	if allowed and data.has("card") and accepts_card.is_valid(): allowed = accepts_card.call(data)
	set_highlight(allowed)
	return allowed
func _drop_data(_at_position: Vector2,data) -> void:
	if data.get("origin","") == "row": row_dropped.emit(int(data.row))
	else: card_dropped.emit(data)
func _get_drag_data(position: Vector2):
	if not interactive or position.x > 55: return null
	var label = Label.new(); label.text = "優先度 "+str(priority); set_drag_preview(label); return {"origin":"row","row":priority-1}
