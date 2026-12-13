extends VBoxContainer
var game
var page: int = 0
var status: Label
var samples: OptionButton
var recalculate: Button
var results: VBoxContainer
var last_result: Dictionary = {}
var last_baseline: Dictionary = {}
var was_busy: bool = true
static func open(owner) -> void:
	var box = owner.modal("探索の予測")
	box.get_parent().custom_minimum_size = Vector2(minf(960,owner.size.x-64),minf(680,owner.size.y-64))
	var view = load("res://native/forecast_view.gd").new(); view.game = owner; view.name = "ForecastDetails"
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL; box.add_child(view)
func _ready() -> void:
	add_theme_constant_override("separation",6)
	var controls = game.row(self)
	game.text(controls,"試行数",15).autowrap_mode = TextServer.AUTOWRAP_OFF
	samples = game.select(controls,["10試行","20試行","30試行"],[10,20,30].find(game.forecast_samples),game.change_forecast_samples)
	samples.name = "DetailSamples"
	recalculate = game.button(controls,"再計算",game.predict); recalculate.name = "DetailRecalculate"
	status = game.text(self,"",14); status.name = "ForecastStatus"
	results = game.column(self); results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	refresh()
func refresh() -> void:
	if not is_inside_tree(): return
	samples.select([10,20,30].find(game.forecast_samples))
	recalculate.disabled = game.forecasting
	status.text = "計算中 %d/%d試行…" % [game.forecast_progress,game.forecast_samples] if game.forecasting else "同じ条件で %d試行。各1200ターンまで。数値は攻略の保証ではありません。" % game.forecast_samples
	if not game.forecast.is_empty() and game.forecast.get("incomplete",0) > 0: status.text += " 上限到達 %d試行" % game.forecast.incomplete
	results.visible = not game.forecasting
	if game.forecasting: was_busy = true; return
	if was_busy or not is_same(last_result,game.forecast) or not is_same(last_baseline,game.forecast_baseline.result):
		was_busy = false; last_result = game.forecast; last_baseline = game.forecast_baseline.result; render_results()
func values(result: Dictionary) -> Array:
	if result.is_empty(): return ["—","—","—","—"]
	return [str(result.chance)+"%","到達なし" if result.turns == null else str(result.turns),str(result.reserve)+"%","%.1f個" % result.get("chests",0)]
func render_results() -> void:
	for child in results.get_children(): results.remove_child(child); child.queue_free()
	var table = GridContainer.new(); table.columns = 3; table.name = "ForecastComparison"; table.add_theme_constant_override("h_separation",20); table.add_theme_constant_override("v_separation",6); results.add_child(table)
	for title in ["結果","準備開始時","現在"]: game.text(table,title,16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var before = values(last_baseline); var current = values(last_result)
	for i in 4:
		game.text(table,["到達率","ターン数（中央値）","終了時HP（平均）","宝箱の取得数（平均）"][i],15)
		game.text(table,before[i],16)
		var value = game.text(table,current[i],16); value.name = "ComparisonCurrent"+str(i)
		if not last_result.is_empty() and ((i == 0 and last_result.chance <= 30) or (i == 2 and last_result.reserve <= 30)): value.modulate = Color("f48473")
	results.add_child(HSeparator.new()); game.text(results,"指示行の結果",19)
	var enabled = last_result.get("rows",[]).filter(func(r): return not r.disabled)
	var pages = maxi(1,ceili(enabled.size()/2.0)); page = clampi(page,0,pages-1)
	var entries = game.scroll(results); entries.get_parent().name = "ForecastRowsScroll"
	if enabled.is_empty(): game.text(entries,"有効な指示行はありません。",16)
	for r in enabled.slice(page*2,page*2+2):
		var article = game.column(entries); article.name = "ForecastRow"+str(r.index); article.add_theme_constant_override("separation",5)
		var rule = game.engine.state.orders[r.index]
		game.text(article,"指示%d「%s」" % [r.index+1,game.engine.cards[rule.effect.kind+":"+rule.effect.id].name],17)
		game.text(article,game.rule_sentence(rule),14)
		var counts = "条件成立 %d/%d試行、実行 %d/%d試行" % [r.matched,last_result.samples,r.executed,last_result.samples]
		var reasons = []
		for pair in [["lowerPriority","上位行を優先"],["noTarget","対象不在"],["used","スキル使用済み"]]:
			if r[pair[0]] > 0: reasons.append(pair[1]+" %d試行" % r[pair[0]])
		if not reasons.is_empty(): counts += "。"+"、".join(reasons)
		game.text(article,counts,14)
		var go = game.button(article,"指示%dを確認" % [r.index+1],func(): game.reveal_forecast_order(r.index)); go.name = "RevealForecastRow"+str(r.index); go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; go.add_theme_font_size_override("font_size",14)
		article.add_child(HSeparator.new())
	var paging = game.row(results); paging.alignment = BoxContainer.ALIGNMENT_CENTER
	game.button(paging,"前へ",func(): page -= 1; render_results(),page == 0).name = "ForecastPrevious"
	var page_label = game.text(paging,"%d / %d" % [page+1,pages],16); page_label.name = "ForecastPage"; page_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	game.button(paging,"次へ",func(): page += 1; render_results(),page >= pages-1).name = "ForecastNext"
