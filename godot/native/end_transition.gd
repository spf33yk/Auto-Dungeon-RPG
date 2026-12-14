extends Control
signal finished
const Values = preload("res://native/values.gd")
var game
var elapsed: float = 0.0
var stage: Control
var black: ColorRect
var still: TextureRect
var outgoing: TextureRect
var effect: VideoStreamPlayer
var flame: VideoStreamPlayer
var burn_material: ShaderMaterial
var flame_material: ShaderMaterial
var burned: bool = false
var outgoing_started: bool = false
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var aspect = AspectRatioContainer.new(); aspect.ratio = 16.0/9; aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT; aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(aspect)
	stage = Control.new(); aspect.add_child(stage)
	black = ColorRect.new(); black.color = Color.BLACK; black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); stage.add_child(black)
	var viewport = SubViewport.new(); viewport.size = Vector2i(1920,1080); viewport.transparent_bg = true; viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(viewport)
	var scene = Control.new(); scene.size = Vector2(viewport.size); viewport.add_child(scene)
	var background = TextureRect.new(); background.texture = load("res://assets/art/opening-awakening.png"); background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scene.add_child(background)
	var shade = ColorRect.new(); shade.color = Color(0,0,0,.25); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scene.add_child(shade)
	var logo = TextureRect.new(); logo.texture = load("res://assets/art/logo-mukuro-journey.png"); logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; logo.position = Vector2(576,126)*1.5; logo.size = Vector2(653,261)*1.5; scene.add_child(logo)
	effect = game.video_player(scene,"title-mukuro",true); var shader = Shader.new(); shader.code = "shader_type canvas_item; render_mode blend_add; void fragment(){COLOR=texture(TEXTURE,UV)*COLOR;}"; var material = ShaderMaterial.new(); material.shader = shader; effect.material = material; effect.paused = true
	outgoing = TextureRect.new(); outgoing.texture = viewport.get_texture(); outgoing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; outgoing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); stage.add_child(outgoing)
	var burn = Values.read_json("res://data/burn-map.json"); var image = Image.create(160,90,false,Image.FORMAT_RGBA8)
	for y in 90:
		for x in 160:
			var time = burn.ignitionMs[y*160+x]; image.set_pixel(x,y,Color(time/3350.0,0,0,1 if time > 0 else 0))
	shader = Shader.new(); shader.code = "shader_type canvas_item; uniform sampler2D ignition:filter_linear; uniform float burn_ms=-1.0; uniform float visibility=0.0; void fragment(){vec4 c=texture(TEXTURE,UV);float alpha=1.0;if(burn_ms>=0.0){vec4 heat=texture(ignition,UV);float burnt=heat.a>.5?clamp((burn_ms-heat.r*3350.0)/1000.0,0.0,1.0):0.0;float finish=clamp((burn_ms-1350.0)/1000.0,0.0,1.0);alpha=(1.0-burnt)*(1.0-finish);}COLOR=vec4(c.rgb,c.a*alpha*visibility);}"
	burn_material = ShaderMaterial.new(); burn_material.shader = shader; burn_material.set_shader_parameter("ignition",ImageTexture.create_from_image(image)); outgoing.material = burn_material
	still = TextureRect.new(); still.texture = load("res://assets/art/ending/true-end-will-at-dawn.png"); still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); stage.add_child(still)
	flame = game.video_player(stage,"true-end-flame"); flame.paused = true; flame.hide()
	shader = Shader.new(); shader.code = "shader_type canvas_item; render_mode blend_add; uniform float opacity=1.0; void fragment(){vec4 c=texture(TEXTURE,UV);float neutral=max(c.r,c.g);float blue=c.b;float coverage=clamp((blue-neutral-4.0/255.0)/(28.0/255.0),0.0,1.0);float low=min(c.r,min(c.g,c.b));float white=clamp((low-165.0/255.0)/(65.0/255.0),0.0,1.0)*(1.0-clamp((max(neutral,blue)-low)/(38.0/255.0),0.0,1.0));float light=clamp((max(neutral,blue)-22.0/255.0)/(52.0/255.0),0.0,1.0);c.a=(1.0-coverage)*(1.0-white)*light*opacity;c.b=blue-max(0.0,blue-neutral)*coverage;COLOR=c;}"
	flame_material = ShaderMaterial.new(); flame_material.shader = shader; flame.material = flame_material
func css_ease(value: float) -> float:
	var low = 0.0; var high = 1.0
	for i in 12:
		var t = (low+high)*.5; var q = 1-t; var x = 3*q*q*t*.25+3*q*t*t*.25+t*t*t
		if x < value: low = t
		else: high = t
	var t = (low+high)*.5; var q = 1-t; return 3*q*q*t*.1+3*q*t*t+t*t*t
func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= .8: still.modulate.a = 1-css_ease(clampf((elapsed-.8)/2.4,0,1))
	if elapsed >= 3.2:
		if not outgoing_started: outgoing_started = true; effect.paused = false
		burn_material.set_shader_parameter("visibility",css_ease(clampf((elapsed-3.2)/2.4,0,1)))
	if elapsed >= 7:
		black.hide()
		if not burned: burned = true; flame.show(); flame.paused = false
		burn_material.set_shader_parameter("burn_ms",(elapsed-7)*1000)
		flame_material.set_shader_parameter("opacity",clampf(1-(elapsed-8.85)/1.5,0,1))
	if elapsed >= 9.35: outgoing.hide(); effect.paused = true
	if elapsed >= 10.6: flame.hide(); flame.paused = true
	if elapsed >= 11.75 and is_instance_valid(game.title_menu): game.title_menu.show(); game.title_menu.modulate.a = clampf(elapsed-11.75,0,1)
	if elapsed >= 12.75: finished.emit(); queue_free()
