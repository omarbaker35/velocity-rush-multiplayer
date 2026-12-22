class_name Grid
extends RefCounted
## Data grid: the single source of truth for a level's layout.
## One character == one 32 px cell (see LevelBuilder for the legend). The TileMapLayer, the entities
## and the level metadata are all derived from this grid, never the other way round.

const CELL := 32
const EMPTY := " "

var width := 0
var height := 0
var _rows := PackedStringArray()

static func from_rows(rows: PackedStringArray) -> Grid:
	var g := Grid.new()
	g._rows = rows.duplicate()
	g.height = rows.size()
	for r in rows:
		g.width = maxi(g.width, r.length())
	return g

static func is_solid_char(ch: String) -> bool:
	return ch == "#" or ch == "/" or ch == "\\" or ch == "H" or ch == "h"

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.y < height and cell.x < width

## Character at a cell; anything outside the grid or past the end of a short row is EMPTY.
func get_cell(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= height or cell.x < 0 or cell.x >= _rows[cell.y].length():
		return EMPTY
	return _rows[cell.y][cell.x]

func set_cell(cell: Vector2i, ch: String) -> void:
	if not in_bounds(cell):
		return
	var row := _rows[cell.y]
	while row.length() < cell.x:
		row += EMPTY
	_rows[cell.y] = row.substr(0, cell.x) + ch.substr(0, 1) + row.substr(cell.x + 1)

func is_solid(cell: Vector2i) -> bool:
	return is_solid_char(get_cell(cell))

func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.y / CELL))

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * CELL + CELL / 2.0, cell.y * CELL + CELL / 2.0)

## Every cell holding `ch`, row by row.
func find_all(ch: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in height:
		for x in _rows[y].length():
			if _rows[y][x] == ch:
				out.append(Vector2i(x, y))
	return out

func row(y: int) -> String:
	return _rows[y] if y >= 0 and y < height else ""
