extends SceneTree
const E = preload("res://native/engine.gd")
func require_true(value: bool,label: String) -> void:
	if not value: push_error(label); quit(1)
func boss(floor_id: int) -> RefCounted:
	var e = E.new(); e.new_game(808); e.state.profile.normalClears = 1; e.state.floor = floor_id; e.make_floor(); e.state.phase = "explore"
	var b = e.state.enemies[0]; e.state.player = {"x":b.x+1,"y":b.y}; b.hp = int(floor(b.maxHp*e.data.bossSkills[b.baseId].hpRatio)); return e
func _initialize() -> void:
	var e = E.new(); e.new_game(808); e.state.phase = "prepare"
	e.grant_card("skill:scout"); e.add_rule()
	require_true(e.set_rule(0,E.make_rule("self",[],"skill","scout")),"first skill placement")
	require_true(not e.set_rule(1,E.make_rule("self",[],"skill","scout")),"duplicate skill rejected")
	var disabled = e.state.orders[0].duplicate(true); disabled.disabled = true; require_true(e.set_rule(0,disabled),"disable row")
	require_true(e.add_rule(),"disabled row does not consume capacity")
	require_true(not e.set_rule(0,E.make_rule("self",[],"skill","scout")),"cannot enable past active capacity")
	e.state.enemies = [{"id":"boss-b20","baseId":"boss-b20","hp":50,"maxHp":100,"boss":true,"x":e.state.player.x+1,"y":e.state.player.y}]
	e.state.hp = 27
	var rule = E.make_rule("self",[{"id":"hp-below","value":50,"subject":"self"}])
	require_true(e.conditions_match(rule,e.state.player),"self HP 50 boundary")
	e.state.hp = 28; require_true(not e.conditions_match(rule,e.state.player),"self HP above boundary")
	rule.conditions[0].subject = "enemy"; require_true(e.conditions_match(rule,e.state.player),"enemy HP independent from actor")
	e.state.enemies[0].hp = 51; require_true(not e.conditions_match(rule,e.state.player),"enemy HP above boundary")
	e.state.enemies.clear(); require_true(not e.conditions_match(rule,e.state.player),"unseen enemy HP does not match")
	for f in [11,21,30]:
		var b = boss(f); var enemy = b.state.enemies[0]; var hp = b.state.hp
		require_true(b.boss_action(enemy,true),"boss begins charge")
		require_true(enemy.has("bossCast"),"boss cast saved")
		var release = enemy.bossCast.releaseAt; b.state.steps = release-1
		b.boss_action(enemy,false); require_true(b.state.hp == hp,"no premature boss damage")
		b.state.steps = release
		if f == 11: b.state.player.x += 1
		if f == 30: b.state.hp = int(ceil(b.max_hp()*0.5))+1
		var before = b.state.hp; b.boss_action(enemy,false)
		require_true(b.state.hp == before,"boss counterplay works B"+str(31-f))
		require_true(not b.boss_action(enemy,true),"boss once per battle")
	print("NATIVE_RULES_AND_BOSSES_PASS")
	quit(0)
