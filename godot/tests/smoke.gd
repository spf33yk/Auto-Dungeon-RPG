extends SceneTree

const ConditionDemo = preload("res://scripts/condition_demo.gd")

func _initialize() -> void:
	assert(ConditionDemo.describe("enemy", 50).contains("敵のHP"))
	assert(ConditionDemo.describe("self", 50).contains("自分のHP"))
	assert(ConditionDemo.matches("enemy", 50, 70, 40))
	assert(not ConditionDemo.matches("self", 50, 70, 40))
	assert(ConditionDemo.matches("self", 50, 50, 99))
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://config/sounds.json"))
	assert(list.size() == 33)
	for sound in list:
		assert(ResourceLoader.exists(sound.path), "Missing audio: " + sound.path)
	var scene: PackedScene = load("res://scenes/main.tscn")
	assert(scene != null)
	print("GODOT_SMOKE_PASS: HP owners, boundaries, 33 audio assets, main scene")
	quit(0)
