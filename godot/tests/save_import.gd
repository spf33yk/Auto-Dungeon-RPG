extends SceneTree
const E = preload("res://native/engine.gd")
const S = preload("res://native/storage.gd")
const V = preload("res://native/values.gd")
class TestStore extends S:
	func filename() -> String: return "user://verification-save-import-test.json"
class FailingStore extends TestStore:
	func write_atomic(_file: String,_content: String) -> bool:
		error = "TEST_WRITE_FAILURE"; return false
func matches(actual,expected) -> bool:
	if expected is Dictionary:
		if not actual is Dictionary: return false
		for key in expected:
			if not actual.has(key) or not matches(actual[key],expected[key]): return false
		return true
	if expected is Array:
		if not actual is Array or actual.size() != expected.size(): return false
		for i in expected.size():
			if not matches(actual[i],expected[i]): return false
		return true
	if expected is float or expected is int: return (actual is float or actual is int) and absf(float(actual)-float(expected)) < .000001
	return actual == expected
func snapshot(e) -> Dictionary:
	var result = {}
	for key in ["phase","floor","turn","steps","hp","experience","level","shards","kills","rngState","player","letter","ownedCards","augments","profile"]: result[key] = e.state[key]
	result.stats = e.stats(); result.enemies = e.state.enemies.map(func(foe): return [foe.baseId,foe.x,foe.y,foe.hp])
	return result
var failures: Array = []
func check(ok: bool,message: String) -> void:
	if not ok: failures.append(message); push_error(message)
func _initialize() -> void:
	var artifact = V.read_json("res://tests/save-import-reference.json")
	var raw = Marshalls.base64_to_raw(artifact.data).decompress_dynamic(128*1024*1024,FileAccess.COMPRESSION_GZIP)
	var cases = V.normalize(JSON.parse_string(raw.get_string_from_utf8()))
	var store = TestStore.new(); var definitions = E.new().cards
	for c in cases:
		var state = store.decode(JSON.stringify(c.state))
		check(not state.is_empty(),"Import rejected: "+c.name+" "+store.error)
		if state.is_empty(): break
		var expected = c.state.duplicate(true); expected.nativeRevision = 1; expected.damageEvents = []; expected.erase("actorSkillEvent")
		if not expected.has("extensions"): expected.extensions = {"unlocked":[],"uses":{},"serviceRevision":1,"cardRerolls":0,"augmentRerolls":0}
		if not expected.has("skillUses"): expected.skillUses = expected.themeState.used.duplicate()
		for enemy in expected.enemies:
			if enemy.has("control") and enemy.control.has("state"):
				enemy.control.themeState = enemy.control.state; enemy.control.erase("state")
		# Unlock repair is the existing native loader behavior.
		for key in expected.ownedCards:
			var definition = definitions[key]
			if definition.has("reward") and not expected.unlockedOrders.has(definition.reward): expected.unlockedOrders.append(definition.reward)
		check(matches(state,expected),"Import changed progress: "+c.name)
		var e = E.new(); e.state = state
		match c.action.kind:
			"tick": e.tick()
			"begin": e.begin()
			"ascend": e.ascend()
			"augment": e.choose_augment(c.action.id)
			"exchange": e.choose_exchange(c.action.key)
			"card":
				if c.action.selectedKind != null:
					e.state.cardOffer.selectedKind = c.action.selectedKind
					e.state.cardOffer.choices = e.state.cardOffer.categories[c.action.selectedKind].duplicate()
				e.choose_card(c.action.key)
		check(store.validate(e.state),"Resumed journey cannot be saved: "+c.name)
		if c.expected != null:
			var snapshot = snapshot(e)
			for key in c.expected:
				if not snapshot.has(key): snapshot[key] = e.state[key]
			check(matches(snapshot,c.expected),"Resume differs from browser: "+c.name)
		if not failures.is_empty(): break
	var e = E.new(); e.new_game(808)
	var legacy = e.state.duplicate(true)
	legacy.enemies[0].control = {"themeState":legacy.themeState.duplicate(true)}
	var compatible = store.decode(JSON.stringify({"format":"mukuro-godot/1","state":legacy},"",true,true))
	check(not compatible.is_empty() and compatible.enemies[0].control.get("visited") == [],"Earlier native partial control is repaired")
	e.state = store.decode(store.encode(e))
	var original = e.state.duplicate(true)
	check(store.save(e),"Initial test save")
	var replacement = E.new(); replacement.new_game(1001)
	replacement.state = store.decode(store.encode(replacement))
	check(store.apply_import(e,replacement.state),"Transactional import")
	check(e.state == replacement.state and store.restore() == replacement.state,"Committed import")
	check(store.import_backup() == original,"Pre-import backup")
	check(store.apply_import(e,store.import_backup(),false),"Backup restore")
	check(e.state == original and store.restore() == original,"Restored original")
	var failing = FailingStore.new()
	check(not failing.apply_import(e,replacement.state) and e.state == original,"Backup failure must not replace state")
	check(not failing.apply_import(e,replacement.state,false) and e.state == original,"Save failure must not replace state")
	var bad_cases = ["{}","null","{broken",'{"version":15}', '{"format":"unknown"}', '{"version":16,"shortJourney":false}']
	for mutation in ["buff","rule","control","cast","grid","offer","profile"]:
		var bad = original.duplicate(true)
		match mutation:
			"buff": bad.themeState.buffs.attack = {"value":"wrong","until":1}
			"rule": bad.orders[0].effect = {}; bad.orders[0].conditions = [{"id":"hp-below","value":"50"}]
			"control": bad.enemies[0].control = {"state":false}
			"cast": bad.enemies[0].bossCast = {"startedAt":1,"releaseAt":0}
			"grid": bad.grid[0][0] = {}
			"offer": bad.cardOffer = {"choices":["not-a-card"],"remaining":1}
			"profile": bad.profile.carryInstructions = {"commandSlots":999,"cardSlots":0,"alternative":true}
		bad_cases.append(JSON.stringify(bad))
	for bad in bad_cases:
		check(store.decode(bad).is_empty() and store.error != "","Malformed save accepted")
	check(store.restore() == original and e.state == original,"Rejected imports changed original")
	for suffix in ["",".tmp",".before-import",".before-import.tmp"]:
		var path = ProjectSettings.globalize_path(store.filename()+suffix)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if failures.is_empty(): print("BROWSER_SAVE_IMPORT_PASS ",cases.size()," checkpoints; rejection, backup, restore, failed-write isolation")
	quit(0 if failures.is_empty() else 1)
