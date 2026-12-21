extends TestCase
## Score rules must match the backend exactly (shared/scoring_vectors.json).

func test_vectors_match_shared_fixture() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../shared/scoring_vectors.json").simplify_path(), FileAccess.READ)
	if not check(f != null, "shared/scoring_vectors.json not found"):
		return
	var vectors: Array = JSON.parse_string(f.get_as_text())
	check(vectors.size() >= 5, "fixture should have vectors")
	for v in vectors:
		var got := Scoring.compute(int(v.rings), int(v.enemies), int(v.timeMs), float(v.parTimeSec), int(v.placement), int(v.players))
		eq(got, int(v.expected), "score for %s" % JSON.stringify(v))

func test_time_bonus_never_negative() -> void:
	eq(Scoring.time_bonus(10_000_000, 60.0), 0)
	gt(Scoring.time_bonus(30_000, 60.0), 0)

func test_grades() -> void:
	eq(Scoring.grade(40_000, 60.0), "S")
	eq(Scoring.grade(60_000, 60.0), "A")
	eq(Scoring.grade(70_000, 60.0), "B")
	eq(Scoring.grade(90_000, 60.0), "C")
	eq(Scoring.grade(200_000, 60.0), "D")
	eq(Scoring.grade(1, 60.0, false), "-")

func test_format_time() -> void:
	eq(Scoring.format_time(83_456), "1:23.45")
	eq(Scoring.format_time(0), "0:00.00")
