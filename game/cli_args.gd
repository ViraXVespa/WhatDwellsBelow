class_name CliArgs
extends RefCounted

## The launch-argument door (design/systems/boot-and-flow.md —
## CliArgs carries: one door for launch arguments; any flag that
## changes normal play is a debug feature entering through here).
##
## Static readers over the user arguments (the tokens after `--`),
## falling back to the full command line so engine-style placement
## also reads. Live code asks this door; nothing else in the game
## touches OS.get_cmdline_user_args() for game flags.


static func args() -> PackedStringArray:
	var user := OS.get_cmdline_user_args()
	if not user.is_empty():
		return user
	return OS.get_cmdline_args()


static func has(flag: String) -> bool:
	for a in args():
		if a == flag:
			return true
	return false


## The value of `--flag=value`, or "" when absent.
static func value(flag: String) -> String:
	var prefix := flag + "="
	for a in args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return ""


static func int_arg(flag: String, fallback: int) -> int:
	var raw := value(flag)
	if raw == "" or not raw.is_valid_int():
		return fallback
	return raw.to_int()


static func float_arg(flag: String, fallback: float) -> float:
	var raw := value(flag)
	if raw == "" or not raw.is_valid_float():
		return fallback
	return raw.to_float()


## The run seed. Absent or unparsable → the fallback; an explicit
## 0 reads as 1 (the shot protocol's convention, carried from the
## demo: seed 0 never means "random" to a capture).
static func seed_arg(flag: String, fallback: int) -> int:
	var n := int_arg(flag, fallback)
	return 1 if n == 0 else n
