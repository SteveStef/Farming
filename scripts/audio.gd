extends Node
## Music, weather ambience and sound effects.
## The sounds in res://assets/audio/ are made by tools/render_sounds.js from tools/sound.js (all synthesized,
## chosen on the "Farm game sounds" page). Three buses, Music, Weather and Sounds, have their own volume,
## set from the Esc menu and kept in user://settings.json.

const DIR := "res://assets/audio/"
const BUSES := {"music": "Music", "weather": "Weather", "sfx": "Sounds"}
## loudness tweaks per effect, in dB, so they sit together
const SFX_DB := {"step": 3.0, "chicken": 4.0, "sheep": 3.0, "pig": 3.0, "click": -4.0, "open": -3.0, "error": -3.0,
	"sell": 2.0, "buy": 2.0, "collect": 0.0, "milestone": -2.0, "sleep": -2.0, "morning": -3.0,
	"pull": 3.0, "chop": -3.0, "crack": 1.0, "caw": 4.0, "cast": 1.0, "bite": -1.0, "catch": 2.0, "lost": 2.0}
## the weather and night sounds sit well under the music (the Weather slider in Esc goes on top of this)
const AMBIENCE_DB := -13.0
const ANIMAL_VOICE := {"chicken": "chicken", "cow": "cow", "sheep": "sheep", "pig": "pig"}

var farm: Node  # main.gd
var SETTINGS := "user://test_settings.json" if DisplayServer.get_name() == "headless" else "user://settings.json"
var volume := {"music": 0.6, "weather": 0.8, "sfx": 0.8}
var muted := false  # M or the Esc menu: silences everything, and the sliders keep their settings
var music: AudioStreamPlayer
var amb: Array[AudioStreamPlayer] = []
var amb_now := ""
var pool: Array[AudioStreamPlayer] = []
var streams := {}
var last_gold := -1
var animal_timer := 6.0
var fades := {}


func _ready() -> void:
	for key: String in BUSES:
		if AudioServer.get_bus_index(BUSES[key]) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, BUSES[key])
			AudioServer.set_bus_send(i, "Master")
	_load_settings()
	music = _player("Music")
	music.stream = _stream("music_porch", true)
	music.volume_db = -60.0
	for i in 2:
		amb.append(_player("Weather"))
	for i in 10:
		pool.append(_player("Sounds"))
	music.play()
	_fade(music, -3.0, 4.0)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _stream(file: String, loop := false) -> AudioStream:
	if not streams.has(file):
		var s: AudioStream = load(DIR + file + ".ogg")
		if s is AudioStreamOggVorbis:
			s.loop = loop
		streams[file] = s
	return streams[file]


func _fade(p: AudioStreamPlayer, to_db: float, secs: float) -> void:
	if fades.has(p) and fades[p].is_valid():
		fades[p].kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, secs)
	fades[p] = tw


## Plays a sound effect: a little random pitch keeps repeats from sounding mechanical.
func sfx(id: String, db := 0.0, wobble := 0.04) -> void:
	var p: AudioStreamPlayer = null
	for q in pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = pool[0]
		pool.push_back(pool.pop_front())
	p.stream = _stream("sfx_" + id)
	p.volume_db = db + SFX_DB.get(id, 0.0)
	p.pitch_scale = 1.0 + randf_range(-wobble, wobble)
	p.play()


## A sound from a spot in the world (an animal): quieter the farther it is from the farmer.
func sfx_at(id: String, at: Node2D, db := 0.0) -> void:
	var p := AudioStreamPlayer2D.new()
	p.bus = "Sounds"
	p.stream = _stream("sfx_" + id)
	p.volume_db = db + SFX_DB.get(id, 0.0)
	p.pitch_scale = randf_range(0.92, 1.08)
	p.max_distance = 260.0
	p.attenuation = 1.6
	at.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func animal(kind: String, at: Node2D = null, db := 0.0) -> void:
	if not ANIMAL_VOICE.has(kind):
		return
	if at:
		sfx_at(ANIMAL_VOICE[kind], at, db)
	else:
		sfx(ANIMAL_VOICE[kind], db, 0.06)


## Going to sleep: the music dips under the fade and comes back in the morning.
func night_fade(down: bool) -> void:
	_fade(music, -24.0 if down else -3.0, 0.6 if down else 2.5)


func _process(delta: float) -> void:
	if farm == null or farm.game == null or farm.weather == null:
		return
	var want := _ambience()
	if want != amb_now:
		_switch_ambience(want)
	# money in and out makes a coin sound, wherever it came from (market, orders, shops, the mayor)
	var g: int = farm.game.gold
	if last_gold >= 0 and g != last_gold and not farm.sleeping:
		sfx("sell" if g > last_gold else "buy")
	last_gold = g
	# now and then an animal near the farmer makes a noise
	animal_timer -= delta
	if animal_timer <= 0.0:
		animal_timer = randf_range(7.0, 16.0)
		var near: Array = farm.animal_nodes.filter(func(a): return ANIMAL_VOICE.has(a.data.kind) \
			and a.position.distance_to(farm.player.position) < 150.0)
		if near.size() > 0 and not farm.sleeping:
			var a: Node2D = near.pick_random()
			animal(a.data.kind, a, -6.0)


func _ambience() -> String:
	var k: String = farm.weather.kind
	var m: float = farm.game.minutes
	var night := m >= 20 * 60 or m < 5 * 60
	if night and k in ["sunny", "cloudy", "windy"]:
		return "snow" if farm.game.season() == "winter" else "night"
	return k


func _switch_ambience(want: String) -> void:
	amb_now = want
	var old := amb[0]
	var new := amb[1]
	amb.reverse()
	_fade(old, -60.0, 3.0)
	new.stream = _stream("amb_" + want, true)
	new.volume_db = -60.0
	new.play(randf() * 10.0)
	_fade(new, AMBIENCE_DB, 3.0)


# ---------- volume settings ----------

func set_volume(key: String, v: float) -> void:
	volume[key] = clampf(v, 0.0, 1.0)
	_apply(key)
	_save_settings()


func set_muted(on: bool) -> void:
	muted = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)
	_save_settings()


func toggle_mute() -> void:
	set_muted(not muted)


func _apply(key: String) -> void:
	var i := AudioServer.get_bus_index(BUSES[key])
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volume[key], 0.0001)))
	AudioServer.set_bus_mute(i, volume[key] <= 0.001)


func _load_settings() -> void:
	if FileAccess.file_exists(SETTINGS):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
		if d is Dictionary:
			for key: String in volume:
				if d.has(key):
					volume[key] = clampf(float(d[key]), 0.0, 1.0)
			muted = bool(d.get("muted", false))
	for key: String in BUSES:
		_apply(key)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)


func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if f:
		var d := volume.duplicate()
		d["muted"] = muted
		f.store_string(JSON.stringify(d))
