extends RefCounted
# Validate JSON before normalization and before any engine/UI code dereferences it.
static func json_tree(value, depth: int = 0, budget: Array = [0]) -> bool:
	budget[0] += 1
	if depth > 32 or budget[0] > 500000: return false
	if value is float: return is_finite(value) and absf(value) <= 9007199254740991.0
	if value is Array or value is Dictionary:
		for key in value:
			if not json_tree(value[key] if value is Dictionary else key,depth+1,budget): return false
	return true
static func integers(value, keys: Array, minimum: int = 0) -> bool:
	if not value is Dictionary: return false
	for key in keys:
		if not value.get(key) is int or value[key] < minimum: return false
	return true
static func typed(value, template: Dictionary) -> bool:
	if not value is Dictionary: return false
	for key in template:
		if not value.has(key) or typeof(value[key]) != typeof(template[key]): return false
	return true
static func indices(value, limit: int) -> bool:
	if not value is Array: return false
	for n in value:
		if not n is int or n < 0 or n >= limit: return false
	return true
static func theme(value, room_count: int) -> bool:
	if not typed(value,{"rooms":[],"mappedRooms":[],"mappedTiles":[],"used":[],"buffs":{},"firstShield":false,"reserveUsed":false,"pioneer":false,"destinyUsed":false}): return false
	if not integers(value,["normalKills","pity","breaths","reserveHits","immunity","shieldHits","trapPass","悟り消費"]): return false
	if not indices(value.rooms,room_count) or not indices(value.mappedRooms,room_count) or not indices(value.mappedTiles,1645): return false
	if not (value.get("shieldRate") is int or value.get("shieldRate") is float): return false
	for id in value.used:
		if not id is String: return false
	for id in value.buffs:
		var b = value.buffs[id]
		if not b is Dictionary or not (b.get("value") is int or b.get("value") is float) or not integers(b,["until"]): return false
		if b.has("from") and not integers(b,["from"]): return false
	return true
static func rule(value) -> bool:
	if not typed(value,{"target":"","effect":{},"conditions":[]}): return false
	if not typed(value.effect,{"kind":"","id":""}): return false
	if value.has("disabled") and not value.disabled is bool: return false
	for c in value.conditions:
		if not typed(c,{"id":""}): return false
		if c.has("value") and not c.value is int: return false
		if c.has("subject") and not c.subject is String: return false
		if c.has("or") and not c.or is bool: return false
	return true
static func gear(value) -> bool:
	return typed(value,{"baseId":"","plus":0,"cursed":false,"identified":false,"boundKnown":false}) and (not value.has("acquiredOrder") or integers(value,["acquiredOrder"]))
static func preflight(s, engine) -> bool:
	if not typed(s,{"profile":{},"levels":{},"gear":{},"player":{},"stairs":{},"extensions":{},"themeState":{},"trapStatus":{},"directiveSafety":{},"gimmick":{},"rooms":[],"enemies":[],"items":[],"traps":[],"orders":[],"inventory":[],"logs":[],"memories":[],"obstacles":[]}): return false
	if not typed(s,{"letter":false,"warped":false,"mended":false,"focusPower":false,"augmentStarted":false,"undyingUsed":false,"firstAttackUsed":false,"mode":"","intent":""}): return false
	if not integers(s,["potionStock","nextAcquisition","kills","floorKills","guardHits","unharmedTurns","trapTriggers","retreatTurns","retreatCooldown"]): return false
	if not integers(s,["steps","turn","experience","rngState"]) or s.rngState > 4294967295: return false
	if not theme(s.themeState,s.rooms.size()): return false
	if not typed(s.directiveSafety,{"recentTiles":[],"timeoutNotified":false}) or not integers(s.directiveSafety,["idleTurns","waitStreak","waitUntil","bypassUntil"]): return false
	if not indices(s.directiveSafety.recentTiles,1645): return false
	if not typed(s.extensions,{"unlocked":[],"uses":{}}) or not integers(s.extensions,["cardRerolls","augmentRerolls"]): return false
	for id in s.extensions.unlocked:
		if not id is String or not id in engine.data.extensions.map(func(d): return d.id)+["forge"]: return false
	for id in s.extensions.uses:
		if not s.extensions.uses[id] is bool and not integers(s.extensions.uses,[id]): return false
	for g in s.inventory+[s.gear.get("weapon"),s.gear.get("armor")]:
		if not gear(g): return false
	for r in s.orders:
		if not rule(r): return false
	for entry in s.logs:
		if not typed(entry,{"text":"","type":"","turn":0}): return false
	for entry in s.memories:
		if not entry is String: return false
	for room in s.rooms:
		if not integers(room,["x","y","w","h"]) or room.w < 1 or room.h < 1 or room.x+room.w > 47 or room.y+room.h > 35: return false
	if not typed(s.gimmick,{"id":"","name":"","hint":"","triggered":false}): return false
	if s.gimmick.get("room") != null and not integers(s.gimmick.room,["x","y","w","h"]): return false
	for id in s.trapStatus:
		if not integers(s.trapStatus,[id]): return false
	for t in s.traps:
		if not typed(t,{"type":"","spent":false,"revealed":false}): return false
	for p in s.obstacles:
		if not integers(p,["x","y","variant"]) or not p.get("type") is String: return false
	for item in s.items:
		if not item is Dictionary: return false
		if not item.get("type","") in ["heart","potion","herb","fragment","letter","gear","reward","chest"]: return false
		if item.has("gear") and (not gear(item.gear) or not engine.gear_defs.has(item.gear.baseId)): return false
		if item.type == "gear" and not item.has("gear"): return false
		if item.has("cardId") and not engine.cards.has(item.cardId): return false
		if item.has("rewardId") and not item.rewardId in engine.data.rewards.map(func(d): return d.id): return false
		if item.type == "reward" and not item.has("rewardId"): return false
		if item.type == "chest" and not item.has("gear") and not item.has("cardId") and not item.has("rewardId"): return false
	for enemy in s.enemies:
		if not typed(enemy,{"baseId":"","name":"","id":""}): return false
		if enemy.has("trapStatus"):
			if not enemy.trapStatus is Dictionary: return false
			for id in enemy.trapStatus:
				if not integers(enemy.trapStatus,[id]): return false
		if enemy.has("control"):
			var c = enemy.control
			if not typed(c,{"visited":[],"mended":false,"warped":false}) or not integers(c,["guardHits","unharmedTurns"]): return false
			if not indices(c.visited,1645) or not theme(c.get("themeState"),s.rooms.size()): return false
		if enemy.has("bossCast"):
			var c = enemy.bossCast
			if not integers(c,["startedAt","releaseAt"]) or c.releaseAt < c.startedAt: return false
			for key in ["origin","target"]:
				if not integers(c.get(key),["x","y"]) or c[key].x >= 47 or c[key].y >= 35: return false
	for key in ["cardOffer","augmentOffer"]:
		var offer = s.get(key)
		if offer == null: continue
		if not typed(offer,{"choices":[]}) or offer.choices.is_empty() or offer.choices.size() > 8: return false
		for id in offer.choices:
			if not (engine.cards if key == "cardOffer" else engine.augments).has(id): return false
		if key == "augmentOffer":
			if not offer.get("source","") in ["start","boss:11","boss:21"]: return false
		else:
			if not integers(offer,["remaining"]) or offer.remaining < 1 or offer.remaining > 2: return false
			if offer.has("categories"):
				if not offer.categories is Dictionary: return false
				for kind in offer.categories:
					if not kind in ["action","condition","skill"] or not offer.categories[kind] is Array: return false
					for id in offer.categories[kind]:
						if not engine.cards.has(id) or engine.cards[id].kind != kind: return false
			if offer.has("selectedKind") and not offer.get("categories",{}).has(offer.selectedKind): return false
			if offer.has("lost") and not offer.lost is bool: return false
			if offer.get("lost",false) and not integers(offer,["consolation"]): return false
	if s.get("exchangeOffer") != null:
		var offer = s.exchangeOffer
		if s.get("phase") != "prepare" or not typed(offer,{"sources":[],"choices":[],"paid":false}) or not offer.paid or offer.sources.size() != 2 or offer.sources[0] == offer.sources[1] or offer.choices.is_empty(): return false
		if not engine.cards.has(offer.sources[0]): return false
		for id in offer.sources+offer.choices:
			if not engine.cards.has(id) or engine.cards[id].kind != engine.cards[offer.sources[0]].kind: return false
		for id in offer.choices:
			if offer.sources.has(id): return false
	if not typed(s.profile,{"trueEnding":false}): return false
	for key in ["cards","augments","monsters","equipment","knownEquipment","skills"]:
		if not s.profile.get(key) is Array: return false
		for id in s.profile[key]:
			if not id is String: return false
			if key == "cards" and not engine.cards.has(id): return false
			if key == "augments" and not engine.augments.has(id): return false
			if key == "monsters" and not engine.enemies_by_id.has(id): return false
			if key in ["equipment","knownEquipment"] and not engine.gear_defs.has(id): return false
	if s.profile.has("carryCards"):
		if not s.profile.carryCards is Array: return false
		for id in s.profile.carryCards:
			if not engine.cards.has(id): return false
	if s.profile.has("carryInstructions"):
		var c = s.profile.carryInstructions
		if not integers(c,["commandSlots","cardSlots"]) or c.commandSlots > 8 or c.cardSlots > 2 or not c.get("alternative") is bool: return false
	for field in ["grid","seen","visited"]:
		if not s.get(field) is Array: return false
		for row in s[field]:
			if not row is Array: return false
			for cell in row:
				if field == "grid":
					if not cell is int or not cell in [0,1]: return false
				elif not cell is bool: return false
	return true
