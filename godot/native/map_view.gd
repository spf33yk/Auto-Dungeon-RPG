extends Control
const Character = preload("res://native/character_view.gd")
const V = preload("res://native/values.gd")
const ROOT = "res://assets/art/"
var engine
var zoom: float = 1.0
var brightness: float = 50
var minimap_size: String = "medium"
var shake_enabled: bool = true
var shaken_at: float = -10.0
var walls = preload("res://assets/art/terrain/walls/crypt/autotile-64.png")
var wall_data = V.read_json("res://assets/art/terrain/walls/crypt/tileset.json")
var elapsed: float = 0.0
var pause_effects: bool = false
var idle_clock: float = 0.0
var hero_definition = V.read_json("res://assets/art/characters/mukuro-march64-v1/sprites.json")
var slash: Texture2D
var attack_started: float = -10.0
var attack_duration: float = .3
var dead_since: float = -1.0
var show_minimap: bool = true
var hero = preload("res://assets/art/characters/mukuro-march64-v1/sprites.png")
var foes = preload("res://assets/art/enemies/v2/atlas-64.png")
var bosses = preload("res://assets/art/enemies/bosses-v1/atlas-128.png")
var props = preload("res://assets/art/props/readable-v1/atlas-64.png")
var floors = preload("res://assets/art/terrain/floors-v2/atlas-64.png")
var boss_fx = preload("res://assets/art/effects/boss-skills-v1/atlas.png")
var trap_fx = preload("res://assets/art/effects/traps-v1/atlas.png")
var effects: Array = []
var fx_data = V.read_json("res://data/effects.json")
var atlases: Dictionary = {}
var previous = Vector2i(-1,-1)
var facing: int = 0
var last_move: float = -1.0
func _ready() -> void:
	set_actor("mukuro"); clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in fx_data.atlases: atlases[id] = load(ROOT+"effects/skills-v1/"+fx_data.atlases[id])
func _process(delta: float) -> void:
	idle_clock += delta
	if not pause_effects: elapsed += delta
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
	if detail.kind == "damage" and not detail.get("hero",false) and detail.get("impact","") == "melee": attack_at(Vector2(detail.x,detail.y))
	if detail.get("hero",false) and detail.kind == "damage": shaken_at = elapsed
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
	var shake = Vector2(sin(elapsed*83),cos(elapsed*71))*4 if shake_enabled and elapsed-shaken_at < .20 else Vector2.ZERO
	var offset = shake+size*0.5-(Vector2(s.player.x,s.player.y)+Vector2(0.5,0.5))*64.0*scale_value
	draw_set_transform(offset,0,Vector2.ONE*scale_value)
	var zone = engine.zone_index()
	for y in 35:
		for x in 47:
			if not s.seen[y][x]: continue
			var p = Vector2(x,y)*64
			var lit = engine.can_see({"x":x,"y":y})
			var shade = lerpf(.65,1.30,brightness/100.0)
			var tint = Color(shade,shade,shade) if lit else Color(0.30,0.33,0.31)
			if s.grid[y][x]: sprite(floors,Vector2i(zone%4,zone/4),p,64,64,tint)
			else:
				draw_wall(s,x,y,p,tint)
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
		if enemy.has("bossCast"):
			var cast = enemy.bossCast; var skill = engine.data.bossSkills[enemy.baseId]
			for y in range(maxi(0,cast.origin.y-skill.range),mini(35,cast.origin.y+skill.range+1)):
				for x in range(maxi(0,cast.origin.x-skill.range),mini(47,cast.origin.x+skill.range+1)):
					var cell = {"x":x,"y":y}; var d = engine.distance(cast.origin,cell)
					var marked = engine.pos(cell) == engine.pos(cast.target) if skill.pattern == "tile" else d >= skill.get("minRange",0) and d <= skill.range
					if marked and s.grid[y][x]: draw_rect(Rect2(Vector2(x,y)*64,Vector2.ONE*64),Color(.35,.65,.85,.35) if enemy.baseId == "boss-b10" else Color(.85,.68,.25,.35) if enemy.baseId == "boss-b1" else Color(.8,.25,.12,.35))
	var state = "dead" if engine.state.phase == "dead" else "attacking" if not pause_effects and elapsed-attack_started < attack_duration else "idle"
	var pose = Character.pose(hero_definition,idle_clock*1000,state); var hero_box = Character.draw_box(hero_definition,Vector2(s.player.x,s.player.y)); var progress = clampf((elapsed-attack_started)/attack_duration,0,1)
	var lunge = Character.attack_offset(hero_definition,facing,progress) if state == "attacking" else Vector2.ZERO; var opacity = clampf(1-(elapsed-dead_since)/.78,0,1) if state == "dead" and dead_since >= 0 else 0.0 if state == "dead" else 1.0
	sprite(hero,Vector2i(pose,facing),hero_box.position+lunge,hero_box.size.x,128,Color(1,1,1,opacity))
	if state == "attacking" and progress >= .25 and progress < .75:
		var definition = hero_definition.effect; var scale = 64.0/hero_definition.tileSize*hero_definition.displayScale; var direction = [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP][facing]; var center = (Vector2(s.player.x+.5,s.player.y+1))*64+lunge+direction*definition.forwardPx*scale-Vector2(0,definition.heightPx*scale); var frame = mini(2,int((progress-.25)/.5*3))
		sprite(slash,Vector2i(frame,facing),center-Vector2(definition.anchor[0],definition.anchor[1])*scale,definition.tileSize*scale,definition.tileSize,Color(1,1,1,minf(1,(.75-progress)/.1)))

	for f in effects:
		if f.kind == "damage":
			var font = get_theme_default_font(); var rise = (elapsed-f.time)*15
			draw_string(font,Vector2(f.x+0.3,f.y)*64-Vector2(0,rise),"-"+str(f.damage),HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color("f28d77") if f.get("hero",false) else Color("ffe0a0"))
			continue
		var id = f.get("id",f.get("skill",""))
		if f.kind == "trap":
			var index = ["spike","teleport","snare","weaken","alarm","mist"].find(f.get("type","")); var fade = clampf((f.duration-(elapsed-f.time))/.6,0,1)
			if index >= 0: sprite(trap_fx,Vector2i(index%3,int(index/3)),Vector2(f.x+.5,f.y+1)*64-Vector2(64,105),128,128,Color(1,1,1,fade))
		elif id in ["boss-b20","boss-b10","boss-b1"] and f.kind != "boss-charge":
			var row = ["boss-b20","boss-b10","boss-b1"].find(id); var frame = mini(7,int((elapsed-f.time)/f.duration*8)); var center = Vector2(f.x+.5,f.y+.5)*64; sprite(boss_fx,Vector2i(frame,row),center-Vector2(64,64),128,128)
		elif fx_data.skills.has(id):
			var definition = fx_data.skills[id]
			var index = mini(7,int((elapsed-f.time)/f.duration*8))
			var center = Vector2(f.x+0.5,f.y+0.5)*64
			sprite(atlases[definition.theme],Vector2i(index,definition.row),center-Vector2(64,64),128,128)
		else:
			var fade = 1.0-(elapsed-f.time)/f.duration
			draw_circle(Vector2(f.x+0.5,f.y+0.5)*64,30+30*(1-fade),Color(0.8,0.65,0.3,fade),false,4)
	draw_enemy_labels()
	draw_set_transform(Vector2.ZERO)
	if not effects.is_empty():
		for effect in effects:
			if effect.kind not in ["skill","boss-charge","boss-skill"]: continue
			var id = effect.get("id",""); var skill_name = engine.cards.get("skill:"+id,{}).get("name",engine.data.bossSkills.get(id,{}).get("name","スキル")); var actor_name = "骸" if effect.get("actor","") == "self" else "魔物"
			if id in ["boss-b20","boss-b10","boss-b1"]: actor_name = engine.enemies_by_id[id].name
			var announcement = actor_name+"が「"+skill_name+"」を"+("構えた" if effect.kind == "boss-charge" else "発動"); var font = get_theme_default_font(); var width = font.get_string_size(announcement,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x; var anchor = Vector2((size.x-width)/2,size.y*.67); draw_style_box(announcement_style(),Rect2(anchor-Vector2(15,28),Vector2(width+30,44))); draw_string(font,anchor,announcement,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("f5dfab")); break
	if not show_minimap: return
	var mini_scale = 2.0 if minimap_size == "small" else 4.0 if minimap_size == "large" else 3.0
	var origin = Vector2(size.x-47*mini_scale-14,110)
	draw_rect(Rect2(origin-Vector2.ONE*5,Vector2(47,35)*mini_scale+Vector2.ONE*10),Color(0.02,0.04,0.03,0.85))
	for y in 35:
		for x in 47:
			if s.seen[y][x] and s.grid[y][x]: draw_rect(Rect2(origin+Vector2(x,y)*mini_scale,Vector2.ONE*mini_scale),Color("5b6252"))
	draw_rect(Rect2(origin+Vector2(s.player.x,s.player.y)*mini_scale,Vector2.ONE*mini_scale),Color("f3d68d"))

func floor_cell(s: Dictionary,x: int,y: int) -> bool:
	return x >= 0 and x < 47 and y >= 0 and y < 35 and bool(s.grid[y][x])
func draw_wall(s: Dictionary,x: int,y: int,p: Vector2,tint: Color) -> void:
	var mask = (0 if floor_cell(s,x,y-1) else 1)|(0 if floor_cell(s,x+1,y) else 2)|(0 if floor_cell(s,x,y+1) else 4)|(0 if floor_cell(s,x-1,y) else 8)
	var f = wall_data.tiles[str(mask)][0]; var source = Rect2(f[0],f[1],f[2],64 if mask == 15 else f[3])
	var foreground = floor_cell(s,x,y-1) or (not floor_cell(s,x-1,y) and not floor_cell(s,x+1,y) and (floor_cell(s,x-1,y-1) or floor_cell(s,x+1,y-1)))
	var destination = Rect2(p if foreground or mask == 15 else p-Vector2(0,48),Vector2(64,64 if foreground or mask == 15 else 112))
	draw_texture_rect_region(walls,destination,source,tint)

func announcement_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new(); style.bg_color = Color(.025,.04,.035,.88); style.border_color = Color("8d784b"); style.set_border_width_all(1); return style

func set_actor(id: String) -> void:
	var path = ROOT+"characters/"+id+"-march64-v1/"; hero_definition = V.read_json(path+"sprites.json"); hero = load((path+hero_definition.image.split("?")[0]).simplify_path()); slash = load((path+hero_definition.effect.image.split("?")[0]).simplify_path()); queue_redraw()
func attack_at(position: Vector2) -> void:
	facing = Character.facing(position-Vector2(engine.state.player.x,engine.state.player.y),facing); attack_started = elapsed
func draw_enemy_labels() -> void:
	var enemies = engine.state.enemies.filter(func(e): return engine.can_see(e)); enemies.sort_custom(func(a,b): return a.y < b.y if a.y != b.y else a.x < b.x)
	var boxes = []; var font = get_theme_default_font()
	for enemy in enemies:
		var boss = enemy.get("boss",false); var width = maxf(76 if boss else 56,enemy.name.length()*11+(20 if boss else 4)); var box = Rect2(Vector2((enemy.x+.5)*64-width/2,(enemy.y+1-(2 if boss else 1))*64-34),Vector2(width,46 if boss else 29)); var offset = 0
		while offset > -260 and boxes.any(func(b): return box.intersects(b)): offset -= 30; box.position.y -= 30
		boxes.append(box)
		var bar_width = 72 if boss else 52; var bar = Vector2((enemy.x+.5)*64-bar_width/2,(enemy.y+1-(2 if boss else 1))*64-16+offset); var title = ("◆ " if boss else "")+enemy.name
		var position = Vector2((enemy.x+.5)*64-font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x/2,bar.y-3)
		for shadow in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]: draw_string(font,position+shadow,title,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("090c10"))
		draw_string(font,position,title,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f2d48a") if boss else Color("f0e9d9"))
		var ratio = clampf(float(enemy.hp)/maxf(1,enemy.maxHp),0,1); draw_rect(Rect2(bar-Vector2(1,0),Vector2(bar_width+2,9)),Color("080c10")); draw_rect(Rect2(bar+Vector2(0,1),Vector2(bar_width,7)),Color("bf9b54") if boss else Color("746b63")); draw_rect(Rect2(bar+Vector2(1,2),Vector2(bar_width-2,5)),Color("351e23")); draw_rect(Rect2(bar+Vector2(1,2),Vector2((bar_width-2)*ratio,5)),Color("ed6f67") if ratio <= .25 else Color("deb56b") if ratio <= .5 else Color("a5bc7c"))
		if boss:
			var hp_text = "%d / %d" % [enemy.hp,enemy.maxHp]; draw_string(font,Vector2((enemy.x+.5)*64-font.get_string_size(hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x/2,bar.y+20),hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("f4e7c5"))
