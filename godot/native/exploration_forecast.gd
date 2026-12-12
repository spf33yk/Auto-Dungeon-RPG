extends RefCounted
const Core = preload("res://native/engine.gd")
# Disposable engine copies only. A caller supplies frame yielding and cancellation.
static func simulate(input: Dictionary,samples: int = 10,cancelled: Callable = Callable(),yield_task: Callable = Callable(),progress: Callable = Callable()) -> Dictionary:
	var runs = []
	if progress.is_valid(): progress.call(0,samples)
	for sample in samples:
		if cancelled.is_valid() and cancelled.call(): return {}
		var simulation = Core.new(); simulation.state = input.duplicate(true)
		var s = simulation.state
		s.phase = "explore"; s.damageEvents = []
		s.rngState = (int(input.rngState)+(sample+1)*2654435761)&0xffffffff
		var start = s.turn; var slice_start = Time.get_ticks_usec()
		for turn in 1200:
			if s.phase != "explore": break
			simulation.tick(); simulation.events.clear()
			while s.cardOffer != null:
				if not simulation.choose_card(s.cardOffer.choices[0]): break
			# Unknown future augment rewards are not selected by the prediction.
			s.augmentOffer = null
			if Time.get_ticks_usec()-slice_start >= 8000 or turn%24 == 23:
				if yield_task.is_valid(): await yield_task.call()
				if cancelled.is_valid() and cancelled.call(): return {}
				slice_start = Time.get_ticks_usec()
		runs.append({"phase":s.phase,"turns":s.turn-start,"hpRatio":maxf(0,s.hp)/simulation.max_hp()})
		if progress.is_valid(): progress.call(sample+1,samples)
		if yield_task.is_valid(): await yield_task.call()
	if cancelled.is_valid() and cancelled.call(): return {}
	return summarize(runs)
static func summarize(runs: Array) -> Dictionary:
	if runs.is_empty(): return {}
	var cleared_turns = []; var hp_total = 0.0; var incomplete = 0
	for run in runs:
		if run.phase == "cleared": cleared_turns.append(run.turns)
		if run.phase == "explore": incomplete += 1
		hp_total += run.hpRatio
	cleared_turns.sort()
	return {"samples":runs.size(),"chance":floori(float(cleared_turns.size())/runs.size()*100+0.5),"turns":cleared_turns[cleared_turns.size()/2] if not cleared_turns.is_empty() else null,"reserve":floori(hp_total/runs.size()*100+0.5),"incomplete":incomplete}
