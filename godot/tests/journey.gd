extends SceneTree
const E = preload("res://native/engine.gd")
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
func snapshot(e) -> Dictionary:
	var result = {}
	for key in ["phase","floor","turn","steps","hp","experience","level","shards","kills","rngState","player","letter","ownedCards","augments","profile"]: result[key] = e.state[key]
	result.stats = e.stats(); result.enemies = e.state.enemies.map(func(foe): return [foe.baseId,foe.x,foe.y,foe.hp])
	return result
func _initialize() -> void:
	var artifact = V.read_json("res://tests/journey-reference.json")
	var raw = Marshalls.base64_to_raw(artifact.data).decompress_dynamic(128*1024*1024,FileAccess.COMPRESSION_GZIP)
	var cases = JSON.parse_string(raw.get_string_from_utf8()); var total = 0
	for c in cases:
		var e = E.new()
		for op in c.operations:
			match op.action:
				"new": e.new_game(op.seed,e.state.get("profile",{}))
				"begin": e.begin()
				"ascend": e.ascend()
				"tick": e.tick()
				"augment": e.choose_augment(op.id)
				"card":
					if op.get("kind") != null and e.state.cardOffer != null:
						e.state.cardOffer.selectedKind = op.kind; e.state.cardOffer.choices = e.state.cardOffer.categories.get(op.kind,[]).duplicate()
					e.choose_card(op.key)
				"prepare":
					e.equip_best()
					for id in op.upgrades:
						if not e.upgrade(id): push_error("Legal upgrade failed: "+id); quit(1); return
					for rule in op.orders:
						if not e.valid_rule(rule): push_error("Legal rule rejected: "+JSON.stringify(rule)); quit(1); return
					e.state.orders = op.orders.duplicate(true); e.state.mode = "custom"
			var actual = snapshot(e); total += 1
			for key in op.expected:
				if not matches(actual.get(key),op.expected[key]):
					FileAccess.open("res://../output/native-journey-diff.json",FileAccess.WRITE).store_string(JSON.stringify({"case":c.seed,"policy":c.policy,"operation":total,"action":op.action,"turn":e.state.turn,"floor":e.state.floor,"key":key,"expected":op.expected[key],"actual":actual.get(key),"logs":e.state.logs.slice(0,10),"state":e.state}))
					push_error("LEGAL JOURNEY MISMATCH %s %s turn=%s key=%s" % [c.seed,op.action,e.state.turn,key]); quit(1); return
			e.events.clear()
		print("LEGAL_JOURNEY_PARITY ",c.policy," ",e.state.get("runEnding",e.state.phase)," turn=",e.state.turn)
	print("NATIVE_LEGAL_JOURNEY_PASS ",cases.size()," cases ",total," operations; no debug boosts")
	quit(0)
