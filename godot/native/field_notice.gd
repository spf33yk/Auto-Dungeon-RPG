extends RefCounted
# The field notice is independent of the atlas lifetime and never blocks a turn.
const DURATION: float = 3.2
var messages: Array = []
var remaining: float = 0.0
func push(message: String) -> void:
	if message.is_empty(): return
	if messages.is_empty(): remaining = DURATION
	messages.append(message)
func advance(seconds: float) -> void:
	var delta = maxf(0,seconds)
	while not messages.is_empty() and delta >= remaining:
		delta -= remaining; messages.pop_front(); remaining = DURATION if not messages.is_empty() else 0.0
	if not messages.is_empty(): remaining -= delta
func current_text() -> String:
	return messages[0] if not messages.is_empty() else ""
