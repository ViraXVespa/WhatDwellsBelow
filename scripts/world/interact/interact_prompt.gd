extends Object

## Prompt / title refresh for world interactables.

const LocS := preload("res://scripts/localization/app_loc.gd")
const PROMPT_KEYS: Dictionary = {
	"anvil": "common.anvil",
	"quest_board": "interact_prompt.guild_tasks",
	"receptionist": "interact_prompt.talk_guild_work",
	"vendor": "interact_prompt.vendor_stall",
	"dumpster": "interact_prompt.read_the_dumpster",
	"billboard": "common.controls_billboard",
	"quest_item": "interact_prompt.take_the_guild_cache",
	"shop": "common.ghost_shop",
	"lever": "interact_prompt.pull_lever",
	"plate": "interact_prompt.step_the_plate",
}
const TITLE_KEYS: Dictionary = {
	"crystal": "common.floor_crystal",
	"loadout_crystal": "common.floor_crystal",
	"anvil": "interact_prompt.title_anvil",
	"quest_board": "interact_prompt.notice_board",
	"receptionist": "interact_prompt.title_reception",
	"vendor": "interact_prompt.title_vendor",
	"dumpster": "interact_prompt.title_dumpster",
	"billboard": "interact_prompt.title_controls",
	"quest_item": "interact_prompt.quest_cache",
	"chest": "interact_prompt.boss_chest",
	"base_chest": "interact_prompt.title_chest",
	"puzzle_chest": "interact_prompt.title_cache",
	"shrine": "interact_prompt.title_shrine",
	"campfire": "interact_prompt.title_campfire",
	"shop": "interact_prompt.ghost_shop",
	"lever": "interact_prompt.title_lever",
	"plate": "interact_prompt.title_plate",
}

static func refresh(host: Node3D) -> void:
	host.prompt = _prompt_for(host)
	host.prompt_locked = _prompt_locked(host)
	_update_label(host)

static func _stairs_prompt(host: Node3D) -> String:
	host.locked = not App.boss_dead
	return LocS.translate("interact_prompt.locked_defeat_the_guardian") if host.locked else LocS.translate("interact_prompt.descend")

static func _shrine_prompt(host: Node3D) -> String:
	return LocS.translate("interact_prompt.already_used") if host.used else LocS.translate("interact_prompt.pray_dmg") % int(App.bal.shrine_dmg * 100.0)

static func _campfire_prompt(host: Node3D) -> String:
	return LocS.translate("interact_prompt.the_fire_is_spent") if host.used else LocS.translate("interact_prompt.sit_heal")

static func _gate_prompt(host: Node3D) -> String:
	return LocS.translate("interact_prompt.spent_the_portal_is_dark") if host.used else LocS.translate("common.extraction_gate")

static func _prompt_for(host: Node3D) -> String:
	if host.kind == "stairs":
		return _stairs_prompt(host)
	if host.kind == "loadout_crystal":
		host.locked = false
		return LocS.translate("interact_prompt.loadout_enter_dungeon")
	if host.kind == "shrine":
		return _shrine_prompt(host)
	if host.kind == "campfire":
		return _campfire_prompt(host)
	if host.kind == "extract_gate":
		return _gate_prompt(host)
	if host.kind == "gate":
		return ""
	if host.kind.ends_with("chest"):
		return _chest_prompt(host)
	if PROMPT_KEYS.has(host.kind):
		return LocS.translate(str(PROMPT_KEYS[host.kind]))
	return LocS.translate("interact_prompt.interact")

static func _chest_prompt(host: Node3D) -> String:
	if host.used:
		return LocS.translate("common.empty")
	if host.hidden:
		return ""
	return LocS.translate("interact_prompt.open_chest")

static func _prompt_locked(host: Node3D) -> bool:
	if host.kind == "stairs" and host.locked:
		return true
	if not host.used:
		return false
	return host.kind in ["shrine", "campfire", "extract_gate"] or host.kind.ends_with("chest")

static func _update_label(host: Node3D) -> void:
	if host.label == null:
		return
	host.label.text = title(host)
	if host.hidden:
		host.label.visible = false
	host.label.modulate = Color(0.95, 0.75, 0.35) if host.locked or host.used else Color(0.75, 0.95, 0.85)

static func title(host: Node3D) -> String:
	if host.kind == "stairs":
		return LocS.translate("interact_prompt.title_stairs") if not host.locked else LocS.translate("interact_prompt.locked_stairs")
	if host.kind == "extract_gate":
		return LocS.translate("interact_prompt.extraction_gate") if not host.used else LocS.translate("interact_prompt.dead_gate")
	if host.kind == "gate":
		return LocS.translate("interact_prompt.title_gate") if not host.open else LocS.translate("interact_prompt.title_open")
	if TITLE_KEYS.has(host.kind):
		return LocS.translate(str(TITLE_KEYS[host.kind]))
	return host.kind
