extends SceneTree
const Feedback = preload("res://native/combat_feedback.gd")
const V = preload("res://native/values.gd")
var failed: bool = false
func check(value: bool,message: String) -> void:
	if not value and not failed: failed = true; push_error(message)
func near(a: float,b: float) -> bool: return absf(a-b) < .00001
func _initialize() -> void:
	for sample in V.read_json("res://tests/combat-reference.json"):
		var actor = {"x":6,"y":5,"hp":0,"boss":sample.boss,"type":"slime"}; var other = {"x":5,"y":6,"hp":20}; var state = {"enemies":[other]}; var before = JSON.stringify(state)
		var f = Feedback.new(); f.queue(sample.hits,[actor,other],state,sample.speed,300,minf(360,300/sample.speed))
		check(f.events.filter(func(e): return e.stop > 0).size() == (0 if sample.speed >= 4 else 1),"One hit stop per batch")
		for frame in sample.frames:
			var fired = f.advance(frame.time,sample.reduced); var enemy = f.presentation(actor,false,sample.reduced); var hero = f.presentation(null,true,sample.reduced); var shake = f.shake(true,sample.reduced)
			check(near(f.time,frame.clock) and near(f.actor_time,frame.actorTime) and near(f.hold_until,frame.hold),"Combat clocks and stop differ")
			check(fired.map(func(e): return e.id) == frame.fired,"Impact contact differs")
			check(enemy.offset.distance_to(Vector2(frame.enemy.offsetX,frame.enemy.offsetY)) < .00001 and enemy.flash == frame.enemy.flash,"Enemy reaction differs")
			check(hero.offset.distance_to(Vector2(frame.hero.offsetX,frame.hero.offsetY)) < .00001 and not hero.flash,"Hero reaction differs")
			check(shake.distance_to(Vector2(frame.shake.x,frame.shake.y)) < .00001 and f.shake(false) == Vector2.ZERO,"Shake differs or ignores setting")
			check(f.ghosts(state.enemies).size() == frame.ghosts and near(f.ghost_opacity(actor),frame.opacity),"Defeated actor fade differs")
		check(JSON.stringify(state) == before and actor.hp == 0,"Presentation must not change actors or game state")
	if not failed: print("NATIVE_COMBAT_PASS 16 reference cases; contact, clocks, stop, knock, flash, shake, defeated actors")
	quit(1 if failed else 0)
