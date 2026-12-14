extends RefCounted
const Core = preload("res://native/engine.gd")
# Disposable engine copies only. A caller supplies frame yielding and cancellation.
static func simulate(input: Dictionary,samples: int = 10,cancelled: Callable = Callable(),yield_task: Callable = Callable(),progress: Callable = Callable(),cache: Dictionary = {}) -> Dictionary:
	var runs = []; var rows = []
	for i in input.orders.size():
		var rule = input.orders[i]
		rows.append({"index":i,"disabled":rule.get("disabled",false),"matched":0,"executed":0,"lowerPriority":0,"noTarget":0,"used":0})
	# Seeds depend on sample index only. Retain complete runs, never a live engine.
	if cache.get("input") != input:
		cache.input = input.duplicate(true)
		cache.trials = []
	var trials = cache.trials
	var reused = mini(samples,trials.size())
	for i in reused:
		runs.append(trials[i].run)
		for index in rows.size():
			for event in trials[i].events[index]: rows[index][event] += 1
	if progress.is_valid(): progress.call(reused,samples)
	for sample in range(reused,samples):
		if cancelled.is_valid() and cancelled.call(): return {}
		var simulation = Core.new(); simulation.state = input.duplicate(true)
		var s = simulation.state
		s.phase = "explore"; s.damageEvents = []
		s.rngState = (int(input.rngState)+(sample+1)*2654435761)&0xffffffff
		var start = s.turn; var slice_start = Time.get_ticks_usec()
		var trial_events = rows.map(func(_r): return {})
		var pending_candidates = {}; var executed = [-1]; var chests = [0]
		simulation.rule_check = func(index,event):
			if event == "candidate": pending_candidates[index] = true
			else: trial_events[index][event] = true
		simulation.rule_action = func(index): executed[0] = index; trial_events[index].executed = true
		simulation.chest_pickup = func(): chests[0] += 1
		for turn in 1200:
			if s.phase != "explore": break
			pending_candidates.clear(); executed[0] = -1
			simulation.tick(); simulation.events.clear()
			for index in pending_candidates:
				if executed[0] >= 0 and executed[0] < index: trial_events[index].lowerPriority = true
			while s.cardOffer != null:
				if not simulation.choose_card(s.cardOffer.choices[0]): break
			# Unknown future augment rewards are not selected by the prediction.
			s.augmentOffer = null
			if Time.get_ticks_usec()-slice_start >= 8000 or turn%24 == 23:
				if yield_task.is_valid(): await yield_task.call()
				if cancelled.is_valid() and cancelled.call():
					stop_observing(simulation); return {}
				slice_start = Time.get_ticks_usec()
		stop_observing(simulation)
		runs.append({"phase":s.phase,"turns":s.turn-start,"hpRatio":maxf(0,s.hp)/simulation.max_hp(),"chests":chests[0]})
		trials.append({"run":runs.back(),"events":trial_events})
		for index in rows.size():
			for event in trial_events[index]: rows[index][event] += 1
		if progress.is_valid(): progress.call(sample+1,samples)
		if yield_task.is_valid(): await yield_task.call()
	if cancelled.is_valid() and cancelled.call(): return {}
	var result = summarize(runs); result.rows = rows
	return result
static func stop_observing(simulation) -> void:
	simulation.rule_check = Callable(); simulation.rule_action = Callable(); simulation.chest_pickup = Callable()
static func summarize(runs: Array) -> Dictionary:
	if runs.is_empty(): return {}
	var cleared_turns = []; var hp_total = 0.0; var incomplete = 0; var chest_total = 0
	for run in runs:
		if run.phase == "cleared": cleared_turns.append(run.turns)
		if run.phase == "explore": incomplete += 1
		hp_total += run.hpRatio; chest_total += run.get("chests",0)
	cleared_turns.sort()
	return {"samples":runs.size(),"chance":floori(float(cleared_turns.size())/runs.size()*100+0.5),"turns":cleared_turns[cleared_turns.size()/2] if not cleared_turns.is_empty() else null,"reserve":floori(hp_total/runs.size()*100+0.5),"incomplete":incomplete,"chests":float(chest_total)/runs.size()}
