extends RefCounted
const Values = preload("res://native/values.gd")
const EngineCore = preload("res://native/engine.gd")
const Guard = preload("res://native/save_guard.gd")
const FILE = "user://native-journey-v1.json"
const SETTINGS = "user://native-settings-v1.json"
var error: String = ""
var verification: bool = false
var source: String = ""
func filename() -> String: return "user://verification-journey-v1.json" if verification else FILE
func encode(engine) -> String:
	return JSON.stringify({"format":"mukuro-godot/1","state":engine.state},"",true,true)
func validate(s) -> bool:
	if not s is Dictionary: return false
	if not Guard.preflight(s,EngineCore.new()): return false
	for key in ["profile","levels","gear","player","stairs","extensions","themeState","trapStatus","directiveSafety","gimmick"]:
		if not s.get(key) is Dictionary: return false
	for key in ["grid","seen","visited","enemies","items","traps","orders","inventory","ownedCards","augments","logs","rooms","obstacles","abilities","unlockedOrders","skillUses","damageEvents","memories"]:
		if not s.get(key) is Array: return false
	for key in ["floor","hp","level","seed","rngState","steps","turn","experience","shards"]:
		if not s.get(key) is int: return false
	if s.get("version") != 16 or not s.get("shortJourney",false) or s.floor < 6 or s.floor > 30 or s.level < 1 or s.level > 30 or s.hp < 0 or s.shards < 0: return false
	if not s.get("phase","") in ["awakening","prepare","explore","cleared","dead","ending"]: return false
	for field in ["grid","seen","visited"]:
		if s[field].size() != 35: return false
		for row in s[field]:
			if not row is Array or row.size() != 47: return false
	for p in [s.player,s.stairs]+s.enemies+s.items+s.traps:
		if not p is Dictionary or not p.get("x") is int or not p.get("y") is int: return false
		if p.x < 0 or p.x >= 47 or p.y < 0 or p.y >= 35 or not s.grid[p.y][p.x]: return false
	var checker = EngineCore.new()
	checker.state = s
	for key in ["vitality","power","guard","scout","cardSlots","commandSlots"]:
		if not s.levels.get(key) is int or s.levels[key] < 0 or s.levels[key] > 100: return false
	for definition in checker.data.upgrades:
		if s.levels[definition.id] > definition.max: return false
	for g in s.inventory+[s.gear.get("weapon"),s.gear.get("armor")]:
		if not g is Dictionary or not checker.gear_defs.has(g.get("baseId","")) or not g.get("plus") is int or g.plus < 0 or g.plus > 20: return false
	for key in s.ownedCards:
		if not checker.cards.has(key): return false
	for id in s.augments:
		if not checker.augments.has(id): return false
	var skills = []
	for rule in s.orders:
		if not rule is Dictionary or not rule.get("effect") is Dictionary or not rule.effect.get("id") is String or not rule.get("conditions") is Array: return false
		for condition in rule.conditions:
			if not condition is Dictionary or not condition.get("id") is String: return false
		if not checker.valid_rule(rule): return false
		if rule.effect.kind == "skill":
			if skills.has(rule.effect.id): return false
			skills.append(rule.effect.id)
	for key in checker.profile_default():
		if not s.profile.has(key): return false
	for key in ["normalClears","runs"]:
		if not s.profile[key] is int or s.profile[key] < 0: return false
	for key in ["augments","cards","monsters","equipment","knownEquipment","skills"]:
		if not s.profile[key] is Array: return false
	if checker.active_orders() > 2+s.levels.commandSlots: return false
	for key in ["rooms","mappedRooms","mappedTiles","used"]:
		if not s.themeState.get(key) is Array: return false
	if not s.themeState.get("buffs") is Dictionary or not s.directiveSafety.get("recentTiles") is Array: return false
	for key in ["normalKills","pity","breaths","reserveHits","immunity","shieldHits","trapPass","悟り消費"]:
		if not s.themeState.get(key) is int or s.themeState[key] < 0: return false
	for enemy in s.enemies:
		if not checker.enemies_by_id.has(enemy.get("baseId","")) or not enemy.get("hp") is int or not enemy.get("maxHp") is int or enemy.maxHp < 1: return false
		for key in ["attack","defense","period"]:
			if not enemy.get(key) is int and not enemy.get(key) is float: return false
	return true
func decode(text: String) -> Dictionary:
	error = ""
	source = ""
	if text.length() > 12000000: error = "保存データが大きすぎます。"; return {}
	var parser = JSON.new()
	if parser.parse(text) != OK: error = "保存データのJSONを確認できませんでした。"; return {}
	var raw = parser.data
	if not raw is Dictionary or not Guard.json_tree(raw,0,[0]):
		error = "保存データのJSONを確認できませんでした。"; return {}
	var parsed = Values.normalize(raw)
	var state = {}
	if parsed.get("format","") == "mukuro-godot/1":
		state = parsed.get("state",{}); source = "Godot版"
		if state is Dictionary and state.get("enemies") is Array:
			for enemy in state.enemies:
				if enemy is Dictionary and enemy.get("control") is Dictionary:
					var control = enemy.control
					control.get_or_add("visited",[])
					for key in ["guardHits","unharmedTurns"]: control.get_or_add(key,0)
					for key in ["mended","warped"]: control.get_or_add(key,false)
	elif parsed.get("version") == 16 and not parsed.has("format"):
		if parsed.get("shortJourney") != true or parsed.get("actorRuleRevision") != 1 or parsed.has("extensions") and (not parsed.extensions is Dictionary or parsed.extensions.get("serviceRevision") != 1):
			error = "既存版を最新版で開き、保存データを書き出し直してください。"; return {}
		state = parsed; source = "既存ブラウザ版 v16"
		state.nativeRevision = 1
		state.damageEvents = []
		if not state.has("extensions"): state.extensions = {"unlocked":[],"uses":{},"serviceRevision":1,"cardRerolls":0,"augmentRerolls":0}
		if not state.has("skillUses"): state.skillUses = state.get("themeState",{}).get("used",[]).duplicate() if state.get("themeState") is Dictionary else []
		state.erase("actorSkillEvent")
		if not state.get("enemies") is Array: error = "敵の保存情報を確認できませんでした。"; return {}
		for enemy in state.get("enemies",[]):
			if enemy is Dictionary and enemy.get("control") is Dictionary:
				var control = enemy.control
				if control.has("state"):
					control.themeState = control.state; control.erase("state")
	else:
		error = "Godot版または現行ブラウザ版v16の書き出しを貼り付けてください。"; return {}
	if not validate(state):
		error = "保存データの内容を確認できませんでした。"; return {}
	var definitions = EngineCore.new().cards
	for key in state.ownedCards:
		var card = definitions.get(key,{})
		if card.has("reward") and not state.unlockedOrders.has(card.reward): state.unlockedOrders.append(card.reward)
	return state
func save(engine) -> bool:
	if not validate(engine.state): error = "保存前の検証に失敗しました。"; return false
	return write_atomic(filename(),encode(engine))
func write_atomic(file: String,content: String) -> bool:
	var f = FileAccess.open(file+".tmp",FileAccess.WRITE)
	if f == null: error = "保存先を開けません。"; return false
	f.store_string(content); f.flush()
	var write_error = f.get_error(); f.close()
	if write_error != OK: error = "保存データを書き込めません。"; return false
	var result = DirAccess.rename_absolute(ProjectSettings.globalize_path(file+".tmp"),ProjectSettings.globalize_path(file))
	if result != OK: error = "保存ファイルを更新できません。"; return false
	return true
func apply_import(engine,proposed: Dictionary,keep_backup: bool = true,backup_saved: bool = false) -> bool:
	error = ""
	if not validate(proposed): error = "読み込むデータの再検証に失敗しました。"; return false
	if keep_backup:
		var previous = engine.state if not backup_saved and not engine.state.is_empty() else restore()
		if previous.is_empty() and FileAccess.file_exists(filename()): error = "現在の保存を確認できないため、読み込みを中止しました。"; return false
		if not previous.is_empty():
			if not validate(previous): error = "現在の旅を退避できません。"; return false
			if not write_atomic(filename()+".before-import",JSON.stringify({"format":"mukuro-godot/1","state":previous},"",true,true)): return false
	var holder = EngineCore.new(); holder.state = proposed.duplicate(true)
	if not save(holder): return false
	engine.state = holder.state
	engine.events.clear()
	return true
func import_backup() -> Dictionary:
	error = ""
	return decode(FileAccess.get_file_as_string(filename()+".before-import")) if FileAccess.file_exists(filename()+".before-import") else {}
func restore() -> Dictionary:
	return decode(FileAccess.get_file_as_string(filename())) if FileAccess.file_exists(filename()) else {}
static func settings() -> Dictionary:
	var defaults = {"muted":false,"tutorial":true,"zoom":1.0,"speed":0,"brightness":50,"minimap":"medium","shake":true,"contrast":false,"skipOpening":false,"musicEnabled":true,"musicVolume":5,"sfxVolume":30}
	if FileAccess.file_exists(SETTINGS):
		var read = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
		if read is Dictionary:
			for key in defaults:
				if read.has(key): defaults[key] = read[key]
	return defaults
static func save_settings(value: Dictionary) -> void:
	var f = FileAccess.open(SETTINGS,FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(value))
