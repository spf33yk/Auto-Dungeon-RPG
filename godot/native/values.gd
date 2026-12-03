extends RefCounted
static func normalize(value):
	if value is Array:
		return value.map(func(v): return normalize(v))
	if value is Dictionary:
		var out = {}
		for key in value: out[key] = normalize(value[key])
		return out
	if typeof(value) == TYPE_FLOAT and is_finite(value) and value == floor(value):
		return int(value)
	return value
static func read_json(file: String):
	return normalize(JSON.parse_string(FileAccess.get_file_as_string(file)))
