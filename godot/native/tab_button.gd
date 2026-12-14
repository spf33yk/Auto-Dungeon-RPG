extends Button
var connected: bool = false
var frame: StyleBox
func _ready() -> void:
	clip_contents = true
	var inset = StyleBoxEmpty.new()
	inset.content_margin_left = 14
	inset.content_margin_right = 14
	for state in ["normal","hover","pressed","hover_pressed","focus"]: add_theme_stylebox_override(state,inset)
	custom_minimum_size = Vector2(120,32)
	mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
func _draw() -> void:
	if frame != null: draw_style_box(frame,Rect2(Vector2.ZERO,Vector2(size.x,size.y+24 if connected else size.y)))
