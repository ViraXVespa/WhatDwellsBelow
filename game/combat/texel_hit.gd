class_name TexelHit
extends RefCounted

## The opaque-texel hit test (design/systems/combat.md: hits
## register against a sprite's opaque texels, not a bounding
## box). A test is a Callable (world point) -> bool answering
## whether that point falls on an opaque texel of one sprite
## image placed at a world rectangle.
##
## Combat resolves every strike through these tests — the
## training dummy's `hit_test` seam takes one directly — so the
## model is the same wherever a sprite exists. Until
## DepthDriver-fed art lands, the arena builds fixture images
## with the generators below (a body silhouette and a disc):
## honest stand-in sprites whose transparent corners are
## exactly what the model must reject.

## The alpha at or above which a texel counts as opaque.
const OPAQUE_ALPHA := 0.5


## Builds the test for `image` drawn over the world rectangle
## `rect` (position + size): a point outside the rectangle is
## no texel at all; inside, the point's texel decides.
static func make_test(image: Image, rect: Rect2) -> Callable:
	return func(point: Vector2) -> bool:
		if not rect.has_point(point):
			return false
		var uv := (point - rect.position) / rect.size
		var x := clampi(int(uv.x * image.get_width()), 0, image.get_width() - 1)
		var y := clampi(int(uv.y * image.get_height()), 0, image.get_height() - 1)
		return image.get_pixel(x, y).a >= OPAQUE_ALPHA


## A fixture body silhouette: a head disc over a rounded body,
## transparent at the corners — the dummy's stand-in sprite.
static func silhouette_image(width: int = 48, height: int = 64) -> Image:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var body := Rect2(width * 0.18, height * 0.34, width * 0.64, height * 0.62)
	var head_centre := Vector2(width * 0.5, height * 0.2)
	var head_radius := width * 0.21
	for y in height:
		for x in width:
			var p := Vector2(x + 0.5, y + 0.5)
			if body.has_point(p) or p.distance_to(head_centre) <= head_radius:
				image.set_pixel(x, y, Color(1, 1, 1, 1))
	return image


## A fixture disc sprite: opaque inside the circle, transparent
## at the square's corners — an enemy's stand-in sprite.
static func disc_image(size: int = 48) -> Image:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var centre := Vector2(size * 0.5, size * 0.5)
	for y in size:
		for x in size:
			if Vector2(x + 0.5, y + 0.5).distance_to(centre) <= size * 0.48:
				image.set_pixel(x, y, Color(1, 1, 1, 1))
	return image
