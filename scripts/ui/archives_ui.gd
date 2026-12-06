extends CanvasLayer

## Title Archives browser. Shared two-column shell.

const BtnSkin := preload("res://scripts/ui/btn_skin.gd")
const Touch := preload("res://scripts/input/touch_pad.gd")
const Docs := preload("res://scripts/data/archives/docs.gd")
const Catalog := preload("res://scripts/data/archives/archives_catalog.gd")
const ArchView := preload("res://scripts/ui/archives_ui/ui_view.gd")
const Act := preload("res://scripts/ui/archives_ui/ui_act.gd")
const Split := preload("res://scripts/ui/split_menu.gd")
const UiSession := preload("res://scripts/ui/ui_session.gd")
const SplitView := preload("res://scripts/ui/split_menu/split_menu_view.gd")
const LocS := preload("res://scripts/localization/app_loc.gd")

var open := false
var selected := 0
var mode := "info"
var col := "list"
var split_page := ""
var doc_i := 0
var list_box: VBoxContainer
var info_box: VBoxContainer
var status: Label
var entries: Array = []
var doc_cache := {}
var http: HTTPRequest
var http_key := ""
var http_busy := false
var list_btns: Array = []
var info_btns: Array = []
var back_btn: Button
var _list_root: Control
var _info_root: Control
var _list_rule: ColorRect
var _info_rule: ColorRect
var _chevron: Label
var _path: Label

func _ready() -> void:
	set_meta("btn_skin", "title")
	BtnSkin.follow(self)
	SplitView.setup_overlay(self, "Archives", tr("archives_ui.standalone_snapshots_title_play"))
	if _info_root:
		_info_root.gui_input.connect(_on_info_gui)
	http = HTTPRequest.new()
	http.timeout = 12.0
	http.request_completed.connect(_http_done)
	add_child(http)
	BtnSkin.follow(self, false)

func show_browser() -> void:
	BtnSkin.follow(self)
	open = true
	visible = true
	App.ui_open = true
	mode = "info"
	col = "list"
	entries = Catalog.all()
	selected = clampi(selected, 0, maxi(0, entries.size() - 1))
	split_page = str(_cur().get("id", ""))
	UiSession.MenuFade.fade_in(self)
	Split.rebuild(self)

func hide_browser() -> void:
	BtnSkin.follow(self, false)
	open = false
	visible = false
	UiSession.MenuFade.fade_out(self)
	mode = "info"
	col = "list"
	if App.pause_menu == null or not bool(App.pause_menu.get("open")):
		var scn: Node = Touch.scene_host()
		if scn == null or str(scn.scene_file_path).find("title") < 0:
			App.ui_open = false
		App.wake_web_pad()
	if App.pause_menu and bool(App.pause_menu.get("open")) and App.pause_menu.has_method("_focus"):
		App.pause_menu._focus()

func split_rows() -> Array:
	var out: Array = []
	for raw: Variant in entries:
		if not (raw is Dictionary):
			continue
		var e: Dictionary = raw
		out.append({
			"id": str(e.get("id", "")),
			"label": str(e.get("label", e.get("id", ""))),
			"kind": "page",
		})
	return out

func split_back_label() -> String:
	return LocS.translate("common.back")

func split_close() -> void:
	hide_browser()

func split_path_text() -> String:
	var e: Dictionary = _cur()
	var lab: String = str(e.get("label", LocS.translate("archives_ui.snapshot")))
	if col == "list":
		return LocS.translate("ui_view.snapshots")
	if mode == "docs":
		return tr("archives_ui.snapshots_documents") % lab
	if mode == "read":
		var docs: PackedStringArray = _docs_of(e)
		var doc_name: String = str(docs[doc_i]) if doc_i >= 0 and doc_i < docs.size() else ""
		return tr("archives_ui.snapshots") % [lab, Docs.display_name(doc_name)]
	return tr("archives_ui.snapshots_2") % lab

func split_build_page(id: String) -> void:
	if id == "":
		SplitView.clear_page(self)
		return
	ArchView.rebuild_info(self)

func _cur() -> Dictionary:
	if selected < 0 or selected >= entries.size():
		return {}
	var raw: Variant = entries[selected]
	if raw is Dictionary:
		return raw
	return {}

func _docs_of(e: Dictionary) -> PackedStringArray:
	return Docs.names(e)

func _st(msg: String) -> void:
	UiSession.status(self, msg)

func _rebuild() -> void:
	Split.rebuild(self)

func _place_chevron() -> void:
	SplitView.place_chevron(self)

func _focus_col() -> void:
	SplitView.focus_col(self)

func _on_list_hover(i: int) -> void:
	Split.preview(self, i)

func _on_list_focus(i: int) -> void:
	Split.preview(self, i)

func _on_list_pressed(i: int) -> void:
	Split.list_pressed(self, i)

func _on_info_gui(event: InputEvent) -> void:
	Act.info_gui(self, event)

func _on_video() -> void:
	Act.on_video(self)

func _on_docs() -> void:
	Act.on_docs(self)

func _on_play() -> void:
	Act.on_play(self)

func _open_read(i: int) -> void:
	Act.open_read(self, i)

func _read_doc(id: String, doc_name: String) -> String:
	return Act.read_doc(self, id, doc_name)

func _http_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	Act.http_done(self, code, body)

func _back() -> void:
	Act.back(self)

func _unhandled_input(event: InputEvent) -> void:
	Act.unhandled(self, event)
