extends RefCounted
# Presentation clocks and retained actor references. Never writes to engine state.
const BLADE = ["frenzy","blood-cut","sweep","life-burn","life-bet","all-in"]
var time: float = 0
var actor_time: float = 0
var hold_until: float = 0
var events: Array = []
var sequence: int = 0
static func hit_stop(speed: float) -> float: return 0.0 if speed >= 4 else 1000.0/60 if speed >= 2 else 50.0
func queue(hits: Array,roster: Array,state: Dictionary,speed: float,hero_duration: float,enemy_duration: float) -> void:
	var assigned = false; var seen = {}
	for hit in hits:
		if hit.get("damage",0) <= 0: continue
		var from = hit.get("source"); var hero = hit.get("hero",false); var trap = hit.get("impact","") == "trap" or from == null
		var delay = (enemy_duration*.45 if hero else hero_duration*.35) if not trap and hit.get("impact","") == "melee" else 0.0
		var target = null
		if not hero:
			for actor in roster+state.enemies:
				if actor.x == hit.x and actor.y == hit.y: target = actor; break
		var key = str(hero)+":"+str(hit.x)+":"+str(hit.y)+":"+(str(from.x)+":"+str(from.y) if from != null else "none")
		var primary = not seen.has(key); seen[key] = true
		var stop = hit_stop(speed) if not trap and not assigned else 0.0
		if not trap: assigned = true
		var e = hit.duplicate(true); e.merge({"hero":hero,"heroDuration":hero_duration,"enemyDuration":enemy_duration,"speed":speed,"at":Vector2(hit.x,hit.y),"from":null if from == null else Vector2(from.x,from.y),"target":target,"physical":hit.get("impact","") == "melee" and not hit.get("skill",false) or hit.get("impact","") == "skill" and hit.get("skillId","") in BLADE,"trap":trap,"primary":primary,"stop":stop,"start":actor_time,"contact":actor_time+delay,"time":null,"id":sequence+1},true); sequence += 1; events.append(e)
	events = events.slice(maxi(0,events.size()-64))
func advance(until: float,reduced: bool = false) -> Array:
	var end = maxf(time,until); var fired = []; var guard = 0
	while time < end and guard < 256:
		guard += 1
		if time < hold_until and not reduced: time = minf(end,hold_until); continue
		var next = null
		for event in events:
			if event.time == null and (next == null or event.contact < next.contact): next = event
		var distance = maxf(0,next.contact-actor_time) if next != null else INF; var dt = minf(end-time,distance)
		time += dt; actor_time += dt
		if next != null and distance <= dt:
			var stop = 0.0
			for event in events:
				if event.time == null and event.contact <= actor_time+.0000001: event.time = time; fired.append(event); stop = maxf(stop,event.stop)
			if not reduced: hold_until = maxf(hold_until,time+stop)
		else: break
	for event in events:
		if event.time == null and event.contact <= actor_time+.0000001:
			event.time = time; fired.append(event)
			if not reduced: hold_until = maxf(hold_until,time+event.stop)
	events = events.filter(func(e): return e.time == null or time-e.time < 850)
	return fired
func presentation(actor = null,hero: bool = false,reduced: bool = false) -> Dictionary:
	var offset = Vector2.ZERO; var flash = false
	for event in events:
		if event.hero != hero or not hero and not is_same(event.target,actor) or event.time == null or event.trap or not event.primary: continue
		var age = time-event.time
		if age < 0: continue
		flash = flash or not hero and not reduced and age < 1000.0/30
		if not reduced and event.from != null:
			var motion = maxf(0,actor_time-event.contact); var q = minf(1,motion/(8000.0/60)); var amount = 6*(1-pow(1-q,3))
			if motion > 8000.0/60: amount *= pow(maxf(0,1-(motion-8000.0/60)/200),2)
			offset += (event.at-event.from).normalized()*amount
	return {"offset":offset.limit_length(6),"flash":flash,"opacity":1.0}
func shake(enabled: bool = true,reduced: bool = false) -> Vector2:
	if not enabled or reduced: return Vector2.ZERO
	for i in range(events.size()-1,-1,-1):
		var e = events[i]
		if e.time == null or e.trap or not e.primary or time-e.time >= 10000.0/60: continue
		var age = time-e.time; var amount = 1.5*pow(1-age/(10000.0/60),2)
		return Vector2(sin(age*.19+1)*amount,cos(age*.23)*amount*.55)
	return Vector2.ZERO
func ghosts(enemies: Array) -> Array:
	var result = []
	for e in events:
		if e.hero or e.target == null or enemies.any(func(a): return is_same(a,e.target)) or e.time != null and time-e.time >= (540 if e.target.get("boss",false) else 350): continue
		if not result.any(func(a): return is_same(a,e.target)): result.append(e.target)
	return result
func ghost_opacity(actor: Dictionary) -> float:
	for e in events:
		if is_same(e.target,actor) and e.time != null: return maxf(0,1-maxf(0,time-e.time-(140 if actor.get("boss",false) else 50))/(400 if actor.get("boss",false) else 300))
	return 1.0
func hurt(actor: Dictionary) -> bool:
	return events.any(func(e): return is_same(e.target,actor) and e.time != null and time-e.time < 400)
