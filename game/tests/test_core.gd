extends TestCase

func test_input_axes() -> void:
	eq(InputFrame.axis_x(InputFrame.RIGHT), 1.0)
	eq(InputFrame.axis_x(InputFrame.LEFT), -1.0)
	eq(InputFrame.axis_x(InputFrame.LEFT | InputFrame.RIGHT), 0.0)
	eq(InputFrame.axis_y(InputFrame.UP), -1.0)
	check(InputFrame.is_valid(InputFrame.ALL), "ALL valid")
	check(not InputFrame.is_valid(64), "64 invalid")
	check(not InputFrame.is_valid(-1), "-1 invalid")

func test_progress_unlocks_next_level() -> void:
	var saved := {"cleared": GameState.cleared.duplicate(), "best": GameState.best_time_ms.duplicate(), "score": GameState.best_score.duplicate(), "xp": GameState.xp, "races": GameState.races, "wins": GameState.wins, "rings": GameState.total_rings}
	GameState.cleared.clear()
	GameState.best_time_ms.clear()  # isolate from whatever the local save holds
	GameState.best_score.clear()
	var l2 := Registry.level(&"shores_2")
	check(not GameState.is_unlocked(l2), "shores_2 locked initially")
	var out := GameState.record_solo_result(&"shores_1", true, 50_000, 20, 5000, 1)
	check(GameState.is_unlocked(l2), "shores_2 unlocked after clearing shores_1")
	check(out["new_best_time"], "first clear is a best time")
	gt(out["xp_gained"], 0)
	var out2 := GameState.record_solo_result(&"shores_1", true, 60_000, 20, 4000, 2)
	check(not out2["new_best_time"], "slower run is not a best")
	GameState.cleared = saved["cleared"]
	GameState.best_time_ms = saved["best"]
	GameState.best_score = saved["score"]
	GameState.xp = saved["xp"]
	GameState.races = saved["races"]
	GameState.wins = saved["wins"]
	GameState.total_rings = saved["rings"]
	GameState.save_progress()

func test_settings_rebind_swaps_conflicts() -> void:
	var saved := Settings.key_overrides.duplicate()
	Settings.reset_controls()
	var jump_key := Settings.primary_key(&"jump")
	Settings.rebind(&"ability", jump_key)
	eq(Settings.primary_key(&"ability"), jump_key, "ability takes jump's key")
	check(Settings.primary_key(&"jump") != jump_key, "jump got swapped key")
	Settings.key_overrides = saved
	Settings.apply_input_map()
	Settings.save_settings()

func test_translations_registered() -> void:
	TranslationServer.set_locale("es")
	eq(tr("PLAY"), "JUGAR")
	TranslationServer.set_locale("fr")
	eq(tr("SETTINGS"), "PARAMÈTRES")
	TranslationServer.set_locale(Settings.language)
