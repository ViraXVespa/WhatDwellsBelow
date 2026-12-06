extends Object

## Split from split_menu_view.gd: _live, _focusable, _set_focus_modes....

static func _live(host: Node) -> bool:
	return host != null and is_instance_valid(host)

static func _focusable(n: Variant) -> bool:
	if n == null or not is_instance_valid(n) or not (n is Control):
		return false
	if n is BaseButton and (n as BaseButton).disabled:
		return false
	return true

static func _set_focus_modes(btns: Array, on: bool) -> void:
	for b: Variant in btns:
		if is_instance_valid(b) and b is Control:
			(b as Control).focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE

static func _set_info_focus(b: Variant, detail_on: bool) -> void:
	if not _focusable(b):
		if b is Control and is_instance_valid(b):
			(b as Control).focus_mode = Control.FOCUS_NONE
		return
	(b as Control).focus_mode = Control.FOCUS_ALL if detail_on else Control.FOCUS_NONE

static func set_col_focus(host: Node) -> void:
	if not _live(host):
		return
	var list_on: bool = str(host.get("col")) == "list"
	_set_focus_modes(host.list_btns, list_on)
	if host.back_btn and is_instance_valid(host.back_btn):
		host.back_btn.focus_mode = Control.FOCUS_ALL if list_on else Control.FOCUS_NONE
	var detail_on: bool = str(host.get("col")) == "detail"
	for b: Variant in host.info_btns:
		_set_info_focus(b, detail_on)

static func first_enabled_info(host: Node) -> Control:
	if not _live(host):
		return null
	for b: Variant in host.info_btns:
		if not _focusable(b):
			continue
		return b as Control
	return null

## Wrap-around focus ring over the focusable `btns` (prev/next neighbor props; `tab` also sets focus_next/previous and pins the other axis).
static func _ring(btns: Array, prev_prop: String, next_prop: String, tab: bool) -> void:
	var live: Array = []
	for b: Variant in btns:
		if _focusable(b):
			live.append(b)
	var n: int = live.size()
	for i: int in n:
		var c: Control = live[i]
		var prev: Control = live[n - 1 if i == 0 else i - 1]
		var nxt: Control = live[0 if i == n - 1 else i + 1]
		c.set(prev_prop, prev.get_path())
		c.set(next_prop, nxt.get_path())
		if tab:
			c.focus_next = nxt.get_path()
			c.focus_previous = prev.get_path()
			c.focus_neighbor_left = c.get_path()
			c.focus_neighbor_right = c.get_path()

static func wire_vert(btns: Array) -> void:
	_ring(btns, "focus_neighbor_top", "focus_neighbor_bottom", true)

static func wire_horiz(btns: Array) -> void:
	_ring(btns, "focus_neighbor_left", "focus_neighbor_right", false)
