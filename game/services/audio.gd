class_name AudioService
extends Node

## Audio (design/systems/boot-and-flow.md, the closed service
## roster; design/content/audio.md, CM-systems-audio).
##
## This is the roster shell, deliberately small: the settled bus
## layout and the one cue door over the cue table. The cue table is
## game-side data (audio.md's cue discipline: one table, cue id →
## asset, one play door) and it is EMPTY here — cue content arrives
## with the Phase 5 audio rungs (SFX riding 5.2, music and ambience
## 5.3), produced through DepthDriver's sound action. No cue assets
## and no cue spec content live in this service.
##
## The fail-loud rule (audio.md) applies to cue ids the game
## actually requests: requesting an id the table does not carry is
## a data problem — recorded and pushed as an error, never a silent
## no-op. An empty table with no requests boots clean.

const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_VOICE := "Voice"
const BUS_LAYOUT: Array[String] = [BUS_MUSIC, BUS_SFX, BUS_VOICE]

## The cue table: cue id -> {"stream": path, "bus": bus name}.
## Empty until the audio content flow lands (see class comment).
const CUE_TABLE := {}

var _problems: Array[String] = []
var _problem_seen: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []


func _init() -> void:
	_ensure_buses()


## The settled minimal bus layout (audio.md): music / sfx / voice,
## each routed to Master. Buses are created if the project does not
## already carry them, so the layout holds whatever order services
## are constructed in.
func _ensure_buses() -> void:
	for bus_name in BUS_LAYOUT:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func bus_index(bus_name: String) -> int:
	return AudioServer.get_bus_index(bus_name)


func cue_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in CUE_TABLE.keys():
		ids.append(str(id))
	ids.sort()
	return ids


## The one door every cue goes through. Returns true when the cue
## resolved and is playing; an unknown cue id fails loud (audio.md:
## a cue id that doesn't resolve is a boot-counted data problem in
## the making, never a silent load) and returns false.
func play_cue(cue_id: String) -> bool:
	if not CUE_TABLE.has(cue_id):
		_add_problem("audio cue requested but not in the cue table: %s" % cue_id)
		return false
	var entry: Dictionary = CUE_TABLE[cue_id]
	var stream := load(str(entry.get("stream", ""))) as AudioStream
	if stream == null:
		_add_problem("audio cue %s names an unloadable stream: %s"
				% [cue_id, str(entry.get("stream", ""))])
		return false
	var player := _free_player()
	player.stream = stream
	player.bus = str(entry.get("bus", BUS_SFX))
	player.play()
	return true


func problems() -> Array[String]:
	return _problems.duplicate()


func _free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	var player := AudioStreamPlayer.new()
	add_child(player)
	_players.append(player)
	return player


func _add_problem(problem: String) -> void:
	if _problem_seen.has(problem):
		return
	_problem_seen[problem] = true
	_problems.append(problem)
	push_error("AudioService: " + problem)
