extends RefCounted

const Dbg := preload("res://scripts/app/dbg.gd")
const T := preload("res://scripts/data/tunables.gd")
const Facing := preload("res://scripts/world/facing.gd")
const SpriteFilt := preload("res://scripts/world/sprite_filter.gd")
const Load := preload("res://scripts/world/player/anim_load.gd")
const Frame := preload("res://scripts/world/player/anim_frame.gd")
const LOC_IDLE := 0
const LOC_START := 1
const LOC_LOOP := 2
const LOC_STOP := 3

static func _locomotion(host: Node, key: String, moving: bool, delta: float) -> Texture2D:
	if moving or host.loc_state != LOC_IDLE:
		Load.ensure_loco(host, key)
	var start_f: Array = Frame.clip(host.idle_to_walk, key)
	var loop_f: Array = Frame.clip(host.walk, key)
	var stop_f: Array = Frame.clip(host.walk_to_idle, key)
	if moving:
		var tex: Texture2D = _moving_frame(host, delta, start_f, loop_f)
		if tex != null:
			return tex
	else:
		var tex2: Texture2D = _stopping_frame(host, delta, start_f, loop_f, stop_f)
		if tex2 != null:
			return tex2
		host.walk_t = 0.0
	return Frame.pose_tex(host, key)

static func _moving_frame(host: Node, delta: float, start_f: Array, loop_f: Array) -> Texture2D:
	if host.loc_state == LOC_IDLE or host.loc_state == LOC_STOP:
		host.loc_state = LOC_START if not start_f.is_empty() else LOC_LOOP
		Dbg.hitch("loco_walk" if host.loc_state == LOC_START else "loco_cycle")
		host.loc_t = 0.0
		host.walk_t = 0.0
		host.loc_foot = 0
		host.loc_rev = false
		host.loc_from = 0
	if host.loc_state == LOC_START:
		host.loc_t += delta
		var idx := int(host.loc_t * T.WALK_FPS)
		if idx >= start_f.size():
			host.loc_state = LOC_LOOP
			Dbg.hitch("loco_cycle")
			host.walk_t = 0.0
			host.loc_foot = 0
			host.loc_from = 0
		else:
			host.loc_from = idx
			return start_f[idx]
	if host.loc_state == LOC_LOOP and not loop_f.is_empty():
		host.walk_t += delta
		var li: int = int(host.walk_t * T.WALK_FPS) % loop_f.size()
		host.loc_from = li
		host.loc_foot = 0 if li * 2 < loop_f.size() else 1
		return loop_f[li]
	return null

static func _stopping_frame(host: Node, delta: float, start_f: Array, loop_f: Array, stop_f: Array) -> Texture2D:
	if host.loc_state == LOC_START:
		# Same foot as the start clip. Play the already-shown idle_to_walk segment backward.
		host.loc_rev = true
		host.loc_state = LOC_STOP
		Dbg.hitch("loco_idle")
		host.loc_t = 0.0
	elif host.loc_state == LOC_LOOP:
		_stop_from_loop(host, start_f, loop_f, stop_f)
	if host.loc_state != LOC_STOP:
		return null
	host.loc_t += delta
	var idx2 := int(host.loc_t * T.WALK_FPS)
	if host.loc_rev and not start_f.is_empty():
		var span := maxi(1, host.loc_from + 1)
		if idx2 >= span:
			host.loc_state = LOC_IDLE
		else:
			return start_f[mini(start_f.size() - 1, span - 1 - idx2)]
	elif not stop_f.is_empty():
		var si := clampi(host.loc_from, 0, stop_f.size() - 1)
		if idx2 >= stop_f.size() - si:
			host.loc_state = LOC_IDLE
		else:
			return stop_f[si + idx2]
	else:
		host.loc_state = LOC_IDLE
	return null

static func _stop_from_loop(host: Node, start_f: Array, loop_f: Array, stop_f: Array) -> void:
	# First foot -> idle_to_walk backward. Opposite foot -> walk_to_idle forward.
	# If that clip is missing, use the other clip in the direction that ends on idle.
	host.loc_rev = host.loc_foot == 0
	if host.loc_rev:
		if start_f.is_empty() and not stop_f.is_empty():
			host.loc_rev = false
			host.loc_from = Frame.stop_from(host.loc_from, loop_f.size(), stop_f.size())
		else:
			host.loc_from = maxi(0, start_f.size() - 1)
	else:
		if stop_f.is_empty() and not start_f.is_empty():
			host.loc_rev = true
			host.loc_from = maxi(0, start_f.size() - 1)
		else:
			host.loc_from = Frame.stop_from(host.loc_from, loop_f.size(), stop_f.size())
	host.loc_state = LOC_STOP
	Dbg.hitch("loco_idle")
	host.loc_t = 0.0
	host.walk_t = 0.0

static func apply_facing(host: Node, delta: float) -> void:
	var prev_face: String = str(host.facing_key)
	var key: String = Facing.from_aim(host.aim_dir)
	if prev_face != key:
		Dbg.hitch("face_" + key)
	host.facing_key = key
	if _apply_exit(host, key):
		return
	var tex: Texture2D = _attack_tex(host, key)
	var planar := Vector2(host.velocity.x, host.velocity.z)
	var moving: bool = planar.length() > T.MOVE_EPS and host.dash_t <= 0.0 and host.atk_state == host.ATK_NONE and host.gathering == null
	if tex == null:
		tex = _locomotion(host, key, moving, delta)
	if tex:
		Frame.apply_tex(host, tex)

static func _apply_exit(host: Node, key: String) -> bool:
	if not host.exiting:
		return false
	var tex: Texture2D = null
	var frames: Array = Frame.clip(host.death if host.exit_cond == "death" else host.dispel, key)
	if not frames.is_empty():
		tex = frames[mini(frames.size() - 1, int(host.exit_t * 8.0))]
	elif host.idle.has(key):
		tex = host.idle[key]
	if tex:
		Frame.apply_tex(host, tex)
	return true

static func _needs_attack_clip(host: Node) -> bool:
	return (
		host.atk_state == host.ATK_WIND
		or host.atk_state == host.ATK_ACT
		or host.atk_state == host.ATK_REC
		or host.atk_state == host.ATK_BASIC
		or host.gathering != null
	)

static func _attack_tex(host: Node, key: String) -> Texture2D:
	if _needs_attack_clip(host):
		Load.ensure_attack(host, key)
	if host.atk_state == host.ATK_WIND or host.atk_state == host.ATK_ACT or host.atk_state == host.ATK_REC:
		return _special_tex(host, key)
	if host.gathering != null:
		return _gather_tex(host, key)
	if host.atk_state == host.ATK_BASIC:
		return _basic_tex(host, key)
	return null

static func _special_tex(host: Node, key: String) -> Texture2D:
	var frames: Array = Frame.clip(host.special, key)
	if frames.is_empty():
		frames = Frame.clip(host.attack, key)
	if frames.is_empty():
		return null
	var idx := mini(frames.size() - 1, int(host.atk_t * App.bal.atk_fps))
	return frames[idx]

static func _gather_tex(host: Node, key: String) -> Texture2D:
	var frames: Array = Frame.clip(host.gather, key)
	if frames.is_empty():
		frames = Frame.clip(host.attack, key)
	if frames.is_empty():
		return null
	var idx := mini(frames.size() - 1, int(host.gather_t * 6.0) % frames.size())
	return frames[idx]

static func _basic_tex(host: Node, key: String) -> Texture2D:
	var frames: Array = Frame.clip(host.attack, key)
	if frames.is_empty():
		return null
	var n: int = frames.size()
	var dur: float = host._basic_duration()
	var idx: int = 0
	if n > 1 and dur > 0.0:
		idx = clampi(int(host.atk_t / dur * float(n - 1)), 0, n - 1)
	var tex: Texture2D = frames[idx]
	host.atk_i = idx
	return tex
