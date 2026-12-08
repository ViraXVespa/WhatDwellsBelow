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


## The GameRight shot-protocol driver (protocol/shot-protocol.md),
## or null when this launch is not a shot run. `host` is the
## composer node; the driver reads the composed services from it.
static func shot_driver(host: Node) -> Object:
	if not OS.has_feature("debug"):
		return null
	if not CliArgs.has("--gameright-shot"):
		return null
	if not ResourceLoader.exists(SHOT_DRIVER_PATH):
		return null
	var script := load(SHOT_DRIVER_PATH) as GDScript
	if script == null:
		return null
	var driver: Object = script.new()
	driver.set("host", host)
	return driver
