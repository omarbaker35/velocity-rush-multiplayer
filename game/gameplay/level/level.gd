class_name Level
extends Node2D
## Runtime stage: terrain, entities, players, camera, background. Used identically by single-player,
## networked clients (mode = &"client") and the authoritative server (mode = &"server").
## UI (HUD, pause, results) is composed on top by GameScreen; the level knows nothing about it.

signal ring_taken(ring_id: int, player: Player)
signal enemy_taken(enemy_id: int, player: Player)
signal player_finished(player: Player)
signal player_died(player: Player)
signal all_players_done

const THEME_COLORS := {
	&"shores": {"accent": Color("#00D9FF"), "metal": Color("#D8DEE8"), "enemy": Color("#E5502A"), "platform": Color("#D9A35B")},
	&"abyss": {"accent": Color("#E52535"), "metal": Color("#A9B2C6"), "enemy": Color("#B03BFF"), "platform": Color("#5B6275")},
}
const SLOT_SPACING := 44.0

var info: LevelInfo
var mode: StringName = &"solo"
var world_time: float = 0.0
var race_ticks: int = 0
var racing: bool = false
var summary: Dictionary = {}
var grid: Grid ## data grid the level was built from (source of truth for the layout)
var players: Array[Player] = []
var drivers: Dictionary = {} # Player -> driver object with get_bits(player) -> int
var rings: Array[Ring] = []
var enemies: Array[Enemy] = []
var platforms: Array[MovingPlatform] = []
var local_player: Player
var visuals: bool = true

var background: Node
var terrain: TileMapLayer
var decor: Node2D
var entities: Node2D
var players_node: Node2D
var fx: Node2D
var camera: PlayerCamera

func setup(p_info: LevelInfo, p_mode: StringName) -> void:
	info = p_info
	mode = p_mode
	visuals = p_mode != &"server" and Fx.enabled()
	name = "Level"
	if visuals:
		background = LevelBackground.new()
		background.theme = info.theme
		add_child(background)
	decor = Node2D.new()
	decor.name = "Decor"
	add_child(decor)
	terrain = TileMapLayer.new()
	terrain.name = "Terrain"
	add_child(terrain)
	entities = Node2D.new()
	entities.name = "Entities"
	add_child(entities)
	players_node = Node2D.new()
	players_node.name = "Players"
	add_child(players_node)
	fx = Node2D.new()
	fx.name = "Fx"
	fx.z_index = 30
	add_child(fx)
	summary = LevelBuilder.build(self, info)
	if visuals:
		camera = PlayerCamera.new()
		camera.bounds = summary["bounds"]
		add_child(camera)

func add_entity(e: Entity) -> void:
	e.level = self
	entities.add_child(e)

func add_secret_visual(rect: Rect2) -> void:
	if not visuals:
		return
	var v := SecretVisual.new()
	v.rect = rect
	v.tileset = terrain.tile_set
	v.z_index = 10
	decor.add_child(v)

func reveal_secret(zone: SecretZone) -> void:
	for c in decor.get_children():
		if c is SecretVisual and c.rect.intersects(Rect2(zone.position, zone.size).grow(2)):
			c.reveal()
	Audio.sfx(&"secret")

func start_position(slot: int) -> Vector2:
	return summary["start"] - Vector2(slot * SLOT_SPACING, 0)

func bounds() -> Rect2:
	return summary["bounds"]

func ring_total() -> int:
	return summary["rings"]

func enemy_total() -> int:
	return summary["enemies"]

func spawn_player(stats: CharacterStats, id: int, display_name: String, is_local: bool, slot: int, driver: Object = null) -> Player:
	var p := Player.new()
	p.setup(stats, id, display_name)
	p.name = "P%d" % id
	p.is_local = is_local
	p.authority = mode != &"client"
	p.unlimited_lives = mode != &"solo"
	p.position = start_position(slot)
	p.checkpoint_pos = p.position
	p.kill_y = bounds().end.y + 96.0
	p.input_enabled = false
	players_node.add_child(p)
	if visuals:
		var pv := PlayerVisual.new()
		pv.player = p
		p.add_child(pv)
		p.visual = pv
	players.append(p)
	if driver:
		drivers[p] = driver
	p.finished.connect(func(pl: Player) -> void: player_finished.emit(pl))
	p.died.connect(func(pl: Player) -> void: player_died.emit(pl))
	if is_local:
		local_player = p
		if camera:
			camera.target = p
			camera.snap_to_target()
	return p

func remove_player(p: Player) -> void:
	players.erase(p)
	drivers.erase(p)
	if p == local_player:
		local_player = null
	p.queue_free()

func start_race() -> void:
	racing = true
	race_ticks = 0
	for p in players:
		p.input_enabled = true

func race_time_ms() -> int:
	return race_ticks * 1000 / 60

func _physics_process(_delta: float) -> void:
	if mode == &"client":
		return # MatchClient drives time and simulation for networked play.
	step()

## One authoritative simulation tick.
func step() -> void:
	world_time += Player.DT
	if racing:
		race_ticks += 1
	update_world()
	for p in players:
		var bits := 0
		if racing and drivers.has(p):
			bits = drivers[p].get_bits(p)
		p.simulate(bits)

## Advances time-driven world objects (platforms, enemies). Deterministic: depends only on world_time.
func update_world() -> void:
	for mp in platforms:
		mp.update(world_time)
	for e in enemies:
		e.update(world_time)

func theme_color(key: String, fallback: Color) -> Color:
	return THEME_COLORS.get(info.theme, {}).get(key, fallback) if info else fallback

func fx_layer() -> Node2D:
	return fx

# ------------------------------------------------------------ entity callbacks (authoritative)

func on_ring_collected(ring: Ring, player: Player) -> void:
	ring_taken.emit(ring.entity_id, player)
	Events.ring_collected.emit(player.player_id, player.rings)

func on_enemy_destroyed(enemy: Enemy, player: Player) -> void:
	enemy_taken.emit(enemy.entity_id, player)
	Events.enemy_destroyed.emit(player.player_id)

func on_player_reached_goal(player: Player) -> void:
	if not racing:
		return
	player.finish(race_time_ms())
	if players.all(func(p: Player) -> bool: return p.has_finished):
		all_players_done.emit()

func everyone_done() -> bool:
	return players.all(func(p: Player) -> bool: return p.has_finished or (p.dead and p.lives <= 0 and not p.unlimited_lives))

## Progress along the course in [0, 1] for rankings.
func progress_of(p: Player) -> float:
	var start_x: float = summary["start"].x
	var goal_x: float = summary["goal_x"]
	if p.has_finished:
		return 1.0
	return clampf((p.global_position.x - start_x) / maxf(goal_x - start_x, 1.0), 0.0, 0.999)

## Players ordered by placement (finishers by time, then by course progress).
func standings() -> Array[Player]:
	var list := players.duplicate()
	list.sort_custom(func(a: Player, b: Player) -> bool:
		if a.has_finished and b.has_finished:
			return a.finish_time_ms < b.finish_time_ms
		if a.has_finished != b.has_finished:
			return a.has_finished
		return progress_of(a) > progress_of(b))
	var typed: Array[Player] = []
	typed.assign(list)
	return typed

func ring_by_id(id: int) -> Ring:
	return rings[id] if id >= 0 and id < rings.size() else null

func enemy_by_id(id: int) -> Enemy:
	return enemies[id] if id >= 0 and id < enemies.size() else null


class SecretVisual extends Node2D:
	var rect: Rect2
	var tileset: TileSet
	var _alpha := 1.0
	func reveal() -> void:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.28, 0.35)
	func _draw() -> void:
		var src := tileset.get_source(0) as TileSetAtlasSource
		var tex := src.texture
		var cols := int(rect.size.x / TilesetFactory.TILE)
		for i in cols:
			var r := Rect2(rect.position + Vector2(i * TilesetFactory.TILE, 0), Vector2.ONE * TilesetFactory.TILE)
			draw_texture_rect_region(tex, r, Rect2(Vector2(TilesetFactory.SECRET * TilesetFactory.TILE), Vector2.ONE * TilesetFactory.TILE))
