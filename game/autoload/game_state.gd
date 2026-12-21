extends Node
## Session selections + local progression (works fully offline; synced to the backend when signed in).

const SAVE_PATH := "user://progress.save"
const SAVE_VERSION := 1

var character_id: StringName = &"bolt"
var level_id: StringName = &"shores_1"
var rivals: int = 2
var ai_personality: StringName = &"coach"  ## ORBIT tone: coach | hype | chill
## Name shown to other players in LAN rooms (online rooms use the account's display name).
var player_name: String = "Racer"
## Results of the last finished race, consumed by the Results screen.
var last_results: Dictionary = {}

# Local progression
var cleared: Dictionary = {}     # level_id(String) -> true
var best_time_ms: Dictionary = {} # level_id -> int
var best_score: Dictionary = {}   # level_id -> int
var total_rings: int = 0
var races: int = 0
var wins: int = 0
var xp: int = 0

func _ready() -> void:
	load_progress()

func character() -> CharacterStats:
	return Registry.character(character_id)

func level() -> LevelInfo:
	return Registry.level(level_id)

func is_unlocked(info: LevelInfo) -> bool:
	return info.unlock_after == &"" or cleared.has(String(info.unlock_after))

func player_level() -> int:
	return 1 + int(sqrt(float(xp) / 120.0))

## Records a finished single-player race; returns what changed (for the results screen).
func record_solo_result(level: StringName, finished: bool, time_ms: int, rings: int, score: int, placement: int) -> Dictionary:
	var key := String(level)
	var out := {"new_best_time": false, "new_best_score": false, "unlocked": [], "xp_gained": 0}
	races += 1
	total_rings += rings
	if finished:
		if placement == 1:
			wins += 1
		var was_cleared := cleared.has(key)
		cleared[key] = true
		if not best_time_ms.has(key) or time_ms < int(best_time_ms[key]):
			best_time_ms[key] = time_ms
			out["new_best_time"] = true
		if not was_cleared:
			for l in Registry.levels():
				if l.unlock_after == level:
					out["unlocked"].append(l.display_name + " " + l.subtitle)
	if not best_score.has(key) or score > int(best_score[key]):
		best_score[key] = score
		out["new_best_score"] = true
	var gained := Scoring.xp_for(score, finished)
	xp += gained
	out["xp_gained"] = gained
	save_progress()
	return out

func save_progress() -> void:
	var data := {
		"version": SAVE_VERSION, "character": String(character_id), "level": String(level_id),
		"rivals": rivals, "cleared": cleared, "best_time_ms": best_time_ms, "best_score": best_score,
		"total_rings": total_rings, "races": races, "wins": wins, "xp": xp,
		"ai_personality": String(ai_personality), "player_name": player_name,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JsonUtil.parse(f.get_as_text())
	if not parsed is Dictionary:
		push_warning("GameState: corrupt save ignored")
		return
	var d: Dictionary = parsed
	var cid := StringName(str(d.get("character", "bolt")))
	if Registry.has_character(cid):
		character_id = cid
	var lid := StringName(str(d.get("level", "shores_1")))
	if Registry.has_level(lid):
		level_id = lid
	rivals = clampi(int(d.get("rivals", 2)), 0, 3)
	cleared = d.get("cleared", {}) if d.get("cleared") is Dictionary else {}
	best_time_ms = d.get("best_time_ms", {}) if d.get("best_time_ms") is Dictionary else {}
	best_score = d.get("best_score", {}) if d.get("best_score") is Dictionary else {}
	total_rings = int(d.get("total_rings", 0))
	races = int(d.get("races", 0))
	wins = int(d.get("wins", 0))
	xp = int(d.get("xp", 0))
	ai_personality = StringName(str(d.get("ai_personality", "coach")))
	player_name = str(d.get("player_name", player_name)).strip_edges().substr(0, 24)
	if player_name.is_empty():
		player_name = "Racer"

func reset_progress() -> void:
	cleared.clear()
	best_time_ms.clear()
	best_score.clear()
	total_rings = 0
	races = 0
	wins = 0
	xp = 0
	save_progress()
