extends SceneTree
const Character = preload("res://native/character_view.gd")
const Values = preload("res://native/values.gd")
func _initialize() -> void:
	for entry in Values.read_json("res://tests/characters-reference.json"):
		var definition = Values.read_json("res://assets/art/characters/"+entry.actor+"-march64-v1/sprites.json"); var box = Character.draw_box(definition,Vector2(1,2))
		if not box.position.is_equal_approx(Vector2(entry.box.x,entry.box.y)) or not box.size.is_equal_approx(Vector2(entry.box.width,entry.box.height)): push_error("Character world size differs: "+entry.actor); quit(1); return
		var foot = box.position+Vector2(definition.anchor[0],definition.anchor[1])*64.0/definition.tileSize*definition.displayScale
		if not foot.is_equal_approx(Vector2(96,192)): push_error("Character feet drift: "+entry.actor); quit(1); return
		for sample in entry.samples:
			if Character.pose(definition,sample.time,sample.state) != sample.pose: push_error("Character cycle differs: "+entry.actor); quit(1); return
		for attack in entry.attacks:
			var offset = Character.attack_offset(definition,attack.direction,attack.progress)
			if offset.distance_to(Vector2(attack.visual.offsetX,attack.visual.offsetY)) > .001: push_error("Character lunge differs: "+entry.actor); quit(1); return
	print("NATIVE_CHARACTER_PARITY_PASS both approved actors, feet, 800ms cycle, four directions, attack lunge"); quit(0)
