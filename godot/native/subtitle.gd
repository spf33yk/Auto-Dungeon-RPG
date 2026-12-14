extends Label
signal completed
var full_text: String = ""
var elapsed: float = 0.0
var caret: bool = true
func _ready() -> void:
	text = full_text+("  ▼" if caret else ""); visible_characters = 0; mouse_filter = Control.MOUSE_FILTER_IGNORE
func _process(delta: float) -> void:
	if elapsed < full_text.length()*.045:
		elapsed += delta; paint()
		if elapsed >= full_text.length()*.045: completed.emit()
func paint() -> void:
	visible_characters = -1 if is_complete() else int(elapsed/.045)
func is_complete() -> bool: return elapsed >= full_text.length()*.045
func finish() -> void:
	elapsed = full_text.length()*.045; paint()
