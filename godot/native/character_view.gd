extends RefCounted
static func pose(definition: Dictionary,time_ms: float,state: String = "idle") -> int:
	if state in ["attacking","dead"]: return 0
	var durations = definition.animation.cycleDurationsMs; var time = fmod(maxf(0,time_ms),float(durations.reduce(func(a,b): return a+b,0)))
	var frame = 0
	while frame < durations.size()-1 and time >= durations[frame]: time -= durations[frame]; frame += 1
	return frame
static func draw_box(definition: Dictionary,position: Vector2,tile: float = 64) -> Rect2:
	var scale = tile/float(definition.tileSize)*definition.displayScale
	return Rect2((position+Vector2(.5,1))*tile-Vector2(definition.anchor[0],definition.anchor[1])*scale,Vector2.ONE*definition.tileSize*scale)
static func facing(delta: Vector2,previous: int) -> int:
	if delta == Vector2.ZERO or absf(delta.x) == absf(delta.y): return previous
	return (1 if delta.x < 0 else 2) if absf(delta.x) > absf(delta.y) else (3 if delta.y < 0 else 0)
static func attack_seconds(definition: Dictionary,speed: float) -> float:
	return roundf(minf(definition.animation.attackMs,420/maxf(1,speed)*.8)/minf(1,speed))/1000
static func attack_offset(definition: Dictionary,direction: int,progress: float,tile: float = 64) -> Vector2:
	var advance = smoothstep(.15,.35,progress) if progress < .35 else 1.0 if progress < .55 else 1-smoothstep(.55,1,progress)
	return [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP][direction]*definition.animation.lungePx*tile/float(definition.tileSize)*definition.displayScale*advance
