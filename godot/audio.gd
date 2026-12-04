extends Node
## Musik (zwischen den Stücken ca. 2 s Pause) und Soundeffekte

var music: AudioStreamPlayer
var pool: Array = []
var pool_i := 0
var streams := {}
var tracks := {"menu": ["menu_zuendung"], "play": ["play_donnerschlag", "play_vollgas", "play_hochspannung", "play_nachbrenner", "play_sternenwind"], "boss": ["boss_schlachtschiff", "boss_sturmangriff", "boss_puls", "boss_finsternis"], "over": ["over"]}
var cat := ""
var last_track := ""
var gap_t := -1.0
var last_play := {}
var music_on := true
var sfx_on := true

## getrennte Kanäle: Musik und Effekte laufen über eigene Busse (eigene Lautstärke, Effekte
## werden nicht von der Musik verschluckt, Musik wird bei Explosionen kurz leiser)
var duck := 0.0
func _buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Music")
		AudioServer.set_bus_send(i, "Master")
		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(2, -3.0)   # Mitten etwas zurück, Platz für die Effekte
		eq.set_band_gain_db(3, -2.0)
		AudioServer.add_bus_effect(i, eq)
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		var j := AudioServer.bus_count - 1
		AudioServer.set_bus_name(j, "SFX")
		AudioServer.set_bus_send(j, "Master")
		var comp := AudioEffectCompressor.new()
		comp.threshold = -16.0
		comp.ratio = 3.0
		comp.attack_us = 1500.0
		comp.release_ms = 120.0
		AudioServer.add_bus_effect(j, comp)
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = -0.8
	lim.threshold_db = -2.0
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, lim)

func _ready() -> void:
	_buses()
	music = AudioStreamPlayer.new()
	music.volume_db = -11.0
	music.bus = "Music"
	add_child(music)
	music.finished.connect(func(): gap_t = 2.0 if cat != "over" else -1.0)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	# alle Effekte vorab laden – sonst ruckelt es beim ersten Abspielen
	for n in ["laser", "hit", "clang", "boom", "boom_big", "missile", "pickup", "hurt", "shield", "roll", "whoosh", "charge", "cube", "zap", "thunder", "warp", "nova", "alarm", "fanfare"]:
		_load(n)

func _load(n: String) -> AudioStream:
	if streams.has(n):
		return streams[n]
	var path := "res://audio/%s.ogg" % n
	if not ResourceLoader.exists(path):
		path = "res://audio/%s.wav" % n
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	streams[n] = s
	return s

func play_music(c: String) -> void:
	if c == cat and music.playing:
		return
	cat = c
	_next()

func _next() -> void:
	gap_t = -1.0
	if not music_on:
		music.stop()
		return
	var list: Array = tracks.get(cat, [])
	if list.is_empty():
		return
	var choice: String = list[randi() % list.size()]
	if list.size() > 1:
		while choice == last_track:
			choice = list[randi() % list.size()]
	last_track = choice
	var s := _load(choice)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	music.stream = s
	music.play()

func set_music(on: bool) -> void:
	music_on = on
	if on:
		_next()
	else:
		music.stop()

func _process(dt: float) -> void:
	# Musik kurz absenken, wenn es kracht
	duck = maxf(0.0, duck - dt * 1.6)
	var mb := AudioServer.get_bus_index("Music")
	if mb >= 0:
		AudioServer.set_bus_volume_db(mb, -6.0 * duck)
	if gap_t > 0:
		gap_t -= dt
		if gap_t <= 0:
			_next()

func sfx(n: String, vol := 0.0, pitch_var := 0.08, min_gap := 0.0) -> void:
	if not sfx_on:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0 and now - float(last_play.get(n, -10.0)) < min_gap:
		return
	last_play[n] = now
	var s := _load(n)
	if s == null:
		return
	var p: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = s
	p.volume_db = vol
	# nur minimale Tonhöhen-Streuung – sonst ergeben schnelle Schussfolgen eine zweite "Melodie"
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var) * 0.25
	p.play()
	if n.begins_with("boom") or n == "nova" or n == "hurt" or n == "thunder":
		duck = 1.0
