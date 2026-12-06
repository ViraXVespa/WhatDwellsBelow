extends Object

## Sample dynamic HUD values; repaint individual elements only when their inputs change.

const Prompts := preload("res://scripts/input/prompts.gd")
const PromptView := preload("res://scripts/ui/prompt_view.gd")
const Look := preload("res://scripts/input/look_ctrl.gd")
const View := preload("res://scripts/ui/hud/hud_view.gd")
const Icons := preload("res://scripts/ui/gear_icons.gd")
const Threat := preload("res://scripts/combat/threat.gd")

const Boss := preload("res://scripts/ui/hud/act_boss.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")
static func _refresh_layout(host: CanvasLayer) -> void:
	var lay_key: Vector3 = Vector3(App.hud_scale * View.UiText.play_scale(), host.get_viewport().get_visible_rect().size.x, host.get_viewport().get_visible_rect().size.y)
	var chrome_key: Vector2 = Vector2(float(App.mini_px), float(App.mini_opacity))
	if lay_key != host._lay_key or chrome_key != host._chrome_key:
		host._lay_key = lay_key
		host._chrome_key = chrome_key
		View.layout(host)
		host._state.clear()

static func _sample_player(player: Node) -> Dictionary:
	var hp := 1.0
	var maxh := 1.0
	var dash := 0.0
	var spec := 0.0
	var atk_now := 0
	if player:
		hp = float(player.get("hp"))
		maxh = maxf(1.0, float(player.get("max_hp")))
		var dcd := float(player.get("dash_cd"))
		dash = 1.0 - clampf(dcd / maxf(0.05, App.bal.dash_cooldown), 0.0, 1.0)
		atk_now = int(player.get("atk_state"))
		if atk_now == 2 or atk_now == 3:
			spec = 0.0
		else:
			spec = 1.0 - clampf(float(player.get("special_cd")) / maxf(0.05, App.bal.special_recovery), 0.0, 1.0)
	var mana_now: float = float(App.prog.mana)
	var mana_cap: float = maxf(1.0, App.prog.mana_max())
	if atk_now == 0:
		spec = minf(spec, mana_now / maxf(1.0, float(App.bal.special_mana)))
	return {"hp": hp, "maxh": maxh, "dash": dash, "spec": spec, "mana_now": mana_now, "mana_cap": mana_cap}

static func _paint_bars(host: CanvasLayer, s: Dictionary, hp_frac: float) -> void:
	var inner: float = View.BAR_INSET * 2.0
	fill(host.hp_fill, host.HP_W - inner, hp_frac)
	fill(host.mana_fill, host.MANA_W - inner, float(s["mana_now"]) / float(s["mana_cap"]))
	fill(host.dash_fill, host.DASH_W - inner, float(s["dash"]))
	fill(host.spec_fill, host.SPEC_W - inner, float(s["spec"]))

static func _paint_labels(host: CanvasLayer, s: Dictionary) -> void:
	var locale: String = TranslationServer.get_locale()
	var hp: float = float(s["hp"])
	var maxh: float = float(s["maxh"])
	var mana_now: float = float(s["mana_now"])
	var mana_cap: float = float(s["mana_cap"])
	var clv: int = App.prog.combat_lv()
	var slv: int = App.prog.style_lv()
	if changed(host, "hp", [int(hp), int(maxh), locale]):
		host.hp_lab.text = LocS.translate("hud_act.text") % [int(hp), int(maxh)]
	if changed(host, "mana", [int(mana_now), int(mana_cap), locale]):
		host.mana_lab.text = LocS.translate("hud_act.text") % [int(mana_now), int(mana_cap)]
	if changed(host, "level", [clv, slv, App.weapon, locale]):
		host.lvl.text = LocS.translate("hud_act.level") % [clv, style_name(), slv] if slv < clv else LocS.translate("hud_act.level_2") % clv
	if changed(host, "resources", [App.gold, App.ore, App.wood, locale]):
		host.res.text = LocS.translate("hud_act.g_ore_wood") % [App.gold, App.ore, App.wood]
	if changed(host, "floor", [App.floor_n, locale]):
		host.floor_lab.text = LocS.translate("hud_act.f") % App.floor_n
	if changed(host, "shrine", [ceili(App.shrine_t), App.bal.shrine_dmg, locale]):
		host.shrine_icon.visible = App.shrine_t > 0.0
		host.shrine_lab.visible = App.shrine_t > 0.0
		if App.shrine_t > 0.0:
			host.shrine_lab.text = LocS.translate("hud_act.shrine_s") % [int(App.bal.shrine_dmg * 100.0), ceili(App.shrine_t)]

static func _paint_consumables(host: CanvasLayer) -> void:
	var locale: String = TranslationServer.get_locale()
	var pot: Dictionary = App.prog.slots.get("potion", {})
	var pn: int = int(pot.get("stack", 0))
	var pcd: float = App.prog.potion_cd
	var pmax: float = maxf(0.05, App.bal.potion_cooldown)
	if changed(host, "potion", [pn, pot.is_empty(), locale]):
		paint_potion(host, pot, pn)
	paint_sweep(host.pot_timer, 0.0 if pcd <= 0.0 else pcd / pmax)
	var food_it: Dictionary = _shown_food()
	var food_stack: int = int(food_it.get("stack", 0))
	var food_remain: float = float(App.prog.food_t)
	if changed(host, "food", [food_stack, str(food_it.get("food", "")), food_it.is_empty(), locale]):
		paint_food(host, food_it, food_stack)
	paint_sweep(host.food_timer, 0.0 if food_remain <= 0.0 else food_remain / maxf(0.05, _food_span(food_it, food_remain)))

static func _paint_toast(host: CanvasLayer) -> void:
	var toast: String = App.toast_msg if App.toast_t > 0.0 else ""
	if changed(host, "toast", toast):
		host.toast.text = toast

static func refresh(host: CanvasLayer, player: Node, dungeon: Node) -> void:
	_refresh_layout(host)
	View.load_portrait(host)
	var s: Dictionary = _sample_player(player)
	var hp_frac: float = float(s["hp"]) / float(s["maxh"])
	_paint_bars(host, s, hp_frac)
	_paint_labels(host, s)
	_paint_consumables(host)
	paint_prompt(host)
	paint_gem(host, dungeon)
	paint_look(host)
	_paint_toast(host)
	View.paint_wounds(host, hp_frac)
	View.paint_border(host, hp_frac)
	boss(host, dungeon, player)
	if host.fps_lab and host.fps_lab.text != "":
		host.fps_lab.text = ""

## Snapshots reconcile direct resource/dictionary writes as well as setters. No scene walk.
static func changed(host: CanvasLayer, key: String, value: Variant) -> bool:
	return Boss.changed(host, key, value)

static func paint_potion(host: CanvasLayer, it: Dictionary, count: int) -> void:
	host.pot_icon.texture = Icons.tex_for_slot("potion", _as_slot("potion", it))
	host.pot_icon.modulate = Color(1, 1, 1, 1) if count > 0 else Color(0.62, 0.62, 0.62, 0.9)
	host.pot_lab.text = LocS.translate("hud_act.stack_x") % count if count > 0 else ""

static func paint_food(host: CanvasLayer, it: Dictionary, count: int) -> void:
	host.food_icon.texture = Icons.tex_for_slot("food", _as_slot("food", it))
	host.food_icon.modulate = Color(1, 1, 1, 1) if not it.is_empty() else Color(0.62, 0.62, 0.62, 0.9)
	host.food_lab.text = LocS.translate("hud_act.stack_x") % count if count > 0 else ""

static func paint_sweep(bar: TextureProgressBar, frac: float) -> void:
	if bar == null:
		return
	var on: bool = frac > 0.001
	if bar.visible != on:
		bar.visible = on
	if on and not is_equal_approx(float(bar.value), frac):
		bar.value = frac

static func _as_slot(slot: String, it: Dictionary) -> Dictionary:
	if it.is_empty():
		return it
	if str(it.get("slot", "")) == slot or str(it.get("kind", "")) == slot:
		return it
	var copy: Dictionary = it.duplicate()
	copy["slot"] = slot
	return copy

static func _shown_food() -> Dictionary:
	var it: Dictionary = App.prog.slots.get("food", {})
	if not it.is_empty():
		return it
	if App.prog.food_t > 0.0 and str(App.prog.food_id) != "":
		return {"slot": "food", "kind": "food", "food": App.prog.food_id}
	return {}

static func _food_span(it: Dictionary, remain: float) -> float:
	var secs: float = float(App.bal.food_hot_y)
	if str(it.get("food", "")) == str(App.prog.food_id):
		var item_secs: float = float(it.get("heal_secs", 0.0))
		if item_secs > 0.0:
			secs = item_secs
	return maxf(secs, remain)

static func paint_look(host: CanvasLayer) -> void:
	if not changed(host, "look", [Look.blocked(), Look.map_open(), Look.mode, TranslationServer.get_locale()]):
		return
	if host.look_lab == null:
		return
	if Look.blocked():
		host.look_lab.text = ""
		return
	if Look.map_open():
		host.look_lab.text = LocS.translate("hud_act.look_rs_zoom_map") if Look.mode else LocS.translate("hud_act.look_rs_pan_map")
		return
	host.look_lab.text = LocS.translate("hud_act.look_rs_zoom_hud") if Look.mode else ""

static func paint_prompt(host: CanvasLayer) -> void:
	var text := str(App.interact_prompt)
	var scheme: String = Prompts.scheme()
	if not changed(host, "prompt", [text, scheme, App.interact_locked, View.UiText.frame_scale(), View.UiText.applied(), TranslationServer.get_locale()]):
		return
	host.prompt_row.set_meta("prompt_tap", false)
	if text == "":
		PromptView.fill(host.prompt_row, [])
		View.fit_prompt_back(host)
		return
	# The strip already scales by play_scale(); keep the row's own font at its pre-DPR size (16 x frame_scale()).
	var px: int = maxi(1, int(round(16.0 * View.UiText.frame_scale() / maxf(View.UiText.applied(), 0.001))))
	if App.interact_locked:
		PromptView.fill(host.prompt_row, [{"text": text}], px, View.STRIP_INK)
	else:
		PromptView.fill(host.prompt_row, [{"action": "interact", "verb": text}], px, View.STRIP_INK)
	View.fit_prompt_back(host)

static func style_name() -> String:
	if App.weapon == "staff":
		return LocS.translate("hud_act.style_magic")
	if App.weapon == "longbow":
		return LocS.translate("hud_act.style_ranged")
	return LocS.translate("hud_act.style_melee")

static func paint_gem(host: CanvasLayer, dungeon: Node) -> void:
	Boss.paint_gem(host, dungeon)

static func gem_color(dungeon: Node) -> Color:
	return Boss.gem_color(dungeon)

static func fill(r: ColorRect, w: float, t: float) -> void:
	Boss.fill(r, w, t)

static func boss(host: CanvasLayer, dungeon: Node, player: Node) -> void:
	Boss.boss(host, dungeon, player)
