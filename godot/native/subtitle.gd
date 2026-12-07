extends Label
signal completed
var full_text: String = ""
var elapsed: float = 0.0
var caret: bool = true
func _ready() -> void:
	text = ""; mouse_filter = Control.MOUSE_FILTER_IGNORE
func _process(delta: float) -> void:
	if elapsed < full_text.length()*.045:
		elapsed += delta; paint()
		if elapsed >= full_text.length()*.045: completed.emit()
func paint() -> void:
	text = full_text.substr(0,int(elapsed/.045))+("  ▼" if is_complete() and caret else "")
func is_complete() -> bool: return elapsed >= full_text.length()*.045
func finish() -> void:
	elapsed = full_text.length()*.045; paint()
