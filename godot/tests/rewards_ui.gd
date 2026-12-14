extends SceneTree
var failures = 0
var completed = 0
func check(value: bool,message: String) -> void:
	if not value: failures += 1; push_error(message)
func nodes(node: Node,name_value: String) -> Array:
	var result = []
	if node.name == name_value or name_value == "RewardCandidate" and node.has_meta("reward_id") or name_value == "RewardCategory" and node.has_meta("category_id"): result.append(node)
	for child in node.get_children(): result.append_array(nodes(child,name_value))
	return result
func within(control: Control,area: Rect2,message: String) -> void:
	var r = control.get_global_rect()
	check(r.position.x >= area.position.x-2 and r.position.y >= area.position.y-2 and r.end.x <= area.end.x+2 and r.end.y <= area.end.y+2,message+" "+str(r))
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate(); root.add_child(game); await process_frame
	game.verification_prepare()
	game.engine.new_game(808); game.engine.state.augmentStarted = true
	var original = game.engine.state.duplicate(true)
	var candidate_keys = game.engine.data.cards.filter(func(c): return c.kind == "action" and c.key != "action:letter" and not game.engine.data.initialCards.has(c.key)).slice(0,8).map(func(c): return c.key)
	game.engine.state.phase = "explore"
	game.engine.state.cardOffer = {"categories":{"action":candidate_keys.duplicate()},"choices":candidate_keys.duplicate(),"remaining":1}
	game.reward_screen(false,func(): pass); await process_frame; await process_frame
	var rng_before = game.engine.state.rngState
	nodes(game.overlay,"RewardCategory")[0].pressed.emit(); await process_frame; await process_frame
	check(game.engine.state.cardOffer.selectedKind == "action" and game.engine.state.rngState == rng_before,"Category selection keeps candidates and RNG")
	for owned_count in [0,3,30]:
		game.engine.state = original.duplicate(true); game.engine.state.phase = "explore"
		game.engine.state.augments = game.engine.augments.keys().slice(0,owned_count)
		game.engine.state.cardOffer = {"choices":candidate_keys.duplicate(),"selectedKind":"action","remaining":1}
		var before = game.engine.state.duplicate(true)
		game.reward_screen(false,func(): completed += 1); await process_frame; await process_frame; await process_frame
		var box = nodes(game.overlay,"RewardContent")[0]
		within(box.get_parent(),Rect2(Vector2.ZERO,game.get_global_rect().size),"Reward frame fits with %d owned" % owned_count)
		var sc = nodes(game.overlay,"RewardCandidatesScroll")[0]
		check(sc.get_h_scroll_bar().max_value <= sc.size.x+1,"No horizontal candidate scrolling")
		var choices = nodes(game.overlay,"RewardCandidate")
		check(choices.size() == 8,"All eight candidates remain available")
		var reroll = nodes(game.overlay,"RewardReroll")[0]; within(reroll,Rect2(Vector2.ZERO,game.get_global_rect().size),"Reroll remains visible")
		choices[-1].grab_focus(); await process_frame; await process_frame
		within(choices[-1],sc.get_global_rect(),"Keyboard scrolls last row into view")
		check(game.engine.state == before,"Viewing and keyboard navigation preserve rewards and RNG")
		choices[-1].pressed.emit(); choices[-1].pressed.emit(); await process_frame
		check(game.engine.state.cardOffer == null and game.engine.state.ownedCards.has(candidate_keys[-1]),"Last candidate can be acquired")
		check(completed == [0,3,30].find(owned_count)+1,"Duplicate click cannot acquire twice")
	game.engine.state = original.duplicate(true); game.engine.state.phase = "explore"; game.engine.state.extensions.cardRerolls = 2
	game.engine.state.cardOffer = {"categories":{"action":candidate_keys.duplicate()},"choices":candidate_keys.duplicate(),"selectedKind":"action","remaining":1}
	game.reward_screen(false,func(): completed += 1); await process_frame; await process_frame
	var reroll = nodes(game.overlay,"RewardReroll")[0]; reroll.pressed.emit(); reroll.pressed.emit(); await process_frame
	check(game.engine.state.extensions.cardRerolls == 1,"Duplicate input consumes one reroll only")
	check(game.engine.state.ownedCards == original.ownedCards,"Reroll does not acquire a card")
	game.engine.state = original.duplicate(true)
	for c in game.engine.data.cards:
		if c.kind == "skill": game.engine.grant_card(c.key)
	game.engine.state.augmentOffer = {"source":"start","choices":["map-reader","leech","ripen"]}
	game.reward_skills_open = true
	var before = game.engine.state.duplicate(true)
	game.reward_screen(true,func(): completed += 1); await process_frame; await process_frame; await process_frame
	within(nodes(game.overlay,"RewardContent")[0].get_parent(),Rect2(Vector2.ZERO,game.get_global_rect().size),"Augment frame fits with skills expanded")
	check(nodes(game.overlay,"OwnedSkillsScroll").size() == 1,"Owned skill drawer exists")
	var skill_scroll = nodes(game.overlay,"OwnedSkillsScroll")[0]
	check(skill_scroll.get_v_scroll_bar().max_value <= skill_scroll.size.y+1,"All six skills per theme fit without unnecessary scroll")
	var augment_scroll = nodes(game.overlay,"RewardCandidatesScroll")[0]
	check(augment_scroll.get_v_scroll_bar().max_value <= augment_scroll.size.y+1,"Three augment frames fit while skills are expanded")
	check(game.engine.state == before,"Skill drawer does not change progression or RNG")
	nodes(game.overlay,"OwnedSkillsToggle")[0].pressed.emit(); await process_frame; await process_frame
	check(nodes(game.overlay,"OwnedSkillsScroll").is_empty() and not game.reward_skills_open,"Skill drawer can close")
	nodes(game.overlay,"RewardCandidate")[0].pressed.emit(); await process_frame
	check(game.engine.state == before,"Augment selection waits for confirmation")
	game.close_modal(); game.queue_free(); await process_frame
	if failures == 0: print("NATIVE_REWARDS_UI_PASS 8 candidates, 0/3/30 owned, keyboard, stable footer, skill drawer, confirmation, duplicate input")
	quit(0 if failures == 0 else 1)
