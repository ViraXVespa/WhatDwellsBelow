extends Object

## Quest / gear meta serialize for progress saves.

static func starters_of(p: Object) -> Dictionary:
	var s: Variant = p.get("starters")
	if s is Dictionary:
		return (s as Dictionary).duplicate(true)
	return {}

static func to_meta(p: Object) -> Dictionary:
	var h: Dictionary = {}
	for s: String in p.SLOTS:
		h[s] = p.holds[s]
	## Mid-run saves (equip from the bag, settings, crash, tab close) store the run as already lost: worn pieces and run
	## root are unextracted and must not survive a quit (design/inventory-gear.md). Empty slots refill from the holds
	## on load (ensure_required_slots), exactly like recap lose_unextracted.
	var lost: bool = run_live()
	var sl: Dictionary = {}
	for s2: String in p.SLOTS:
		sl[s2] = {} if lost else p.slots[s2]
	return {
		"holds": h,
		"slots": sl,
		"skills_perm": p.skills_perm.duplicate(),
		"deepest": p.deepest,
		"start_floor": p.start_floor,
		"tool_type": p.tool_type,
		"pick_weapon": p.pick_weapon,
		"root": 0 if lost else p.root,
		"next_uid": p.next_uid,
		"bank_items": p.bank_items.duplicate(true),
		"quest_active": p.quest_active.duplicate(true),
		"quests_offered": p.quests_offered.duplicate(true),
		"quest_pinned": p.quest_pinned.duplicate(true),
		"quest_delved": p.quest_delved,
		"forge_count": p.forge_count,
		"hold_pick": p.hold_pick.duplicate(),
		"starters": starters_of(p),
	}

static func run_live() -> bool:
	return App != null and bool(App.in_dungeon)

static func _restore_holds(p: Object, d: Dictionary) -> void:
	var hv: Variant = d.get("holds", {})
	if hv is Dictionary:
		for s: String in p.SLOTS:
			if hv.has(s) and hv[s] is Array:
				p.holds[s] = (hv[s] as Array).duplicate(true)

static func _restore_skills(p: Object, d: Dictionary) -> void:
	var sp: Variant = d.get("skills_perm", {})
	if sp is Dictionary:
		for id: String in p.SKILLS:
			p.skills_perm[id] = float(sp.get(id, 0.0))

static func _restore_scalars(p: Object, d: Dictionary) -> void:
	p.deepest = maxi(1, int(d.get("deepest", 1)))
	p.start_floor = clampi(int(d.get("start_floor", 1)), 1, p.deepest)
	p.tool_type = str(d.get("tool_type", "pickaxe"))
	p.pick_weapon = str(d.get("pick_weapon", "great_axe"))
	p.root = int(d.get("root", 0))
	p.next_uid = maxi(1, int(d.get("next_uid", 1)))

static func _restore_slots(p: Object, d: Dictionary) -> void:
	var slv: Variant = d.get("slots", {})
	if slv is Dictionary:
		for s3: String in p.SLOTS:
			if slv.has(s3) and slv[s3] is Dictionary:
				p.slots[s3] = (slv[s3] as Dictionary).duplicate(true)

static func _restore_bank(p: Object, d: Dictionary) -> void:
	var bi: Variant = d.get("bank_items", [])
	if bi is Array:
		p.bank_items = bi.duplicate(true)

static func _restore_quests(p: Object, d: Dictionary) -> void:
	var qa: Variant = d.get("quest_active", {})
	if qa is Dictionary:
		p.quest_active = qa.duplicate(true)
	var qo: Variant = d.get("quests_offered", [])
	if qo is Array:
		p.quests_offered = (qo as Array).duplicate(true)
	var qp: Variant = d.get("quest_pinned", [])
	if qp is Array:
		p.quest_pinned = (qp as Array).duplicate(true)
	else:
		p.quest_pinned = []
	p.quest_delved = bool(d.get("quest_delved", false))
	p.forge_count = int(d.get("forge_count", 0))

static func _restore_named_quest(p: Object) -> void:
	if str(p.quest_active.get("kind", "")) == "named":
		App.quest_named_type = str(p.quest_active.get("type", ""))
		App.quest_named_name = str(p.quest_active.get("nname", ""))
	else:
		App.quest_named_type = ""
		App.quest_named_name = ""

static func _restore_meta_tail(p: Object, d: Dictionary) -> void:
	var hpicks: Variant = d.get("hold_pick", {})
	if hpicks is Dictionary:
		p.hold_pick = (hpicks as Dictionary).duplicate(true)
	var st: Variant = d.get("starters", {})
	if st is Dictionary:
		p.starters = (st as Dictionary).duplicate(true)
	else:
		p.starters = {}
	_restore_named_quest(p)

static func from_meta(p: Object, d: Dictionary) -> void:
	p.reset_meta()
	_restore_holds(p, d)
	_restore_skills(p, d)
	_restore_scalars(p, d)
	_restore_slots(p, d)
	_restore_bank(p, d)
	_restore_quests(p, d)
	_restore_meta_tail(p, d)
