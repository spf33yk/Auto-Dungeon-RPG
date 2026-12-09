extends RefCounted
const TRAPS = ["spike","teleport","snare","weaken","alarm","mist"]
static func frame(elapsed_ms: float,format: Dictionary,reduced: bool = false) -> Dictionary:
	var total = float(format.durationsMs.reduce(func(a,b): return a+b,0))
	if elapsed_ms < 0 or elapsed_ms >= total: return {"alive":false}
	var age = elapsed_ms; var index = 0
	while index < format.durationsMs.size()-1 and age >= format.durationsMs[index]: age -= format.durationsMs[index]; index += 1
	return {"alive":true,"index":4 if reduced else index,"opacity":.7 if reduced else format.opacity*format.envelope[index]}
static func box(definition: Dictionary,center: Vector2,format: Dictionary,tile: float = 64) -> Rect2:
	var scale = tile/format.worldTile; return Rect2(center-Vector2(definition.anchor[0],definition.anchor[1])*scale,Vector2.ONE*format.cellSize*scale)
static func hero_center(at: Vector2,definition: Dictionary,offset: Vector2,format: Dictionary,tile: float = 64) -> Vector2:
	var scale = tile/definition.tileSize*definition.displayScale
	return (at+Vector2(.5,1))*tile+(Vector2(format.heroBodyCenter[0],format.heroBodyCenter[1])-Vector2(definition.anchor[0],definition.anchor[1]))*scale+offset
static func enemy_center(bounds: Rect2,index: int,format: Dictionary) -> Vector2:
	var center = format.enemyCenters.get(str(index),[32,32]); return bounds.position+Vector2(center[0],center[1])/64*bounds.size
static func bindings(event: Dictionary,roster: Array,state: Dictionary,format: Dictionary) -> Array:
	if not format.skills.has(event.id): return []
	var result = []; var side = event.get("side","hero" if event.get("actor","") == "self" else "enemy"); var caster = event.get("caster",{"x":event.get("x",0),"y":event.get("y",0)}); var from = event.get("from",caster); var targets = event.get("targets",[])
	if event.has("ground") and event.ground != null: return [{"kind":"ground","at":Vector2(event.ground.x,event.ground.y)}]
	var hit = format.skills[event.id].placement == "hit" and not targets.is_empty()
	for at in targets if hit else [caster]:
		var kind = ("enemy" if side == "hero" else "hero") if hit else side
		if kind == "hero": result.append({"kind":"hero","at":Vector2(at.x,at.y)}); continue
		var origin = at if hit else from; var actor = null
		for old in roster:
			if old.x == origin.x and old.y == origin.y: actor = old.actor; break
		if actor == null:
			for living in state.enemies:
				if living.x == at.x and living.y == at.y: actor = living; break
		result.append({"kind":"enemy","at":Vector2(at.x,at.y),"actor":actor})
	return result
static func trap_draws(event: Dictionary,elapsed_ms: float,reduced: bool = false,tile: float = 64) -> Array:
	var index = TRAPS.find(event.type)
	if index < 0 or elapsed_ms < 0 or elapsed_ms >= 2400: return []
	var q = .35 if reduced else elapsed_ms/2400; var opacity = .82 if reduced else minf(1,minf(q*9,(1-q)*3.8))
	var scales = {"spike":.72+minf(.32,q*2),"teleport":.72+q*.32,"snare":1.13-q*.22,"weaken":.83+q*.25,"alarm":.65+q*1.05,"mist":.78+q*.85}
	var scale = scales[event.type]*tile/64; var at = event.get("at",event); var rise = q*tile*.47 if event.type == "weaken" else 0.0
	var origin = Vector2((at.x+.5)*tile,(at.y+.82)*tile-rise)
	var alpha = opacity*(.45 if event.get("destination") != null and q >= .42 else .78 if event.type == "mist" else 1)
	var result = [{"at":Vector2(at.x,at.y),"rect":Rect2(origin-Vector2(64,105)*scale,Vector2.ONE*128*scale),"alpha":alpha,"index":index}]
	if event.get("destination") != null and (q >= .42 or reduced):
		at = event.destination; scale = .85*tile/64; origin = Vector2((at.x+.5)*tile,(at.y+.82)*tile); result.append({"at":Vector2(at.x,at.y),"rect":Rect2(origin-Vector2(64,105)*scale,Vector2.ONE*128*scale),"alpha":opacity,"index":index})
	return result
static func warning_tiles(state: Dictionary,enemy: Dictionary,skills: Dictionary) -> Array:
	if not enemy.has("bossCast") or not skills.has(enemy.baseId): return []
	var cast = enemy.bossCast; var skill = skills[enemy.baseId]
	if skill.pattern == "tile": return [cast.target.duplicate()]
	var cells = []
	for y in range(maxi(0,cast.origin.y-skill.range),mini(state.grid.size()-1,cast.origin.y+skill.range)+1):
		for x in range(maxi(0,cast.origin.x-skill.range),mini(state.grid[y].size()-1,cast.origin.x+skill.range)+1):
			var distance = absi(x-cast.origin.x)+absi(y-cast.origin.y)
			if state.grid[y][x] and distance >= maxi(1,skill.get("minRange",0)) and distance <= skill.range: cells.append({"x":x,"y":y})
	return cells
