class_name Iso
extends RefCounted

# Quarter view: grid +x goes down-right on screen, +y goes down-left.
const TILE_W := 32
const TILE_H := 16

# Center of the cell.
static func to_px(c: Vector2i) -> Vector2i:
	return Vector2i((c.x - c.y) * TILE_W / 2, (c.x + c.y) * TILE_H / 2)

static func to_cell(p: Vector2i) -> Vector2i:
	return Vector2i(
		floori(float(p.x + 2 * p.y) / TILE_W + 0.5),
		floori(float(2 * p.y - p.x) / TILE_W + 0.5))

# Draw order: the larger value is in front.
static func depth(c: Vector2i) -> int:
	return c.x + c.y

# One cell toward a facing.
static func ahead(toward: String) -> Vector2i:
	return {"dr": Vector2i.RIGHT, "dl": Vector2i.DOWN, "ul": Vector2i.LEFT, "ur": Vector2i.UP}[toward]

static func facing(from: Vector2i, to: Vector2i) -> String:
	var d := to - from
	if absi(d.x) >= absi(d.y):
		return "dr" if d.x >= 0 else "ul"
	return "dl" if d.y > 0 else "ur"

# Pixels per frame at walk speed 0 (slow), 1 (normal), 2 (fast).
static func step_px(speed: int) -> Vector2i:
	return Vector2i(2, 1) * (1 << speed)
