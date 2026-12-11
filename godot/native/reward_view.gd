extends RefCounted
const Augment = preload("res://native/augment_view.gd")
static func display_only(node: Control) -> void:
	# Keep long effect text scrollable without making the artwork a separate button.
	if node is RichTextLabel: return
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control: display_only(child)
static func skills(game,parent: Node) -> void:
	var area = ScrollContainer.new(); area.name = "OwnedSkillsScroll"; area.custom_minimum_size.y = 180; area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; parent.add_child(area)
	var groups = HBoxContainer.new(); groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL; groups.add_theme_constant_override("separation",12); area.add_child(groups)
	for theme in game.engine.data.themes:
		var col = game.column(groups); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.add_theme_constant_override("separation",2)
		var owned = game.engine.data.cards.filter(func(c): return c.kind == "skill" and c.get("themeId","") == theme.id and game.engine.state.ownedCards.has(c.key))
		game.text(col,theme.name+"  %d種" % owned.size(),14)
		if owned.is_empty(): game.text(col,"所持なし",13)
		for card in owned: game.text(col,card.name,14)
static func build(game,augment: bool,after: Callable) -> void:
	game.clear_screen()
	var box = game.modal("旅に宿す記憶を選ぶ" if augment else "持ち帰る記憶を選ぶ")
	box.name = "RewardContent"; box.get_parent().custom_minimum_size.x = minf(1110,game.size.x-60)
	box.get_child(0).get_child(1).hide()
	var offer = game.engine.state.augmentOffer if augment else game.engine.state.cardOffer
	if offer == null: return
	var choosing_kind = not augment and offer.has("categories") and not offer.has("selectedKind")
	if choosing_kind:
		var categories = game.row(box)
		for id in ["action","condition","skill"]:
			if not offer.categories.has(id): continue
			var b = game.button(categories,{"action":"アクション","condition":"条件","skill":"スキル"}[id],func():
				if not is_same(game.engine.state.cardOffer,offer): return
				offer.choices = offer.categories[id]; offer.selectedKind = id; game.save_now(); game.reward_screen(false,after))
			b.set_meta("category_id",id)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 72; b.icon = load(game.ART+"kind-"+id+".png"); b.expand_icon = true; b.add_theme_constant_override("icon_max_width",28)
	var row_count = int(ceil(offer.choices.size()/3.0))
	var desired = 440.0 if augment else row_count*300.0+(row_count-1)*12
	var available = game.size.y-208-(194 if augment and game.reward_skills_open else 0)
	var body_height = minf(desired,maxf(220,available))
	if choosing_kind: body_height = minf(220,available)
	var body = game.row(box); body.name = "RewardBody"
	if not augment and not game.engine.state.augments.is_empty():
		var owned = game.column(body); owned.custom_minimum_size.x = 220
		game.text(owned,"所持オーグメント",15)
		var list = game.scroll(owned); var sc = list.get_parent(); sc.name = "OwnedAugmentsScroll"; sc.custom_minimum_size = Vector2(220,maxf(100,body_height-32))
		for id in game.engine.state.augments: game.augment_chip(list,id)
	if not choosing_kind:
		var sc = ScrollContainer.new(); sc.name = "RewardCandidatesScroll"; sc.custom_minimum_size.y = body_height; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; body.add_child(sc)
		var grid = GridContainer.new(); grid.name = "RewardCandidates"; grid.columns = 3; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid.add_theme_constant_override("h_separation",12); grid.add_theme_constant_override("v_separation",12); sc.add_child(grid)
		for id in offer.choices:
			var choice = Button.new(); choice.name = "RewardCandidate"; choice.set_meta("reward_id",id); choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL; choice.custom_minimum_size = Vector2(250,body_height if augment else 300); grid.add_child(choice)
			for state_name in ["normal","hover","pressed","focus"]: choice.add_theme_stylebox_override(state_name,StyleBoxEmpty.new() if augment else game.texture_style("reward.png",12))
			var content = VBoxContainer.new(); content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); content.offset_left = 12; content.offset_right = -12; content.offset_top = 12; content.offset_bottom = -12; content.add_theme_constant_override("separation",8); choice.add_child(content)
			if augment:
				var art = Augment.new(); art.definition = game.engine.augments[id]; art.description = game.augment_description(id); art.stars = game.engine.stars(id); art.custom_minimum_size.x = 220; art.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(art)
				art.custom_minimum_size.y = minf(390,body_height-24)
			else:
				var definition = game.engine.cards[id]
				if definition.kind == "skill":
					var themes = game.engine.data.themes.filter(func(t): return t.id == definition.get("themeId",""))
					if not themes.is_empty(): game.text(content,themes[0].name,14)
				var card = game.card_control(content,definition); card.custom_minimum_size = Vector2(220,95)
				game.text(content,{"action":"アクション","condition":"条件","skill":"スキル"}.get(definition.kind,"")+" · "+definition.rarity,14)
				game.text(content,str(definition.get("detail","")),15)
				game.text(content,"所持済み：記憶の欠片 +5" if game.engine.state.ownedCards.has(id) else "このカードを選ぶ",14)
			display_only(content)
			content.minimum_size_changed.connect(func(): choice.custom_minimum_size.y = maxf(body_height if augment else 300,content.get_combined_minimum_size().y+24))
			choice.mouse_entered.connect(func(): content.modulate = Color(1.12,1.12,1.12)); choice.mouse_exited.connect(func(): if not choice.has_focus(): content.modulate = Color.WHITE)
			choice.focus_entered.connect(func(): sc.ensure_control_visible(choice); content.modulate = Color(1.12,1.12,1.12))
			choice.focus_exited.connect(func(): content.modulate = Color.WHITE)
			var committed = [false]
			choice.pressed.connect(func():
				var acquire = func():
					var current = game.engine.state.augmentOffer if augment else game.engine.state.cardOffer
					if committed[0] or not is_same(current,offer): return
					var success = game.engine.choose_augment(id) if augment else game.engine.choose_card(id)
					if not success: return
					committed[0] = true; game.sound("reward-select"); game.save_now()
					if not augment and game.engine.state.cardOffer != null: game.reward_screen(false,after)
					else: after.call()
				if augment: game.confirm_augment(id,acquire,after)
				else: acquire.call())
		var controls = game.row(box); controls.alignment = BoxContainer.ALIGNMENT_CENTER
		var remaining = game.engine.state.extensions.augmentRerolls if augment else game.engine.state.extensions.cardRerolls
		var rerolled = [false]
		var reroll = game.button(controls,"リロール（残り%d回）" % remaining,func():
			var current = game.engine.state.augmentOffer if augment else game.engine.state.cardOffer
			if rerolled[0] or not is_same(current,offer): return
			if game.engine.reroll_offer(augment): rerolled[0] = true; game.sound("reroll"); game.save_now(); game.reward_screen(augment,after),remaining <= 0)
		reroll.name = "RewardReroll"
	if augment:
		var toggle = game.button(box,("▼" if game.reward_skills_open else "▶")+" 所持スキルを見る",func(): game.reward_skills_open = not game.reward_skills_open; game.reward_screen(true,after))
		toggle.name = "OwnedSkillsToggle"
		if game.reward_skills_open: skills(game,box)
