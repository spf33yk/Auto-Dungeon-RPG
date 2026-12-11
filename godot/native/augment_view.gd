extends Control
var definition: Dictionary
var description: String
var stars: int = 0
var status: String = ""
var frame = preload("res://assets/art/ui/augments-v1/frame.png")
var icon: TextureRect
var heading: Label
var meta: Label
var effect: RichTextLabel
var status_label: Label
func _ready() -> void:
	custom_minimum_size = Vector2(240,390)
	mouse_filter = Control.MOUSE_FILTER_PASS
	icon = TextureRect.new(); icon.texture = load("res://assets/art/ui/build-themes-v2/"+definition.id+".webp"); icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(icon)
	heading = Label.new(); heading.text = definition.name+" "+"★".repeat(stars)+"☆".repeat(3-stars); heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; heading.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(heading)
	meta = Label.new(); meta.text = {"explorer":"探索家","monk":"修行僧","berserker":"狂戦士","guardian":"守護者","gambler":"勝負師"}.get(definition.get("themeId",""),"")+" · "+definition.get("rarity","NORMAL"); meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; meta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; meta.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(meta)
	effect = RichTextLabel.new(); effect.text = description; effect.scroll_active = true; effect.mouse_filter = Control.MOUSE_FILTER_PASS; effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; add_child(effect)
	status_label = Label.new(); status_label.text = status; status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE; status_label.add_theme_color_override("font_color",Color("e7d6ad")); add_child(status_label)
	for control in [heading,meta]: control.add_theme_color_override("font_color",Color("f0dfb6"))
	effect.add_theme_color_override("default_color",Color("e7d6ad")); resized.connect(layout_content); layout_content()
func layout_content() -> void:
	if icon == null: return
	var factor = minf(size.x/frame.get_width(),size.y/frame.get_height()); var dimensions = frame.get_size()*factor; var origin = (size-dimensions)*.5
	meta.position = origin+dimensions*Vector2(.13,.16); meta.size = dimensions*Vector2(.74,.05); meta.add_theme_font_size_override("font_size",clampi(int(dimensions.y*.026),11,15))
	icon.position = origin+dimensions*Vector2(.37,.23); icon.size = dimensions*Vector2(.26,.18)
	heading.position = origin+dimensions*Vector2(.13,.43); heading.size = dimensions*Vector2(.74,.10); heading.add_theme_font_size_override("font_size",clampi(int(dimensions.y*.038),15,23))
	effect.position = origin+dimensions*Vector2(.15,.54); effect.size = dimensions*Vector2(.70,.35); effect.add_theme_font_size_override("normal_font_size",clampi(int(dimensions.y*.031),12,18)); queue_redraw()
	status_label.position = origin+dimensions*Vector2(.15,.90); status_label.size = dimensions*Vector2(.70,.04); status_label.add_theme_font_size_override("font_size",clampi(int(dimensions.y*.025),11,15))
func _draw() -> void:
	var factor = minf(size.x/frame.get_width(),size.y/frame.get_height()); var dimensions = frame.get_size()*factor; var origin = (size-dimensions)*.5
	var polygon = PackedVector2Array([Vector2(.08,.20)])
	for segment in [[Vector2(.08,.20),Vector2(.08,.14),Vector2(.25,.08),Vector2(.44,.09)],[Vector2(.56,.09),Vector2(.75,.08),Vector2(.92,.14),Vector2(.92,.20)],[Vector2(.92,.85),Vector2(.92,.92),Vector2(.84,.95),Vector2(.73,.95)],[Vector2(.27,.95),Vector2(.16,.95),Vector2(.08,.92),Vector2(.08,.85)]]:
		if segment[0] == Vector2(.56,.09): polygon.append(Vector2(.5,.14)); polygon.append(segment[0])
		elif segment[0] == Vector2(.92,.85): polygon.append(segment[0])
		elif segment[0] == Vector2(.27,.95):
			for p in [Vector2(.56,.95),Vector2(.5,.915),Vector2(.44,.95),Vector2(.27,.95)]: polygon.append(p)
		for i in range(1,17):
			var t = i/16.0; var q = 1-t; polygon.append(q*q*q*segment[0]+3*q*q*t*segment[1]+3*q*t*t*segment[2]+t*t*t*segment[3])
	for i in polygon.size(): polygon[i] = origin+polygon[i]*dimensions
	draw_colored_polygon(polygon,Color.BLACK); draw_texture_rect(frame,Rect2(origin,dimensions),false)
