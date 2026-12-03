extends Control
const V = preload("res://native/values.gd")
const ROOT = "res://assets/art/"
var engine
var zoom: float = 1.0
var elapsed: float = 0.0
var hero = preload("res://assets/art/characters/mukuro-march64-v1/sprites.png")
var foes = preload("res://assets/art/enemies/v2/atlas-64.png")
var bosses = preload("res://assets/art/enemies/bosses-v1/atlas-128.png")
var props = preload("res://assets/art/props/readable-v1/atlas-64.png")
var floors = preload("res://assets/art/terrain/floors-v2/atlas-64.png")
var effects: Array = []
var fx_data = V.read_json("res://data/effects.json")
var atlases: Dictionary = {}
var previous = Vector2i(-1,-1)
var facing: int = 0
var last_move: float = -1.0
func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in fx_data.atlases: atlases[id] = load(ROOT+"effects/skills-v1/"+fx_data.atlases[id])
func _process(delta: float) -> void:
	elapsed += delta
	effects = effects.filter(func(f): return elapsed-f.time < f.duration)
	if engine != null and not engine.state.is_empty():
		var p = engine.pos(engine.state.player)
		if previous != p:
			var d = p-previous
			if previous.x >= 0: facing = 3 if d.y < 0 else 0 if d.y > 0 else 1 if d.x < 0 else 2
			previous = p
			last_move = elapsed
	queue_redraw()
func add_effect(detail: Dictionary) -> void:
	var f = detail.duplicate(true)
	f.time = elapsed
	f.duration = 2.8 if f.kind in ["skill","boss-skill","boss-charge"] else 2.4
	if fx_data.skills.has(f.get("id","")) and fx_data.skills[f.id].placement == "caster" and f.has("caster"):
		f.x = f.caster.x; f.y = f.caster.y
	if not f.has("x"): f.merge(engine.state.player)
	effects.append(f)
func sprite(texture: Texture2D,cell: Vector2i,p: Vector2,size_px: float = 64.0,source_px: float = 64.0,tint: Color = Color.WHITE) -> void:
	draw_texture_rect_region(texture,Rect2(p,Vector2.ONE*size_px),Rect2(Vector2(cell)*source_px,Vector2.ONE*source_px),tint)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("07100e"))
	if engine == null or engine.state.is_empty(): return
	var s = engine.state
	var scale_value = 0.75*zoom
	var offset = size*0.5-(Vector2(s.player.x,s.player.y)+Vector2(0.5,0.5))*64.0*scale_value
	draw_set_transform(offset,0,Vector2.ONE*scale_value)
	var zone = engine.zone_index()
	for y in 35:
		for x in 47:
			if not s.seen[y][x]: continue
			var p = Vector2(x,y)*64
			var lit = engine.can_see({"x":x,"y":y})
			var tint = Color.WHITE if lit else Color(0.30,0.33,0.31)
			if s.grid[y][x]: sprite(floors,Vector2i(zone%4,zone/4),p,64,64,tint)
			else:
				draw_rect(Rect2(p,Vector2.ONE*64),Color("273029")*tint)
				draw_line(p+Vector2(0,61),p+Vector2(64,61),Color("495145")*tint,3)
	var frames = {"heart":Vector2i(0,0),"potion":Vector2i(0,0),"herb":Vector2i(0,0),"fragment":Vector2i(1,0),"chest":Vector2i(0,1),"letter":Vector2i(2,2)}
	if s.seen[s.stairs.y][s.stairs.x]: sprite(props,Vector2i(2,1),Vector2(s.stairs.x,s.stairs.y)*64)
	for o in s.obstacles:
		if s.seen[o.y][o.x]: sprite(props,Vector2i(3,1),Vector2(o.x,o.y)*64)
	for t in s.traps:
		if t.revealed and not t.spent and s.seen[t.y][t.x]:
			draw_circle(Vector2(t.x+0.5,t.y+0.5)*64,18,Color("9f6a40"),false,3)
	for i in s.items:
		if not s.seen[i.y][i.x]: continue
		var frame = frames.get(i.type,Vector2i(1,2))
		if i.type == "gear": frame = Vector2i(2,0) if engine.gear_defs[i.gear.baseId].slot == "weapon" else Vector2i(3,0)
		sprite(props,frame,Vector2(i.x,i.y)*64)
	for enemy in s.enemies:
		if not engine.can_see(enemy): continue
		var p = Vector2(enemy.x,enemy.y)*64
		if enemy.get("boss",false):
			var index = ["boss-b20","boss-b10","boss-b1"].find(enemy.baseId)
			sprite(bosses,Vector2i(index,0),p-Vector2(32,64),128,128)
		else:
			var index = -1
			for n in engine.data.monsters.size():
				if engine.data.monsters[n].id == enemy.get("spriteId",enemy.baseId): index = n; break
			if index >= 0: sprite(foes,Vector2i(index%5,index/5),p)
		draw_rect(Rect2(p+Vector2(4,-8),Vector2(56,5)),Color("361c20"))
		draw_rect(Rect2(p+Vector2(4,-8),Vector2(56.0*enemy.hp/enemy.maxHp,5)),Color("b5bf7d"))
		if enemy.has("bossCast"):
			var cast = enemy.bossCast; var skill = engine.data.bossSkills[enemy.baseId]
			for y in range(maxi(0,cast.origin.y-skill.range),mini(35,cast.origin.y+skill.range+1)):
				for x in range(maxi(0,cast.origin.x-skill.range),mini(47,cast.origin.x+skill.range+1)):
					var cell = {"x":x,"y":y}; var d = engine.distance(cast.origin,cell)
					var marked = engine.pos(cell) == engine.pos(cast.target) if skill.pattern == "tile" else d >= skill.get("minRange",0) and d <= skill.range
					if marked and s.grid[y][x]: draw_rect(Rect2(Vector2(x,y)*64,Vector2.ONE*64),Color(0.8,0.25,0.12,0.45))
		var label = enemy.name; var font = get_theme_default_font()
		draw_string(font,p+Vector2(32-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x/2,-14),label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("f1dfb4"))
	var pose = 0
	if elapsed-last_move < 0.4:
		var ms = fmod(elapsed*1000,800)
		pose = 0 if ms < 120 else 1 if ms < 400 else 2 if ms < 520 else 3
	var hero_size = 128.0*1.71875
	var hp = (Vector2(s.player.x,s.player.y)+Vector2(0.5,0.85))*64-Vector2(64,96)*1.71875
	sprite(hero,Vector2i(pose,facing),hp,hero_size,128)
	for f in effects:
		if f.kind == "damage":
			var font = get_theme_default_font(); var rise = (elapsed-f.time)*15
			draw_string(font,Vector2(f.x+0.3,f.y)*64-Vector2(0,rise),"-"+str(f.damage),HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color("f28d77") if f.get("hero",false) else Color("ffe0a0"))
			continue
		var id = f.get("id",f.get("skill",""))
		if fx_data.skills.has(id):
			var definition = fx_data.skills[id]
			var index = mini(7,int((elapsed-f.time)/f.duration*8))
			var center = Vector2(f.x+0.5,f.y+0.5)*64
			sprite(atlases[definition.theme],Vector2i(index,definition.row),center-Vector2(64,64),128,128)
		else:
			var fade = 1.0-(elapsed-f.time)/f.duration
			draw_circle(Vector2(f.x+0.5,f.y+0.5)*64,30+30*(1-fade),Color(0.8,0.65,0.3,fade),false,4)
	draw_set_transform(Vector2.ZERO)
	var mini_scale = 3.0
	var origin = Vector2(size.x-47*mini_scale-14,14)
	draw_rect(Rect2(origin-Vector2.ONE*5,Vector2(47,35)*mini_scale+Vector2.ONE*10),Color(0.02,0.04,0.03,0.85))
	for y in 35:
		for x in 47:
			if s.seen[y][x] and s.grid[y][x]: draw_rect(Rect2(origin+Vector2(x,y)*mini_scale,Vector2.ONE*mini_scale),Color("5b6252"))
	draw_rect(Rect2(origin+Vector2(s.player.x,s.player.y)*mini_scale,Vector2.ONE*mini_scale),Color("f3d68d"))
