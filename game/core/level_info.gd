class_name LevelInfo
extends Resource
## Metadata for a playable stage. Geometry lives in the ASCII map at `map_path`.

@export var id: StringName = &"shores_1"
@export var display_name: String = ""
@export var subtitle: String = ""
@export_multiline var description: String = ""
@export var theme: StringName = &"shores" ## &"shores" | &"abyss"
@export_file("*.txt") var map_path: String = ""
@export var music: StringName = &"shores"
@export var par_time_sec: float = 90.0
@export_range(1, 5) var difficulty: int = 1
@export var order: int = 0
@export var unlock_after: StringName = &"" ## level id that must be cleared first
@export var time_limit_sec: float = 600.0
