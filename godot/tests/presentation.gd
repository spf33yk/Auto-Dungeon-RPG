extends SceneTree
const P = preload("res://native/map_presentation.gd")
const C = preload("res://native/character_view.gd")
const V = preload("res://native/values.gd")
const A = preload("res://native/atmosphere.gd")
var failed = false
func check(value: bool,message: String) -> void:
	if not value: failed = true; push_error(message)
func _initialize() -> void:
	var reference = V.read_json("res://tests/presentation-reference.json")
	for sample in reference.camera: check(absf(P.camera_scale(Vector2(sample.width,sample.height),sample.fog,sample.zoom)-sample.scale) < .000001,"Camera scale differs")
	for sample in reference.timing:
		var definition = V.read_json("res://assets/art/characters/"+sample.actor+"-march64-v1/sprites.json")
		check(absf(P.turn_seconds(sample.speed)-sample.turn) < .000001,"Turn interval differs")
		check(absf(P.move_seconds(sample.speed)-sample.move) < .000001,"Move timing differs")
		check(absf(C.attack_seconds(definition,sample.speed)-sample.attack) < .000001,"Actor attack timing differs")
	for sample in reference.movement:
		check(P.position(Vector2(1,2),Vector2(2,2),sample.progress*.19,.19).distance_to(Vector2(sample.x,sample.y)) < .00001,"Movement easing differs")
	check(P.position(Vector2(1,2),Vector2(20,20),.01,.19) == Vector2(20,20),"Teleport must not sweep through walls")
	for sample in reference.attacks:
		var actual = P.enemy_attack(sample.progress,Vector2(sample.x,sample.y))
		check(actual.offset.distance_to(Vector2(sample.frame.offsetX,sample.frame.offsetY)) < .00001 and absf(actual.opacity-sample.frame.effectOpacity) < .00001,"Enemy attack presentation differs")
	for sample in reference.minimap:
		var tiles = P.minimap_tiles(sample.state); tiles.sort_custom(func(a,b): return a.y < b.y if a.y != b.y else a.x < b.x)
		check(tiles == sample.tiles,"Entered rooms, walls or mapped tiles differ")
	for sample in reference.shade:
		var stops = A.shade_stops(sample.brightness)
		for i in 4: check(absf(stops[i]-sample.stops[i]) < .000001,"Brightness gradient differs")
	var noise = A.noise_values()
	for i in noise.size(): check(absf(noise[i]-reference.noise[i]) < .000001,"Mist noise differs")
	for sample in reference.idle: check(A.enemy_idle(sample.time,A.enemy_phase(sample.actor.baseId,sample.actor.x,sample.actor.y),sample.blocked) == sample.pose,"Enemy feet or idle timing differs")
	for sample in reference.damage:
		var frame = P.damage_frame(sample.time,sample.stack)
		check(frame.alive == sample.frame.alive and absf(frame.alpha-sample.frame.alpha) < .000001 and absf(frame.rise-sample.frame.rise) < .000001,"Damage fade or stacking differs")
	var view = load("res://native/map_view.gd").new(); view.engine = load("res://native/engine.gd").new(); view.engine.new_game(808); view.engine.state.phase = "explore"
	var target = Vector2(view.engine.state.player.x,view.engine.state.player.y); view.begin_motion(target-Vector2.RIGHT); view._process(.09)
	check(view.visual_position().distance_to(target) > 0 and view.visual_position().distance_to(target-Vector2.RIGHT) > 0,"Movement must interpolate between tiles")
	var position = view.visual_position(); var time = view.elapsed; var idle = view.idle_clock; view.pause_effects = true; view._process(.5)
	check(view.elapsed == time and view.visual_position() == position and view.idle_clock > idle,"Pause freezes movement and effects while idle footsteps continue")
	view.free()
	if not failed: print("NATIVE_PRESENTATION_PASS camera, timing, movement, enemy attacks, minimap; both actors")
	quit(1 if failed else 0)
