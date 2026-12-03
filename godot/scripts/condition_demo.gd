extends RefCounted

static func describe(subject: String, threshold: int) -> String:
	return "自分は%sのHPが%d%%以下のとき、相手から離れる" % ["敵" if subject == "enemy" else "自分", threshold]

static func matches(subject: String, threshold: int, own_hp: int, enemy_hp: int) -> bool:
	return (enemy_hp if subject == "enemy" else own_hp) <= threshold
