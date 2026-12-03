extends SceneTree
const E = preload("res://native/engine.gd")
func fixture() -> RefCounted:
	var e = E.new(); e.new_game(808)
	e.state.phase = "prepare"
	e.state.player = {"x":10,"y":10}; e.state.stairs = {"x":13,"y":10}
	e.state.grid = E.Map.empty_grid(47,35,1); e.state.seen = E.Map.empty_grid(47,35,true); e.state.visited = E.Map.empty_grid(47,35,false)
	e.state.hp = 20
	e.state.enemies.clear(); e.spawn_enemy(e.data.monsters[0],{"x":11,"y":10}); e.state.enemies[0].hp = 500; e.state.enemies[0].maxHp = 1000
	e.state.items = [{"type":"fragment","x":10,"y":10}]; e.state.traps.clear(); e.state.obstacles.clear()
	return e
func _initialize() -> void:
	var count = 0
	for c in E.new().data.skills:
		for enemy_actor in [false,true]:
			if enemy_actor and c.id in ["trap-step","treasure-bet","homeward"]: continue
			var e = fixture(); var actor = e.state.enemies[0] if enemy_actor else {}
			if not E.Skills.cast(e,c.id,actor): push_error("Skill did not cast "+c.id); quit(1); return
			if E.Skills.cast(e,c.id,actor): push_error("Skill repeated "+c.id); quit(1); return
			count += 1
	for a in E.new().data.augments:
		var e = fixture(); e.state.augments = [a.id]
		e.stats(); e.update_passives(); e.hit_hero(e.state.enemies[0]); e.attack_enemy(e.state.enemies[0])
		for value in e.params(a.id).values():
			if not is_finite(float(value)): push_error("Invalid augment "+a.id); quit(1); return
	print("NATIVE_SKILLS_PASS ",count," hero/enemy casts; 30 augment smoke cases")
	quit(0)

