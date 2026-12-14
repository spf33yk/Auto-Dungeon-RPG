extends Control
signal hit_fired(event: Dictionary)
const Character = preload("res://native/character_view.gd")
const Presentation = preload("res://native/map_presentation.gd")
const Accents = preload("res://native/combat_accents.gd")
const Effect = preload("res://native/effect_presentation.gd")
const Feedback = preload("res://native/combat_feedback.gd")
const Atmosphere = preload("res://native/atmosphere.gd")
const V = preload("res://native/values.gd")
const ROOT = "res://assets/art/"
var engine
var zoom: float = 1.0
var brightness: float = 50
var minimap_size: String = "medium"
var shake_enabled: bool = true
var combat = Feedback.new()
var actor_elapsed: float = 0.0
var enemy_flash: Texture2D
var boss_flash: Texture2D
static var flash_cache: Dictionary = {}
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
var trap_markers: Texture2D
var effects: Array = []
var notices = preload("res://native/field_notice.gd").new()
var fx_data = V.read_json("res://data/effects.json")
var atlases: Dictionary = {}
var previous = Vector2i(-1,-1)
var facing: int = 0
var last_move: float = -1.0
var motion_from = Vector2.ZERO
var move_duration: float = .190
var speed: float = 1.0
var enemy_attacks: Array = []
var minimap_step: int = -1
var minimap_cache: Array = []
var foreground: Control
var lighting: ColorRect
var mist: ColorRect
var surface: Array = []
var idle_cuts: Array = []
var enemy_phases: Array = []
var effect_centers: Array = []
var hero_effect_center: Vector2
func _ready() -> void:
	set_actor("mukuro"); clip_contents = true
	trap_markers = load("res://assets/art/props/traps-v1/atlas-64.png")
	prepare_surface()
	enemy_flash = white_texture(foes); boss_flash = white_texture(bosses)
	lighting = shader_layer(preload("res://native/exploration_light.gdshader"))
	mist = shader_layer(preload("res://native/forgetting_mist.gdshader"))
	var noise = Image.create(32,24,false,Image.FORMAT_RF)
	var values = Atmosphere.noise_values()
	for i in 32*24:
		noise.set_pixel(i%32,int(i/32),Color(values[i],0,0))
	mist.material.set_shader_parameter("noise_grid",ImageTexture.create_from_image(noise))
	foreground = preload("res://native/map_overlay.gd").new(); foreground.view = self; foreground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(foreground)
	var image = foes.get_image()
	for i in 25:
		var bottom = 0
		for y in 64:
			for x in 64:
				if image.get_pixel((i%5)*64+x,int(i/5)*64+y).a > 0: bottom = y+1
		idle_cuts.append(maxi(1,(bottom if bottom > 0 else 64)-10))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in fx_data.atlases: atlases[id] = load(ROOT+"effects/skills-v1/"+fx_data.atlases[id])
	update_atmosphere()
func _process(delta: float) -> void:
	if pause_effects: idle_clock += delta
	else:
		notices.advance(delta)
		var before_actor = actor_elapsed
		var fired = combat.advance((elapsed+delta)*1000); elapsed = combat.time/1000; actor_elapsed = combat.actor_time/1000
		idle_clock += actor_elapsed-before_actor
		for event in fired: show_damage(event)
	effects = effects.filter(func(f): return elapsed-f.time < f.duration)
	enemy_attacks = enemy_attacks.filter(func(a): return actor_elapsed-a.time < a.duration)
	if engine != null and not engine.state.is_empty(): enemy_phases = enemy_phases.filter(func(entry): return engine.state.enemies.has(entry.actor))
	if engine != null and not engine.state.is_empty():
		var p = engine.pos(engine.state.player)
		if previous != p:
			begin_motion(Vector2(previous) if previous.x >= 0 else Vector2(p))
	update_atmosphere()
	if foreground != null: foreground.queue_redraw()
	queue_redraw()
func add_effect(detail: Dictionary) -> void:
	if detail.kind == "skill" and fx_data.skills.has(detail.get("id","")): add_skill_effect(detail); return
	var f = detail.duplicate(true)
	f.time = elapsed
	if detail.kind == "damage": receive_damage([detail],engine.state.enemies); return
	f.duration = 2.8 if f.kind in ["skill","boss-skill","boss-charge"] else 2.4
	if f.kind == "trap" and f.get("hero",false) and f.get("destination") == null: f.time += move_duration
	effects.append(f)
func sprite(texture: Texture2D,cell: Vector2i,p: Vector2,size_px: float = 64.0,source_px: float = 64.0,tint: Color = Color.WHITE) -> void:
	draw_texture_rect_region(texture,Rect2(p,Vector2.ONE*size_px),Rect2(Vector2(cell)*source_px,Vector2.ONE*source_px),tint)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c1416"))
	if engine == null or engine.state.is_empty(): return
	var s = engine.state
	var scale_value = Presentation.camera_scale(size,s.gimmick.id == "fog",zoom)
	var hero_position = visual_position()
	var shake = shake_offset()
	var offset = shake+size*0.5-(hero_position+Vector2(0.5,0.5))*64.0*scale_value
	draw_set_transform(offset,0,Vector2.ONE*scale_value)
	var zone = engine.zone_index()
	for y in 35:
		for x in 47:
			var p = Vector2(x,y)*64
			var screen = offset+p*scale_value
			if screen.x < -64*scale_value or screen.x > size.x+64*scale_value or screen.y < -112*scale_value or screen.y > size.y+112*scale_value: continue
			var tint = Color.WHITE
			if floor_cell(s,x,y): sprite(floors,Vector2i(zone%4,zone/4),p,64,64,tint)
			else:
				draw_wall(s,x,y,p,tint)
	var frames = {"heart":Vector2i(0,0),"potion":Vector2i(0,0),"herb":Vector2i(0,0),"fragment":Vector2i(1,0),"chest":Vector2i(0,1),"letter":Vector2i(2,2)}
	if s.seen[s.stairs.y][s.stairs.x]: sprite(props,Vector2i(2,1),Vector2(s.stairs.x,s.stairs.y)*64)
	for o in s.obstacles:
		if s.seen[o.y][o.x]: sprite(props,Vector2i(3,1),Vector2(o.x,o.y)*64)
	for t in s.traps:
		if t.revealed and (s.gimmick.id == "traps" or s.seen[t.y][t.x]):
			var row = ["spike","teleport","snare","weaken","alarm","mist"].find(t.type)
			if row >= 0: sprite(trap_markers,Vector2i(1 if t.spent else 0,row),Vector2(t.x,t.y)*64,64,64,Color(1,1,1,1 if engine.can_see(t) else .4))
	for i in s.items:
		if not s.seen[i.y][i.x]: continue
		var frame = frames.get(i.type,Vector2i(1,2))
		if i.type == "gear": frame = Vector2i(2,0) if engine.gear_defs[i.gear.baseId].slot == "weapon" else Vector2i(3,0)
		sprite(props,frame,Vector2(i.x,i.y)*64)
	effect_centers.clear()
	for enemy in s.enemies+combat.ghosts(s.enemies):
		if not engine.can_see(enemy): continue
		var hit = combat.presentation(enemy); var opacity = 1.0 if s.enemies.any(func(e): return is_same(e,enemy)) else combat.ghost_opacity(enemy)
		var tint = Color(1,1,1,opacity)
		var p = Vector2(enemy.x,enemy.y)*64
		p += enemy_offset(enemy)+hit.offset
		foot_shadow(p)
		var visual_size = 2 if enemy.get("boss",false) else 1
		var bounds = Rect2(p+Vector2((1-visual_size)*32,(1-visual_size)*64),Vector2.ONE*64*visual_size)
		var index_for_center = enemy_art_index(enemy); var center = Effect.enemy_center(bounds,index_for_center,fx_data)
		if not enemy.get("boss",false): center.y += idle_crouch(enemy)
		effect_centers.append({"actor":enemy,"center":center})
		if enemy.get("boss",false):
			var index = ["boss-b20","boss-b10","boss-b1"].find(enemy.baseId)
			sprite(boss_flash if hit.flash else bosses,Vector2i(index,0),p-Vector2(32,64),128,128,tint)
		else:
			var index = -1
			for n in engine.data.monsters.size():
				if engine.data.monsters[n].id == enemy.get("spriteId",enemy.baseId): index = n; break
			if index >= 0: enemy_sprite(enemy,index,p,tint,hit.flash)

	var state = "dead" if engine.state.phase == "dead" and actor_elapsed >= dead_since else "attacking" if not pause_effects and actor_elapsed-attack_started < attack_duration else "idle"
	var pose = Character.pose(hero_definition,idle_clock*1000,state); var hero_box = Character.draw_box(hero_definition,hero_position); var progress = clampf((actor_elapsed-attack_started)/attack_duration,0,1)
	var lunge = (Character.attack_offset(hero_definition,facing,progress) if state == "attacking" else Vector2.ZERO)+combat.presentation(null,true).offset; var opacity = clampf(1-(actor_elapsed-dead_since)/.78,0,1) if state == "dead" and dead_since >= 0 else 0.0 if state == "dead" else 1.0
	hero_effect_center = Effect.hero_center(hero_position,hero_definition,lunge,fx_data)
	foot_shadow(hero_position*64+lunge,opacity)
	sprite(hero,Vector2i(pose,facing),hero_box.position+lunge,hero_box.size.x,128,Color(1,1,1,opacity))
	if state == "attacking" and progress >= .25 and progress < .75:
		var definition = hero_definition.effect; var scale = 64.0/hero_definition.tileSize*hero_definition.displayScale; var direction = [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP][facing]; var center = (hero_position+Vector2(.5,1))*64+lunge+direction*definition.forwardPx*scale-Vector2(0,definition.heightPx*scale); var frame = mini(2,int((progress-.25)/.5*3))
		sprite(slash,Vector2i(frame,facing),center-Vector2(definition.anchor[0],definition.anchor[1])*scale,definition.tileSize*scale,definition.tileSize,Color(1,1,1,minf(1,(.75-progress)/.1)))


func draw_overlay() -> void:
	if engine == null or engine.state.is_empty() or foreground == null: return
	var s = engine.state; var scale_value = Presentation.camera_scale(size,s.gimmick.id == "fog",zoom); var offset = shake_offset()+size*.5-(visual_position()+Vector2(.5,.5))*64*scale_value
	foreground.draw_set_transform(offset,0,Vector2.ONE*scale_value)
	draw_boss_warnings()
	for f in effects:
		if f.kind == "damage": continue
		var id = f.get("id",f.get("skill",""))
		if f.kind == "boss-charge": continue
		if f.kind == "trap":
			for instruction in Effect.trap_draws(f,(elapsed-f.time)*1000):
				if not f.get("hero",false) and not engine.can_see({"x":instruction.at.x,"y":instruction.at.y}): continue
				foreground.draw_texture_rect_region(trap_fx,instruction.rect,Rect2(Vector2(instruction.index%3,int(instruction.index/3))*128,Vector2.ONE*128),Color(1,1,1,instruction.alpha))
		elif fx_data.skills.has(id):
			var frame = Effect.frame((elapsed-f.time)*1000,fx_data)
			if not frame.alive: continue
			var center = resolve_effect(f.target)
			if center == null: continue
			var definition = fx_data.skills[id]; var bounds = Effect.box(definition,center,fx_data)
			Accents.cast(foreground,center,id,definition,elapsed-f.time)
			foreground.draw_texture_rect_region(atlases[definition.theme],bounds,Rect2(Vector2(frame.index,definition.row)*128,Vector2.ONE*128),Color(1,1,1,frame.opacity))

	draw_enemy_attacks()
	draw_contact_effects()
	foreground.draw_set_transform(offset-shake_offset(),0,Vector2.ONE*scale_value)
	draw_enemy_labels()
	for f in effects:
		if f.kind != "damage": continue
		var font = get_theme_default_font(); var frame = Presentation.damage_frame((elapsed-f.time)*1000,f.get("stack",0)); var rise = frame.rise; var opacity = frame.alpha; var hero_hit = f.get("hero",false)
		if not hero_hit and not engine.can_see(f): continue
		var boss_height = 64 if not hero_hit and s.enemies.any(func(e): return e.x == f.x and e.y == f.y and e.get("boss",false)) else 0
		var at = visual_position() if hero_hit else Vector2(f.x,f.y); var label = "−"+str(f.damage)+("!" if f.get("critical",false) else ""); var font_size = 30 if f.get("critical",false) else 25; var width = font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x; var anchor = at*64+Vector2(46.08 if hero_hit else 32,-34 if hero_hit else -42-boss_height)-Vector2(width/2,rise)
		for shadow in [Vector2(-2,0),Vector2(2,0),Vector2(0,-2),Vector2(0,2)]: foreground.draw_string(font,anchor+shadow,label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(.035,.035,.043,opacity))
		foreground.draw_string(font,anchor,label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(1,.61,.60,opacity) if hero_hit else Color(1,.90,.64,opacity))

	foreground.draw_set_transform(Vector2.ZERO)
	var announcement = notices.current_text()
	if not announcement.is_empty():
		var font = get_theme_default_font(); var width = font.get_string_size(announcement,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x; var anchor = Vector2((size.x-width)/2,size.y*.67); foreground.draw_style_box(announcement_style(),Rect2(anchor-Vector2(15,28),Vector2(width+30,44))); foreground.draw_string(font,anchor,announcement,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("f5dfab"))
	if not show_minimap: return
	var mini_scale = 2.0 if minimap_size == "small" else 4.0 if minimap_size == "large" else 3.0
	var origin = Vector2(size.x-47*mini_scale-16,80 if s.gimmick.id == "none" else 156)
	if minimap_step != s.steps: minimap_cache = Presentation.minimap_tiles(s); minimap_step = s.steps
	var tiles = minimap_cache; var known = {}
	for tile in tiles:
		known[tile.y*47+tile.x] = true; foreground.draw_rect(Rect2(origin+Vector2(tile.x,tile.y)*mini_scale,Vector2.ONE*mini_scale),Color("739d86") if tile.walkable else Color("253c32"))
	var marker = func(p,color): foreground.draw_rect(Rect2(origin+Vector2(p.x,p.y)*mini_scale,Vector2.ONE*mini_scale),color)
	if known.has(s.stairs.y*47+s.stairs.x) and s.seen[s.stairs.y][s.stairs.x]: marker.call(s.stairs,Color("9ddff2"))
	for item in s.items:
		if known.has(item.y*47+item.x) and s.seen[item.y][item.x]: marker.call(item,Color("dec68c"))
	for trap in s.traps:
		if trap.revealed and (s.gimmick.id == "traps" or known.has(trap.y*47+trap.x) and s.seen[trap.y][trap.x]): marker.call(trap,Color("827b73") if trap.spent else Color("f3a66d"))
	for enemy in s.enemies:
		if known.has(enemy.y*47+enemy.x) and engine.can_see(enemy): marker.call(enemy,Color("ffb44e") if enemy.get("boss",false) else Color("ff8c83"))
	for obstacle in s.obstacles:
		if known.has(obstacle.y*47+obstacle.x) and s.seen[obstacle.y][obstacle.x]: marker.call(obstacle,Color("a3aa9b"))
	foreground.draw_rect(Rect2(origin+Vector2(s.player.x,s.player.y)*mini_scale,Vector2.ONE*mini_scale),Color("fff3b0"))

func floor_cell(s: Dictionary,x: int,y: int) -> bool:
	return x >= 0 and x < 47 and y >= 0 and y < 35 and bool((surface if not surface.is_empty() else s.grid)[y][x])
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
	facing = Character.facing(position-Vector2(engine.state.player.x,engine.state.player.y),facing); attack_started = actor_elapsed
func begin_motion(from: Vector2) -> void:
	var to = Vector2(engine.state.player.x,engine.state.player.y)
	facing = Character.facing(to-from,facing); motion_from = from; previous = Vector2i(to); last_move = actor_elapsed
func visual_position() -> Vector2:
	var to = Vector2(engine.state.player.x,engine.state.player.y)
	return to if last_move < 0 or engine.state.phase != "explore" else Presentation.position(motion_from,to,actor_elapsed-last_move,move_duration)
func enemy_offset(enemy: Dictionary) -> Vector2:
	for attack in enemy_attacks:
		if is_same(attack.get("actor"),enemy): return Presentation.enemy_attack((actor_elapsed-attack.time)/attack.duration,attack.to-attack.from).offset
	return Vector2.ZERO
func draw_enemy_attacks() -> void:
	for attack in enemy_attacks:
		var frame = Presentation.enemy_attack((elapsed-attack.time)/attack.duration,attack.to-attack.from)
		if frame.opacity <= 0: continue
		var actor = attack.get("actor")
		if actor == null or not engine.state.enemies.any(func(e): return is_same(e,actor)) or not engine.can_see(actor): continue
		var direction = (attack.to-attack.from).normalized(); var center = (attack.to+Vector2(.5,.45))*64-direction*Vector2(.22,.15)*64
		for y in [-4,0,4]:
			for i in 4:
				var p = center+Vector2(-4+i*2,y-2+i).rotated(direction.angle())*1.6
				attack_mark(p,Vector2(4.8,3.2),direction.angle(),Color(.71,.42,.32,frame.opacity)); attack_mark(p,Vector2(3.2,1.6),direction.angle(),Color(.96,.84,.72,frame.opacity))
func attack_mark(origin: Vector2,dimensions: Vector2,rotation: float,color: Color) -> void:
	var points = PackedVector2Array()
	for p in [Vector2.ZERO,Vector2(dimensions.x,0),dimensions,Vector2(0,dimensions.y)]: points.append(origin+p.rotated(rotation))
	foreground.draw_colored_polygon(points,color)
func draw_enemy_labels() -> void:
	var enemies = engine.state.enemies.filter(func(e): return engine.can_see(e)); enemies.sort_custom(func(a,b): return a.y < b.y if a.y != b.y else a.x < b.x)
	var boxes = []; var font = get_theme_default_font()
	for enemy in enemies:
		var boss = enemy.get("boss",false); var width = maxf(76 if boss else 56,enemy.name.length()*11+(20 if boss else 4)); var box = Rect2(Vector2((enemy.x+.5)*64-width/2,(enemy.y+1-(2 if boss else 1))*64-34),Vector2(width,46 if boss else 29)); var offset = 0
		while offset > -260 and boxes.any(func(b): return box.intersects(b)): offset -= 30; box.position.y -= 30
		boxes.append(box)
		var bar_width = 72 if boss else 52; var bar = Vector2((enemy.x+.5)*64-bar_width/2,(enemy.y+1-(2 if boss else 1))*64-16+offset); var title = ("◆ " if boss else "")+enemy.name
		var position = Vector2((enemy.x+.5)*64-font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x/2,bar.y-3)
		for shadow in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]: foreground.draw_string(font,position+shadow,title,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("090c10"))
		foreground.draw_string(font,position,title,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f2d48a") if boss else Color("f0e9d9"))
		var ratio = clampf(float(enemy.hp)/maxf(1,enemy.maxHp),0,1); foreground.draw_rect(Rect2(bar-Vector2(1,0),Vector2(bar_width+2,9)),Color("080c10")); foreground.draw_rect(Rect2(bar+Vector2(0,1),Vector2(bar_width,7)),Color("bf9b54") if boss else Color("746b63")); foreground.draw_rect(Rect2(bar+Vector2(1,2),Vector2(bar_width-2,5)),Color("351e23")); foreground.draw_rect(Rect2(bar+Vector2(1,2),Vector2((bar_width-2)*ratio,5)),Color("ed6f67") if ratio <= .25 else Color("deb56b") if ratio <= .5 else Color("a5bc7c"))
		if boss:
			var hp_text = "%d / %d" % [enemy.hp,enemy.maxHp]; foreground.draw_string(font,Vector2((enemy.x+.5)*64-font.get_string_size(hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x/2,bar.y+20),hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("f4e7c5"))

func shader_layer(shader: Shader) -> ColorRect:
	var layer = ColorRect.new(); layer.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); var m = ShaderMaterial.new(); m.shader = shader; layer.material = m; add_child(layer); return layer
func prepare_surface() -> void:
	if engine == null or engine.state.is_empty(): return
	surface = engine.state.grid.duplicate(true)
	for obstacle in engine.state.obstacles: surface[obstacle.y][obstacle.x] = 1
func update_atmosphere() -> void:
	if lighting == null or engine == null or engine.state.is_empty(): return
	var scale_value = Presentation.camera_scale(size,engine.state.gimmick.id == "fog",zoom); var center = Vector2(.5,.5-.2*64*scale_value/maxf(1,size.y))+shake_offset()/Vector2(maxf(1,size.x),maxf(1,size.y))
	lighting.material.set_shader_parameter("viewport_size",size); lighting.material.set_shader_parameter("center",center); lighting.material.set_shader_parameter("radius_px",(engine.radius()+1.3)*64*scale_value); lighting.material.set_shader_parameter("shade_stops",Atmosphere.shade_stops(brightness))
	mist.visible = engine.state.gimmick.id == "fog"; mist.material.set_shader_parameter("viewport_size",size); mist.material.set_shader_parameter("center",center); mist.material.set_shader_parameter("clock",idle_clock)
func foreground_sprite(texture: Texture2D,cell: Vector2i,p: Vector2,size_px: float = 64.0,source_px: float = 64.0,tint: Color = Color.WHITE) -> void:
	foreground.draw_texture_rect_region(texture,Rect2(p,Vector2.ONE*size_px),Rect2(Vector2(cell)*source_px,Vector2.ONE*source_px),tint)
func enemy_sprite(enemy: Dictionary,index: int,p: Vector2,tint: Color = Color.WHITE,flash: bool = false) -> void:
	var crouch = idle_crouch(enemy)
	var texture = enemy_flash if flash else foes
	var cut = idle_cuts[index] if index < idle_cuts.size() else 54; var source = Vector2(index%5,int(index/5))*64
	if crouch > 0:
		draw_texture_rect_region(texture,Rect2(p+Vector2(0,cut),Vector2(64,64-cut)),Rect2(source+Vector2(0,cut),Vector2(64,64-cut)),tint)
		draw_texture_rect_region(texture,Rect2(p+Vector2(0,crouch),Vector2(64,cut)),Rect2(source,Vector2(64,cut)),tint)
	else: sprite(texture,Vector2i(index%5,int(index/5)),p,64,64,tint)
func shake_offset() -> Vector2:
	return combat.shake(shake_enabled)
func foot_shadow(p: Vector2,opacity: float = 1) -> void:
	var points = PackedVector2Array()
	for i in 32: points.append(p+Vector2(32,62)+Vector2(cos(i*TAU/32)*18.56,sin(i*TAU/32)*5.76))
	draw_colored_polygon(points,Color(.027,.063,.051,.4*opacity))

func receive_damage(hits: Array,roster: Array = []) -> void:
	var visible_hits = hits.filter(func(e): return e.get("hero",false) or engine.can_see(e))
	var aim = visible_hits.filter(func(e): return not e.get("hero",false) and e.get("impact","") in ["melee","skill"])
	if not aim.is_empty() and attack_started != actor_elapsed: attack_at(Vector2(aim[0].x,aim[0].y))
	for e in visible_hits:
		if e.get("hero",false) and e.has("source"):
			var source = e.source; var actors = engine.state.enemies.filter(func(a): return a.x == source.x and a.y == source.y)
			if actors.is_empty(): continue
			enemy_attacks = enemy_attacks.filter(func(a): return not is_same(a.get("actor"),actors[0])); enemy_attacks.append({"actor":actors[0],"from":Vector2(source.x,source.y),"to":Vector2(e.x,e.y),"time":actor_elapsed,"duration":minf(.360,.300/speed)})
	combat.queue(visible_hits,roster,engine.state,speed,attack_duration*1000,minf(360,300/speed))
	for event in combat.advance(elapsed*1000): show_damage(event)
func show_damage(event: Dictionary) -> void:
	for existing in effects:
		if existing.kind == "damage" and (existing.get("hero",false) if event.hero else not existing.get("hero",false) and existing.x == event.x and existing.y == event.y): existing.stack = mini(3,existing.get("stack",0)+1)
	var f = event.duplicate(false); f.kind = "damage"; f.time = event.time/1000; f.duration = .85; f.stack = 0; effects.append(f); hit_fired.emit(event)
func mark_hero_death() -> float:
	var contact = actor_elapsed
	for e in combat.events:
		if e.hero and e.time == null: contact = maxf(contact,e.contact/1000)
	dead_since = contact
	return .78+contact-actor_elapsed+Feedback.hit_stop(speed)/1000
static func white_texture(source: Texture2D) -> Texture2D:
	var key = source.resource_path
	if flash_cache.has(key): return flash_cache[key]
	var image = source.get_image(); image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var color = image.get_pixel(x,y); image.set_pixel(x,y,Color(1,1,1,color.a))
	var texture = ImageTexture.create_from_image(image); flash_cache[key] = texture; return texture
func draw_contact_effects() -> void:
	for e in combat.events:
		if e.trap or not e.primary: continue
		if not e.hero and not engine.can_see(e): continue
		var direction = (e.at-e.from).normalized() if e.from != null else Vector2.ZERO
		var progress = (combat.actor_time-e.start)/(e.enemyDuration if e.hero else e.heroDuration)
		if e.physical and e.from != null and progress > .22 and progress < .73 and engine.can_see({"x":e.from.x,"y":e.from.y}):
			var q = (progress-.22)/.51; var end = -1.3+2.45*q; var color = Color("f8efd2"); color.a = .7*(1-q*.7); foreground.draw_arc((e.from+Vector2(.5,.5))*64,32,maxf(-1.3,end-.72)+direction.angle(),end+direction.angle(),20,color,2,true)
		if e.time == null: continue
		var age = combat.time-e.time
		var center = hero_effect_center if e.hero else (e.at+Vector2(.5,.5))*64
		if not e.hero:
			for entry in effect_centers:
				if e.target != null and is_same(entry.actor,e.target): center = entry.center; break
		center -= direction*64*.18
		var boss_defeat = e.target != null and e.target.get("boss",false) and e.target.hp <= 0
		Accents.contact(foreground,center,direction,age,e.hero,boss_defeat or e.get("critical",false),e.id)
		var skill_hit = e.get("impact","") == "skill"; var spark_time = 240.0 if boss_defeat else 140.0 if skill_hit else 105.0 if e.speed >= 2 else 4000.0/60
		if age >= 0 and age < spark_time:
			var points = PackedVector2Array(); var radius = (14 if boss_defeat else 9 if skill_hit else 6)*(1-age/spark_time*.35)
			for i in 8:
				var angle = -PI/2+i*PI/4; points.append(center+Vector2(cos(angle),sin(angle))*radius*(.24 if i%2 else 1.0))
			var color = Color("ffd477") if boss_defeat else Color("ffe5a4") if skill_hit else Color("fff0c3"); color.a = 1-age/spark_time*.75; foreground.draw_colored_polygon(points,color)
		if age >= 0 and age < 360:
			var q = age/360; var color = Color("a28d79") if e.hero else Color("a9b78e") if e.target != null and e.target.get("type","") == "slime" else Color("b1b195"); color.a = .78*(1-q)
			for i in 6:
				var n = float((int(e.id)*97+i*67)%997)/997; var angle = -2.7+n*3.35; var velocity = 28+((i*37+int(e.id)*11)%26); foreground.draw_circle(center+Vector2(cos(angle)*velocity*q,sin(angle)*velocity*q+27*q*q),1 if i%3 else 2,color)

func feedback_remaining() -> float:
	var wait = 0.0
	for e in combat.events:
		if e.target == null or engine.state.enemies.any(func(actor): return is_same(actor,e.target)): continue
		var delay = maxf(0,e.contact-combat.actor_time) if e.time == null else -maxf(0,combat.time-e.time)
		wait = maxf(wait,(delay+(540 if e.target.get("boss",false) else 350))/1000)
	return wait+Feedback.hit_stop(speed)/1000 if wait > 0 else 0.0

func effects_remaining() -> float:
	var remaining = 0.0
	for effect in effects:
		if effect.kind != "boss-charge": remaining = maxf(remaining,effect.time+effect.duration-elapsed)
	return remaining

func enemy_art_index(enemy: Dictionary) -> int:
	if enemy.get("boss",false): return -1
	for n in engine.data.monsters.size():
		if engine.data.monsters[n].id == enemy.get("spriteId",enemy.baseId): return n
	return -1
func idle_crouch(enemy: Dictionary) -> int:
	var entries = enemy_phases.filter(func(entry): return is_same(entry.actor,enemy))
	if entries.is_empty():
		var entry = {"actor":enemy,"phase":Atmosphere.enemy_phase(enemy.baseId,enemy.x,enemy.y)}; enemy_phases.append(entry); entries.append(entry)
	return Atmosphere.enemy_idle(idle_clock*1000,entries[0].phase,combat.hurt(enemy) or enemy.hp <= 0 or enemy_offset(enemy) != Vector2.ZERO)
func add_skill_effect(event: Dictionary,roster: Array = []) -> void:
	if not fx_data.skills.has(event.id): return
	if not engine.data.bossSkills.has(event.id):
		var actor_name = ("倅" if hero_definition.id.begins_with("segare") else "骸") if event.get("actor","") == "self" else event.get("actorName","魔物")
		notices.push(actor_name+"が「"+engine.cards.get("skill:"+event.id,{}).get("name","スキル")+"」を発動！")
	var records = Effect.bindings(event,roster,engine.state,fx_data)
	for target in records:
		var f = event.duplicate(true); f.kind = "skill"; f.time = elapsed; f.duration = float(fx_data.durationsMs.reduce(func(a,b): return a+b,0))/1000; f.target = target; effects.append(f)
	if event.get("actor","") == "self" and fx_data.skills[event.id].placement == "hit" and attack_started != actor_elapsed:
		var player = Vector2(engine.state.player.x,engine.state.player.y); var at = event.targets[0] if not event.get("targets",[]).is_empty() else null
		attack_at(Vector2(at.x,at.y) if at != null else player+[Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP][facing])
func resolve_effect(target: Dictionary):
	if target.kind == "hero": return hero_effect_center
	if target.kind == "ground": return (target.at+Vector2(.5,.5))*64 if engine.can_see({"x":target.at.x,"y":target.at.y}) else null
	var actor = target.get("actor"); var living = actor != null and engine.state.enemies.any(func(e): return is_same(e,actor)); var at = Vector2(actor.x,actor.y) if living else target.at
	if not engine.can_see({"x":at.x,"y":at.y}): return null
	for entry in effect_centers:
		if actor != null and is_same(entry.actor,actor): return entry.center
	return Effect.enemy_center(Rect2(at*64,Vector2.ONE*64),enemy_art_index(actor) if actor != null else -1,fx_data)
func draw_boss_warnings() -> void:
	if engine.state.phase != "explore": return
	for enemy in engine.state.enemies:
		if not enemy.has("bossCast") or not engine.can_see(enemy) or not engine.data.bossSkills.has(enemy.baseId): continue
		var skill = engine.data.bossSkills[enemy.baseId]; var color = Color("8be3ef") if skill.pattern == "ring" else Color("f2aa7e") if skill.pattern == "tile" else Color("f1d77d")
		var pulse = .5+.5*cos(elapsed*TAU*1.4)
		for cell in Effect.warning_tiles(engine.state,enemy,engine.data.bossSkills):
			if not engine.can_see(cell): continue
			var bounds = Rect2(Vector2(cell.x,cell.y)*64+Vector2(3,3),Vector2(58,58)); color.a = .10+.09*pulse; foreground.draw_rect(bounds,color); color.a = .70+.28*pulse; foreground.draw_rect(bounds,color,false,2)
			Accents.warning(foreground,bounds,color,pulse)
		color.a = 1; var font = get_theme_default_font(); var label = skill.name+" あと"+str(maxi(0,enemy.bossCast.releaseAt-engine.state.steps))+"ターン"; var width = font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x; var at = Vector2((enemy.x+.5)*64-width/2,(enemy.y-1)*64-52)
		for shift in [Vector2(-2,0),Vector2(2,0),Vector2(0,-2),Vector2(0,2)]: foreground.draw_string(font,at+shift,label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("111716"))
		foreground.draw_string(font,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
