extends Control
var view
func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	if is_instance_valid(view): view.draw_overlay()
