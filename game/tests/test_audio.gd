extends TestCase
## Every sound the code can request must exist and be playable. Scans the source for literal
## Audio.sfx(&"…") / play_music(&"…") calls plus the data-driven names (abilities, level music).

const DYNAMIC_SFX := [&"boost", &"rift_dash", &"charge_roll", &"defeat"]

func _scan(dir: String, out: Dictionary) -> void:
	var re := RegEx.create_from_string("Audio\\.(sfx|play_music)\\(&\"([a-z0-9_]+)\"")
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for m in re.search_all(FileAccess.get_file_as_string(dir.path_join(f))):
				out["%s/%s" % ["music" if m.get_string(1) == "play_music" else "sfx", m.get_string(2)]] = true
	for d in DirAccess.get_directories_at(dir):
		if d != "tests" and not d.begins_with("."):
			_scan(dir.path_join(d), out)

func test_every_referenced_sound_exists() -> void:
	var names := {}
	_scan("res://", names)
	for n in DYNAMIC_SFX:
		names["sfx/%s" % n] = true
	for info in Registry.levels():
		names["music/%s" % info.music] = true
	gt(names.size(), 30, "found sound references")
	for key: String in names:
		var parts := key.split("/")
		var stream: AudioStream = Audio._load(parts[0], StringName(parts[1]))
		if check(stream != null, "missing audio %s" % key):
			gt(stream.get_length(), 0.03, "%s has content" % key)

func test_music_loops_cleanly() -> void:
	Audio.play_music(&"shores")
	var wav := Audio._load("music", &"shores") as AudioStreamWAV
	check(wav != null, "shores music is a WAV")
	if wav:
		eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "music loops")
		near(float(wav.loop_end) / wav.mix_rate, wav.get_length(), 0.01, "loop spans the whole track")
	Audio.stop_music()
