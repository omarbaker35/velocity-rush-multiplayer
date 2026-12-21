class_name Scoring
extends RefCounted
## Score rules. Mirrored exactly by backend/src/domain/scoring.ts; both are verified against
## shared/scoring_vectors.json so client display and server authority never disagree.

const RING_POINTS := 100
const ENEMY_POINTS := 250
const TIME_POINTS_PER_SEC := 100
const PAR_MULTIPLIER := 1.5
const PLACEMENT_POINTS := 1000

static func time_bonus(time_ms: int, par_time_sec: float) -> int:
	var limit_ms := int(round(par_time_sec * PAR_MULTIPLIER * 1000.0))
	return maxi(0, (limit_ms - time_ms) * TIME_POINTS_PER_SEC / 1000)

static func compute(rings: int, enemies: int, time_ms: int, par_time_sec: float, placement: int = 0, players: int = 1) -> int:
	var s := rings * RING_POINTS + enemies * ENEMY_POINTS + time_bonus(time_ms, par_time_sec)
	if placement > 0 and players > 1:
		s += (players - placement) * PLACEMENT_POINTS
	return s

## Letter grade relative to what a strong run on this level earns.
static func grade(time_ms: int, par_time_sec: float, finished: bool = true) -> String:
	if not finished:
		return "-"
	var ratio := float(time_ms) / (par_time_sec * 1000.0)
	if ratio <= 0.8: return "S"
	if ratio <= 1.0: return "A"
	if ratio <= 1.25: return "B"
	if ratio <= 1.6: return "C"
	return "D"

static func xp_for(score: int, finished: bool) -> int:
	return (score / 50) + (100 if finished else 10)

static func format_time(ms: int) -> String:
	ms = maxi(ms, 0)
	return "%d:%02d.%02d" % [ms / 60000, (ms / 1000) % 60, (ms % 1000) / 10]
