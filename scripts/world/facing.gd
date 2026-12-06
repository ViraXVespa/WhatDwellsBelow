extends Object

## Eight game-centric facings. Aim octants, not movement.
const KEYS := [
	"right", "down_right", "down", "down_left",
	"left", "up_left", "up", "up_right",
]

static func from_aim(dir: Vector2) -> String:
	if dir.length_squared() < 0.0001:
		return "down"
	var oct := int(round(atan2(dir.y, dir.x) / (PI * 0.25)))
	## Octants run clockwise from "right": 0..4, then -4..-1 wraps to the same KEYS slots.
	var i: int = oct if oct >= 0 else 8 + oct
	if i < 0 or i > 7:
		return "down"
	return str(KEYS[i])
