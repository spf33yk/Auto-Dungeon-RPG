extends RefCounted
const D = [Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]
static func empty_grid(w: int = 47, h: int = 35, fill_value = 0) -> Array:
	var grid = []
	for _y in range(h):
		var row = []
		row.resize(w)
		row.fill(fill_value)
		grid.append(row)
	return grid
static func pos(p: Dictionary) -> Vector2i:
	return Vector2i(int(p.x), int(p.y))
static func point(p: Vector2i) -> Dictionary:
	return {"x":p.x,"y":p.y}
static func walk(grid: Array, p: Vector2i) -> bool:
	return p.y >= 0 and p.y < grid.size() and p.x >= 0 and p.x < grid[p.y].size() and bool(grid[p.y][p.x])
static func neighbours(cell: int) -> Array:
	var result = []
	if cell % 4 > 0: result.append(cell - 1)
	if cell % 4 < 3: result.append(cell + 1)
	if cell >= 4: result.append(cell - 4)
	if cell < 8: result.append(cell + 4)
	return result
static func line(path: Array, p: Vector2i, axis: int, end: int) -> Vector2i:
	while p[axis] != end:
		path.append(p)
		p[axis] += int(sign(end-p[axis]))
	return p
static func generate(floor_number: int, rng, layout: String = "rooms") -> Dictionary:
	var cols = [1,11+rng.pick(3),23+rng.pick(3),34+rng.pick(2),46]
	var rows = [1,10+rng.pick(3),21+rng.pick(3),34]
	var chosen = [rng.pick(12)]
	var links = []
	while chosen.size() < 5 + mini(5, maxi(0, int(floor(float(floor_number-1)/5)))):
		var edges = []
		for a in chosen:
			for b in neighbours(a):
				if not chosen.has(b): edges.append([a,b])
		var edge = edges[rng.pick(edges.size())]
		chosen.append(edge[1])
		links.append(edge)
	var extras = []
	for a in chosen:
		for b in neighbours(a):
			if a < b and chosen.has(b) and not links.has([a,b]) and not links.has([b,a]): extras.append([a,b])
	if not extras.is_empty() and rng.next() < 0.15: links.append(extras[rng.pick(extras.size())])
	var rooms = []
	var centers = []
	for cell in chosen:
		var col = cell % 4
		var row = int(cell/4)
		var cw = cols[col+1]-cols[col]
		var ch = rows[row+1]-rows[row]
		var mw = mini(9 if layout == "hall" else 8,cw-2)
		var mh = mini(8 if layout == "hall" else 7,ch-2)
		var w = 4+rng.pick(mw-3)
		var h = 4+rng.pick(mh-3)
		var room = {"x":cols[col]+1+rng.pick(cw-w-1),"y":rows[row]+1+rng.pick(ch-h-1),"w":w,"h":h}
		rooms.append(room)
		centers.append(Vector2i(room.x+int(w/2),room.y+int(h/2)))
	var grid = empty_grid()
	var room_tiles = empty_grid(47,35,false)
	for r in rooms:
		for y in range(r.y,r.y+r.h):
			for x in range(r.x,r.x+r.w):
				if layout != "caves" or Vector2((x-r.x-r.w/2.0)/(r.w/2.0),(y-r.y-r.h/2.0)/(r.h/2.0)).length() < 1.15:
					grid[y][x] = 1
					room_tiles[y][x] = true
	var corridors = []
	for edge in links:
		var a = edge[0]
		var b = edge[1]
		var ca = chosen.find(a)
		var cb = chosen.find(b)
		var from = centers[ca]
		var to = centers[cb]
		var path = []
		var p = from
		if int(a/4) == int(b/4):
			var left = rooms[ca if from.x < to.x else cb]
			var right = rooms[cb if from.x < to.x else ca]
			var bend = left.x+left.w+rng.pick(maxi(1,right.x-left.x-left.w))
			p = line(path,p,0,bend)
			p = line(path,p,1,to.y)
			p = line(path,p,0,to.x)
		else:
			var top = rooms[ca if from.y < to.y else cb]
			var bottom = rooms[cb if from.y < to.y else ca]
			var bend = top.y+top.h+rng.pick(maxi(1,bottom.y-top.y-top.h))
			p = line(path,p,1,bend)
			p = line(path,p,0,to.x)
			p = line(path,p,1,to.y)
		path.append(p)
		var wide = rng.next() < 0.05
		for i in range(path.size()):
			p = path[i]
			grid[p.y][p.x] = 1
			if wide:
				var next = path[i+1] if i+1 < path.size() else path[i-1] if i > 0 else p
				var n = p+Vector2i(1 if next.y != p.y else 0,1 if next.y == p.y else 0)
				if n.x > 0 and n.y > 0 and n.x < 46 and n.y < 34 and not room_tiles[n.y][n.x]: grid[n.y][n.x] = 1
		corridors.append({"wide":wide,"path":path.map(func(v): return point(v))})
	var start = centers[rng.pick(rooms.size())]
	var queue = [start]
	var distance = {start:0}
	var i = 0
	while i < queue.size():
		var p = queue[i]
		for dir in D:
			var n = p+dir
			if walk(grid,n) and not distance.has(n):
				distance[n] = distance[p]+1
				queue.append(n)
		i += 1
	var end = centers[0]
	for c in centers:
		if distance.get(end,0) <= distance.get(c,0): end = c
	return {"grid":grid,"rooms":rooms,"start":point(start),"end":point(end),"corridors":corridors}
static func arena(basement: int) -> Dictionary:
	var grid = empty_grid()
	var room = {"x":13,"y":9,"w":21,"h":17}
	for y in range(9,26):
		for x in range(13,34): grid[y][x] = 1
	var offset = 6 if basement == 20 else 7 if basement == 10 else 8
	var vertical = 6 if basement == 1 else 5
	var blocks = [[23-offset,17-vertical,2,2]]
	if basement != 20: blocks.append([19,16,2,3])
	for block in blocks:
		for x in [block[0],46-block[0]-block[2]+1]:
			for y in [block[1],34-block[1]-block[3]+1]:
				for dy in range(block[3]):
					for dx in range(block[2]): grid[y+dy][x+dx] = 0
	return {"grid":grid,"rooms":[room],"start":{"x":23,"y":25},"end":{"x":23,"y":9}}
