extends SceneTree
const E = preload("res://native/engine.gd")
const S = preload("res://native/storage.gd")
const V = preload("res://native/values.gd")
func matches(actual,expected) -> bool:
	if expected is Dictionary:
		if not actual is Dictionary: return false
		for key in expected:
			if not actual.has(key) or not matches(actual[key],expected[key]): return false
		return true
	if expected is Array:
		if not actual is Array or actual.size() != expected.size(): return false
		for i in expected.size():
			if not matches(actual[i],expected[i]): return false
		return true
	if expected is float or expected is int: return (actual is float or actual is int) and absf(float(actual)-float(expected)) < .000001
	return actual == expected
func fail(message: String,actual,expected) -> void:
	var file = FileAccess.open("res://../output/boundary-failure.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"message":message,"actual":actual,"expected":expected},"  ",true,true))
	push_error(message); quit(1)
func make_rule(id: String,enemy: bool = false) -> Dictionary:
	return {"id":"cards","cards":true,"target":"enemy" if enemy else "self","conditions":[],"effect":{"kind":"skill","id":id}}
func setup_skill(s: Dictionary,c: Dictionary) -> void:
	s.orders = [make_rule(c.id,c.enemy)]
	E.register(s.ownedCards,"skill:"+c.id); E.register(s.abilities,c.id)
	s.hp = 1 if c.variant == "critical" else 54 if c.variant == "full" else 27 if c.variant == "half" else 28 if c.variant == "above-half" else 26
	if c.variant.begins_with("time-"): s.steps = int(c.variant.trim_prefix("time-")); s.turn = s.steps
	if c.variant.ends_with("-end"): s.steps = 2; s.turn = 2
	if c.variant.ends_with("-expired"): s.steps = 3; s.turn = 3
	var foe = s.enemies[0]; foe.hp = 1 if c.variant == "critical" else 1000 if c.variant == "full" else 500
	if c.variant == "distant": foe.x = 15
	var theme = s.themeState
	if c.enemy:
		foe.control = {"visited":[],"themeState":s.themeState.duplicate(true),"guardHits":0,"unharmedTurns":0,"mended":false,"warped":false}
		theme = foe.control.themeState
	if c.variant == "rooted" or c.variant.begins_with("root-"):
		if c.enemy: foe.trapStatus = {"snare":3}
		else: s.trapStatus.snare = 3
	if c.variant == "locked" or c.variant.begins_with("lock-"): theme.buffs.attackLock = {"value":1,"until":3}
	if c.variant == "used": s.themeState.used = [c.id]; s.skillUses = [c.id]
	if c.variant == "legacy-used": (foe.control if c.enemy else s)["mended" if c.id == "mend" else "warped"] = true
func _initialize() -> void:
	var artifact = V.read_json("res://tests/boundaries-reference.json")
	var d = V.normalize(JSON.parse_string(Marshalls.base64_to_raw(artifact.data).decompress_dynamic(128*1024*1024,FileAccess.COMPRESSION_GZIP).get_string_from_utf8()))
	var store = S.new(); var base = store.decode(JSON.stringify(d.base,"",true,true))
	if base.is_empty(): fail("Boundary base rejected: "+store.error,{},{}); return
	var e = E.new()
	e.state = base.duplicate(true)
	var before = e.state.duplicate(true)
	e.stats(); e.visible_enemies(); e.enemy_attack(e.state.enemies[0]); e.enemy_defense(e.state.enemies[0])
	if e.state != before: fail("Reading enemy abilities changed journey state",e.state,before); return
	# A blocked wave must not consume RNG, even when called outside tick.
	for reason in ["prepare","offer","occupied"]:
		e.state = base.duplicate(true)
		e.state.steps = 300
		if reason == "prepare": e.state.phase = "prepare"
		if reason == "offer": e.state.augmentOffer = {"choices":["moon"]}
		if reason == "occupied":
			e.state.grid = e.state.grid.duplicate(true)
			for row in e.state.grid: row.fill(0)
			e.state.grid[20][20] = 1
			e.state.obstacles = [{"x":20,"y":20}]
		before = e.state.duplicate(true)
		e.reinforce()
		if e.state != before: fail("Blocked reinforcement: "+reason,e.state,before); return
	var turns = 0
	for c in d.interactions:
		e.events.clear(); e.state = base.duplicate(true)
		e.state.merge(c.patch.duplicate(true),true)
		for i in c.expected.size():
			e.tick(); turns += 1
			if not matches(e.state,c.expected[i]):
				fail("Interaction mismatch: "+c.name+" turn "+str(i+1),e.state,c.expected[i]); return
	print("INTERACTIONS_PASS ",turns)
	for c in d.skills:
		e.events.clear(); e.state = base.duplicate(true); e.grant_card("skill:"+c.id); setup_skill(e.state,c); e.tick()
		if not matches(e.state,c.expected): fail("Skill boundary mismatch: "+c.id+" / "+str(c.enemy)+" / "+c.variant,e.state,c.expected); return
		if not store.validate(e.state): fail("Skill result cannot be saved: "+c.id+" / "+c.variant,e.state,{}); return
	for c in d.augments:
		e.state = base.duplicate(true)
		e.state.augments = [c.id]; e.state.hp = c.hp; e.state.steps = c.steps; e.state.turn = c.steps; e.state.levels.commandSlots = 4
		var definition = e.augments[c.id]
		var skills = e.data.skills.filter(func(k): return k.themeId == definition.themeId).slice(0,c.count)
		e.state.orders = []
		for skill in skills:
			var r = make_rule(skill.id)
			if c.disabled: r.disabled = true
			e.state.orders.append(r); E.register(e.state.ownedCards,"skill:"+skill.id); E.register(e.state.abilities,skill.id)
		var actual = {"stars":e.stars(c.id),"params":e.params(c.id),"stats":e.stats()}
		if not matches(actual,c.expected): fail("Augment boundary mismatch: "+JSON.stringify(c),actual,c.expected); return
	print("NATIVE_BOUNDARIES_PASS ",d.skills.size()," skill turns; ",d.augments.size()," augment stat boundaries; synthetic, not balance evidence")
	quit(0)
