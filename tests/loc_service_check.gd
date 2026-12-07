extends SceneTree

## Behavioural check for the localization service
## (design/systems/localization.md, CM-systems-loc).
##
## The Python suite (tests/test_localization.py) validates the
## string DATA structurally; this script proves the loader's
## behaviour against the real tables: lookup hits, fallback to the
## source language, and a source-missing key recorded as a data
## problem. Run it headlessly after an import:
##
##   godot --headless --script tests/loc_service_check.gd
##
## Prints "WDB LOC CHECK OK" and exits 0 on success; prints one
## FAIL line per failure and exits 1 otherwise.

var _failures: Array[String] = []


func _init() -> void:
	var loc := LocService.new()

	# The shipped registry and tables are healthy data.
	_expect(loc.problems().is_empty(),
			"shipped string data loads with no problems, got: %s" % [loc.problems()])
	_expect(loc.source_locale() == "en", "source language is English")
	var expected: Array[String] = ["en", "es", "fr", "de", "pt-BR",
			"ja", "zh-Hans", "ko", "ru", "sv"]
	var registered := loc.registered_locales()
	registered.sort()
	expected.sort()
	_expect(registered == expected,
			"registry lists the source plus the 9 starter languages, got: %s" % [registered])

	# Lookup hit in the source language.
	_expect(loc.text("game.title") == "What Dwells Below",
			"lookup hit returns the source string")
	_expect(loc.has("game.title"), "has() sees a source key")
	_expect(loc.key_count() == 33, "the seeded source set resolves 33 keys")

	# Fallback: Spanish ships empty, so its lookups read as English
	# — and that absence is NOT a data problem.
	loc.load_locale("es")
	_expect(loc.locale() == "es", "active locale switches")
	_expect(loc.text("game.title") == "What Dwells Below",
			"a key absent from Spanish falls back to the English string")
	_expect(loc.problems().is_empty(),
			"fallback to English records no problem, got: %s" % [loc.problems()])

	# A key absent from the SOURCE table is a data problem: the key
	# itself renders, and the miss is recorded for the boot check.
	var before := loc.problems().size()
	_expect(not loc.has("test.absent_key"), "has() rejects an unknown key")
	_expect(loc.text("test.absent_key") == "test.absent_key",
			"a source-missing key renders as the key itself")
	_expect(loc.problems().size() == before + 1,
			"a source-missing key is recorded as a data problem")
	_expect(loc.problems()[before].contains("test.absent_key"),
			"the recorded problem names the missing key")

	if _failures.is_empty():
		print("WDB LOC CHECK OK")
		quit(0)
	else:
		for failure in _failures:
			print("WDB LOC CHECK FAIL: ", failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
