extends SceneTree
const E = preload("res://native/effect_presentation.gd")
const V = preload("res://native/values.gd")
var failures: int = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; if failures <= 6: push_error(message)
func near(a: float,b: float) -> bool: return absf(a-b) < .00001
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var data = V.read_json("res://tests/effects-reference.json"); var format = V.read_json("res://data/effects.json")
	for sample in data.frames:
		var frame = E.frame(sample.time,format,sample.reduced); check(frame.alive == sample.frame.alive,"Effect expiry differs")
		if frame.alive: check(frame.index == sample.frame.index and near(frame.opacity,sample.frame.opacity),"Frame boundary or alpha differs")
	for sample in data.boxes:
		var bounds = E.box(format.skills[sample.id],Vector2(314.5,271.25),format,sample.size)
		check(bounds.position.distance_to(Vector2(sample.box.x,sample.box.y)) < .00001 and near(bounds.size.x,sample.box.width) and near(bounds.size.y,sample.box.height),"Accepted skill anchor differs: "+sample.id)
	for sample in data.heroes:
		var definition = V.read_json("res://assets/art/characters/"+sample.actor+"-march64-v1/sprites.json"); check(E.hero_center(Vector2(3.25,6.5),definition,Vector2(4,-2),format,sample.size).distance_to(Vector2(sample.center.x,sample.center.y)) < .00001,"Hero body center differs")
	for sample in data.enemies: check(E.enemy_center(Rect2(96,64,sample.size,sample.size),sample.index,format).distance_to(Vector2(sample.center.x,sample.center.y)) < .00001,"Enemy artwork center differs")
	for sample in data.traps:
		var draws = E.trap_draws(sample.event,sample.time,sample.reduced); check(draws.size() == sample.draws.size(),"Trap destination or expiry differs")
		for i in mini(draws.size(),sample.draws.size()):
			var d = draws[i]; var expected = sample.draws[i]; var actual = [int(d.index)%3*128,int(int(d.index)/3)*128,128,128,d.rect.position.x,d.rect.position.y,d.rect.size.x,d.rect.size.y]
			for n in 8:
				check(absf(actual[n]-expected.values[n]) < .0001,"Trap source/scale/rise differs")
			check(near(d.alpha,expected.alpha),"Trap alpha differs")
	var engine = load("res://native/engine.gd").new(); engine.new_game(808)
	for sample in data.warnings: check(E.warning_tiles(sample.state,sample.enemy,engine.data.bossSkills) == sample.tiles,"Boss warning ring, walls or edge differs")
	var actor = {"baseId":"enemy-0-0","x":6,"y":5}; var state = {"enemies":[actor]}; var roster = [{"actor":actor,"x":6,"y":5}]
	actor.x = 20; actor.y = 20
	var event = {"id":"warp","side":"enemy","from":{"x":6,"y":5},"caster":{"x":20,"y":20},"targets":[]}
	var binding = E.bindings(event,roster,state,format)[0]; check(is_same(binding.actor,actor),"Teleport must retain original caster identity")
	event = {"id":"sweep","side":"hero","caster":{"x":5,"y":5},"targets":[{"x":6,"y":5},{"x":5,"y":6}]}
	var bound = E.bindings(event,roster,state,format); check(bound.size() == 2 and is_same(bound[0].actor,actor),"Area attack preserves every victim")
	event.targets = []; bound = E.bindings(event,roster,state,format); check(bound.size() == 1 and bound[0].kind == "hero","Missed cast stays on caster")
	event.id = "boss-b20"; event.ground = {"x":8,"y":9}; bound = E.bindings(event,roster,state,format); check(bound[0].kind == "ground" and bound[0].at == Vector2(8,9),"Missed boss attack remains on warned ground")
	if failures == 0: print("NATIVE_EFFECTS_PASS 99 anchors, 52 boundaries, 240 trap samples, both actors, binding identity, boss warning cells")
	quit(1 if failures > 0 else 0)
