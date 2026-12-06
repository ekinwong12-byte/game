class_name NavGrid
extends RefCounted
## Walkable grid for the dining room (and terrace), so guests and staff can find their way
## around any furniture layout. Half-metre cells, A* paths with diagonal moves.

const CELL := 0.5
const ORIGIN := Vector2(-40.0, -3.8)       # the main grid: world x, z of cell (0, 0)
const SIZE := Vector2i(204, 29)            # covers x -40..62 (room, terrace, front path, east plot), z -3.8..10.7
const Z_MAX := 10.1

var astar := AStarGrid2D.new()
var _blocked := {}                         # Vector2i -> true for furniture cells
var origin := ORIGIN
var grid_size := SIZE
## Extra walkable rectangles (x, z): the front path, Sidewalk Cafe and East Wing on the main
## grid; for the rooftop, basement and other separate floors (only_rects) they are the floor.
var rects: Array = []
var only_rects := false


func _init(o := ORIGIN, s := SIZE) -> void:
	origin = o
	grid_size = s
	astar.region = Rect2i(Vector2i.ZERO, grid_size)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()


func to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x - origin.x) / CELL)), int(floor((p.z - origin.y) / CELL)))


func to_world(c: Vector2i) -> Vector3:
	return Vector3(origin.x + (c.x + 0.5) * CELL, 0.0, origin.y + (c.y + 0.5) * CELL)


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < grid_size.x and c.y < grid_size.y


## Cells of a footprint rectangle centred at pos.
func rect_cells(pos: Vector3, size: Vector2) -> Array:
	var out: Array = []
	var a := to_cell(pos - Vector3(size.x * 0.5 - 0.01, 0, size.y * 0.5 - 0.01))
	var b := to_cell(pos + Vector3(size.x * 0.5 - 0.01, 0, size.y * 0.5 - 0.01))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			out.append(Vector2i(x, y))
	return out


## Rebuilds the walkable area: the room interior (west wall at min_x), the terrace if owned,
## and the cells covered by furniture.
func rebuild(min_x: float, terrace: bool, furniture: Array) -> void:
	_blocked.clear()
	for x in grid_size.x:
		for y in grid_size.y:
			var c := Vector2i(x, y)
			astar.set_point_solid(c, not _inside(to_world(c), min_x, terrace))
	for f in furniture:
		for c in rect_cells(f.pos, f.size):
			if in_grid(c):
				_blocked[c] = true
				astar.set_point_solid(c, true)


func _inside(p: Vector3, min_x: float, terrace: bool) -> bool:
	for r in rects:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	if only_rects:
		return false
	if p.z < origin.y + 0.1 or p.z > Z_MAX:
		return false
	if p.x > min_x + 0.35 and p.x < 11.65:
		return true
	if terrace and p.x > -37.6 and p.x < min_x + 0.4:
		# the terrace, reached through a side door in the west wall
		return p.x < min_x - 0.35 or (p.z > 2.9 and p.z < 5.1)
	return false


func is_walkable(p: Vector3) -> bool:
	var c := to_cell(p)
	return in_grid(c) and not astar.is_point_solid(c)


func nearest_walkable(p: Vector3, radius := 6) -> Vector2i:
	var c := to_cell(p)
	if in_grid(c) and not astar.is_point_solid(c):
		return c
	var best := Vector2i(-1, -1)
	var best_d := 1e9
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var n := c + Vector2i(dx, dy)
			if in_grid(n) and not astar.is_point_solid(n):
				var d := to_world(n).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = n
	return best


## Path from a to b as world points (b itself is the last point even if it is inside furniture,
## e.g. a chair: the final step is a short straight walk).
func path(a: Vector3, b: Vector3) -> Array:
	var ca := nearest_walkable(a)
	var cb := nearest_walkable(b)
	if ca.x < 0 or cb.x < 0:
		return [b]
	var cells := astar.get_id_path(ca, cb, true)
	var pts: Array = []
	for i in cells.size():
		if i > 0 and i < cells.size() - 1 and cells[i] - cells[i - 1] == cells[i + 1] - cells[i]:
			continue  # skip points in the middle of a straight run
		pts.append(to_world(cells[i]))
	if pts.is_empty() or pts.back().distance_to(b) > 0.05:
		pts.append(b)
	return pts


## Cells reachable on foot from p (used to check a layout doesn't trap anyone).
## Cells reachable from p. `extra` (Vector2i -> true) are cells treated as blocked too, so a
## build preview can be tested without rebuilding the whole grid.
func reachable_from(p: Vector3, extra: Dictionary = {}) -> Dictionary:
	var start := nearest_walkable(p)
	var seen := {}
	if start.x < 0:
		return seen
	if extra.has(start):
		start = _nearest_open(start, extra)
		if start.x < 0:
			return seen
	var todo: Array[Vector2i] = [start]
	seen[start] = true
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in dirs:
			var n: Vector2i = c + d
			if not seen.has(n) and in_grid(n) and not extra.has(n) and not astar.is_point_solid(n):
				seen[n] = true
				todo.append(n)
	return seen


func _nearest_open(c: Vector2i, extra: Dictionary) -> Vector2i:
	for r in range(1, 7):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if in_grid(n) and not extra.has(n) and not astar.is_point_solid(n):
					return n
	return Vector2i(-1, -1)
