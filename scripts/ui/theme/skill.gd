extends Object

## Split from theme.gd: skill_row_sb, skill_row, skill_name....

const UiText := preload("res://scripts/ui/ui_text.gd")
const Box := preload("res://scripts/ui/theme/box.gd")
const Ink := preload("res://scripts/ui/theme/ink.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static func skill_row_sb(lit: bool) -> StyleBoxFlat:
	var s: StyleBoxFlat = Box._box(Ink.PAPER_DEEP, Ink.INK, 1, 3) if lit else Box._box(Ink.PAPER, Ink.RULE_QUIET, 1, 1)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 10
	return s

static func skill_row() -> PanelContainer:
	var p := PanelContainer.new()
	p.focus_mode = Control.FOCUS_ALL
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = UiText.min_size(0.0, 52.0)
	p.add_theme_stylebox_override("panel", skill_row_sb(false))
	return p

const _NAME_KEY := {
	"axe": "common.great_axe",
	"staff": "skill.staff",
	"bow": "skill.bow",
	"str": "skill.str",
	"mag": "skill.mag",
	"rng": "skill.rng",
	"def": "skill.def",
	"hp": "skill.hp",
	"mine": "skill.mine",
	"wood": "skill.wood",
	"smith": "skill.smith",
}

static func skill_name(id: String) -> String:
	if not _NAME_KEY.has(id):
		return id
	return LocS.translate(String(_NAME_KEY[id]))

static func _pct(v: float) -> String:
	return "%d%%" % int(round(v * 100.0))

## Tip keys per weapon skill (now, per level) and per style skill (now); same wording pattern, different weapon.
const _WEAPON_TIP := {
	"axe": ["theme.now_great_axe_damage_great", "theme.each_level_after_1_great"],
	"staff": ["theme.now_staff_damage_staff_special", "theme.each_level_after_1_staff"],
	"bow": ["theme.now_longbow_damage_longbow_speci", "theme.each_level_after_1_longbow"],
}
const _STYLE_TIP := {
	"str": "theme.now_melee_style_damage_great",
	"mag": "theme.now_magic_style_damage_staff",
	"rng": "theme.now_ranged_style_damage_longbow",
}

## Tip keys per gather skill (now, per level); same wording pattern, different skill.
const _GATHER_TIP := {
	"mine": ["theme.now_mining_success_chance", "theme.each_level_mining_success_chance"],
	"wood": ["theme.now_woodcutting_success_chance", "theme.each_level_woodcutting_success_c"],
}

## [now, per] for one weapon skill.
static func _tip_weapon(id: String, ranks: int) -> Array:
	var wk: Array = _WEAPON_TIP[id]
	var wpn := float(App.bal.skill_dmg_weapon)
	var spec := float(App.bal.skill_special_bonus)
	var now: String = LocS.translate("common.now_no_damage_bonus_yet") if ranks <= 0 else LocS.translate(wk[0]) % [_pct(ranks * wpn), _pct(ranks * spec)]
	var per: String = LocS.translate(wk[1]) % [_pct(wpn), _pct(spec)]
	return [now, per]

## [now, per] for one style skill.
static func _tip_style(id: String, ranks: int) -> Array:
	var sty := float(App.bal.skill_dmg_style)
	var now: String = LocS.translate("common.now_no_style_bonus_yet") if ranks <= 0 else LocS.translate(_STYLE_TIP[id]) % _pct(ranks * sty)
	var per: String = LocS.translate("common.each_level_after_1_style") % _pct(sty)
	return [now, per]

## [now, per] for one gather skill.
static func _tip_gather(id: String, lv: int) -> Array:
	var gk: Array = _GATHER_TIP[id]
	var chance: float = float(App.bal.skill_gather)
	return [LocS.translate(gk[0]) % _pct(float(lv) * chance), LocS.translate(gk[1]) % _pct(chance)]

## [now, per] for def / hp / smith and anything unlisted.
static func _tip_other(id: String, ranks: int, lv: int) -> Array:
	match id:
		"def":
			var dnow := float(ranks) * float(App.bal.skill_def_per_lv)
			var now: String = LocS.translate("theme.now_no_defense_bonus_yet") if ranks <= 0 else LocS.translate("theme.now_defense") % dnow
			return [now, LocS.translate("theme.each_level_after_1_defense") % float(App.bal.skill_def_per_lv)]
		"hp":
			var hnow := int(round(float(ranks) * float(App.bal.skill_hp_per_lv)))
			var now_hp: String = LocS.translate("theme.now_no_hitpoints_bonus_yet") if ranks <= 0 else LocS.translate("theme.now_max_hp") % hnow
			return [now_hp, LocS.translate("theme.each_level_after_1_max") % int(round(float(App.bal.skill_hp_per_lv)))]
		"smith":
			var speed := 1.0 + float(ranks) * 0.12
			var extra := int(lv / 4.0)
			return [LocS.translate("theme.now_forge_cost_g_ore") % [lv * 2, lv, speed, extra], LocS.translate("theme.each_level_2g_1_ore")]
	return [LocS.translate("theme.now_no_listed_bonus"), LocS.translate("theme.no_per_level_bonus_is")]

static func skill_tip(id: String, lv: int) -> String:
	lv = maxi(1, lv)
	var ranks := maxi(0, lv - 1)
	var pair: Array
	if _WEAPON_TIP.has(id):
		pair = _tip_weapon(id, ranks)
	elif _STYLE_TIP.has(id):
		pair = _tip_style(id, ranks)
	elif _GATHER_TIP.has(id):
		pair = _tip_gather(id, lv)
	else:
		pair = _tip_other(id, ranks, lv)
	return LocS.translate("theme.level") % [skill_name(id), lv, pair[0], pair[1]]
