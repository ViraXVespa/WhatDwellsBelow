class_name Dbg
extends RefCounted

## The debug door (design/systems/boot-and-flow.md — the Dbg shim
## principle carries: live code never names debug code; one door,
## and in release builds the door opens onto nothing).
##
## The composer asks this door for the debug drivers a launch
## requested; the implementations live under res://game/debug/ and
## are loaded only here, only in a debug build. A release build —
## or a debug build whose debug area is absent — gets null, and
## boot proceeds untouched.

const SHOT_DRIVER_PATH := "res://game/debug/shot_driver.gd"
const SHOT_ARGS_PATH := "res://game/debug/shot_args.gd"


## The GameRight shot-protocol driver (protocol/shot-protocol.md),
## or null when this launch is not a shot run. `host` is the
## composer node; the driver reads the composed services from it.
## Whether this launch is a shot run is the args reader's call —
## the activation spelling lives in the emitted protocol artifact
## (game/debug/shot_protocol.json), not in this door. An artifact
## problem is named in plain words and reads as not-a-shot-run;
## the protocol check suite is where that failure bites.
static func shot_driver(host: Node) -> Object:
	if not OS.has_feature("debug"):
		return null
	if not ResourceLoader.exists(SHOT_ARGS_PATH):
		return null
	var args_script := load(SHOT_ARGS_PATH) as GDScript
	if args_script == null:
		return null
	var problem := str(args_script.problem())
	if problem != "":
		push_warning("shot protocol: " + problem)
		return null
	if not args_script.is_active(CliArgs.args()):
		return null
	if not ResourceLoader.exists(SHOT_DRIVER_PATH):
		return null
	var script := load(SHOT_DRIVER_PATH) as GDScript
	if script == null:
		return null
	var driver: Object = script.new()
	driver.set("host", host)
	return driver
