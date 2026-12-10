extends RefCounted
const ATTACKS = ["palm","one-thought","frenzy","bite","blood-cut","sweep","life-burn","shield-bash","coin-strike","life-bet","all-in"]
static func visible(engine,actor: Dictionary = {}) -> Array:
	if actor.is_empty(): return engine.visible_enemies()
	var s = engine.state
	var sight = maxi(2,6+int(engine.buff("sight",actor)-engine.buff("sightFatigue",actor))-(2 if engine.trap_active("mist",actor) else 0))
	return [s.player] if maxi(absi(s.player.x-actor.x),absi(s.player.y-actor.y)) <= sight and engine.line_of_sight(actor,s.player) else []
static func steps(engine,actor: Dictionary = {}) -> Array:
	var s = engine.state
	var center = s.player if actor.is_empty() else actor
	var cells = []
	for d in [Vector2i.DOWN,Vector2i.UP,Vector2i.RIGHT,Vector2i.LEFT]:
		var p = engine.point(engine.pos(center)+d)
		if engine.walk(p) and not s.enemies.any(func(e): return e != actor and engine.pos(e) == engine.pos(p)) and (actor.is_empty() or engine.pos(p) != engine.pos(s.player)) and not s.obstacles.any(func(o): return engine.pos(o) == engine.pos(p)): cells.append(p)
	return cells
static func adjacent_targets(engine,actor: Dictionary = {}) -> Array:
	if not actor.is_empty(): return engine.adjacent(actor)
	# Skill targeting follows enemy registration order, unlike basic attacks.
	return engine.state.enemies.filter(func(enemy): return engine.distance(enemy,engine.state.player) == 1 and engine.can_see(enemy))
static func treasure_route(engine) -> Dictionary:
	var blocked = engine.visible_enemies().map(func(e): return engine.pos(e))
	for item in engine.state.items:
		if item.type != "fragment" or not engine.state.seen[item.y][item.x]: continue
		var next = engine.route(func(p): return engine.pos(p) == engine.pos(item),{},true,blocked)
		if next != null: return {"item":item,"next":next}
	return {}
static func can_run(engine,id: String,actor: Dictionary = {}) -> bool:
	var s = engine.state
	var hp = s.hp if actor.is_empty() else actor.hp
	var maxhp = engine.max_hp() if actor.is_empty() else actor.maxHp
	if engine.theme().used.has(id): return false
	var flags = s if actor.is_empty() else actor.get("control",{})
	if id == "mend" and flags.get("mended",false) or id == "warp" and flags.get("warped",false): return false
	if not actor.is_empty() and id in ["trap-step","treasure-bet","homeward"]: return false
	if id in ["warp","homeward","waymark","fortune","treasure-bet"] and (engine.trap_active("snare",actor) or engine.buff("root",actor) > 0): return false
	if id in ATTACKS and (engine.buff("attackLock",actor) > 0 or adjacent_targets(engine,actor).is_empty()): return false
	if id in ["blood-cut","life-burn","life-bet"] and hp <= 1: return false
	if id in ["first-aid","breathe","mend"] and hp >= maxhp: return false
	if id in ["focus","guard","shield-stance","iron-stance","warp"] and visible(engine,actor).is_empty(): return false
	if id in ["fortune","waymark"] and steps(engine,actor).is_empty(): return false
	if id == "homeward" and (not s.seen[s.stairs.y][s.stairs.x] or s.enemies.any(func(e): return e.get("boss",false))): return false
	if id == "treasure-bet":
		if treasure_route(engine).is_empty(): return false
	return true
static func cast(engine,id: String,actor: Dictionary = {}) -> bool:
	if not can_run(engine,id,actor): return false
	var s = engine.state
	var t = engine.theme(actor)
	var player = s.player if actor.is_empty() else actor
	var maxhp = engine.max_hp() if actor.is_empty() else actor.maxHp
	var owner = s if actor.is_empty() else actor.get_or_add("control",{})
	var bonus = 1.0
	if actor.is_empty() and engine.has_aug("enlightenment") and (id in ATTACKS or id in ["first-aid","breathe","small-prayer","mend","fortress","gamble-heal"]):
		var earned = maxi(0,int(s.steps/100)-t["悟り消費"])
		bonus *= 1+mini(3,earned)*engine.params("enlightenment").perCharge
		t["悟り消費"] = int(s.steps/100)
	var effect_from = engine.point(engine.pos(player)); var damage_start = s.damageEvents.size()
	var hit = func(target,power: float = 1.0,leech: float = 0.0):
		if actor.is_empty(): engine.attack_enemy(target,power*bonus,id,leech)
		else: engine.hit_hero(actor,power*bonus,id,leech)
	var cost = func(amount: float):
		if actor.is_empty(): s.hp = maxi(1,s.hp-int(ceil(amount)))
		else: actor.hp = maxi(1,actor.hp-int(ceil(amount)))
	var adjacent = adjacent_targets(engine,actor)
	var target = adjacent[0] if not adjacent.is_empty() else {}
	if id == "treasure-bet":
		var route = treasure_route(engine)
		if route.is_empty(): return false
		var next = route.next
		s.player = next
		engine.reveal()
		var item = route.item
		if engine.pos(item) != engine.pos(next): return true
		s.items.erase(item)
		s.shards += 9 if engine.rng() < 0.5 else 0
	engine.theme().used.append(id)
	s.skillUses = engine.theme().used.duplicate()
	match id:
		"scout":
			engine.set_buff("sight",2,10,actor)
			engine.set_buff("sightFatigue",2,3,actor,10)
		"trap-step": t.trapPass = 1
		"first-aid": engine.heal((0.15 if not visible(engine,actor).is_empty() else 0.25)*bonus,actor)
		"warp":
			var dest = engine.warp_destination(actor)
			if dest != null: player.x = dest.x; player.y = dest.y
			owner.warped = true
		"waymark":
			var foes = visible(engine,actor)
			foes.sort_custom(func(a,b): return engine.distance(a,player) < engine.distance(b,player))
			var available = steps(engine,actor)
			if not foes.is_empty(): available.sort_custom(func(a,b): return engine.distance(a,foes[0]) > engine.distance(b,foes[0]))
			if not available.is_empty():
				var before = engine.pos(player)
				var next = available[0]
				player.x = next.x
				player.y = next.y
				var end = engine.pos(next)*2-before
				for p in steps(engine,actor):
					if engine.pos(p) == end: player.x = p.x; player.y = p.y; break
		"homeward": s.player = s.stairs.duplicate()
		"focus":
			engine.set_buff("nextPower",1.3,1,actor)
			owner.unharmedTurns = owner.get("unharmedTurns",0)+3
		"clear-mind":
			if actor.is_empty(): s.hp = maxhp
			else: actor.hp = maxhp
			engine.set_buff("sleep",1,11,actor)
		"breathe": engine.heal((0.25 if s.steps >= 100 else 0.15)*bonus,actor)
		"iron-stance":
			engine.set_buff("defense",3,5,actor)
			engine.set_buff("weakStrike",1,5,actor)
		"palm":
			hit.call(target,2.5 if s.steps >= 100 else 1.5)
			engine.set_buff("weakAttack",1,2,actor,1)
		"one-thought": hit.call(target,minf(4,2+int(s.steps/100)*0.5))
		"blood-offering":
			engine.set_buff("nextPower",1.5,1,actor)
			engine.set_buff("exposed",3,5,actor)
		"frenzy": hit.call(target,2.0 if float(s.hp if actor.is_empty() else actor.hp)/maxhp <= 0.5 else 1.5)
		"bite": hit.call(target,1.0,0.3)
		"blood-cut":
			cost.call(maxhp*0.1)
			hit.call(target,2.5)
		"sweep":
			for e in adjacent: hit.call(e,1.2)
			engine.set_buff("attackLock",1,1,actor,1)
		"life-burn":
			cost.call((s.hp if actor.is_empty() else actor.hp)*0.5)
			hit.call(target,4.0,0.5)
		"small-prayer":
			engine.set_buff("defense",4,5,actor)
			engine.set_buff("root",1,5,actor)
		"shield-stance":
			t.shieldHits = 1
			t.shieldRate = 0.7
		"shield-bash":
			hit.call(target)
			if actor.is_empty(): target.weakenedHits = 1
			else: s.heroWeakenedHits = 1
		"mend":
			engine.heal(0.4*bonus,actor)
			owner.mended = true
		"guard":
			owner.guardHits = 3
			engine.set_buff("attackDown",3,3,actor,1)
		"fortress":
			engine.heal(0.3*bonus,actor)
			t.immunity = 2
		"coin-strike": hit.call(target,2.0 if engine.rng() < 0.5 else 0.5)
		"gamble-heal":
			if engine.rng() < 0.5: engine.heal(0.3*bonus,actor)
			else:
				cost.call(maxhp*0.05)
				engine.set_buff("vulnerable",1,3,actor,1)
		"fortune":
			var cells = steps(engine,actor)
			if not cells.is_empty():
				var chosen = engine.random_pick(cells)
				player.x = chosen.x
				player.y = chosen.y
		"life-bet":
			cost.call(maxhp*0.1)
			hit.call(target,4.0 if engine.rng() < 0.5 else 1.0)
		"all-in":
			if engine.rng() < 0.5: hit.call(target,6.0)
			else: t.immunity = 1
	var definition = engine.cards["skill:"+id]
	engine.log_line(("骸" if actor.is_empty() else actor.name)+"が「"+definition.name+"」を使った。","good")
	var effect_targets = []
	for damage in s.damageEvents.slice(damage_start):
		if damage.get("hero",false) != (not actor.is_empty()): continue
		var at = engine.point(engine.pos(damage))
		if not effect_targets.has(at): effect_targets.append(at)
	var caster = s.player if actor.is_empty() else actor
	engine.event("skill",{"id":id,"x":target.get("x",caster.x),"y":target.get("y",caster.y),"caster":engine.point(engine.pos(caster)),"from":effect_from,"targets":effect_targets,"side":"hero" if actor.is_empty() else "enemy","actorName":"骸" if actor.is_empty() else actor.name,"actor":"self" if actor.is_empty() else "enemy"})
	var sound = "heal" if id in ["first-aid","breathe","mend","fortress","gamble-heal"] else "warp" if id in ["warp","homeward"] else "guard" if id in ["guard","iron-stance","shield-stance","shield-bash"] else "skill"
	engine.event("sound",{"id":sound})
	engine.reveal()
	return true
