class_name Registry
extends RefCounted
## Static catalogue of characters and levels. Paths are listed explicitly so exported builds
## (where res:// directory listing is unreliable) behave identically to the editor.

const CHARACTER_PATHS: Array[String] = [
	"res://data/characters/bolt.tres",
	"res://data/characters/umbra.tres",
]
const LEVEL_PATHS: Array[String] = [
	"res://data/levels/shores_1.tres",
	"res://data/levels/shores_2.tres",
	"res://data/levels/abyss_1.tres",
	"res://data/levels/abyss_2.tres",
]

static var _characters: Array[CharacterStats] = []
static var _levels: Array[LevelInfo] = []

static func characters() -> Array[CharacterStats]:
	if _characters.is_empty():
		for p in CHARACTER_PATHS:
			var c := load(p) as CharacterStats
			if c:
				_characters.append(c)
	return _characters

static func levels() -> Array[LevelInfo]:
	if _levels.is_empty():
		for p in LEVEL_PATHS:
			var l := load(p) as LevelInfo
			if l:
				_levels.append(l)
		_levels.sort_custom(func(a: LevelInfo, b: LevelInfo) -> bool: return a.order < b.order)
	return _levels

static func character(id: StringName) -> CharacterStats:
	for c in characters():
		if c.id == id:
			return c
	return characters()[0]

static func level(id: StringName) -> LevelInfo:
	for l in levels():
		if l.id == id:
			return l
	return levels()[0]

static func has_character(id: StringName) -> bool:
	return characters().any(func(c: CharacterStats) -> bool: return c.id == id)

static func has_level(id: StringName) -> bool:
	return levels().any(func(l: LevelInfo) -> bool: return l.id == id)
