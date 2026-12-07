extends Control
signal animation_finished
const Values = preload("res://native/values.gd")
static var cached_textures: Dictionary = {}
static var cached_frames: Array = []
var viewport: SubViewport
var mesh_node: MeshInstance3D
var frames: Array = []
var materials: Dictionary = {}
var progress: float = 1.0
var playing: bool = false
var closing: bool = false
var current_frame: int = -1
var elapsed: float = 0.0
var closing_from: float = 1.0
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var data = Values.read_json("res://data/codex-motion.json")
	if cached_frames.is_empty():
		var compressed = Marshalls.base64_to_raw(data.data)
		cached_frames = JSON.parse_string(compressed.decompress_dynamic(20000000,FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	frames = cached_frames
	viewport = SubViewport.new(); viewport.size = Vector2i(1400,1300); viewport.transparent_bg = true; viewport.own_world_3d = true; viewport.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(viewport)
	var camera = Camera3D.new(); camera.projection = Camera3D.PROJECTION_ORTHOGONAL; camera.size = 13.0; camera.position = Vector3(0,0,20); camera.near = .01; camera.far = 100; viewport.add_child(camera)
	mesh_node = MeshInstance3D.new(); viewport.add_child(mesh_node)
	var textures = make_textures()
	for i in range(-1,data.textures.size()):
		var material = ShaderMaterial.new(); var shader = Shader.new()
		shader.code = "shader_type spatial; render_mode unshaded,cull_disabled; uniform sampler2D image:source_color,filter_linear; uniform bool textured; void fragment(){vec4 c=COLOR;if(textured)c*=texture(image,UV);ALBEDO=c.rgb;ALPHA=c.a;ALPHA_SCISSOR_THRESHOLD=0.2;}"
		material.shader = shader; material.set_shader_parameter("textured",i >= 0)
		if i >= 0: material.set_shader_parameter("image",textures[data.textures[i]])
		materials[str(i)] = material
	show_frame(frames.size()-1)
	resized.connect(queue_redraw)
func make_textures() -> Dictionary:
	if not cached_textures.is_empty(): return cached_textures
	var case_image = load("res://assets/art/ui/codex-case-v1/continuous-case.png").get_image()
	var paper_image = load("res://assets/art/ui/codex-v2/open-book.png").get_image()
	var source = Rect2i(int(paper_image.get_width()*.6),int(paper_image.get_height()*.12),int(paper_image.get_width()*.3),int(paper_image.get_height()*.72))
	var paper = paper_image.get_region(source); paper.resize(600,798,Image.INTERPOLATE_LANCZOS)
	for y in paper.get_height():
		for x in paper.get_width():
			paper.set_pixel(x,y,paper.get_pixel(x,y).lerp(Color("fff5dc"),.10))
	var textures = {"case":ImageTexture.create_from_image(case_image),"paper":ImageTexture.create_from_image(paper)}
	for name in ["leaf-front","leaf-back"]:
		var image = paper.duplicate()
		for y in image.get_height():
			for x in image.get_width():
				var shade = .32*(1.0-x/599.0 if name == "leaf-front" else x/599.0)
				image.set_pixel(x,y,image.get_pixel(x,y).lerp(Color("0f0f0f"),shade))
		textures[name] = ImageTexture.create_from_image(image)
	var front = case_image.get_region(Rect2i(844,16,704,960)); front.resize(585,798,Image.INTERPOLATE_LANCZOS)
	var face = Image.create(600,798,false,Image.FORMAT_RGBA8); face.blit_rect(front,Rect2i(0,0,585,798),Vector2i(7,0)); textures.front = ImageTexture.create_from_image(face)
	textures.left = textures.front; textures.right = textures.front; textures.spine = textures.front
	cached_textures = textures
	return textures
func show_frame(index: int) -> void:
	if frames.is_empty() or current_frame == index: return
	current_frame = clampi(index,0,frames.size()-1)
	var mesh = ArrayMesh.new()
	for key in frames[current_frame]:
		var g = frames[current_frame][key]; var vertices = PackedVector3Array(); var uvs = PackedVector2Array(); var colors = PackedColorArray()
		for i in range(0,g.p.size(),3): vertices.append(Vector3((g.p[i]-700)/100.0,(650-g.p[i+1])/100.0,g.p[i+2]/100.0))
		for i in range(0,g.uv.size(),2): uvs.append(Vector2(g.uv[i],g.uv[i+1]))
		for i in range(0,g.c.size(),4): colors.append(Color(g.c[i],g.c[i+1],g.c[i+2],g.c[i+3]))
		var arrays = []; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX] = vertices; arrays[Mesh.ARRAY_TEX_UV] = uvs; arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays); mesh.surface_set_material(mesh.get_surface_count()-1,materials[key])
	mesh_node.mesh = mesh; viewport.render_target_update_mode = SubViewport.UPDATE_ONCE; queue_redraw()
func animate(is_closing: bool = false) -> void:
	closing_from = current_frame/float(frames.size()-1) if is_closing else 1.0; closing = is_closing; elapsed = 0; playing = true; show_frame(current_frame if closing else 0)
func _process(delta: float) -> void:
	if not playing: return
	elapsed += delta; progress = clampf(elapsed/maxf(.001,2.0*closing_from if closing else 2.0),0,1); var smooth = progress*progress*(3-2*progress); show_frame(roundi((closing_from*(1-smooth) if closing else smooth)*(frames.size()-1)))
	if progress >= 1: playing = false; animation_finished.emit()
func _draw() -> void:
	if viewport == null: return
	var factor = minf(size.x/1200.0,size.y/798.0); var origin = (size-Vector2(1200,798)*factor)*.5
	draw_texture_rect(viewport.get_texture(),Rect2(origin-Vector2(100,298)*factor,Vector2(1400,1300)*factor),false)
	if current_frame >= frames.size()-2:
		for i in range(8,0,-1):
			draw_line(origin+Vector2(600-i,26)*factor,origin+Vector2(600-i,736)*factor,Color(.18,.11,.05,(9-i)*.025),factor)
			draw_line(origin+Vector2(600+i,26)*factor,origin+Vector2(600+i,736)*factor,Color(.18,.11,.05,(9-i)*.025),factor)
