extends VBoxContainer
signal returned(data: Dictionary)
func _can_drop_data(_position: Vector2,data) -> bool: return data is Dictionary and data.get("origin","") in ["slot","row"]
func _drop_data(_position: Vector2,data) -> void: returned.emit(data)
