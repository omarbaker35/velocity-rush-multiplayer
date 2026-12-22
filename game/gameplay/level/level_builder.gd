class_name LevelBuilder
extends RefCounted
## Turns an ASCII map (data/maps/*.txt) into TileMapLayer terrain + entity nodes.
## Lines starting with ';' are comments. One character == one 32 px cell. Legend:
##   #  solid ground (auto top/fill)     /  slope up-right     \  slope down-right
##   =  one-way platform                 H  secret wall (looks solid, walk-through)  h  secret wall + ring
##   o  ring                             C  checkpoint          G  goal        P  start
##   S  spring up       R  strong spring up      >  spring right     <  spring left
##   B  boost pad right b  boost pad left       ^  spikes           L  laser gate
##   E  crawler robot   F  flyer robot          M  moving platform → V  moving platform ↑
##   ~  water           T  decoration (palm / neon pylon)

const TILE := TilesetFactory.TILE

static func load_rows(path: String) -> PackedStringArray:
	var rows := PackedStringArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("LevelBuilder: cannot open %s" % path)
		return rows
	while not f.eof_reached():
		var line := f.get_line().replace("\t", "    ").rstrip(" \r")
		if line.begins_with(";"):
			continue
		rows.append(line)
	while rows.size() > 0 and rows[rows.size() - 1].strip_edges().is_empty():
		rows.remove_at(rows.size() - 1)
	return rows

## Populates `level` (see Level.gd) from `info`. Returns a summary dictionary used by tests and
## the backend metadata export.
static func build(level: Node, info: LevelInfo) -> Dictionary:
	var rows := load_rows(info.map_path)
	var grid := Grid.from_rows(rows)
	level.grid = grid
	var terrain: TileMapLayer = level.terrain
	terrain.tile_set = TilesetFactory.build(info.theme)
	var width := grid.width
	var height := grid.height
	var ring_id := 0
	var enemy_id := 0
	var checkpoints: Array[Checkpoint] = []
	var start := Vector2(64, 64)
	var goal_x := float(width * TILE)
	var water_runs: Array = []
	var secret_runs: Array = []

	for y in height:
		var row := rows[y]
		var x := 0
		while x < row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			var center := Vector2(x * TILE + TILE / 2.0, y * TILE + TILE / 2.0)
			var floor_pos := Vector2(x * TILE + TILE / 2.0, (y + 1) * TILE)
			match ch:
				"#":
					var atlas := TilesetFactory.TOP if not grid.is_solid(Vector2i(x, y - 1)) else TilesetFactory.FILL
					if atlas == TilesetFactory.FILL and (x * 7 + y * 3) % 11 == 0:
						atlas = TilesetFactory.FILL_ALT
					terrain.set_cell(cell, 0, atlas)
				"/":
					terrain.set_cell(cell, 0, TilesetFactory.SLOPE_UP)
				"\\":
					terrain.set_cell(cell, 0, TilesetFactory.SLOPE_DOWN)
				"=":
					terrain.set_cell(cell, 0, TilesetFactory.ONE_WAY)
				"H", "h", "~":
					var secret := ch != "~"
					var run := 0
					while x + run < row.length() and (row[x + run] == ch or (secret and row[x + run] in ["H", "h"])):
						if row[x + run] == "h":
							var hr := Ring.new()
							hr.position = Vector2((x + run) * TILE + TILE / 2.0, center.y)
							hr.entity_id = ring_id
							ring_id += 1
							level.add_entity(hr)
							level.rings.append(hr)
						run += 1
					(secret_runs if secret else water_runs).append(Rect2(x * TILE, y * TILE, run * TILE, TILE))
					x += run
					continue
				"o":
					var r := Ring.new()
					r.position = center
					r.entity_id = ring_id
					ring_id += 1
					level.add_entity(r)
					level.rings.append(r)
				"S", "R":
					var s := Spring.new()
					s.direction = Vector2.UP
					s.strength = 1350.0 if ch == "R" else 950.0
					s.position = floor_pos
					level.add_entity(s)
				">", "<":
					var hs := Spring.new()
					hs.direction = Vector2.RIGHT if ch == ">" else Vector2.LEFT
					hs.strength = 1100.0
					hs.position = Vector2(x * TILE + (0.0 if ch == ">" else TILE), y * TILE + TILE / 2.0)
					level.add_entity(hs)
				"B", "b":
					var bp := BoostPad.new()
					bp.dir = 1 if ch == "B" else -1
					bp.position = floor_pos
					level.add_entity(bp)
				"C":
					var cp := Checkpoint.new()
					cp.position = floor_pos
					checkpoints.append(cp)
					level.add_entity(cp)
				"^":
					var sp := Spikes.new()
					sp.position = floor_pos
					level.add_entity(sp)
				"L":
					var lz := Laser.new()
					lz.position = floor_pos
					lz.height = 96.0
					lz.phase = float(x % 5) * 0.37
					level.add_entity(lz)
				"E", "F":
					var e := Enemy.new()
					e.kind = Enemy.Kind.CRAWLER if ch == "E" else Enemy.Kind.FLYER
					e.position = floor_pos if ch == "E" else center
					e.range_px = 64.0 if ch == "E" else 80.0
					e.period = 3.0 + float(x % 3) * 0.5
					e.entity_id = enemy_id
					enemy_id += 1
					level.add_entity(e)
					level.enemies.append(e)
				"M", "V":
					var mp := MovingPlatform.new()
					mp.level = level
					mp.position = Vector2(x * TILE, y * TILE)
					mp.travel = Vector2(TILE * 5, 0) if ch == "M" else Vector2(0, -TILE * 4)
					mp.period = 4.0 if ch == "M" else 3.5
					level.entities.add_child(mp)
					level.platforms.append(mp)
				"P":
					start = floor_pos
				"G":
					var g := Goal.new()
					g.position = floor_pos
					goal_x = floor_pos.x
					level.add_entity(g)
				"T":
					var d := Decoration.new()
					d.theme = info.theme
					d.position = floor_pos
					d.variant = x % 3
					level.decor.add_child(d)
			x += 1

	for rect in water_runs:
		var w := WaterZone.new()
		w.position = rect.position
		w.size = rect.size
		level.add_entity(w)
	for rect in secret_runs:
		var sz := SecretZone.new()
		sz.position = rect.position
		sz.size = rect.size
		level.add_entity(sz)
		level.add_secret_visual(rect)

	checkpoints.sort_custom(func(a: Checkpoint, b: Checkpoint) -> bool: return a.position.x < b.position.x)
	for i in checkpoints.size():
		checkpoints[i].index = i

	if level.visuals:
		_add_npc(level, info, grid, start)

	var bounds := Rect2(0, 0, width * TILE, height * TILE)
	return {
		"width": width, "height": height, "bounds": bounds, "start": start, "goal_x": goal_x,
		"rings": ring_id, "enemies": enemy_id, "checkpoints": checkpoints.size(),
	}

## Places the talking NPC (NpcGuide) a few cells after the start, on flat ground. Local-only scenery:
## it is never created on the dedicated server and never enters the synced entity lists.
const NPC_CELLS_AFTER_START := 9

static func _add_npc(level: Node, info: LevelInfo, grid: Grid, start: Vector2) -> void:
	var start_row := int(start.y / TILE) - 1
	var base_col := int(start.x / TILE) + NPC_CELLS_AFTER_START
	for col in range(base_col, base_col + 8):
		for row in range(start_row - 3, start_row + 7):
			var cell := Vector2i(col, row)
			if grid.get_cell(cell) == "#" and not grid.is_solid(Vector2i(col, row - 1)) \
					and grid.get_cell(Vector2i(col - 1, row)) == "#" and grid.get_cell(Vector2i(col + 1, row)) == "#" \
					and grid.get_cell(Vector2i(col, row - 2)) == " " and grid.get_cell(Vector2i(col, row - 3)) == " ":
				var npc := NpcGuide.new()
				npc.level = level
				npc.persona = NpcBrain.persona_for(info.theme, info.display_name)
				npc.position = Vector2(col * TILE + TILE / 2.0, row * TILE)
				level.decor.add_child(npc)
				return
