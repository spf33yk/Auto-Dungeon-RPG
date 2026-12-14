extends RefCounted
# World-space accents use the map's pause-aware clock; no simulation RNG.
const PALETTE = {
	"explorer":"76e6cf", "monk":"ffe4a4", "berserker":"ff734e",
	"guardian":"7dbfff", "gambler":"ffca59", "boss":"ee80cb",
	"boss-b20":"ff854c", "boss-b10":"69ecff", "boss-b1":"df8aff"
}
const HEAL = ["first-aid","breathe","clear-mind","mend","fortress"]

static func spark(canvas: CanvasItem, p: Vector2, r: float, tint: Color) -> void:
	canvas.draw_circle(p,r*1.45,Color(tint,tint.a*.12))
	canvas.draw_line(p-Vector2.UP*r,p+Vector2.UP*r,tint,1.3,true)
	canvas.draw_line(p-Vector2.RIGHT*r*.7,p+Vector2.RIGHT*r*.7,tint,1.3,true)

static func contact(canvas: CanvasItem, center: Vector2, direction: Vector2, ms: float, hero: bool, critical: bool, seed_id: int) -> void:
	var t = ms/(420.0 if critical else 280.0)
	if t < 0 or t >= 1: return
	var tint = Color("ff9173" if hero else "ffd176",1.0-t*t)
	var count = 12 if critical else 7
	var spread = 1.0-(1.0-t)*(1.0-t)
	for i in count:
		var ray = Vector2.from_angle(direction.angle()+i*2.4+seed_id*.83)
		var reach = (16+((i*13+seed_id)%19))*(1.45 if critical else 1.0)
		var head = center+ray*(4+spread*reach)+Vector2.DOWN*13*t*t
		var tail = head-ray*(1-t)*reach*.46
		canvas.draw_line(tail,head,Color(tint,tint.a*.24),3.5,true)
		canvas.draw_line(tail,head,tint,1.2,true)
	if critical:
		canvas.draw_arc(center,8+32*spread,0,TAU,36,Color(tint,(1-t)*.8),1.6,true)

static func cast(canvas: CanvasItem, center: Vector2, id: String, definition: Dictionary, seconds: float) -> void:
	var boss = definition.theme == "boss"
	var heal = id in HEAL
	var hit = definition.placement == "hit"
	var t = seconds/(1.45 if boss else .95 if hit else 1.25)
	if t < 0 or t >= 1: return
	var alpha = smoothstep(0,.13,t)*(1-smoothstep(.38,1,t))
	var tint = Color("85ffbb" if heal else PALETTE.get(id,PALETTE[definition.theme]),alpha)
	var radius = (54 if boss else 34)*(1.0-.48*pow(1-t,3))
	var origin = center if hit else center+Vector2.DOWN*21
	var aspect = Vector2.ONE if hit else Vector2(1,.36)
	var start = t*2.6 if id != "boss-b1" else -t*3.4
	if id == "boss-b20":
		var slash = Vector2(1,-.72)*radius
		canvas.draw_line(center-slash,center+slash,Color(tint,.28*alpha),8,true)
		canvas.draw_line(center-slash,center+slash,Color("fff3c7",alpha),1.6,true)
	elif id == "boss-b10":
		canvas.draw_arc(center,radius*(.65+.32*t),0,TAU,40,Color(tint,.65*alpha),2,true)
	elif id == "boss-b1":
		for i in 6:
			var ray = Vector2.from_angle(start+i*TAU/6)
			canvas.draw_line(center+ray*radius,center+ray*radius*(1.25-.55*t),tint,2,true)
	var count = 3 if boss else 2
	for i in count:
		var angle = start+TAU*i/count
		var end = angle+TAU/count*.75
		var arc = PackedVector2Array()
		for j in 21:
			arc.append(origin+Vector2.from_angle(lerpf(angle,end,j/20.0))*aspect*radius)
		canvas.draw_polyline(arc,Color(tint,.17*alpha),5,true)
		canvas.draw_polyline(arc,Color(tint,.86*alpha),1.5,true)
	for i in (12 if boss else 7):
		var ray = Vector2.from_angle(i*2.4+.3)
		var p = origin+ray*aspect*radius*(.65+i%3*.23)
		if hit:
			var length = (1-t)*13
			var across = ray.orthogonal() if id in ["sweep","boss-b20"] else ray
			var side = across.orthogonal()*1.25
			canvas.draw_colored_polygon(PackedVector2Array([p-across*length*1.7,p+side,p+across*2,p-side]),tint)
			canvas.draw_circle(p,1.0,Color("fff4c8",alpha))
		else:
			p.y -= (15+55*t)*(.55+i%4*.16)
			if heal: spark(canvas,p,(1.4+absf(sin(t*5+i))*2.2),tint)
			else: canvas.draw_circle(p,1.3+sin(t*5+i)*.6,tint)

static func warning(canvas: CanvasItem, bounds: Rect2, tint: Color, pulse: float) -> void:
	var mid = bounds.get_center()
	for i in 4:
		var dir = Vector2.RIGHT.rotated(i*PI/2)
		var tip = mid+dir*(21-4*pulse)
		var side = dir.orthogonal()*4
		canvas.draw_polyline(PackedVector2Array([tip+dir*4+side,tip,tip+dir*4-side]),tint,1.6,true)
