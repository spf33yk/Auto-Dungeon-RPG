extends Control
signal finished
var elapsed: float = 0.0
var reverse: bool = false
var active: bool = false
var poses: Array = preload("res://native/values.gd").read_json("res://data/codex-turn.json")
var paper: Texture2D
func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
func start(backward: bool) -> void:
	reverse = backward; elapsed = 0; active = true; show(); queue_redraw()
func _process(delta: float) -> void:
	if not active: return
	elapsed += delta; queue_redraw()
	if elapsed >= .383334: active = false; hide(); finished.emit()
func point(raw) -> Vector2: return Vector2(600+raw[0]*542,29+raw[1]*710)
func curve(a: Vector2,b: Vector2,c: Vector2,d: Vector2) -> PackedVector2Array:
	var result = PackedVector2Array()
	for i in 17:
		var t = i/16.0; var q = 1-t; result.append(q*q*q*a+3*q*q*t*b+3*q*t*t*c+t*t*t*d)
	return result
func registered_pose(index: int) -> Dictionary:
	var k = poses[index].duplicate(true)
	if index <= 3: k.tl = [0,0]; k.bl = [0,1]; k.lc = [0,.66,0,.33]
	else: k.tr = [0,0]; k.br = [0,1]; k.rc = [0,.33,0,.66]
	# Keep the traced controls on the exposed side of the pinned hinge.
	# Otherwise the narrow middle pose makes a tiny self-intersection.
	for key in ["tc","bc"]:
		for i in [0,2]: k[key][i] = maxf(0,k[key][i]) if index <= 3 else minf(0,k[key][i])
	return k
func outline_points(k: Dictionary) -> PackedVector2Array:
	var points = PackedVector2Array()
	for side in [[k.tl,k.tc.slice(0,2),k.tc.slice(2),k.tr],[k.tr,k.rc.slice(0,2),k.rc.slice(2),k.br],[k.br,k.bc.slice(0,2),k.bc.slice(2),k.bl],[k.bl,k.lc.slice(0,2),k.lc.slice(2),k.tl]]:
		var edge = curve(point(side[0]),point(side[1]),point(side[2]),point(side[3])); for i in range(16): points.append(edge[i])
	return points
func _draw() -> void:
	if not active or paper == null: return
	var index = -1
	for i in poses.size():
		if elapsed*1000 >= poses[i].at: index = i
	if index < 0: return
	var k = registered_pose(index); var points = outline_points(k)
	var factor = minf(size.x/1200.0,size.y/798.0); var origin = (size-Vector2(1200,798)*factor)*.5
	if reverse: draw_set_transform(origin+Vector2(1200*factor,0),0,Vector2(-factor,factor))
	else: draw_set_transform(origin,0,Vector2.ONE*factor)
	var uv = PackedVector2Array(); var colors = PackedColorArray()
	for p in points: uv.append(Vector2((p.x-58)/1084,(p.y-29)/710)); colors.append(Color(.98,.97,.94))
	var shadow = PackedVector2Array(); for p in points: shadow.append(p+Vector2(4,6))
	draw_colored_polygon(shadow,Color(0.13,.09,.04,.22))
	draw_lip(k,index)
	draw_polygon(points,colors,uv,paper)
	var outline = points.duplicate(); outline.append(points[0]); draw_polyline(outline,Color("8d7854"),1.4,true)
	draw_line(Vector2(600,29),Vector2(600,739),Color(.27,.20,.10,.20),1)
	draw_set_transform(Vector2.ZERO)
func draw_lip(k: Dictionary,index: int) -> void:
	var a = point(k.bl); var b = point(k.bc.slice(2)); var c = point(k.bc.slice(0,2)); var d = point(k.br); var inner = PackedVector2Array(); var outer = PackedVector2Array()
	for i in 49:
		var t = i/48.0; var q = 1-t; var p = q*q*q*a+3*q*q*t*b+3*q*t*t*c+t*t*t*d; var tangent = 3*q*q*(b-a)+6*q*t*(c-b)+3*t*t*(d-c); var length = maxf(.001,tangent.length()); var width = [4,7,10,16,18,7,2][index]*pow(maxf(0,sin(PI*t)),.8)
		inner.append(p); outer.append(p+Vector2(-tangent.y/length*width,absf(tangent.x/length)*width))
	# A tapered lip can fold over itself in projection. Submit independent
	# triangles instead of asking the canvas to triangulate a self-crossing loop.
	for i in range(inner.size()-1):
		for triangle in [[inner[i],outer[i],outer[i+1]],[inner[i],outer[i+1],inner[i+1]]]:
			if absf((triangle[1]-triangle[0]).cross(triangle[2]-triangle[0])) < .001: continue
			var uv = PackedVector2Array(); var colors = PackedColorArray()
			for p in triangle: uv.append(Vector2((p.x-58)/1084,(p.y-29)/710)); colors.append(Color(.91,.88,.82))
			draw_primitive(PackedVector2Array(triangle),colors,uv,paper)
	draw_polyline(outer,Color(.4,.35,.26,.4),1.2,true)
