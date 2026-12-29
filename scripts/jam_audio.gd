extends Node
# Separate preference file so old score/checkpoint keys and bytes stay unchanged.
const PREFS := "user://ghr_audio_v1.cfg"
const MUSIC := preload("res://audio/snowlight.ogg")
const CUES := {
	"throw": preload("res://audio/throw.wav"),
	"hit": preload("res://audio/hit.wav"),
	"roll": preload("res://audio/roll.wav"),
	"win": preload("res://audio/win.wav"),
	"lose": preload("res://audio/lose.wav"),
}
var prefs_path := PREFS
var persist := true
var muted := false
var activated := false
var music: AudioStreamPlayer
var players := {}

func _ready() -> void:
	if persist:
		var cfg := ConfigFile.new()
		if cfg.load(prefs_path) == OK:
			muted = cfg.get_value("audio", "muted", false) == true
	music = AudioStreamPlayer.new()
	var loop := MUSIC.duplicate() as AudioStreamOggVorbis
	loop.loop = true
	music.stream = loop
	music.volume_db = -15
	add_child(music)
	for cue in CUES:
		var player := AudioStreamPlayer.new()
		player.stream = CUES[cue]
		player.volume_db = -8 if cue in ["throw", "hit", "roll"] else -5
		player.max_polyphony = 2
		add_child(player)
		players[cue] = player

func activate() -> void:
	# Called from a real input press, not startup; respects browser autoplay.
	if activated:
		return
	activated = true
	if not muted:
		music.play()

func stop_all() -> void:
	music.stop()
	for player in players.values():
		player.stop()

func toggle() -> void:
	muted = not muted
	if muted:
		stop_all()
	elif activated:
		music.play()
	if persist:
		var cfg := ConfigFile.new()
		cfg.set_value("audio", "muted", muted)
		if cfg.save(prefs_path) != OK:
			push_warning("Could not remember audio preference")

func cue(name: String) -> void:
	if activated and not muted:
		players[name].play()
