class_name WorldMap
extends RefCounted

# A regional city travel map. All coordinates are map pixels, as in data/world/<id>.json.
const MAPS: Array[String] = ["han", "southeast"]

var size: Vector2i
var cities: Dictionary  # id -> {name, pos, scene}
var roads: Array        # {a, b, points}
var territories: Array  # {nation, kind, polygon, flag, label_at}
var flags: Array        # {nation, pos}

static func load(json: String) -> WorldMap:
	var data: Dictionary = JSON.parse_string(json)
	var w := WorldMap.new()
	w.size = Vector2i(data.size[0], data.size[1])
	w.cities = data.cities
	w.roads = data.roads
	w.territories = data.territories
	w.flags = data.flags
	return w

# The id of the map the city is on; "han" if it is on none.
static func map_of(city: String) -> String:
	for id in MAPS:
		if JSON.parse_string(FileAccess.get_file_as_string("res://data/world/%s.json" % id)).cities.has(city):
			return id
	return "han"

# True if every segment is horizontal, vertical, 45 degrees or 2:1.
func road_ok(points: Array) -> bool:
	for i in range(1, points.size()):
		var d := (_point(points[i]) - _point(points[i - 1])).abs()
		if not (d.x == 0 or d.y == 0 or d.x == d.y or d.x == 2 * d.y or d.y == 2 * d.x):
			return false
	return true

func can_go(from: String, to: String, open: Array[String]) -> bool:
	return to in open and not _road_points(from, to).is_empty()

# One position per frame, without the start and ending at the destination; empty without a road.
# `step` must be even so that the short axis of a 2:1 segment stays on whole pixels.
func walk_points(from: String, to: String, step: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var points := _road_points(from, to)
	for i in range(1, points.size()):
		var start := _point(points[i - 1])
		var delta := _point(points[i]) - start
		var length := maxi(absi(delta.x), absi(delta.y))
		for moved in range(step, length + step, step):
			found.append(start + delta * mini(moved, length) / length)
	return found

# The territory's kind ("own", "enemy", "neutral", "friend"); "own" outside every territory.
func kind_at(p: Vector2) -> String:
	for t in territories:
		var polygon := PackedVector2Array(t.polygon.map(_point))
		if Geometry2D.is_point_in_polygon(p, polygon):
			return t.kind
	return "own"

# Points of the direct road, ordered from `from`; empty if there is none.
func _road_points(from: String, to: String) -> Array:
	for r in roads:
		if r.a == from and r.b == to:
			return r.points
		if r.a == to and r.b == from:
			var reversed: Array = r.points.duplicate()
			reversed.reverse()
			return reversed
	return []

static func _point(xy: Array) -> Vector2i:
	return Vector2i(xy[0], xy[1])
