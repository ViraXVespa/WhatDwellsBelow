extends Object

## Pause > Settings > Report Bug page (tools/relay/README.md). Gamepad-first: an optional one-line summary
## (the issue title), then Door and Job comboboxes (report_pick.gd) with the highlighted one's description, and a
## "what happened" cycle on A, so a report can go without typing; details and email are optional text fields. The
## form lives in static vars so a rebuild (cycle, send result) keeps it. Sending goes through bug_send.gd.

const ThemeS := preload("res://scripts/ui/theme.gd")
const View := preload("res://scripts/ui/split_menu/split_menu_view.gd")
const Pages := preload("res://scripts/ui/pause_settings/settings_pages.gd")
const UiText := preload("res://scripts/ui/ui_text.gd")
const Send := preload("res://scripts/app/bug_report/bug_send.gd")
const Crash := preload("res://scripts/app/bug_report/crash_mark.gd")
const Pick := preload("res://scripts/ui/pause_settings/report_pick.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

static var form := {"summary": "", "door": "", "job": "", "kind": 0, "details": "", "email": "", "opt_in": false, "shot": true, "crash": true}
static var status := ""
static var busy := false

static func build(host: Node) -> void:
	var sm := LineEdit.new()
	sm.name = "report_summary"
	sm.placeholder_text = LocS.translate("bug_report.summary_hint")
	sm.text = str(form.summary)
	sm.max_length = 80
	sm.text_changed.connect(func(t: String) -> void: form.summary = t)
	guard_backspace(sm)
	_field(host, sm)
	Pick.build(host, form, func(c: Control) -> void: _field(host, c))
	_cycle(host, "bug_report.kind", Send.KINDS[int(form.kind)], "kind", Send.KINDS.size())
	var te := TextEdit.new()
	te.placeholder_text = LocS.translate("bug_report.details_hint")
	te.text = str(form.details)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.custom_minimum_size = Vector2(560, 120)
	te.set("tab_input_mode", false)
	te.text_changed.connect(func() -> void: form.details = te.text)
	_field(host, te)
	var em := LineEdit.new()
	em.placeholder_text = LocS.translate("bug_report.email_hint")
	em.text = str(form.email)
	em.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	guard_backspace(em)
	_field(host, em)
	var opt: CheckBox = _toggle(host, "bug_report.opt_in", "opt_in")
	gate_opt(form, opt, false)
	em.text_changed.connect(func(t: String) -> void:
		form.email = t
		gate_opt(form, opt, true)
		View.wire_vert(host.info_btns)  # a disabled opt-in is out of the pad ring
	)
	_toggle(host, "bug_report.shot", "shot")
	if Crash.crashed_log != "":
		_toggle(host, "bug_report.crash", "crash")
	var go: Button = ThemeS.btn(LocS.translate("bug_report.send"), func() -> void: send(host), not busy)
	View.add_page_btn(host, go)
	var note: Label = ThemeS.lab(LocS.translate("bug_report.privacy"), 16, ThemeS.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.info_box.add_child(note)
	if status != "":
		var st: Label = ThemeS.lab(status, 20, ThemeS.INK, HORIZONTAL_ALIGNMENT_CENTER)
		st.name = "report_status"
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		host.info_box.add_child(st)

static func send(host: Node, dry_run: bool = false) -> void:
	if busy:
		return
	if not Send.email_ok(str(form.email)):
		_done(host, LocS.translate("bug_report.bad_email"))
		return
	busy = true
	_done(host, LocS.translate("bug_report.sending"))
	var shot := ""
	if bool(form.shot) and host.get("pause") is CanvasLayer:
		shot = await Send.capture(host.pause)
	Send.post(Send.payload(form, shot, dry_run), func(code: int, data: Dictionary) -> void:
		busy = false
		if code == 201:
			form.details = ""
			form.summary = ""
		_done(host, Send.status_text(code, data))
	)

static func _done(host: Node, text: String) -> void:
	status = text
	if not is_instance_valid(host) or str(host.get("split_page")) != "report":
		return
	host.split_build_page("report")
	View.apply_col(host)
	if str(host.get("col")) == "detail":
		_focus_send(host)

static func _focus_send(host: Node) -> void:
	for b: Variant in host.info_btns:
		if b is Button and str((b as Button).text) == LocS.translate("bug_report.send"):
			(b as Button).grab_focus()
			return

static func _cycle(host: Node, key: String, val_key: String, field: String, n: int) -> void:
	var i: int = host.info_btns.size()
	View.add_page_btn(host, ThemeS.btn(LocS.translate(key) % LocS.translate(val_key), func() -> void:
		form[field] = (int(form[field]) + 1) % n
		host.split_build_page("report")
		View.apply_col(host)
		if i < host.info_btns.size():
			(host.info_btns[i] as Control).grab_focus()
	))

## Backspace is also ui_cancel (binds/table.gd MENU), and LineEdit checks ui_cancel first, so it stopped editing
## instead of deleting. The gui_input signal runs before LineEdit's own handler: delete here and accept the key.
static func guard_backspace(le: LineEdit) -> void:
	le.gui_input.connect(func(e: InputEvent) -> void:
		var k := e as InputEventKey
		if k == null or not k.pressed or k.keycode != KEY_BACKSPACE or not le.is_editing():
			return
		if le.has_selection():
			le.delete_text(le.get_selection_from_column(), le.get_selection_to_column())
		elif le.caret_column > 0:
			le.delete_text(le.caret_column - 1, le.caret_column)
		le.text_changed.emit(le.text)
		le.accept_event()
	)

static func _toggle(host: Node, key: String, field: String) -> CheckBox:
	var b: CheckBox = Pages._check(LocS.translate(key), bool(form[field]), func(on: bool) -> void: form[field] = on)
	Pages._add_check_centered(host, b)
	return b

## Email updates need an email: the opt-in is off and disabled until a valid one is entered, then typing it checks the
## box once (the player can still clear it); emptying the email turns it off again.
static func gate_opt(f: Dictionary, opt: CheckBox, typed: bool) -> void:
	var s: String = str(f.get("email", "")).strip_edges()
	var on: bool = s != "" and Send.email_ok(s)
	if not on or (typed and opt.disabled):
		opt.button_pressed = on
		f.opt_in = on
	opt.disabled = not on
	opt.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE

static func _field(host: Node, c: Control) -> void:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.focus_mode = Control.FOCUS_ALL
	c.add_theme_font_override("font", ThemeS.ink_font())
	UiText.track(c, 20)
	for k: String in ["font_color", "caret_color"]:
		c.add_theme_color_override(k, ThemeS.INK)
	c.add_theme_color_override("font_placeholder_color", ThemeS.INK_FAINT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = ThemeS.PAPER.lightened(0.08)
	sb.border_color = ThemeS.INK_SOFT
	sb.set_border_width_all(2)
	sb.set_content_margin_all(8)
	var foc: StyleBoxFlat = sb.duplicate()
	foc.border_color = ThemeS.INK
	foc.set_border_width_all(3)
	c.add_theme_stylebox_override("normal", sb)
	c.add_theme_stylebox_override("focus", foc)
	host.info_box.add_child(c)
	host.info_btns.append(c)
