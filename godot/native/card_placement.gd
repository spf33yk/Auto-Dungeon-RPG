extends RefCounted
static func actor_can_use(target: String,effect: Dictionary) -> bool:
	if target == "self": return true
	if target != "enemy": return false
	return not effect.id in ["trap-step","treasure-bet","homeward"] if effect.kind == "skill" else effect.id in ["wait","retreat","frontier","explore-all"]
static func commit(engine,rows: Array,preview: bool = false) -> bool:
	if not rows.all(func(r): return engine.valid_rule(r)): return false
	var skills = []
	for rule in rows:
		if rule.effect.kind == "skill":
			if skills.has(rule.effect.id): return false
			skills.append(rule.effect.id)
	if rows.filter(func(r): return not r.get("disabled",false)).size() > 2+engine.state.levels.commandSlots: return false
	if preview: return true
	engine.state.orders = rows; engine.state.mode = "custom"; return true
static func place(engine,source: Dictionary,destination: Dictionary,preview: bool = false) -> bool:
	if engine.state.phase != "prepare" or not destination.get("row") is int: return false
	var rows = engine.state.orders.duplicate(true); var ri = destination.row
	if ri < 0 or ri >= rows.size(): return false
	var dest = rows[ri]; var slot = destination.slot; var ci = int(destination.get("index",0))
	if slot not in ["target","condition","effect"] or (slot == "condition" and (ci < 0 or ci > dest.conditions.size())): return false
	if source.get("origin","palette") == "palette":
		var key = str(source.get("card",""))
		if not engine.cards.has(key) or not engine.state.ownedCards.has(key): return false
		var card = engine.cards[key]
		if card.has("ability") and not engine.state.abilities.has(card.ability): return false
		if card.has("reward") and not engine.state.unlockedOrders.has(card.reward): return false
		if card.kind == "target" and slot == "target":
			dest.target = card.id
			if not actor_can_use(dest.target,dest.effect): dest.effect = {"kind":"action","id":"wait"}
		elif card.kind == "condition" and slot == "condition":
			var value = {"id":card.id}
			if card.has("param"): value.value = source.get("value",card.value)
			if card.id in ["hp-below","hp-above"]: value.subject = "self"
			if destination.get("insert",false): dest.conditions.insert(ci,value)
			elif ci == dest.conditions.size(): dest.conditions.append(value)
			else: dest.conditions[ci] = value
		elif card.kind in ["action","skill"] and slot == "effect": dest.effect = {"kind":card.kind,"id":card.id}
		else: return false
	elif source.origin == "slot":
		var sr = int(source.get("row",-1)); var si = int(source.get("index",0))
		if sr < 0 or sr >= rows.size() or source.slot != slot: return false
		var from = rows[sr]
		if slot == "condition":
			if si < 0 or si >= from.conditions.size(): return false
			if sr == ri:
				var value = from.conditions.pop_at(si); var target = ci-1 if destination.get("insert",false) and si < ci else ci; from.conditions.insert(mini(target,from.conditions.size()),value)
			elif destination.get("insert",false) or ci == dest.conditions.size(): dest.conditions.insert(ci,from.conditions.pop_at(si))
			else: var value = from.conditions[si]; from.conditions[si] = dest.conditions[ci]; dest.conditions[ci] = value
		elif slot == "target": var value = from.target; from.target = dest.target; dest.target = value
		else: var value = from.effect; from.effect = dest.effect; dest.effect = value
	else: return false
	return commit(engine,rows,preview)
static func remove(engine,source: Dictionary) -> bool:
	if engine.state.phase != "prepare": return false
	var rows = engine.state.orders.duplicate(true); var ri = int(source.get("row",-1))
	if ri < 0 or ri >= rows.size(): return false
	if source.get("slot","") == "condition":
		var ci = int(source.get("index",-1))
		if ci < 0 or ci >= rows[ri].conditions.size(): return false
		rows[ri].conditions.remove_at(ci)
	else: rows.remove_at(ri)
	return commit(engine,rows)
static func move_row(engine,from: int,to: int) -> bool:
	if engine.state.phase != "prepare" or from < 0 or to < 0 or from >= engine.state.orders.size() or to >= engine.state.orders.size(): return false
	var rows = engine.state.orders.duplicate(true); var row = rows.pop_at(from); rows.insert(to,row); return commit(engine,rows)
