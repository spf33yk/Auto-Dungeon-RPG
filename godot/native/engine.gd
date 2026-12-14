extends RefCounted
const Rng = preload("res://native/random.gd")
const Map = preload("res://native/layout.gd")
const Values = preload("res://native/values.gd")
const Skills = preload("res://native/skills.gd")
const DIRS = [Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]
var data: Dictionary
var cards: Dictionary = {}
var augments: Dictionary = {}
var gear_defs: Dictionary = {}
var enemies_by_id: Dictionary = {}
var state: Dictionary = {}
var events: Array = []
# Optional read-only prediction observers; never serialized.
var rule_check: Callable
var rule_action: Callable
var chest_pickup: Callable
func _init() -> void:
	data = Values.read_json("res://data/definitions.json")
	for c in data.cards: cards[c.key] = c
	for a in data.augments: augments[a.id] = a
	for g in data.equipment: gear_defs[g.id] = g
	for e in data.monsters: enemies_by_id[e.id] = e
func point(p: Vector2i) -> Dictionary: return Map.point(p)
func pos(p: Dictionary) -> Vector2i: return Map.pos(p)
func distance(a: Dictionary,b: Dictionary) -> int: return absi(int(a.x)-int(b.x))+absi(int(a.y)-int(b.y))
func rng() -> float:
	var r = Rng.new(int(state.rngState))
	var v = r.next()
	state.rngState = r.value
	return v
func random_pick(list: Array): return list[mini(list.size()-1,int(rng()*list.size()))] if not list.is_empty() else null
func log_line(text: String, kind: String = "") -> void:
	state.logs.push_front({"text":text,"type":kind,"turn":state.turn})
func event(kind: String, detail: Dictionary = {}) -> void:
	detail["kind"] = kind
	events.append(detail)
func has_aug(id: String) -> bool: return state.augments.has(id)
func stars(id: String) -> int:
	if not augments.has(id): return 0
	var theme_id = augments[id].themeId
	var placed = []
	for rule in state.orders:
		var key = "skill:"+str(rule.effect.id)
		if not rule.get("disabled",false) and rule.effect.kind == "skill" and state.ownedCards.has(key) and cards.has(key) and cards[key].themeId == theme_id and not placed.has(key): placed.append(key)
	return 3 if placed.size() >= 6 else 2 if placed.size() >= 3 else 1 if placed.size() >= 1 else 0
func params(id: String) -> Dictionary:
	var result = {}
	for key in data.growth.get(id,{}): result[key] = data.growth[id][key][stars(id)]
	return result
func theme(actor: Dictionary = {}) -> Dictionary:
	var owner = state if actor.is_empty() else actor.get_or_add("control",{})
	if not actor.is_empty():
		owner.get_or_add("visited",[])
		for key in ["guardHits","unharmedTurns"]: owner.get_or_add(key,0)
		for key in ["mended","warped"]: owner.get_or_add(key,false)
	return owner.get_or_add("themeState",{"rooms":[],"mappedRooms":[],"mappedTiles":[],"used":[],"buffs":{},"normalKills":0,"pity":0,"breaths":0,"firstShield":false,"reserveUsed":false,"reserveHits":0,"immunity":0,"shieldHits":0,"shieldRate":0.0,"trapPass":0,"pioneer":false,"destinyUsed":false,"悟り消費":0})
func buff(id: String, actor: Dictionary = {}) -> float:
	var t = theme() if actor.is_empty() else actor.get("control",{}).get("themeState",{})
	var b = t.get("buffs",{}).get(id,{})
	var value = float(b.get("value",0)) if not b.is_empty() and (id == "nextPower" or state.steps >= b.get("from",0) and state.steps <= b.until) else 0.0
	if id == "sight":
		var extra = t.get("buffs",{}).get("roomSight",{})
		if not extra.is_empty() and state.steps <= extra.until: value += extra.value
	return value
func set_buff(id: String,value: float,turns: int,actor: Dictionary = {},delay: int = 0) -> void:
	theme(actor).buffs[id] = {"value":value,"from":state.steps+delay,"until":0 if id == "nextPower" else state.steps+delay+maxi(0,turns-1)}
func trap_active(id: String,actor: Dictionary = {}) -> bool:
	return (state if actor.is_empty() else actor).get("trapStatus",{}).get(id,-1) >= state.steps
func max_hp() -> int: return 54+(state.level-1)*3+state.levels.vitality*12
func gear_stats(g: Dictionary) -> Dictionary:
	var base = gear_defs[g.baseId]
	return {"attack":base.attack+(g.plus if base.slot == "weapon" else 0),"defense":base.defense+(g.plus if base.slot == "armor" else 0)}
func gear_name(g: Dictionary) -> String: return str(gear_defs[g.baseId].name)+("+"+str(g.plus) if g.plus > 0 else "")
func stats() -> Dictionary:
	var t = theme()
	var hp_ratio = float(state.hp)/max_hp()
	var attack = buff("attack")-buff("attackDown")
	var defense = buff("defense")-buff("exposed")
	var grow_counts = {"ripen":int(state.steps/40),"pilgrim":int(state.turn/200),"desperate":mini(9,int(floor((1-hp_ratio)*10+0.00000001))),"surrounded":visible_enemies().size(),"trailblazer":t.rooms.size(),"patience":int(state.steps/60)}
	for id in grow_counts:
		if has_aug(id):
			var amount = minf(params(id).cap,grow_counts[id]*params(id).step)
			if id == "patience": defense += amount
			else: attack += amount
	if has_aug("pioneer") and t.pioneer: attack += params("pioneer").attack
	if has_aug("shell") and hp_ratio >= 0.8: defense += params("shell").defense
	var w = gear_stats(state.gear.weapon)
	var a = gear_stats(state.gear.armor)
	return {"maxHp":max_hp(),"attack":snappedf((7+state.levels.power*2+w.attack+a.attack+attack)*(0.7 if trap_active("weaken") else 1.0),0.000001),"defense":snappedf(1+state.levels.guard+w.defense+a.defense+defense,0.000001)}
func zone_index(floor_id: int = -1) -> int:
	return [0,1,3,4,9][clampi(int(((state.floor if floor_id < 0 else floor_id)-6)/5),0,4)]
func basement() -> int: return 31-state.floor
func floor_label() -> String: return "地上 1F" if state.phase == "ending" else "B"+str(basement())
func boss_for(floor_id: int) -> Dictionary:
	for m in data.monsters:
		if m.get("basement",-1) == 31-floor_id: return m.duplicate(true)
	return {}
func field_plan(seed_value: int,floor_id: int) -> Dictionary:
	var id = "none"
	if not boss_for(floor_id).is_empty(): id = "boss"
	elif floor_id != 6:
		var n = (seed_value*1664525+floor_id*1013904223)&0xffffffff
		n = n ^ (n>>16)
		n = (n*0x7feb352d)&0xffffffff
		n = n ^ (n>>15)
		var value = float(n&0xffffffff)/4294967296.0
		id = "monsters" if value < 0.12 else "traps" if value < 0.24 else "fog" if value < 0.4 else "none"
	return data.fieldEvents[id].duplicate(true)
func profile_default() -> Dictionary:
	return {"normalClears":0,"trueEnding":false,"augments":[],"cards":[],"runs":0,"monsters":[],"equipment":[],"knownEquipment":[],"skills":[]}
func make_gear(id: String,plus: int = 0) -> Dictionary:
	return {"baseId":id,"plus":plus,"cursed":false,"identified":true,"boundKnown":false,"acquiredOrder":0}
func new_game(seed_value: int = 808, profile: Dictionary = {}) -> Dictionary:
	var p = profile_default() if profile.is_empty() else profile.duplicate(true)
	p.runs += 1
	state = {"version":16,"nativeRevision":1,"shortJourney":true,"actorRuleRevision":1,"heroWeakenedHits":0,"augments":[],"augmentOffer":null,"augmentStarted":false,"trapTriggers":0,"ownedCards":data.initialCards.duplicate(),"newCards":[],"level":1,"experience":0,"damageEvents":[],"abilities":[],"unlockedOrders":[],"rngState":seed_value&0xffffffff,"warped":false,"nextAcquisition":3,"willChestRevision":1,"willHintShown":false,"orders":[make_rule()],"seed":seed_value,"floor":6,"phase":"awakening","hp":54,"shards":12,"levels":{"vitality":0,"power":0,"guard":0,"scout":0,"cardSlots":0,"commandSlots":0},"gear":{"weapon":make_gear("weapon-0"),"armor":make_gear("armor-0")},"inventory":[make_gear("armor-1")],"potionStock":1,"tutorialFloors":[],"guidedJourney":true,"mode":"stairs","turn":0,"kills":0,"logs":[],"memories":[],"profile":p,"letter":false,"extensions":{"unlocked":[],"cardRerolls":0,"augmentRerolls":0,"uses":{},"serviceRevision":1}}
	state.gear.armor.acquiredOrder = 1
	state.inventory[0].acquiredOrder = 2
	for g in [state.gear.weapon,state.gear.armor,state.inventory[0]]:
		register(p.equipment,g.baseId)
		register(p.knownEquipment,g.baseId)
	for key in data.initialCards: register(p.cards,key)
	grant_card("skill:first-aid")
	if p.normalClears > 0:
		for key in p.get("carryCards",p.cards):
			if cards.has(key) and key != "action:letter" and not state.ownedCards.has(key): grant_card(key)
		var carry = p.get("carryInstructions",{})
		state.levels.commandSlots = carry.get("commandSlots",0)
		state.levels.cardSlots = carry.get("cardSlots",0)
		if carry.get("alternative",false): state.extensions.unlocked.append("condition-or")
	state.newCards = []
	make_floor()
	log_line("目が覚めると、そこには骨だけの手があった。","story")
	events = []
	return state
static func register(list: Array,id) -> void:
	if not list.has(id): list.append(id)
static func make_rule(target: String = "self", conditions: Array = [], kind: String = "action", effect: String = "stairs") -> Dictionary:
	return {"id":"cards","cards":true,"target":target,"conditions":conditions.duplicate(true),"effect":{"kind":kind,"id":effect}}
func reset_floor_state() -> void:
	state.merge({"themeState":{},"trapStatus":{},"trapContact":null,"skillUses":[],"guardHits":0,"focusPower":false,"cardOffer":null,"executingRule":null,"mended":false,"warped":false,"floorKills":0,"heroWeakenedHits":0,"steps":0,"damageEvents":[],"intent":"視界の先を調べる","retreatTurns":0,"retreatCooldown":0,"undyingUsed":false,"firstAttackUsed":false,"unharmedTurns":0,"obstacles":[],"traps":[],"items":[],"enemies":[],"visitedRooms":[],"directiveSafety":{"idleTurns":0,"waitStreak":0,"waitUntil":0,"bypassUntil":0,"timeoutNotified":false,"recentTiles":[]}},true)
	state.erase("themeState")
	theme()
func floor_enemy(zone_id: int,index: int) -> Dictionary:
	var base = data.monsters[zone_id*2+index].duplicate(true)
	if zone_id == 9:
		var grade = mini(9,5+state.floor-26)
		var power = data.monsters[grade*2+index]
		for key in ["hp","attack","defense"]: base[key] = power[key]
	return base
func spawn_enemy(base: Dictionary,p: Dictionary,house: bool = false) -> void:
	var enemy = base.duplicate(true)
	enemy.merge(p,true)
	enemy.merge({"baseId":base.id,"maxHp":base.hp,"aggro":false,"house":house,"trapStatus":{}},true)
	state.enemies.append(enemy)
func make_floor() -> void:
	reset_floor_state()
	var boss = boss_for(state.floor)
	state.bossFloor = not boss.is_empty()
	state.gimmick = field_plan(state.seed,state.floor)
	state.gimmick.merge({"triggered":false,"room":null},true)
	if state.bossFloor:
		var tuning = {20:[70,12,3],10:[125,21,6],1:[185,28,9]}[boss.basement]
		boss.hp = tuning[0]
		boss.attack = tuning[1]
		boss.defense = tuning[2]
		var arena = Map.arena(boss.basement)
		state.grid = arena.grid
		state.rooms = arena.rooms
		state.player = arena.start
		state.stairs = arena.end
		spawn_enemy(boss,{"x":23,"y":17})
		state.enemies[0].boss = true
		state.enemies[0].aggro = true
		state.items = [{"x":15,"y":17,"type":"heart"},{"x":31,"y":17,"type":"heart"}]
	else:
		var z = zone_index()
		var floor_rng = Rng.new(state.seed+(state.floor-5)*997)
		var layout = Map.generate(state.floor-5,floor_rng,data.zones[z].layout)
		state.grid = layout.grid
		state.rooms = layout.rooms
		state.player = layout.start
		state.stairs = layout.end
		var free = []
		for y in range(1,34):
			for x in range(1,46):
				var p = {"x":x,"y":y}
				if walk(p) and p != state.player and p != state.stairs and distance(p,state.player) > 4: free.append(p)
		for i in range(6+int((6 if z == 9 else z)/2)):
			spawn_enemy(floor_enemy(z,1 if i%3 == 2 else 0),take_spot(free,floor_rng))
		for _i in range(2): add_item(take_spot(free,floor_rng),"heart")
		for _i in range(2):
			var p = take_spot(free,floor_rng)
			add_item(p,"heart" if floor_rng.next() < 0.25 else "fragment")
		for _i in range(4):
			if floor_rng.next() < 0.35:
				var p = take_spot(free,floor_rng)
				add_item(p,"chest",{"cardId":roll_card(floor_rng)})
		place_letter()
		if state.gimmick.id in ["monsters","traps"]:
			var candidates = state.rooms.filter(func(r): return not inside(state.player,r) and not inside(state.stairs,r))
			if not candidates.is_empty():
				var room = candidates[floor_rng.pick(candidates.size())]
				state.gimmick.room = room
				var tiles = free.filter(func(p): return inside(p,room))
				var house = state.gimmick.id == "monsters"
				var loot = mini(4+floor_rng.pick(4),int(tiles.size()/2)) if house else 0
				var count = mini(clampi(int(room.w*room.h/6),5,8) if house else 8,tiles.size()-loot)
				for i in range(count):
					var p = take_spot(tiles,floor_rng)
					if house: spawn_enemy(floor_enemy(z,i%2),p,true)
					else: add_trap(p,data.traps[floor_rng.pick(6)].id)
				for _i in range(loot):
					var roll = floor_rng.next()
					var kind = "chest" if roll < 0.3 else "heart" if roll < 0.6 else "fragment"
					var p = take_spot(tiles,floor_rng)
					add_item(p,kind,{"cardId":roll_card(floor_rng)} if kind == "chest" else {})
		if state.gimmick.id == "none" and state.floor > 6:
			var trap_rng = Rng.new(state.seed+state.floor*7919+43)
			if trap_rng.next() < 0.25:
				for _i in range(1+trap_rng.pick(2)):
					if not free.is_empty(): add_trap(take_spot(free,floor_rng),data.traps[trap_rng.pick(6)].id)
		if z == 0: place_obstacles()
	state.seen = Map.empty_grid(47,35,false)
	state.visited = Map.empty_grid(47,35,false)
	reveal()
static func take_spot(free: Array,r):
	return free.pop_at(r.pick(free.size()))
func add_item(p: Dictionary,kind: String,extra: Dictionary = {}) -> void:
	var item = p.duplicate()
	item.type = kind
	item.merge(extra,true)
	state.items.append(item)
func add_trap(p: Dictionary,id: String) -> void:
	var trap = p.duplicate()
	trap.merge({"type":id,"spent":false,"revealed":true})
	state.traps.append(trap)
static func inside(p: Dictionary,r: Dictionary) -> bool: return p.x >= r.x and p.y >= r.y and p.x < r.x+r.w and p.y < r.y+r.h
func walk(p: Dictionary) -> bool: return Map.walk(state.grid,pos(p))
func place_letter() -> void:
	if state.floor != 6 or state.letter: return
	for offset in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]:
		var p = point(pos(state.player)+offset)
		if walk(p) and not occupied(p) and p != state.stairs:
			add_item(p,"letter")
			return
func occupied(p: Dictionary,except_enemy: Dictionary = {}) -> bool:
	for e in state.enemies:
		if e != except_enemy and pos(e) == pos(p): return true
	for item in state.items:
		if pos(item) == pos(p): return true
	return false
func place_obstacles() -> void:
	for room in state.rooms:
		if state.obstacles.size() >= 6: break
		var candidates = []
		for y in range(room.y+1,room.y+room.h-1):
			for x in range(room.x+1,room.x+room.w-1):
				var p = {"x":x,"y":y}
				if occupied(p) or distance(p,state.stairs) < 2 or maxi(absi(x-state.player.x),absi(y-state.player.y)) <= 1 or state.traps.any(func(t): return pos(t) == pos(p)): continue
				var open = true
				for dy in range(-1,2):
					for dx in range(-1,2):
						if not walk({"x":x+dx,"y":y+dy}): open = false
				if open:
					var h = (((x+1)*73856093)&0xffffffff)^(((y+1)*19349663)&0xffffffff)^(state.seed&0xffffffff)^((state.floor*83492791)&0xffffffff)
					h = h^(h>>13)
					h = (h*0x5bd1e995)&0xffffffff
					p.rank = (h^(h>>15))&0xffffffff
					candidates.append(p)
		candidates.sort_custom(func(a,b): return a.rank < b.rank if a.rank != b.rank else a.y < b.y if a.y != b.y else a.x < b.x)
		for p in candidates:
			state.grid[p.y][p.x] = 0
			var reachable = flood(state.player)
			var floors = 0
			for row in state.grid:
				for v in row: floors += int(bool(v))
			if reachable.size() != floors:
				state.grid[p.y][p.x] = 1
				continue
			state.obstacles.append({"x":p.x,"y":p.y,"type":"tombstone","variant":p.rank&1})
			break
func radius() -> int: return maxi(2,3+state.levels.scout+int(buff("sight")-buff("sightFatigue"))-(2 if state.gimmick.id == "fog" else 0)-(2 if trap_active("mist") else 0))
func line_of_sight(a: Dictionary,b: Dictionary) -> bool:
	var p = pos(a)
	var end = pos(b)
	var dx = absi(end.x-p.x)
	var dy = absi(end.y-p.y)
	var sx = int(sign(end.x-p.x))
	var sy = int(sign(end.y-p.y))
	var error = dx-dy
	while p != end:
		var twice = error*2
		var next = p
		if twice > -dy:
			error -= dy
			next.x += sx
		if twice < dx:
			error += dx
			next.y += sy
		if next.x != p.x and next.y != p.y and not Map.walk(state.grid,Vector2i(next.x,p.y)) and not Map.walk(state.grid,Vector2i(p.x,next.y)): return false
		p = next
		if p == end: return true
		if not Map.walk(state.grid,p): return false
	return true
func can_see(p: Dictionary) -> bool:
	return maxi(absi(p.x-state.player.x),absi(p.y-state.player.y)) <= radius() and line_of_sight(state.player,p)
func reveal() -> void:
	# Discovery is permanent for this floor. Enemy visibility below stays live.
	var sight = radius()
	var player = state.player
	for y in range(maxi(0,player.y-sight),mini(35,player.y+sight+1)):
		var row = state.seen[y]
		for x in range(maxi(0,player.x-sight),mini(47,player.x+sight+1)):
			if not row[x] and line_of_sight(player,{"x":x,"y":y}): row[x] = true
	state.visited[state.player.y][state.player.x] = true
	for e in state.enemies:
		if can_see(e): register(state.profile.monsters,e.baseId)
func visible_enemies() -> Array:
	return state.get("enemies",[]).filter(func(e): return e.hp > 0 and can_see(e))
func flood(start: Dictionary,known: bool = false,blocked: Array = []) -> Dictionary:
	var source = pos(start)
	var previous = {source:source}
	var queue = [source]
	var i = 0
	while i < queue.size():
		var p = queue[i]
		for dir in DIRS:
			var n = p+dir
			if Map.walk(state.grid,n) and (not known or state.seen[n.y][n.x]) and not previous.has(n) and not blocked.has(n):
				previous[n] = p
				queue.append(n)
		i += 1
	return previous
func route(test: Callable,start: Dictionary = {},known: bool = true,blocked: Array = []):
	var source = pos(state.player if start.is_empty() else start)
	var queue = [source]
	var previous = {source:source}
	var i = 0
	while i < queue.size():
		var p = queue[i]
		if test.call(point(p)):
			if p == source: return point(source)
			while previous[p] != source: p = previous[p]
			return point(p)
		for dir in DIRS:
			var n = p+dir
			if Map.walk(state.grid,n) and (not known or state.seen[n.y][n.x]) and not previous.has(n) and not blocked.has(n):
				previous[n] = p
				queue.append(n)
		i += 1
	return null
func grant_card(key: String) -> bool:
	if not cards.has(key): return false
	var fresh = not state.ownedCards.has(key)
	if fresh: state.ownedCards.append(key)
	else: state.shards += 5
	register(state.profile.cards,key)
	if cards[key].kind == "skill":
		register(state.abilities,cards[key].id)
		register(state.profile.skills,cards[key].id)
	if cards[key].has("reward"): register(state.unlockedOrders,cards[key].reward)
	return fresh
func weighted(list: Array,r) -> Dictionary:
	var total = 0.0
	for entry in list: total += entry.weight
	var roll = r.call()*total
	for entry in list:
		roll -= entry.weight
		if roll < 0: return entry
	return list.back()
func roll_card(r = null) -> String:
	var rand_fn: Callable = rng if r == null else r.next
	var rarity = weighted([{"id":"NORMAL","weight":70},{"id":"EPIC","weight":25},{"id":"LEGENDARY","weight":5}],rand_fn).id
	var pool = data.cards.filter(func(c): return c.rarity == rarity and c.kind in ["action","condition","skill"] and not data.initialCards.has(c.key) and c.key != "action:letter")
	var fresh = pool.filter(func(c): return not state.ownedCards.has(c.key))
	if not fresh.is_empty(): pool = fresh
	return pool[mini(pool.size()-1,int(rand_fn.call()*pool.size()))].key
func candidate(pool: Array) -> String:
	var tiers = []
	for row in [{"id":"NORMAL","weight":70},{"id":"EPIC","weight":25},{"id":"LEGENDARY","weight":5}]:
		if pool.any(func(c): return c.rarity == row.id): tiers.append(row)
	var tier = weighted(tiers,rng).id
	var choices = pool.filter(func(c): return c.rarity == tier)
	var fresh = choices.filter(func(c): return not state.ownedCards.has(c.key))
	if not fresh.is_empty(): choices = fresh
	return random_pick(choices).key
func chest_choices(anchor: String) -> Array:
	var result = [anchor]
	var pool = data.cards.filter(func(c): return c.kind == cards[anchor].kind and c.key != anchor and not data.initialCards.has(c.key) and c.key != "action:letter")
	var count = params("treasure-sense").candidates if has_aug("treasure-sense") else 3
	while not pool.is_empty() and result.size() < count:
		var key = candidate(pool)
		result.append(key)
		pool = pool.filter(func(c): return c.key != key)
	return result
func open_chest(anchor: String) -> void:
	var categories = {}
	for kind in ["action","condition","skill"]:
		var pool = data.cards.filter(func(c): return c.kind == kind and not data.initialCards.has(c.key) and c.key != "action:letter")
		categories[kind] = chest_choices(anchor if cards[anchor].kind == kind else candidate(pool))
	var gamble = has_aug("destiny") and not theme().destinyUsed
	if gamble: theme().destinyUsed = true
	var win = gamble and rng() < params("destiny").chance
	state.cardOffer = {"categories":categories,"choices":categories[cards[anchor].kind],"remaining":2 if win else 1,"gamble":gamble,"lost":gamble and not win,"consolation":params("destiny").consolation if has_aug("destiny") else 10}
	log_line("宝箱を開けた。持ち帰る記憶を選ぼう。","good")
	event("sound",{"id":"chest"})
func choose_card(key: String) -> bool:
	var offer = state.cardOffer
	if offer == null or not offer.choices.has(key): return false
	if offer.get("lost",false):
		state.shards += offer.consolation
		state.cardOffer = null
		return true
	grant_card(key)
	log_line("「"+cards[key].name+"」を選んだ。","good")
	if offer.remaining > 1 and cards[key].kind != "skill" and offer.choices.size() > 1:
		offer.remaining -= 1
		offer.choices.erase(key)
	else: state.cardOffer = null
	event("sound",{"id":"reward-select"})
	return true
func offer_augments(source: String) -> void:
	if state.augmentOffer != null: return
	var pool = data.augments.filter(func(a): return not has_aug(a.id))
	var choices = []
	while not pool.is_empty() and choices.size() < 3:
		var rows = pool.map(func(a): return {"id":a.id,"weight":{"NORMAL":70,"EPIC":25,"LEGENDARY":5}[a.rarity]})
		var id = weighted(rows,rng).id
		choices.append(id)
		pool = pool.filter(func(a): return a.id != id)
	state.augmentOffer = {"source":source,"choices":choices} if not choices.is_empty() else null
func choose_augment(id: String) -> bool:
	if state.augmentOffer == null or not state.augmentOffer.choices.has(id) or has_aug(id): return false
	state.augments.append(id)
	register(state.profile.augments,id)
	if state.augmentOffer.source == "start": state.augmentStarted = true
	state.augmentOffer = null
	log_line("「"+augments[id].name+"」が骨に宿った。","good")
	event("sound",{"id":"reward-select"})
	return true
func begin() -> bool:
	if not state.phase in ["awakening","prepare"]: return false
	if not state.augmentStarted:
		offer_augments("start")
		if state.augmentOffer != null: return false
		state.augmentStarted = true
	if state.augmentOffer != null: return false
	state.phase = "explore"
	return true
func adjacent(actor: Dictionary = {}) -> Array:
	if not actor.is_empty(): return [state.player] if distance(actor,state.player) == 1 else []
	var found = []
	for dir in DIRS:
		for e in state.enemies:
			if pos(e) == pos(state.player)+dir: found.append(e)
	return found
func enemy_defense(e: Dictionary) -> float:
	return e.defense+buff("defense",e)-buff("exposed",e)
func enemy_attack(e: Dictionary) -> float:
	return (e.attack+buff("attack",e)-buff("attackDown",e))*(0.7 if trap_active("weaken",e) else 1.0)
func mitigate(damage: float,actor: Dictionary = {}) -> int:
	if not actor.is_empty() and not actor.has("control"): return int(ceil(damage))
	var t = theme(actor)
	if buff("vulnerable",actor) > 0: damage *= 1.25
	if t.immunity > 0:
		t.immunity -= 1
		return 0
	var choices = []
	var owner = state if actor.is_empty() else actor.get_or_add("control",{})
	if t.shieldHits > 0: choices.append({"rate":t.shieldRate,"key":"shieldHits","target":t})
	if owner.get("guardHits",0) > 0: choices.append({"rate":0.5,"key":"guardHits","target":owner})
	if actor.is_empty() and has_aug("first-shield") and not t.firstShield: choices.append({"rate":minf(1,params("first-shield").reduction),"key":"firstShield","target":t})
	if actor.is_empty() and t.reserveHits > 0: choices.append({"rate":minf(1,params("reserve").reduction),"key":"reserveHits","target":t})
	choices.sort_custom(func(a,b): return a.rate > b.rate)
	var rate = 0.0
	if not choices.is_empty():
		var c = choices[0]
		rate = c.rate
		if c.key == "firstShield": c.target[c.key] = true
		else: c.target[c.key] -= 1
	if actor.is_empty() and has_aug("blood-pact") and float(state.hp)/max_hp() <= 0.3: damage *= 1.2
	var result = int(ceil(damage*(1-rate)))
	if not actor.is_empty() and result > 0: owner.unharmedTurns = 0
	return result
func heal(ratio: float,actor: Dictionary = {}) -> int:
	var maxhp = max_hp() if actor.is_empty() else actor.maxHp
	var hp = state.hp if actor.is_empty() else actor.hp
	var amount = maxi(0,mini(maxhp-hp,int(ceil(maxhp*ratio))))
	if actor.is_empty(): state.hp += amount
	else: actor.hp += amount
	return amount
func take_damage(damage: int) -> void:
	if damage <= 0: return
	var before = state.hp
	state.unharmedTurns = 0
	if damage >= state.hp and has_aug("undying") and not state.undyingUsed:
		state.hp = 1
		state.undyingUsed = true
		theme().immunity = params("undying").immunity
		log_line("骨の執念で踏みとどまった。","good")
	else: state.hp = maxi(0,state.hp-damage)
	if has_aug("reserve") and not theme().reserveUsed and before-state.hp >= max_hp()*0.2:
		theme().reserveUsed = true
		theme().reserveHits = 2
	if state.hp <= 0:
		state.phase = "dead"
		state.cardOffer = null
		log_line("骨が崩れた。再びB25へ。","story")
		event("sound",{"id":"debuff"})
func attack_enemy(enemy: Dictionary,power: float = 1.0,skill: String = "",extra_leech: float = 0.0,followup: bool = false) -> void:
	if not state.enemies.has(enemy) or enemy.hp <= 0: return
	var hp_ratio = float(state.hp)/max_hp()
	var t = theme()
	var critical_chance = params("critical").chance if has_aug("critical") else 0.0
	for id in ["hunter","pity"]:
		if has_aug(id): critical_chance += minf(params(id).cap,params(id).step*(t.normalKills if id == "hunter" else t.pity))
	var moon = has_aug("moon") and not state.firstAttackUsed and state.hp == max_hp()
	var critical = moon or (critical_chance > 0 and rng() < minf(1,critical_chance))
	var charged = has_aug("charge") and state.unharmedTurns >= 10
	var strike_power = (params("charge").damage if charged else 1.0)*(buff("nextPower") if buff("nextPower") > 0 else 1.0)*(0.8 if buff("weakStrike") > 0 else 1.0)*(0.5 if buff("weakAttack") > 0 else 1.0)*(0.5 if state.heroWeakenedHits > 0 else 1.0)
	if has_aug("blood-pact") and hp_ratio <= 0.3: strike_power *= params("blood-pact").damage
	if has_aug("risky-blade"): strike_power *= params("risky-blade").damage if rng() < 0.5 else 0.8
	var raw = maxf(1,stats().attack-enemy_defense(enemy))*power*strike_power
	if critical: raw *= params("moon").damage if moon else 1.5
	var amount = mitigate(ceil(raw),enemy)
	var actual = mini(enemy.hp,amount)
	enemy.hp -= amount
	if state.heroWeakenedHits > 0: state.heroWeakenedHits -= 1
	state.firstAttackUsed = true
	state.focusPower = false
	t.buffs.erase("nextPower")
	t.buffs.erase("weakStrike")
	t.pity = 0 if critical else t.pity+1
	if charged: state.unharmedTurns = 0
	var leech = extra_leech+(params("leech").rate if has_aug("leech") else 0.0)+(params("blood").rate*(1-hp_ratio) if has_aug("blood") else 0.0)+(params("blood-pact").leech if has_aug("blood-pact") and hp_ratio <= 0.3 else 0.0)
	state.hp = mini(max_hp(),state.hp+int(floor(actual*leech)))
	var hit = {"x":enemy.x,"y":enemy.y,"damage":amount,"hero":false,"source":state.player.duplicate(),"impact":"melee" if skill == "" else "skill","skillId":skill,"critical":critical}
	state.damageEvents.append(hit)
	event("damage",hit.duplicate(true))
	if skill == "": event("sound",{"id":"critical" if critical else "sword"})
	if critical: log_line("会心の一撃！ %dダメージ。" % amount,"good")
	if enemy.hp <= 0: defeat_enemy(enemy)
	elif skill == "" and not followup and has_aug("double-strike") and rng() < minf(1,params("double-strike").chance):
		log_line("追撃の記憶が発動！","good")
		attack_enemy(enemy,1.0,"",0.0,true)
func hit_hero(enemy: Dictionary,power: float = 1.0,skill: String = "",leech: float = 0.0) -> void:
	var raw = maxf(1,maxf(ceil(enemy_attack(enemy)*0.2),enemy_attack(enemy)-stats().defense))*power
	if buff("nextPower",enemy) > 0: raw *= buff("nextPower",enemy)
	if buff("weakAttack",enemy) > 0: raw *= 0.5
	if buff("weakStrike",enemy) > 0: raw *= 0.8
	if enemy.get("weakenedHits",0) > 0:
		raw *= 0.5
		enemy.weakenedHits -= 1
	var damage = mitigate(ceil(raw))
	var before = state.hp
	take_damage(damage)
	theme(enemy).buffs.erase("nextPower")
	theme(enemy).buffs.erase("weakStrike")
	if leech > 0: enemy.hp = mini(enemy.maxHp,enemy.hp+int(floor((before-state.hp)*leech)))
	var hit = {"x":state.player.x,"y":state.player.y,"hero":true,"damage":damage,"source":point(pos(enemy)),"impact":"melee" if skill == "" else "skill","skillId":skill}
	state.damageEvents.append(hit)
	event("damage",hit.duplicate(true))
	log_line(enemy.name+"の攻撃。%dダメージ。" % damage,"bad")
	if skill == "": event("sound",{"id":"hurt"})
func gain_experience(amount: int) -> void:
	if amount <= 0 or state.level >= 30: return
	state.experience += amount
	while state.level < 30 and state.experience >= 10+(state.level-1)*5:
		state.experience -= 10+(state.level-1)*5
		state.level += 1
		state.hp += 3
		log_line("レベルアップ！ Lv.%d" % state.level,"good")
	if state.level == 30: state.experience = 0
func acquire(g: Dictionary) -> void:
	g.acquiredOrder = state.nextAcquisition
	state.nextAcquisition += 1
	state.inventory.append(g)
	register(state.profile.equipment,g.baseId)
	register(state.profile.knownEquipment,g.baseId)
func defeat_enemy(enemy: Dictionary) -> void:
	state.enemies.erase(enemy)
	state.kills += 1
	state.floorKills += 1
	if not enemy.get("reinforcement",false):
		if not enemy.get("boss",false): theme().normalKills += 1
		gain_experience(enemies_by_id[enemy.baseId].experience)
		state.shards += 8 if enemy.get("boss",false) else 1
		var table = data.enemyDropTables.get(enemy.baseId,{})
		if not table.is_empty() and rng() < table.rate:
			var drop = weighted(table.entries,rng)
			var locations = flood(point(pos(enemy)),false).keys()
			for location in locations:
				var p = point(location)
				if p != state.stairs and not occupied(p):
					var plus = 1+int(rng()*3) if rng() < 0.12 else 0
					add_item(p,"gear",{"gear":make_gear(drop.id,plus)})
					break
	log_line(enemy.name+"を倒した。","good")
	if enemy.get("boss",false):
		var memory = data.story.boss[1 if state.profile.normalClears > 0 else 0].get(str(state.floor),"")
		if memory != "": story_notice(memory)
		log_line("門番の封印が解けた。階段を上れる。","story")
		if state.floor < 30: offer_augments("boss:"+str(state.floor))
func story_notice(text: String) -> void:
	state.memories.append(text)
	log_line(text,"story")
	event("story",{"text":text})
func obtainable(item: Dictionary) -> bool:
	return item.type != "letter" or state.profile.normalClears > 0 and not state.letter
func pickup() -> void:
	var item = null
	for candidate_item in state.items:
		if pos(candidate_item) == pos(state.player):
			item = candidate_item
			break
	if item == null or not obtainable(item): return
	state.items.erase(item)
	match item.type:
		"heart","herb","potion":
			if state.hp >= max_hp(): state.potionStock += 1
			else: state.hp = mini(max_hp(),state.hp+10)
			event("sound",{"id":"heal"})
		"fragment":
			state.shards += 3+(params("scavenger").extra if has_aug("scavenger") else 0)+(4 if has_aug("lucky-find") and rng() < params("lucky-find").chance else 0)
			event("sound",{"id":"pickup"})
		"gear":
			acquire(item.gear)
			log_line(gear_name(item.gear)+"を拾った。","good")
			event("sound",{"id":"pickup"})
		"letter":
			state.letter = true
			story_notice(data.story.willPickup)
			event("will")
			event("sound",{"id":"letter"})
		"chest":
			if chest_pickup.is_valid(): chest_pickup.call()
			open_chest(item.get("cardId","skill:first-aid"))
		"reward":
			if augments.has(item.rewardId):
				if has_aug(item.rewardId): state.shards += 5
				else: state.augments.append(item.rewardId)
				register(state.profile.augments,item.rewardId)
			else:
				for c in data.cards:
					if c.id == item.rewardId: grant_card(c.key); break
func trigger_trap(actor: Dictionary = {}) -> void:
	var p = state.player if actor.is_empty() else actor
	var owner = state if actor.is_empty() else actor
	var contact = "%d,%d" % [p.x,p.y]
	if owner.get("trapContact","") == contact: return
	owner.trapContact = contact
	var trap = null
	for t in state.traps:
		if not t.spent and pos(t) == pos(p): trap = t; break
	if trap == null:
		owner.trapContact = null
		return
	var effect_origin = point(pos(p))
	trap.revealed = true
	trap.spent = rng() < 0.5
	var protection = actor.is_empty() and theme().trapPass > 0
	if actor.is_empty(): state.trapTriggers += 1
	if protection: theme().trapPass -= 1
	else:
		match trap.type:
			"spike":
				var damage = mitigate(ceil((max_hp() if actor.is_empty() else actor.maxHp)*0.08),actor)
				if actor.is_empty(): take_damage(damage)
				else:
					actor.hp -= damage
					if actor.hp <= 0: defeat_enemy(actor)
				event("damage",{"x":p.x,"y":p.y,"hero":actor.is_empty(),"damage":damage,"impact":"trap"})
			"teleport":
				var dest = warp_destination(actor,true)
				if dest != null:
					p.x = dest.x
					p.y = dest.y
					owner.trapContact = "%d,%d" % [p.x,p.y]
			"snare","weaken","mist":
				owner.get_or_add("trapStatus",{})[trap.type] = state.steps+(3 if trap.type == "snare" else 5)
			"alarm":
				for enemy in state.enemies:
					if enemy == actor or enemy.get("boss",false) or distance(enemy,p) > 8: continue
					enemy.aggro = true
					enemy.trapAlarm = {"x":p.x,"y":p.y,"until":state.steps+5}
	log_line(("骸" if actor.is_empty() else actor.name)+"が"+data.traps.filter(func(t): return t.id == trap.type)[0].name+"を踏んだ。","bad")
	event("trap",{"type":trap.type,"x":effect_origin.x,"y":effect_origin.y,"at":effect_origin,"hero":actor.is_empty(),"destination":point(pos(p)) if pos(p) != pos(effect_origin) else null})
	if actor.is_empty(): event("sound",{"id":"debuff" if trap.type in ["snare","weaken","mist"] else "warp" if pos(p) != pos(effect_origin) else "trap"})
func warp_destination(actor: Dictionary = {},from_trap: bool = false):
	if not from_trap and trap_active("snare",actor): return null
	var p = state.player if actor.is_empty() else actor
	var cells = []
	for y in range(1,34):
		for x in range(1,46):
			var target = {"x":x,"y":y}
			if not walk(target) or pos(target) == pos(p) or target == state.stairs or state.enemies.any(func(e): return e != actor and pos(e) == pos(target)) or not actor.is_empty() and pos(target) == pos(state.player): continue
			if from_trap and state.items.any(func(i): return pos(i) == pos(target)): continue
			cells.append(target)
	return random_pick(cells)
func update_passives() -> void:
	var t = theme()
	var changed = false
	for i in range(state.rooms.size()):
		if inside(state.player,state.rooms[i]) and not t.rooms.has(i):
			t.rooms.append(i)
			changed = true
	if changed and has_aug("map-reader"): set_buff("roomSight",params("map-reader").sight,params("map-reader").duration)
	if not state.rooms.is_empty() and t.rooms.size() == state.rooms.size() and has_aug("pioneer") and not t.pioneer:
		t.pioneer = true
		heal(params("pioneer").heal)
		state.shards += params("pioneer").shards
		log_line("全ての部屋を見つけた。未知を拓く者が力をくれた。","good")
	if has_aug("breath") and state.unharmedTurns > 0 and state.unharmedTurns%20 == 0 and t.breaths < params("breath").uses:
		t.breaths += 1
		heal(params("breath").heal)
func boss_action(enemy: Dictionary,can_start: bool) -> bool:
	var skill = data.bossSkills.get(enemy.baseId,{}) if enemy.get("boss",false) else {}
	if skill.is_empty(): return false
	var blocked = buff("sleep",enemy) > 0 or buff("attackLock",enemy) > 0
	if enemy.has("bossCast"):
		var cast = enemy.bossCast
		if blocked:
			enemy.erase("bossCast")
			log_line(enemy.name+"の構えが崩れた。","good boss-cancel")
			event("sound",{"id":"boss-cancel"})
			return true
		if state.steps < cast.releaseAt: return true
		enemy.erase("bossCast")
		if skill.has("cancelHeroHpRatio") and float(state.hp)/max_hp() > skill.cancelHeroHpRatio:
			log_line(enemy.name+"の大技は、骸が立て直したため中断した。","good boss-cancel")
			event("sound",{"id":"boss-cancel"})
			return true
		var d = distance(cast.origin,state.player)
		var landed = (distance(cast.target,state.player) == 0 if skill.pattern == "tile" else d >= skill.get("minRange",0) and d <= skill.range) and line_of_sight(cast.origin,state.player)
		log_line(enemy.name+"は「"+skill.name+"」を放った。","bad boss-skill")
		if landed: hit_hero(enemy,skill.power,enemy.baseId)
		else: log_line("骸は「"+skill.name+"」をかわした。","good")
		event("skill",{"id":enemy.baseId,"x":state.player.x if landed else cast.target.x,"y":state.player.y if landed else cast.target.y,"caster":point(pos(enemy)),"from":point(pos(enemy)),"side":"enemy","targets":[state.player.duplicate()] if landed else [],"ground":null if landed else cast.target.duplicate()})
		event("sound",{"id":enemy.baseId})
		return true
	if not can_start or blocked or state.profile.normalClears < 1 or enemy.get("bossSkillUsed",false) or float(enemy.hp)/enemy.maxHp > skill.hpRatio or distance(enemy,state.player) > skill.range or not line_of_sight(enemy,state.player): return false
	enemy.bossSkillUsed = true
	enemy.bossCast = {"startedAt":state.steps,"releaseAt":state.steps+skill.chargeTurns,"origin":point(pos(enemy)),"target":state.player.duplicate()}
	log_line(enemy.name+"は「"+skill.name+"」の構え！ %dターン後に発動。" % skill.chargeTurns,"bad boss-warning")
	event("boss-charge",{"id":enemy.baseId,"x":enemy.x,"y":enemy.y,"caster":point(pos(enemy))})
	event("sound",{"id":"boss-charge"})
	return true
func valid_rule(rule: Dictionary,ignore_owned: bool = false) -> bool:
	if not rule.get("target","") in ["self","enemy"] or not rule.get("effect",{}).get("kind","") in ["action","skill"] or not rule.get("conditions",null) is Array: return false
	var key = rule.effect.kind+":"+rule.effect.id
	if not cards.has(key) or rule.conditions.size()+2 > 4+state.levels.cardSlots: return false
	if not ignore_owned and (not state.ownedCards.has(key) or not state.ownedCards.has("target:"+rule.target)): return false
	if rule.target == "enemy" and (rule.effect.kind == "skill" and rule.effect.id in ["trap-step","treasure-bet","homeward"] or rule.effect.kind == "action" and not rule.effect.id in ["wait","retreat","frontier","explore-all"]): return false
	var identities = []
	for c in rule.conditions:
		if not c is Dictionary or not cards.has("condition:"+str(c.get("id",""))): return false
		if not ignore_owned and not state.ownedCards.has("condition:"+c.id): return false
		var definition = cards["condition:"+c.id]
		var identity = c.id+(":"+c.get("subject",rule.target) if c.id in ["hp-below","hp-above"] else "")
		if identities.has(identity): return false
		identities.append(identity)
		if c.has("subject") and (not c.id in ["hp-below","hp-above"] or not c.subject in ["self","enemy"]): return false
		if definition.has("param") and (not c.has("value") or c.value < definition.min or c.value > definition.max or fmod(c.value-definition.min,definition.step) != 0): return false
	return true
func set_rule(index: int,rule: Dictionary) -> bool:
	if not state.phase in ["awakening","prepare"] or index < 0 or index >= state.orders.size() or not valid_rule(rule): return false
	if state.orders[index].get("disabled",false) and not rule.get("disabled",false) and active_orders() >= 2+state.levels.commandSlots: return false
	if rule.effect.kind == "skill":
		for i in range(state.orders.size()):
			if i != index and state.orders[i].effect.kind == "skill" and state.orders[i].effect.id == rule.effect.id: return false
	state.orders[index] = rule.duplicate(true)
	return true
func add_rule() -> bool:
	if not state.phase in ["awakening","prepare"] or active_orders() >= 2+state.levels.commandSlots: return false
	state.orders.append(make_rule())
	return true
func active_orders() -> int:
	return state.orders.filter(func(r): return not r.get("disabled",false)).size()
func hp_enemy() -> Dictionary:
	var enemies = visible_enemies()
	enemies.sort_custom(func(a,b):
		if a.get("boss",false) != b.get("boss",false): return a.get("boss",false)
		if distance(a,state.player) != distance(b,state.player): return distance(a,state.player) < distance(b,state.player)
		return a.y < b.y if a.y != b.y else a.x < b.x)
	return enemies[0] if not enemies.is_empty() else {}
func conditions_match(rule: Dictionary,destination: Dictionary,actor: Dictionary = {}) -> bool:
	var group = true
	for i in range(rule.conditions.size()):
		var c = rule.conditions[i]
		if i > 0 and c.get("or",false) and state.extensions.unlocked.has("condition-or"):
			if group: return true
			group = true
		var test = false
		match c.id:
			"hp-below","hp-above":
				var subject = c.get("subject",rule.target)
				var reference = {"hp":state.hp,"maxHp":max_hp()} if subject == "self" else hp_enemy() if c.has("subject") else actor
				if not reference.is_empty():
					var ratio = 100.0*reference.hp/reference.maxHp
					test = ratio <= c.value if c.id == "hp-below" else ratio >= c.value
			"visible": test = can_see(destination)
			"range": test = distance(state.player,destination) <= c.value
			"turns": test = state.steps >= c.value
			"enemy-count": test = adjacent(actor).size() >= c.value
			"adjacent": test = not adjacent(actor).is_empty()
			"one-hit":
				var foes = visible_enemies()
				foes.sort_custom(func(a,b): return distance(a,state.player) < distance(b,state.player))
				if actor.is_empty(): test = not foes.is_empty() and foes[0].hp <= ceil(maxf(1,stats().attack-foes[0].defense))
				else: test = state.hp <= ceil(maxf(1,actor.attack-stats().defense))
		group = group and test
	return group
func destinations(id: String) -> Array:
	if id == "stairs": return [state.stairs] if state.seen[state.stairs.y][state.stairs.x] and not state.enemies.any(func(e): return e.get("boss",false)) else []
	if id in ["retreat","warp"]: return visible_enemies()
	if id == "avoid-traps": return state.traps.filter(func(t): return t.revealed and not t.spent)
	var types = {"chests":["chest","letter"],"collect-weapons":["gear"],"collect-armor":["gear"],"collect-fragments":["fragment"],"collect-herbs":["heart","herb","potion"],"letter":["letter"]}
	if types.has(id):
		return state.items.filter(func(i):
			if not state.seen[i.y][i.x] or not obtainable(i) or not types[id].has(i.type): return false
			if id == "collect-weapons": return gear_defs[i.gear.baseId].slot == "weapon"
			if id == "collect-armor": return gear_defs[i.gear.baseId].slot == "armor"
			return true)
	return [state.player]
func avoid_traps() -> bool:
	for r in state.orders:
		if r.get("disabled",false) or r.effect.id != "avoid-traps" or not valid_rule(r): continue
		for target in destinations("avoid-traps"):
			if conditions_match(r,target): return true
	return false
func seek(test: Callable,block: Array = []):
	var blocked = block.duplicate()
	if avoid_traps():
		for trap in state.traps:
			if trap.revealed and not trap.spent: register(blocked,pos(trap))
	var next = route(test,{},true,blocked)
	return route(test,{},true,block) if next == null and blocked != block else next
func danger(p: Dictionary,foes: Array) -> float:
	var value = 0.0
	for e in foes: value += (20 if distance(p,e) == 1 else 0)+6.0/(1+distance(p,e))
	return value
func plan_enemy(rule: Dictionary,enemy: Dictionary,preview: bool = false) -> Dictionary:
	if enemy.get("boss",false) or buff("sleep",enemy) > 0 or state.turn%enemy.period != 0: return {}
	var id = rule.effect.id
	if rule.effect.kind == "skill": return {"actor":enemy,"skill":id} if Skills.can_run(self,id,enemy) else {}
	if id == "wait": return {"actor":enemy,"wait":true}
	if buff("root",enemy) > 0 or trap_active("snare",enemy): return {}
	var blocked = state.enemies.filter(func(e): return e != enemy).map(func(e): return pos(e))
	blocked.append(pos(state.player))
	if id == "retreat":
		var cells = Skills.steps(self,enemy).filter(func(p): return distance(p,state.player) > distance(enemy,state.player))
		cells.sort_custom(func(a,b): return distance(a,state.player) > distance(b,state.player))
		return {"actor":enemy,"next":cells[0]} if not cells.is_empty() else {}
	var visited = enemy.get("control",{}).get("visited",[]).duplicate() if preview else enemy.get_or_add("control",{}).get_or_add("visited",[])
	register(visited,enemy.y*47+enemy.x)
	var entered = enemy.get("control",{}).get("themeState",{}).get("rooms",[]).duplicate() if preview else theme(enemy).rooms
	for i in range(state.rooms.size()):
		if inside(enemy,state.rooms[i]): register(entered,i)
	var next = route(func(p):
		if id == "explore-all": return not visited.has(p.y*47+p.x)
		for i in range(state.rooms.size()):
			if not entered.has(i) and inside(p,state.rooms[i]): return true
		return false,enemy,false,blocked)
	return {"actor":enemy,"next":next} if next != null else {}
func choose_plan(observer: Callable = Callable()) -> Dictionary:
	var route_cache = {}
	if buff("sleep") > 0: return {"wait":true,"intent":"深い眠りで行動できない"}
	var foes = visible_enemies()
	var blocked = foes.map(func(e): return pos(e))
	var bypass = state.steps >= 1000 or state.steps < state.directiveSafety.bypassUntil
	var action = {}
	for item in state.items:
		if item.type == "letter" and obtainable(item) and buff("root") <= 0:
			var will_step = seek(func(p): return pos(p) == pos(item),blocked)
			if will_step != null:
				action = {"next":will_step,"intent":"固定指示：古びた遺書の宝箱を取得","fixed":"chests"}
				break
	var rules = state.orders.duplicate()
	rules.append(make_rule())
	if action.is_empty():
		for i in range(rules.size()):
			var rule = rules[i]
			var fixed = i == state.orders.size()
			if fixed and not action.is_empty(): break
			if bypass and not fixed or rule.get("disabled",false) or not valid_rule(rule): continue
			if fixed and state.profile.normalClears > 0 and not bypass:
				var chest_step = seek(func(p): return state.items.any(func(item): return item.type == "chest" and state.seen[item.y][item.x] and pos(p) == pos(item)),blocked)
				if chest_step != null:
					action = {"next":chest_step,"intent":"固定指示：宝箱を取得","fixed":"chests"}
					break
			var targets = destinations(rule.effect.id) if rule.target == "self" else foes.filter(func(e): return not e.get("boss",false))
			if rule.target == "enemy":
				targets.sort_custom(func(a,b): return distance(a,state.player) < distance(b,state.player) if distance(a,state.player) != distance(b,state.player) else a.y < b.y if a.y != b.y else a.x < b.x)
				targets = targets.slice(0,1)
			var candidates_empty = targets.is_empty()
			targets = targets.filter(func(p): return fixed or conditions_match(rule,p,{} if rule.target == "self" else p))
			if observer.is_valid() and not fixed:
				if candidates_empty: observer.call(i,"noTarget")
				if not targets.is_empty(): observer.call(i,"matched")
			if targets.is_empty() or rule.effect.id == "avoid-traps" or (rule.effect.id == "wait" and state.steps < state.directiveSafety.waitUntil): continue
			var next_action = {}
			var id = rule.effect.id
			if observer.is_valid() and not fixed and rule.effect.kind == "skill":
				var flags = state if rule.target == "self" else targets[0].get("control",{})
				if theme().used.has(id) or id == "mend" and flags.get("mended",false) or id == "warp" and flags.get("warped",false): observer.call(i,"used")
			if rule.target == "enemy":
				# Only lower-priority diagnostics must suppress enemy bookkeeping.
				var command = plan_enemy(rule,targets[0],not action.is_empty())
				if not command.is_empty(): next_action = {"control":command}
			elif rule.effect.kind == "skill":
				if Skills.can_run(self,id): next_action = {"skill":id,"exit":id == "homeward"}
			elif id == "wait":
				if state.steps >= state.directiveSafety.waitUntil: next_action = {"wait":true}
			elif id == "retreat":
				if state.retreatCooldown <= 0 and not foes.is_empty():
					var cells = []
					for dir in DIRS:
						var p = point(pos(state.player)+dir)
						if walk(p) and state.seen[p.y][p.x] and not blocked.has(pos(p)): cells.append(p)
					cells.sort_custom(func(a,b): return danger(a,foes) < danger(b,foes))
					if not cells.is_empty() and danger(cells[0],foes) < danger(state.player,foes): next_action = {"next":cells[0],"flee":true}
			elif id in ["frontier","explore-all"]:
				var in_range = func(p):
					for c in rule.conditions:
						if c.id == "range" and distance(p,state.player) > c.value and not rule.conditions.any(func(c2): return c2.get("or",false)): return false
					return true
				var nearby = foes.filter(in_range)
				var combat = seek(func(p): return in_range.call(p) and nearby.any(func(e): return distance(p,e) == 1),blocked) if not nearby.is_empty() else null
				var entered = theme().rooms
				var all_rooms = true
				for ri in range(state.rooms.size()):
					if not entered.has(ri) and not inside(state.player,state.rooms[ri]): all_rooms = false
				if id == "frontier" and all_rooms: continue
				var next = combat
				if next == null and id == "frontier":
					next = seek(func(p):
						if not in_range.call(p): return false
						for ri in range(state.rooms.size()):
							if not entered.has(ri) and not inside(state.player,state.rooms[ri]) and inside(p,state.rooms[ri]): return true
						return false,blocked)
				if next == null: next = seek(func(p): return in_range.call(p) and not state.visited[p.y][p.x],blocked)
				if next != null: next_action = {"next":next}
			else:
				var cache_key = targets.map(func(target): return pos(target)) if observer.is_valid() else null
				var next
				if observer.is_valid() and route_cache.has(cache_key): next = route_cache[cache_key]
				else:
					next = seek(func(p): return targets.any(func(target): return pos(target) == pos(p)),blocked)
					if observer.is_valid(): route_cache[cache_key] = next
				if next != null: next_action = {"next":next,"exit":id == "stairs"}
			if not next_action.is_empty():
				if not action.is_empty():
					if observer.is_valid(): observer.call(i,"candidate")
					continue
				action = next_action
				action.intent = ("固定指示：" if fixed else "カード指示：")+cards[rule.effect.kind+":"+id].name
				action.ruleIndex = null if fixed else i
				if not observer.is_valid(): break
	var escape = action.has("skill") or action.has("control") or action.has("wait") or action.get("flee",false)
	var nearby = adjacent()
	if not escape and buff("attackLock") <= 0 and not nearby.is_empty(): return {"enemy":nearby[0],"intent":"隣接する"+nearby[0].name+"と交戦"}
	if not action.is_empty(): return action
	if not state.enemies.any(func(e): return e.get("boss",false)) and state.seen[state.stairs.y][state.stairs.x]:
		var next = seek(func(p): return pos(p) == pos(state.stairs))
		if next != null: return {"next":next,"exit":true,"intent":"基本行動：見つけた階段へ向かう"}
	var frontier = func(p):
		if state.visited[p.y][p.x]: return false
		for dir in DIRS:
			var n = pos(p)+dir
			if n.x >= 0 and n.y >= 0 and n.x < 47 and n.y < 35 and not state.seen[n.y][n.x]: return true
		return false
	var next = seek(frontier)
	if next == null: next = seek(func(p): return not state.visited[p.y][p.x])
	if next != null: return {"next":next,"intent":"基本行動：視界の先を調べる"}
	next = seek(func(p): return pos(p) == pos(state.stairs))
	return {"next":next,"exit":true,"intent":"基本行動：探索を終え、階段へ"} if next != null else {"wait":true,"intent":"進路を確認している"}
func remember_controlled(enemy: Dictionary) -> void:
	var control = enemy.get_or_add("control",{})
	for key in ["guardHits","unharmedTurns"]: control.get_or_add(key,0)
	for key in ["mended","warped"]: control.get_or_add(key,false)
	var visited = control.get_or_add("visited",[])
	register(visited,enemy.y*47+enemy.x)
	var t = theme(enemy)
	for i in state.rooms.size():
		if inside(enemy,state.rooms[i]): register(t.rooms,i)
func tick() -> bool:
	if state.phase != "explore" or state.augmentOffer != null or state.cardOffer != null: return false
	state.turn += 1
	state.steps += 1
	state.unharmedTurns += 1
	for enemy in state.enemies:
		if enemy.has("control"): enemy.control.unharmedTurns = enemy.control.get("unharmedTurns",0)+1
	state.damageEvents = []
	if state.retreatCooldown > 0: state.retreatCooldown -= 1
	reveal()
	var before_tile = pos(state.player)
	var before_kills = state.kills
	var before_items = state.items.size()
	var before_used = theme().used.size()
	var before_seen = discovered(state.seen)
	var before_visited = discovered(state.visited)
	if state.directiveSafety.recentTiles.is_empty(): state.directiveSafety.recentTiles.append(state.player.y*47+state.player.x)
	if state.steps >= 1000 and not state.directiveSafety.timeoutNotified:
		state.directiveSafety.timeoutNotified = true
		log_line("この階で1000ターン経過。以後は指示より階段への進行を優先します。ボスがいれば通常戦闘を続けます。","story")
	var plan = choose_plan(rule_check)
	var rule_index = plan.get("ruleIndex")
	if rule_action.is_valid() and rule_index != null and (plan.has("control") or plan.has("enemy") or plan.has("wait") or plan.has("skill") or plan.has("next") and not trap_active("snare") and buff("root") <= 0): rule_action.call(rule_index)
	state.intent = plan.get("intent","")
	state.executingRule = plan.get("ruleIndex",null)
	var controlled = {}
	if plan.has("control"):
		var command = plan.control
		controlled = command.actor
		remember_controlled(controlled)
		if command.has("skill"): Skills.cast(self,command.skill,controlled)
		elif command.has("next") and not trap_active("snare",controlled): controlled.x = command.next.x; controlled.y = command.next.y
		remember_controlled(controlled)
		if state.hp <= 0: return true
	elif plan.has("enemy"): attack_enemy(plan.enemy)
	else:
		if plan.has("skill"): Skills.cast(self,plan.skill)
		if plan.get("next",null) != null and not trap_active("snare") and buff("root") <= 0:
			state.player = plan.next.duplicate()
			reveal()
		if plan.get("flee",false):
			state.retreatTurns += 1
			if state.retreatTurns >= 4: state.retreatTurns = 0; state.retreatCooldown = 6
		else: state.retreatTurns = 0
	update_passives()
	if state.augmentOffer != null: return true
	pickup()
	var room = state.gimmick.get("room",null)
	if room != null and not state.gimmick.triggered and inside(state.player,room):
		state.gimmick.triggered = true
		log_line(state.gimmick.name+"！","bad")
		event("house",{"text":state.gimmick.name+"！"})
		for e in state.enemies:
			if e.get("house",false): e.aggro = true
	trigger_trap()
	if state.hp <= 0: return true
	for enemy in state.enemies.duplicate():
		if not state.enemies.has(enemy): continue
		if enemy.has("bossCast") and boss_action(enemy,false):
			trigger_trap(enemy)
			if state.hp <= 0: return true
			continue
		if enemy != controlled and buff("sleep",enemy) <= 0:
			var sight = maxi(2,6+int(buff("sight",enemy)-buff("sightFatigue",enemy))-(2 if trap_active("mist",enemy) else 0))
			var visible = distance(enemy,state.player) <= sight and line_of_sight(enemy,state.player)
			if visible: enemy.aggro = true
			var alarm = enemy.get("trapAlarm",{})
			if not alarm.is_empty() and alarm.until < state.steps: alarm = {}
			var obscured = (trap_active("mist",enemy) or buff("sightFatigue",enemy) > 0) and not visible
			if (not enemy.get("house",false) or state.gimmick.triggered or not alarm.is_empty()) and (not obscured or not alarm.is_empty()) and enemy.aggro and state.turn%enemy.period == 0:
				if boss_action(enemy,true): pass
				elif distance(enemy,state.player) == 1:
					if buff("attackLock",enemy) <= 0: hit_hero(enemy)
				elif not trap_active("snare",enemy) and buff("root",enemy) <= 0:
					var blocked = state.enemies.filter(func(e): return e != enemy).map(func(e): return pos(e))
					var next = route(func(p): return pos(p) == pos(alarm) if not alarm.is_empty() else distance(p,state.player) == 1,enemy,false,blocked)
					if next != null and pos(next) != pos(state.player): enemy.x = next.x; enemy.y = next.y
		trigger_trap(enemy)
		if state.hp <= 0 or state.augmentOffer != null: return true
	reveal()
	var progressed = discovered(state.seen) > before_seen or discovered(state.visited) > before_visited or state.damageEvents.any(func(hit): return not hit.hero and hit.damage > 0)
	update_safety(before_tile,before_kills,before_items,before_used,plan,progressed)
	var boss_alive = state.enemies.any(func(e): return e.get("boss",false))
	if boss_alive and pos(state.player) == pos(state.stairs): state.intent = "階段は封印中。門番を倒す必要がある"
	if plan.get("exit",false) and not boss_alive and pos(state.player) == pos(state.stairs):
		state.shards += 8+int(state.floor/3)
		state.phase = "cleared"
		if has_aug("swift-ascent") and state.steps < 150: heal(params("swift-ascent").heal)
		log_line(floor_label()+" Clear。","good")
		var memory = data.story.fragments[1 if state.profile.normalClears > 0 else 0].get(str(state.floor),"")
		if memory != "": story_notice(memory)
		event("sound",{"id":"floor-clear"})
	if state.phase == "explore": reinforce()
	return true
func discovered(matrix: Array) -> int:
	var count = 0
	for line in matrix:
		count += line.count(true)
	return count
func update_safety(before: Vector2i,kills: int,items: int,used: int,plan: Dictionary,progressed: bool = false) -> void:
	var safety = state.directiveSafety
	var waited = plan.get("wait",false) or plan.get("control",{}).get("wait",false)
	if waited and buff("sleep") <= 0:
		safety.waitStreak += 1
		if safety.waitStreak >= 8:
			safety.waitStreak = 0
			safety.waitUntil = state.steps+21
			log_line("待機が8ターン続いたため、20ターンは待機指示を飛ばします。","story")
	else: safety.waitStreak = 0
	var tile = state.player.y*47+state.player.x
	var progress = progressed or not safety.recentTiles.has(tile) or state.kills != kills or state.items.size() < items or theme().used.size() > used
	safety.recentTiles.append(tile)
	if safety.recentTiles.size() > 20: safety.recentTiles.pop_front()
	if progress: safety.idleTurns = 0
	elif state.steps >= safety.bypassUntil: safety.idleTurns += 1
	if safety.idleTurns >= 10:
		safety.idleTurns = 0
		safety.bypassUntil = state.steps+21
		log_line("10ターン進展がないため、20ターンは指示より基本行動を優先します。","story")
func reinforce() -> void:
	if state.phase != "explore" or state.augmentOffer != null: return
	if state.get("debugUsed",false) and state.get("debugNoReinforcements",false): return
	if state.steps < 300 or (state.steps-300)%60 != 0 or state.enemies.size() >= 16: return
	var cells = []
	for y in range(35):
		for x in range(47):
			var p = {"x":x,"y":y}
			if walk(p) and distance(p,state.player) >= 6 and not can_see(p) and not occupied(p) and pos(p) != pos(state.stairs) and not state.traps.any(func(t): return pos(t) == pos(p)) and not state.obstacles.any(func(o): return pos(o) == pos(p)): cells.append(p)
	if cells.is_empty(): return
	var p = random_pick(cells)
	var base = floor_enemy(zone_index(),int(rng()*2))
	var tier = int((state.steps-300)/240)
	base.hp = int(ceil(base.hp*(1+tier*0.2)))
	base.attack = int(ceil(base.attack*(1+tier*0.15)))
	base.defense += int(tier/2)
	base.name += "（増援）"
	spawn_enemy(base,p)
	state.enemies.back().aggro = true
	state.enemies.back().reinforcement = true
	state.enemies.back().reinforcementTier = tier
	log_line("遠くで、新たな足音が響いた。長居は危険だ。","bad")
func ascend() -> bool:
	if state.phase != "cleared": return false
	if state.floor == 30:
		state.phase = "ending"
		var first = state.profile.normalClears == 0
		state.runEnding = "first" if first else "will" if state.letter else "missed"
		if state.runEnding == "will": state.profile.trueEnding = true
		else:
			if first:
				state.profile.carryCards = state.ownedCards.duplicate()
				state.profile.carryInstructions = {"commandSlots":state.levels.commandSlots,"cardSlots":state.levels.cardSlots,"alternative":state.extensions.unlocked.has("condition-or")}
			state.profile.normalClears += 1
		event("ending",{"ending":state.runEnding})
		return true
	state.floor += 1
	state.phase = "prepare"
	make_floor()
	heal(0.2+(params("restful").heal if has_aug("restful") else 0.0))
	log_line(floor_label()+"へ。休息して次の探索に備える。","good")
	return true
func upgrade(id: String) -> bool:
	if state.phase != "prepare" or state.floor == 6: return false
	for row in data.upgrades:
		if row.id == id:
			if row.has("requires") and state.levels.get(row.requires,0) <= 0: return false
			if row.get("event",false) and state.profile.normalClears <= 0: return false
			var cost = row.cost+state.levels[id]*row.get("costStep",4)
			if state.shards < cost or state.levels[id] >= row.max: return false
			state.shards -= cost
			state.levels[id] += 1
			if id == "vitality": state.hp += 12
			reveal()
			return true
	return false
func equip(index: int) -> bool:
	if state.phase != "prepare" or index < 0 or index >= state.inventory.size(): return false
	var item = state.inventory[index]
	var slot = gear_defs[item.baseId].slot
	if state.gear[slot].get("cursed",false): return false
	state.inventory[index] = state.gear[slot]
	state.gear[slot] = item
	log_line(gear_name(item)+"を装備。","good")
	return true
func equip_best() -> void:
	for slot in ["weapon","armor"]:
		var stat = "attack" if slot == "weapon" else "defense"
		var best = -1
		var score = gear_stats(state.gear[slot])[stat]
		for i in range(state.inventory.size()):
			var g = state.inventory[i]
			if gear_defs[g.baseId].slot == slot and not g.get("cursed",false) and gear_stats(g)[stat] > score:
				best = i
				score = gear_stats(g)[stat]
		if best >= 0: equip(best)
func extension(id: String) -> bool:
	if state.phase != "prepare" or state.floor == 6: return false
	for row in data.extensions:
		if row.id != id: continue
		if id == "exchange" or id == "condition-or" and state.extensions.unlocked.has(id) or state.shards < row.cost: return false
		state.shards -= row.cost
		register(state.extensions.unlocked,id)
		match id:
			"potion": state.potionStock += 1
			"augment": state.extensions.augmentRerolls += 1
			"chest": state.extensions.cardRerolls += 1
		return true
	return false
func reroll_offer(augment: bool) -> bool:
	var key = "augmentRerolls" if augment else "cardRerolls"
	var offer = state.augmentOffer if augment else state.cardOffer
	if state.extensions[key] < 1 or offer == null: return false
	if not augment and not offer.has("selectedKind"): return false
	state.extensions[key] -= 1
	if augment:
		state.augmentOffer = null
		offer_augments(offer.source)
	else:
		var kind = offer.selectedKind
		var pool = data.cards.filter(func(c): return c.kind == kind and not data.initialCards.has(c.key) and c.key != "action:letter")
		offer.choices = chest_choices(candidate(pool))
		offer.categories[kind] = offer.choices.duplicate()
	event("sound",{"id":"reroll"})
	return true
func use_potion(paused: bool) -> bool:
	if not paused or state.phase != "explore" or state.augmentOffer != null or state.cardOffer != null or state.potionStock < 1 or state.hp >= max_hp() or state.hp <= 0: return false
	state.hp = mini(max_hp(),state.hp+10)
	state.potionStock -= 1
	event("sound",{"id":"heal"})
	return true
func start_exchange(keys: Array) -> bool:
	if state.phase != "prepare" or state.floor == 6 or keys.size() != 2 or keys[0] == keys[1] or state.shards < 10: return false
	var placed = []
	for rule in state.orders:
		placed.append(rule.effect.kind+":"+rule.effect.id)
		for c in rule.conditions: placed.append("condition:"+c.id)
	for key in keys:
		if not state.ownedCards.has(key) or data.initialCards.has(key) or placed.has(key) or not cards.has(key): return false
	if cards[keys[0]].kind != cards[keys[1]].kind: return false
	var pool = data.cards.filter(func(c): return c.kind == cards[keys[0]].kind and not keys.has(c.key) and not data.initialCards.has(c.key) and c.key != "action:letter")
	if pool.size() < 3: return false
	var choices = []
	for _i in range(3):
		var key = candidate(pool)
		choices.append(key)
		pool = pool.filter(func(c): return c.key != key)
	for key in keys:
		state.ownedCards.erase(key)
		state.abilities.erase(cards[key].id)
	state.shards -= 10
	state.exchangeOffer = {"sources":keys.duplicate(),"choices":choices,"paid":true}
	return true
func choose_exchange(key: String) -> bool:
	if not state.has("exchangeOffer") or not state.exchangeOffer.choices.has(key): return false
	grant_card(key)
	state.erase("exchangeOffer")
	return true

