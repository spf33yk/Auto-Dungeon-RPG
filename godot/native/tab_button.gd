extends Button
var connected: bool = false
var frame: StyleBox
func _ready() -> void:
	clip_contents = true
	for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
	custom_minimum_size = Vector2(120,32)
	mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
func _draw() -> void:
	if frame != null: draw_style_box(frame,Rect2(Vector2.ZERO,Vector2(size.x,size.y+24 if connected else size.y)))
