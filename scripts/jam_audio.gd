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
var away := false
var web_leave: JavaScriptObject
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
	_watch_browser()

func _watch_browser() -> void:
	# The web build gets no application focus notification when its tab is hidden,
	# and its frame loop stops there, so listen to the page itself.
	if not OS.has_feature("web"):
		return
	web_leave = JavaScriptBridge.create_callback(_on_browser_focus)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", web_leave)
	var window := JavaScriptBridge.get_interface("window")
	window.addEventListener("blur", web_leave)
	window.addEventListener("focus", web_leave)

func _on_browser_focus(args: Array) -> void:
	var type := str(args[0].type)
	if type == "visibilitychange":
		_set_away(JavaScriptBridge.get_interface("document").hidden)
	else:
		_set_away(type == "blur")

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_set_away(true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_set_away(false)

func _set_away(value: bool) -> void:
	# Browsers keep playing a hidden tab's audio, so the game has to pause it.
	if away == value or music == null:
		return
	away = value
	music.stream_paused = away
	if away:
		for player in players.values():
			player.stop()

func activate() -> void:
	# Called from a real input press, not startup; respects browser autoplay.
	# A press also means the player is back, even if focus-in never arrived.
	_set_away(false)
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
	if activated and not muted and not away:
		players[name].play()
