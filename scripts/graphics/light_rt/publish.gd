extends Object

## Dungeon light ring maintain and publish. State stays on light_rt.gd.

const Dbg := preload("res://scripts/app/dbg.gd")
const Stamp := preload("res://scripts/graphics/light_stamp.gd")
const StampJob := preload("res://scripts/graphics/light_stamp/stamp_job.gd")
const Plan := preload("res://scripts/graphics/torch_plan.gd")
const Lights := preload("res://scripts/graphics/light_rt/lights.gd")
const Grid := preload("res://scripts/graphics/chunk_grid.gd")
const RT_PATH := "res://scripts/graphics/light_rt.gd"
## Walking restamps run in units of at most this many microseconds per frame (step, from process_floor; the first
## stamp, under the cover, runs whole).
const STAGE_US := 4000

static func maintain(host: Node) -> void:
	var rt: Variant = load(RT_PATH)
	if host == null or host.get("data") == null:
		return
	var entering: bool = _is_entering(rt)
	if rt._job != null and _handle_pending_job(host, rt, entering):
		return
	var rect: Rect2i = _ring_rect(host)
	if rect.size.x < 1 or rect.size.y < 1:
		return
	var key: String = Lights._knob_key()
	var live: String = Lights._live_key(host)
	var need_plan: bool = _plan_needed(rt, entering)
	var need_torch: bool = live != rt._live
	var need_stamp: bool = _stamp_needed(rt, rect, key)
	if not need_plan and not need_stamp and not need_torch:
		return
	_do_step(host, rt, rect, key, entering)

## Plan, then stamp, then refill: the one step maintain takes this tick.
static func _do_step(host: Node, rt: Variant, rect: Rect2i, key: String, entering: bool) -> void:
	if _plan_needed(rt, entering):
		_plan_step(host, rt, rect, entering)
		return
	if _stamp_needed(rt, rect, key):
		_stamp_step(host, rt, rect, key, entering)
		return
	Dbg.hitch("light_refill")
	Dbg.lt_dnote("light_kind", "refill")
	rt._live = Lights._live_key(host)
	_refill(host)

static func _is_entering(rt: Variant) -> bool:
	var mode := ""
	if App.present:
		mode = str(App.present.get("_mode"))
	return mode == "enter_hold" or mode == "enter_fade" or rt._rect.size.x < 1

static func _plan_needed(rt: Variant, entering: bool) -> bool:
	return rt._plan_dirty or not rt._planned or (rt._plan_partial and not entering)

static func _stamp_needed(rt: Variant, rect: Rect2i, key: String) -> bool:
	return key != rt._knob or rect != rt._rect

static func _handle_pending_job(host: Node, rt: Variant, entering: bool) -> bool:
	if not entering and Lights.plant_old:
		_advance()
		return true
	if not entering:
		# The job itself advances every frame (step); bills for newly live chunks must not wait for it.
		var live_now: String = Lights._live_key(host)
		if live_now != rt._live:
			rt._live = live_now
			_refill(host)
		return true
	rt._job = null
	rt._knob = ""
	return false

static func _plan_step(host: Node, rt: Variant, rect: Rect2i, entering: bool) -> void:
	rt._sites = Plan.build(host, rt._props, rect if entering else Rect2i())
	rt._plan_partial = entering
	Dbg.hitch("light_plan")
	Dbg.lt_dnote("light_kind", "plan")
	rt._planned = true
	rt._plan_dirty = false

static func _stamp_step(host: Node, rt: Variant, rect: Rect2i, key: String, entering: bool) -> void:
	Dbg.hitch("light_stamp")
	Dbg.lt_dnote("light_kind", "stamp")
	rt._rect = rect
	rt._knob = key
	var job: StampJob = _begin_dungeon(host, rect)
	if entering:
		job.step(-1)
		_commit(job)
	else:
		rt._job = job
		_advance()
## Under the cover, before the reveal: the entering plan only covered the first ring; build the whole floor's plan
## now, or the first maintain after the fade does it in view (~120 ms on web).
static func finish_plan(host: Node) -> void:
	var rt: Variant = load(RT_PATH)
	if host == null or host.get("data") == null or not rt._plan_partial:
		return
	rt._sites = Plan.build(host, rt._props, Rect2i())
	rt._plan_partial = false
	rt._plan_dirty = false
	Dbg.hitch("light_plan_full")

static func _begin_dungeon(host: Node, rect: Rect2i) -> RefCounted:
	var x0: int = rect.position.x
	var z0: int = rect.position.y
	var tw: int = rect.size.x
	var th: int = rect.size.y
	var solid: PackedByteArray = PackedByteArray()
	var sw: int = 0
	var sh: int = 0
	var n: int = 1
	if host.data.has("solid") and host.data["solid"] is PackedByteArray:
		solid = host.data["solid"]
		sw = int(host.data.get("solid_w", 0))
		sh = int(host.data.get("solid_h", 0))
		n = maxi(1, int(host.data.get("solid_n", 1)))
	var lights: Array = Lights._dungeon_lights(host, Rect2i(x0, z0, tw, th))
	var loops: Array = []
	if host.data.has("outline_loops") and host.data["outline_loops"] is Array:
		loops = host.data["outline_loops"]
	return Stamp.begin({
		"tw": tw, "th": th, "lights": lights, "ambient": Stamp.COL_FLOOR, "solid": solid,
		"sw": sw, "sh": sh, "n": n, "x0": x0, "z0": z0, "loops": loops,
	})

## Every dungeon frame: run STAGE_US of a pending walking restamp (maintain itself only runs on the 0.2 s stream tick).
static func step() -> void:
	var rt: Variant = load(RT_PATH)
	if rt._job != null and not Lights.plant_old:
		_advance()

static func _advance() -> void:
	var rt: Variant = load(RT_PATH)
	var job: StampJob = rt._job
	if job.step(STAGE_US):
		rt._job = null
		_commit(job)

## Swap the finished stamp in: image, origin, span and solid together, then one upload.
static func _commit(job: StampJob) -> void:
	var rt: Variant = load(RT_PATH)
	rt._img = job.image()
	rt.origin = Vector2(float(job.x0), float(job.z0))
	rt.span = Vector2(float(job.tw), float(job.th))
	rt._solid = job.solid
	rt._sw = job.sw
	rt._sh = job.sh
	rt._sn = job.n
	_keep_casts(job.x0, job.z0, job.tw, job.th, job.lights)
	# hub lift skipped: warm fill flattened the yard RT
	if rt._gpu == null:
		rt._gpu = ImageTexture.create_from_image(rt._img)
	else:
		rt._gpu.set_image(rt._img)
	Dbg.hitch("light_gpu")
	rt.tex = rt._gpu
	rt._push()
	Dbg.hitch("light_push")

static func _ring_rect(host: Node) -> Rect2i:
	var rt: Variant = load(RT_PATH)
	var stream: GDScript = Grid
	var pc: Vector2i = Lights._focus(host)
	var origin_cell: Vector2i = stream.chunk_origin(pc)
	var entering: bool = _is_entering(rt)
	var ring: int = int(stream.RING_IN) if entering else int(stream.RING_OUT)
	var chunk: int = int(stream.CHUNK)
	var map_w: int = int(host.data.w)
	var map_h: int = int(host.data.h)
	var x0: int = origin_cell.x - ring * chunk
	var z0: int = origin_cell.y - ring * chunk
	var x1: int = origin_cell.x + (ring + 1) * chunk
	var z1: int = origin_cell.y + (ring + 1) * chunk
	x0 = clampi(x0, 0, maxi(0, map_w - 1))
	z0 = clampi(z0, 0, maxi(0, map_h - 1))
	x1 = clampi(x1, x0 + 1, map_w)
	z1 = clampi(z1, z0 + 1, map_h)
	var hold: int = chunk
	if rt._rect.size.x >= chunk and rt._rect.size.y >= chunk:
		if entering:
			return rt._rect
		if _in_hold(pc, rt._rect, hold):
			return rt._rect
	return Rect2i(x0, z0, x1 - x0, z1 - z0)

## The player is still this far inside the stamped rect on every side: keep it, no restamp.
static func _in_hold(pc: Vector2i, rect: Rect2i, hold: int) -> bool:
	return pc.x >= rect.position.x + hold and pc.x < rect.end.x - hold and pc.y >= rect.position.y + hold and pc.y < rect.end.y - hold
static func _refill(host: Node) -> void:
	var rt: Variant = load(RT_PATH)
	if rt._bill == null:
		rt._bill = load("res://scripts/graphics/torch_bill.gd") as GDScript
	var stream: GDScript = Grid
	rt._bill.refill(host, rt._sites, int(stream.CHUNK))

static func _keep_casts(x0: int, z0: int, tw: int, th: int, lights: Array) -> void:
	var rt: Variant = load(RT_PATH)
	rt._casts.clear()
	var x1: float = float(x0 + tw)
	var z1: float = float(z0 + th)
	for src in lights:
		var item: Dictionary = src
		var mx: float = float(item["mx"])
		var mz: float = float(item["mz"])
		if mx < float(x0) or mz < float(z0) or mx >= x1 or mz >= z1:
			continue
		if not Stamp.near_open(rt._solid, rt._sw, rt._sh, rt._sn, mx, mz):
			continue
		var reach: float = float(item["reach"])
		if reach < 0.25:
			continue
		if str(item.get("kind", "")) == "sun":
			continue
		rt._casts.append({
			"xz": Vector2(mx, mz),
			"reach": reach,
			"kind": str(item.get("kind", "")),
		})
	rt._casts_ver += 1
