extends RefCounted
static func noise_values() -> PackedFloat32Array:
	var values = PackedFloat32Array()
	for i in 32*24:
		var n = ((i+81110)*0x45d9f3b)&0xffffffff; n = n^(n>>16); values.append(float(n)/4294967295.0)
	return values
static func enemy_phase(id: String,x: int,y: int) -> int:
	var n = 0; var identity = id+":"+str(x)+":"+str(y)
	for i in identity.length(): n = (n*31+identity.unicode_at(i))&0xffffffff
	return n%1400
static func enemy_idle(time_ms: float,phase: int,blocked: bool = false) -> int:
	return 0 if blocked else roundi(1-cos(TAU*(maxf(0,time_ms)+phase)/1400))
static func shade_stops(display_brightness: float) -> Vector4:
	var factor = 1-(clampf(display_brightness+50,50,150)-100)/200
	return Vector4(minf(250,roundf(5*factor)),minf(250,roundf(53*factor)),minf(250,roundf(163*factor)),minf(250,roundf(210*factor)))/255
