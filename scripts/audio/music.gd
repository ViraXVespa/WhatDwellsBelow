extends Node

## Bitter in the dungeon: full intro (including two-measure fade-in) once,
## then loop from measure 10 beat 1 (~15.52s on the supplied master).

const Dbg := preload("res://scripts/app/dbg.gd")
## The App instance, bound by Boot at construction (before this node enters the tree); the
## volume and balance reads go through it, never the App autoload.
var host: Node

func bind(h: Node) -> void:
	host = h

var player: AudioStreamPlayer
var kind := ""
var passed_intro := false
var _dungeon_stream: Resource = null
## On the web the browser plays the music (scripts/audio/web_music.gd); null on desktop.
var web: WebMusic = null
const WebMusic := preload("res://scripts/audio/web_music.gd")
const WEB_DUNGEON := "music_dungeon.mp3"
const WEB_HUB := "music_hub.wav"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.bus = "Master"
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(player)
	if OS.has_feature("web"):
		web = WebMusic.new()
	player.finished.connect(_on_finished)
	_apply_vol()


func _dungeon_path() -> String:
	var path := "res://assets/audio/music_dungeon.mp3"
	if not ResourceLoader.exists(path):
		path = "res://assets/audio/music_dungeon.wav"
	return path if ResourceLoader.exists(path) else ""

## Called first in the hub preload so the dungeon track is decoded and held before anything else loads.
func preload_dungeon() -> void:
	if web:
		web.fetch(WEB_DUNGEON)
		return
	var path := _dungeon_path()
	if _dungeon_stream == null and path != "":
		_dungeon_stream = load(path)

func play_dungeon() -> void:
	kind = "dungeon"
	passed_intro = false
	if web:
		web.play(WEB_DUNGEON, loop_offset())
		_apply_vol()
		Dbg.lt_dmark("music_play")
		return
	if _dungeon_path() == "":
		return
	preload_dungeon()
	var s: Resource = _dungeon_stream
	Dbg.lt_dmark("music_load")
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = false
	player.stream = s
	_apply_vol()
	player.play(0.0)
	Dbg.lt_dmark("music_play")

func play_hub() -> void:
	kind = "hub"
	passed_intro = true
	if web:
		web.play(WEB_HUB, 0.0)
		_apply_vol()
		return
	var path := "res://assets/audio/music_hub.wav"
	if not ResourceLoader.exists(path):
		return
	var s: Resource = load(path)
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	player.stream = s
	_apply_vol()
	player.play(0.0)

func stop_music() -> void:
	kind = ""
	if web:
		web.stop()
	if player:
		player.stop()

func _apply_vol() -> void:
	if web:
		web.volume(clampf(host.vol_music * host.vol_master, 0.0, 1.0))
	if player == null:
		return
	player.volume_db = linear_to_db(maxf(0.001, host.vol_music * host.vol_master))

func loop_offset() -> float:
	return maxf(0.0, host.bal.bitter_loop_offset)

func _on_finished() -> void:
	if kind != "dungeon":
		if kind == "hub" and player.stream:
			player.play(0.0)
		return
	passed_intro = true
	player.play(loop_offset())

func _process(_delta: float) -> void:
	if kind != "dungeon" or player == null or not player.playing:
		return
	if player.get_playback_position() + 0.05 >= loop_offset():
		passed_intro = true

func _exit_tree() -> void:
	# Stop and let the mixer drain before the tree frees, or the playback is reported leaked at exit.
	if player.stream != null:
		player.stop()
		OS.delay_msec(60)
