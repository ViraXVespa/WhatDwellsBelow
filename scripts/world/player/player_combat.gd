extends Object

const BowMode := preload("res://scripts/world/bow_mode.gd")

static var _setup_s: GDScript

static func _setup() -> GDScript:
	if _setup_s == null:
		_setup_s = load("res://scripts/world/player/player_setup.gd") as GDScript
	return _setup_s

static func try_dash(p: CharacterBody3D, move: Vector2) -> void:
	_setup().ensure_combat_fx(p)
	if App.ui_open or p.interact_lock > 0.0:
		return
	if p.dash_t > 0.0:
		return
	if not (p._ai_just("dash") or App.pad_just("dash")):
		return
	if p.dash_cd > 0.0:
		return
	if move.length() > 0.2:
		p.dash_dir = move.normalized()
	elif p.aim_dir.length() > 0.2:
		p.dash_dir = p.aim_dir
	p.dash_t = App.bal.dash_duration
	p.dash_cd = App.bal.dash_cooldown
	p.iframe = App.bal.dash_duration
	App.sfx("dash")
	if App.tel:
		App.tel.note_dash()

## The special can start: idle, not dashing, off cooldown, mana to pay.
static func _special_ready(p: CharacterBody3D) -> bool:
	if p.atk_state != p.ATK_NONE or p.dash_t > 0.0 or p.special_cd > 0.0:
		return false
	return float(App.prog.mana) >= float(App.bal.special_mana)

static func try_special(p: CharacterBody3D) -> void:
	_setup().ensure_combat_fx(p)
	var held: bool = p._ai_held("special") or App.pad_held("special")
	if App.ui_open:
		p.special_held = held
		return
	var pressed: bool = held and not p.special_held
	p.special_held = held
	if not pressed or not _special_ready(p):
		return
	p.atk_state = p.ATK_WIND
	p.atk_t = 0.0
	p.hit_done = false
	p.spec_point = p._special_point()
	p._draw_special_tele(false)
	if App.tel:
		App.tel.note_special(false)

static func try_basic(p: CharacterBody3D) -> void:
	_setup().ensure_combat_fx(p)
	if App.ui_open:
		return
	if p.atk_state != p.ATK_NONE or p.dash_t > 0.0:
		return
	if not (p._ai_held("attack") or App.pad_held("attack") or BowMode.fire_held()):
		return
	p.atk_state = p.ATK_BASIC
	p.atk_t = 0.0
	p.hit_done = false
	p._draw_basic_tele(false)

static func advance_attack(p: CharacterBody3D, delta: float) -> void:
	if p.atk_state == p.ATK_NONE:
		if p.telegraph:
			p.telegraph.hide_now()
		return
	p.atk_t += delta
	if p.atk_state == p.ATK_BASIC:
		_advance_basic(p)
		return
	if p.atk_state == p.ATK_WIND:
		_advance_wind(p)
		return
	if p.atk_state == p.ATK_ACT:
		_advance_act(p)
		return
	if p.atk_state == p.ATK_REC:
		_advance_rec(p)

static func _advance_basic(p: CharacterBody3D) -> void:
	var dur: float = p._basic_duration()
	var hit_at: float = dur * p._hit_norm()
	if not p.hit_done and p.atk_t >= hit_at:
		p.hit_done = true
		p._draw_basic_tele(true)
		p._apply_basic()
	if p.atk_t >= dur:
		p.atk_state = p.ATK_NONE
		if p.telegraph:
			p.telegraph.hide_now()

static func _advance_wind(p: CharacterBody3D) -> void:
	p._draw_special_tele(false)
	if p.atk_t < App.bal.special_windup:
		return
	if not App.prog.spend_mana(float(App.bal.special_mana)):
		p.atk_state = p.ATK_NONE
		p.atk_t = 0.0
		if p.telegraph:
			p.telegraph.hide_now()
		return
	p.atk_state = p.ATK_ACT
	p.atk_t = 0.0
	p._draw_special_tele(true)
	p._apply_special()

static func _advance_act(p: CharacterBody3D) -> void:
	if p.atk_t < 0.16:
		return
	p.atk_state = p.ATK_REC
	p.special_cd = App.bal.special_recovery
	p.atk_t = 0.0
	if p.telegraph:
		p.telegraph.hide_now()

static func _advance_rec(p: CharacterBody3D) -> void:
	if p.atk_t >= p._basic_duration():
		p.atk_state = p.ATK_NONE

static func basic_duration() -> float:
	var rate: float = App.bal.axe_rate
	if App.weapon == "staff":
		rate = App.bal.staff_rate
	elif App.weapon == "longbow":
		rate = App.bal.bow_rate
	rate *= 1.0 + App.gear("atk_spd")
	return 1.0 / maxf(0.2, rate)

static func hit_norm() -> float:
	if App.weapon == "staff":
		return App.bal.staff_hit_norm
	if App.weapon == "longbow":
		return App.bal.bow_hit_norm
	return App.bal.axe_hit_norm

static func update_aim_line(p: CharacterBody3D) -> void:
	if p.aim_line == null:
		return
	var bow_spec: bool = App.weapon == "longbow" and (p.atk_state == p.ATK_WIND or p.atk_state == p.ATK_ACT)
	var on: bool = (bool(App.bal.aim_line_on) or BowMode.aiming()) and not bow_spec
	var length: float = App.bal.aim_line_length
	if App.bal.aim_line_use_weapon_range:
		length = p._weapon_reach()
	if App.weapon == "longbow":
		length = App.bal.bow_range + App.gear("atk_range")
	p.aim_line.update_line(p.global_position, p.aim_dir, length, App.bal.aim_line_width, App.bal.aim_line_opacity, on)
static func weapon_reach() -> float:
	var extra: float = App.gear("atk_range")
	if App.weapon == "great_axe":
		return maxf(App.bal.axe_range, App.bal.slam_radius) + extra
	if App.weapon == "staff":
		return maxf(App.bal.staff_range, App.bal.staff_special_radius) + extra
	return maxf(App.bal.bow_range, App.bal.bow_special_range) + extra

static func update_aura(p: CharacterBody3D, delta: float) -> void:
	if p.aura == null:
		return
	var a: float = 0.55 if App.adrenaline else 0.0
	if absf(p.aura.modulate.a - a) < 0.01 and not App.adrenaline:
		return
	p.aura.modulate.a = move_toward(p.aura.modulate.a, a, delta * 3.0)
	p.aura.visible = p.aura.modulate.a > 0.02
	if p.aura.visible:
		p.aura.rotate_y(delta * 2.4)
		if p.body:
			p.aura.texture = p.body.texture
			p.aura.pixel_size = p.body.pixel_size * 1.15
			p.aura.position.y = p.body.position.y
