extends Object

const LocS := preload("res://scripts/localization/app_loc.gd")

## Quest board offer roll / accept / abandon.

## The active quest is still unfinished: keep it, do not re-roll over it.
static func _active_unfinished(p: Object) -> bool:
	return not p.quest_active.is_empty() and int(p.quest_active.get("have", 0)) < int(p.quest_active.get("need", 1))

## Name a named quest: "Gra" + a suffix, title from the name and type.
static func _name_quest(q: Dictionary, pick: int) -> void:
	q.nname = "Gra" + ["tok", "nash", "rath"][pick]
	q.title = LocS.translate("common.vanquish_the") % [q.nname, q.type]

static func roll_quests(p: Object, keep_active: bool) -> void:
	if keep_active and _active_unfinished(p):
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var types: PackedStringArray = PackedStringArray(["slime", "goblin", "bat", "spider", "archer", "orc", "wolf"])
	var kt: String = types[rng.randi() % types.size()]
	var nt: String = types[rng.randi() % types.size()]
	var ff: int = maxi(1, rng.randi_range(1, maxi(1, p.deepest)))
	var pool: Array = [
		{"kind": "kill", "title": LocS.translate("quest_roll.cull_the") % kt, "type": kt, "need": int(App.bal.quest_kill_need), "have": 0, "reward": "xp"},
		{"kind": "ore", "title": LocS.translate("quest_roll.mail_ore") % int(App.bal.quest_ore_need), "need": int(App.bal.quest_ore_need), "have": 0, "reward": "gold"},
		{"kind": "fetch", "title": LocS.translate("quest_roll.retrieve_a_guild_cache_from") % ff, "floor": ff, "have": 0, "need": 1, "reward": "gear"},
		{"kind": "named", "title": LocS.translate("quest_roll.vanquish_a_named_foe"), "type": nt, "nname": "", "need": 1, "have": 0, "reward": "xp"},
	]
	p.quests_offered = []
	var used: Dictionary = {}
	while p.quests_offered.size() < 3 and pool.size() > 0:
		var i: int = rng.randi() % pool.size()
		var q: Dictionary = pool[i]
		pool.remove_at(i)
		if used.has(q.kind):
			continue
		used[q.kind] = true
		if str(q.kind) == "named":
			_name_quest(q, rng.randi() % 3)
		p.quests_offered.append(q)
	if keep_active and _active_unfinished(p):
		pass
	elif not keep_active:
		p.quest_active = {}
		App.quest_named_type = ""
		App.quest_named_name = ""
	p.quest_pinned = []
	p.quest_delved = false

static func accept_quest(p: Object, i: int) -> String:
	if i < 0 or i >= p.quests_offered.size():
		return LocS.translate("quest_roll.none")
	if not p.quest_active.is_empty() and int(p.quest_active.get("have", 0)) < int(p.quest_active.get("need", 1)):
		return LocS.translate("quest_roll.finish_or_abandon_the_current")
	p.quest_pinned = p.quests_offered.duplicate(true)
	p.quest_delved = false
	p.quest_active = p.quests_offered[i].duplicate(true)
	p.quests_offered.remove_at(i)
	if str(p.quest_active.kind) == "named":
		if str(p.quest_active.get("nname", "")) == "":
			_name_quest(p.quest_active, randi() % 3)
		App.quest_named_type = str(p.quest_active.type)
		App.quest_named_name = str(p.quest_active.nname)
	else:
		App.quest_named_type = ""
		App.quest_named_name = ""
	App.toast(LocS.translate("quest_roll.quest_title").format({"title": str(p.quest_active.title)}))
	return LocS.translate("quest_roll.accepted")

static func abandon_quest(p: Object) -> String:
	if p.quest_active.is_empty():
		return LocS.translate("quest_roll.no_task")
	var delved: bool = bool(p.quest_delved)
	var pinned: Array = p.quest_pinned.duplicate(true)
	p.quest_active = {}
	App.quest_named_type = ""
	App.quest_named_name = ""
	p.quest_delved = false
	p.quest_pinned = []
	if not delved and pinned.size() > 0:
		p.quests_offered = pinned
	else:
		roll_quests(p, true)
	App.toast(LocS.translate("quest_roll.task_abandoned"))
	return LocS.translate("quest_roll.abandoned")
