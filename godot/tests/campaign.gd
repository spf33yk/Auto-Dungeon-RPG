extends SceneTree
const E = preload("res://native/engine.gd")
func _initialize() -> void:
	var e = E.new(); e.new_game(808)
	for journey in 2:
		if journey == 1: e.new_game(808,e.state.profile)
		e.state.levels.power = 25; e.state.levels.guard = 50; e.state.levels.vitality = 25; e.state.hp = e.max_hp()
		for floor_id in range(6,31):
			e.begin()
			if e.state.augmentOffer != null: e.choose_augment(e.state.augmentOffer.choices[0]); e.begin()
			for turn_id in 2000:
				if e.state.cardOffer != null: e.choose_card(e.state.cardOffer.choices[0])
				if e.state.augmentOffer != null: e.choose_augment(e.state.augmentOffer.choices[0])
				if e.state.phase != "explore": break
				e.tick(); e.events.clear()
			if e.state.phase != "cleared": push_error("CAMPAIGN STUCK %d %d %s" % [journey,floor_id,e.state.phase]); quit(1); return
			e.ascend()
		print("NATIVE_CAMPAIGN journey=",journey+1," ending=",e.state.runEnding," letter=",e.state.letter," turn=",e.state.turn)
	print("NATIVE_CAMPAIGN_SMOKE_PASS (boosted QA stats, not balance validation)")
	quit(0)
