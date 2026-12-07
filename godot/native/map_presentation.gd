extends RefCounted
static func turn_seconds(speed: float) -> float: return .420/maxf(.5,speed)
static func move_seconds(speed: float) -> float: return minf(.190,.340/maxf(.5,speed))/minf(1,speed)
static func camera_scale(viewport_size: Vector2,fog: bool,zoom: float) -> float:
	return minf(viewport_size.x,viewport_size.y)/((9 if fog else 11)*64.0)*zoom
static func position(from: Vector2,to: Vector2,elapsed: float,duration: float) -> Vector2:
	if absf(to.x-from.x)+absf(to.y-from.y) > 1: return to
	var progress = clampf(elapsed/maxf(.001,duration),0,1)
	return from.lerp(to,1-pow(1-progress,3))
static func enemy_attack(progress: float,direction: Vector2) -> Dictionary:
	var amount = 0.0; var opacity = 0.0
	if progress >= 0 and progress < 1:
		if progress < .2: amount = -.05*sin(progress/.2*PI/2)
		elif progress < .45: amount = -.05+.27*(1-pow(1-(progress-.2)/.25,3))
		else: amount = .22*pow(1-(progress-.45)/.55,2)
		if progress >= .25 and progress <= .8: opacity = sin((progress-.25)/.55*PI)
	return {"offset":direction.normalized()*64*amount,"opacity":opacity}
static func damage_frame(time_ms: float,stack: int) -> Dictionary:
	return {"alive":time_ms >= 0 and time_ms < 850,"alpha":0.0 if time_ms < 0 else clampf((850-time_ms)/300,0,1),"rise":stack*22+7*sin(clampf(time_ms/100,0,1)*PI/2)}
static func minimap_tiles(s: Dictionary) -> Array:
	var all = {}; var walls = {}; var shown = {}; var graves = {}
	for obstacle in s.obstacles: graves[obstacle.y*47+obstacle.x] = true
	var floor_cell = func(x,y): return x >= 0 and x < 47 and y >= 0 and y < 35 and (bool(s.grid[y][x]) or graves.has(y*47+x))
	for ri in s.rooms.size():
		var r = s.rooms[ri]; var cells = []; var border = {}; var entered = false
		for y in range(r.y,r.y+r.h):
			for x in range(r.x,r.x+r.w):
				if not floor_cell.call(x,y): continue
				var index = y*47+x; cells.append(index); all[index] = true
				if s.visited[y][x] or (s.player.x == x and s.player.y == y): entered = true
				for dy in range(-1,2):
					for dx in range(-1,2):
						if x+dx >= 0 and x+dx < 47 and y+dy >= 0 and y+dy < 35 and not floor_cell.call(x+dx,y+dy): border[(y+dy)*47+x+dx] = true
		for index in border: walls[index] = true
		if entered or s.themeState.get("mappedRooms",[]).has(ri):
			for index in cells: shown[index] = true
			for index in border: shown[index] = true
	for y in 35:
		for x in 47:
			var index = y*47+x
			if s.seen[y][x] and not all.has(index) and not walls.has(index): shown[index] = true
	for index in s.themeState.get("mappedTiles",[]): shown[index] = true
	var tiles = []
	for index in shown: tiles.append({"x":int(index)%47,"y":int(index)/47,"walkable":bool(s.grid[int(index)/47][int(index)%47])})
	return tiles
