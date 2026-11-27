class_name Sound
extends Node
## Central audio hub. Runs as the autoload "SoundHub"; the static API works from anywhere:
##   Sound.sfx("hit")                      one-shot (random variation <id>_N, pitch jitter, voice pool)
##   Sound.sfx_at("orc_grunt", pos)        positional one-shot (AudioStreamPlayer3D pool)
##   Sound.music("battle", 1.5)            looping music with crossfade ("" fades out)
##   Sound.jingle("item_get")              short cue, ducks the music while it plays
##   Sound.ambient("fire")                 looping ambient bed with crossfade ("" stops)
##   Sound.set_volume("Music", 0.8)        bus volume for the options menu (linear 0..1)
## Files: res://assets/audio/{sfx,music,ambient}/<id>.ogg (rendered by tools/audio/render_all.py).
## Missing files only push a warning once and never crash.

const BASE := "res://assets/audio/"
const BUSES: Array[String] = ["Music", "SFX", "Ambient"]
const VOICES := 24
const VOICES_3D := 16
const RATE_LIMIT_MSEC := 30
const PITCH_JITTER := 0.04
const DUCK_LEVEL := 0.25
## Musical / UI sounds keep their exact pitch.
const NO_JITTER: Array[String] = ["menu_move", "menu_select", "menu_back", "heart", "pickup", "heal",
	"charge_ready", "low_health", "error"]
## Top-down camera ~12 m above the action: 0 dB at that distance, gentle roll-off beyond.
const UNIT_SIZE_3D := 12.0
const MAX_DISTANCE_3D := 70.0

static var hub: Sound

var _streams: Dictionary = {}     # path -> AudioStream (or null when missing)
var _variants: Dictionary = {}    # sfx id -> Array of paths
var _last_variant: Dictionary = {}
var _last_play: Dictionary = {}   # sfx id -> msec
var _warned: Dictionary = {}

var _pool: Array[AudioStreamPlayer] = []
var _pool_started: Array[int] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool3d_started: Array[int] = []

var _music: Array[AudioStreamPlayer] = []
var _music_cur := 0
var _music_id := ""
var _amb: Array[AudioStreamPlayer] = []
var _amb_cur := 0
var _amb_id := ""
var _jingle: AudioStreamPlayer

var _fade: Dictionary = {}        # AudioStreamPlayer -> {g, target, speed}
var _duck := 1.0
var _duck_target := 1.0


# ---------------------------------------------------------------------------
# static API
# ---------------------------------------------------------------------------

static func sfx(id: String, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	if hub == null:
		return null
	return hub._play_sfx(id, volume_db, pitch)


static func sfx_at(id: String, pos: Vector3, volume_db := 0.0) -> AudioStreamPlayer3D:
	if hub == null:
		return null
	return hub._play_sfx_at(id, pos, volume_db)


static func music(id: String, fade := 1.0) -> void:
	if hub:
		hub._play_music(id, fade)


static func jingle(id: String) -> void:
	if hub:
		hub._play_jingle(id)


static func ambient(id: String, fade := 1.0) -> void:
	if hub:
		hub._play_ambient(id, fade)


static func current_music() -> String:
	return hub._music_id if hub else ""


static func current_ambient() -> String:
	return hub._amb_id if hub else ""


## Linear 0..1 (values above 1 boost). bus: "Master", "Music", "SFX" or "Ambient".
static func set_volume(bus: String, linear: float) -> void:
	ensure_buses()
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		push_warning("Sound: unknown bus '%s'" % bus)
		return
	linear = maxf(linear, 0.0)
	AudioServer.set_bus_mute(i, linear <= 0.0001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))


static func get_volume(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i < 0 or AudioServer.is_bus_mute(i):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(i))


## Wet level of the light room reverb on the SFX bus (e.g. 0.0 outdoors, 0.15 in halls).
static func set_sfx_reverb(wet: float) -> void:
	ensure_buses()
	var i := AudioServer.get_bus_index("SFX")
	for k in AudioServer.get_bus_effect_count(i):
		var fx := AudioServer.get_bus_effect(i, k)
		if fx is AudioEffectReverb:
			(fx as AudioEffectReverb).wet = clampf(wet, 0.0, 1.0)
			AudioServer.set_bus_effect_enabled(i, k, wet > 0.0)


## Creates the Music / SFX / Ambient buses (children of Master) if the project has none.
static func ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")
		if bus_name == "SFX":
			var rv := AudioEffectReverb.new()
			rv.room_size = 0.45
			rv.damping = 0.65
			rv.spread = 0.8
			rv.predelay_msec = 18.0
			rv.dry = 1.0
			rv.wet = 0.06
			AudioServer.add_bus_effect(i, rv)
	# Safety limiter on Master so many overlapping sounds never clip (only if Master is untouched).
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		lim.pre_gain_db = 0.0
		AudioServer.add_bus_effect(0, lim)


# ---------------------------------------------------------------------------
# lifecycle
# ---------------------------------------------------------------------------

func _enter_tree() -> void:
	hub = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	if _pool.is_empty():
		_build_players()


func _exit_tree() -> void:
	if hub == self:
		hub = null
	for p in get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer3D:
			p.stop()
			p.stream = null
	_streams.clear()
	_variants.clear()
	_fade.clear()


func _build_players() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.name = "Sfx%d" % i
		add_child(p)
		_pool.append(p)
		_pool_started.append(0)
	for i in VOICES_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.name = "Sfx3D%d" % i
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = UNIT_SIZE_3D
		p3.max_distance = MAX_DISTANCE_3D
		p3.panning_strength = 0.7
		p3.attenuation_filter_cutoff_hz = 9000.0
		p3.attenuation_filter_db = -10.0
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p3)
		_pool3d.append(p3)
		_pool3d_started.append(0)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.name = "Music%d" % i
		add_child(m)
		_music.append(m)
		var a := AudioStreamPlayer.new()
		a.bus = "Ambient"
		a.name = "Ambient%d" % i
		add_child(a)
		_amb.append(a)
	_jingle = AudioStreamPlayer.new()
	_jingle.bus = "Music"
	_jingle.name = "Jingle"
	add_child(_jingle)
	_jingle.finished.connect(func() -> void: _duck_target = 1.0)


func _process(delta: float) -> void:
	var rate := 7.0 if _duck_target < _duck else 1.2
	_duck = move_toward(_duck, _duck_target, delta * rate)
	if _jingle.playing:
		_duck_target = DUCK_LEVEL
	for p: AudioStreamPlayer in _fade.keys():
		var st: Dictionary = _fade[p]
		var g: float = st.g
		var target: float = st.target
		g = target if st.speed <= 0.0 else move_toward(g, target, st.speed * delta)
		st.g = g
		var amp := sin(g * PI * 0.5)  # equal-power crossfade curve
		if _music.has(p):
			amp *= _duck
		p.volume_db = linear_to_db(maxf(amp, 0.00001))
		if g <= 0.0 and target <= 0.0:
			if p.playing:
				p.stop()
			_fade.erase(p)


# ---------------------------------------------------------------------------
# loading
# ---------------------------------------------------------------------------

func _warn_once(key: String, msg: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(msg)


func _load(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	_streams[path] = s
	return s


func _loop_stream(kind: String, id: String) -> AudioStream:
	var path := "%s%s/%s.ogg" % [BASE, kind, id]
	var s := _load(path)
	if s == null:
		_warn_once(path, "Sound: missing %s '%s' (%s)" % [kind, id, path])
		return null
	if "loop" in s:
		s.set("loop", true)
	return s


func _sfx_paths(id: String) -> Array:
	if _variants.has(id):
		return _variants[id]
	var list: Array = []
	var i := 1
	while true:
		var p := "%ssfx/%s_%d.ogg" % [BASE, id, i]
		if not ResourceLoader.exists(p):
			break
		list.append(p)
		i += 1
	if list.is_empty():
		var p := "%ssfx/%s.ogg" % [BASE, id]
		if ResourceLoader.exists(p):
			list.append(p)
	_variants[id] = list
	return list


func _pick_sfx(id: String) -> AudioStream:
	var paths := _sfx_paths(id)
	if paths.is_empty():
		_warn_once("sfx:" + id, "Sound: missing sfx '%s'" % id)
		return null
	var k := 0
	if paths.size() > 1:
		k = randi() % paths.size()
		if k == _last_variant.get(id, -1):
			k = (k + 1 + randi() % (paths.size() - 1)) % paths.size()
	_last_variant[id] = k
	var s := _load(paths[k])
	if s == null:
		_warn_once(paths[k], "Sound: could not load '%s'" % paths[k])
	return s


func _rate_ok(id: String) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(id, -100000)) < RATE_LIMIT_MSEC:
		return false
	_last_play[id] = now
	return true


func _jitter(id: String, pitch: float) -> float:
	if NO_JITTER.has(id):
		return pitch
	return pitch * (1.0 + randf_range(-PITCH_JITTER, PITCH_JITTER))


# ---------------------------------------------------------------------------
# players
# ---------------------------------------------------------------------------

func _play_sfx(id: String, volume_db: float, pitch: float) -> AudioStreamPlayer:
	if not _rate_ok(id):
		return null
	var s := _pick_sfx(id)
	if s == null:
		return null
	var i := _free_voice(_pool, _pool_started)
	var p := _pool[i]
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.05, _jitter(id, pitch))
	p.play()
	_pool_started[i] = Time.get_ticks_msec()
	return p


func _play_sfx_at(id: String, pos: Vector3, volume_db: float) -> AudioStreamPlayer3D:
	if not _rate_ok(id + "@3d"):
		return null
	var s := _pick_sfx(id)
	if s == null:
		return null
	var i := _free_voice(_pool3d, _pool3d_started)
	var p := _pool3d[i]
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = _jitter(id, 1.0)
	p.global_position = pos
	p.play()
	_pool3d_started[i] = Time.get_ticks_msec()
	return p


## First idle voice, otherwise steal the one that started longest ago.
func _free_voice(pool: Array, started: Array[int]) -> int:
	var oldest := 0
	for i in pool.size():
		if not pool[i].playing:
			return i
		if started[i] < started[oldest]:
			oldest = i
	return oldest


func _fade_to(p: AudioStreamPlayer, target: float, time: float, from := -1.0) -> void:
	var st: Dictionary = _fade.get(p, {"g": 1.0 if p.playing else 0.0})
	if from >= 0.0:
		st.g = from
	st.target = target
	st.speed = 0.0 if time <= 0.0 else 1.0 / time
	_fade[p] = st


func _crossfade(players: Array[AudioStreamPlayer], cur: int, s: AudioStream, fade: float) -> int:
	_fade_to(players[cur], 0.0, fade)
	if s == null:
		return cur
	var nxt := 1 - cur
	var p := players[nxt]
	p.stop()
	p.stream = s
	_fade_to(p, 1.0, fade, 0.0 if fade > 0.0 else 1.0)
	p.volume_db = -80.0 if fade > 0.0 else 0.0
	p.play()
	return nxt


func _play_music(id: String, fade: float) -> void:
	if id == _music_id and (id == "" or _music[_music_cur].playing):
		return
	_music_id = id
	var s: AudioStream = null
	if id != "":
		s = _loop_stream("music", id)
	_music_cur = _crossfade(_music, _music_cur, s, fade)


func _play_ambient(id: String, fade: float) -> void:
	if id == _amb_id and (id == "" or _amb[_amb_cur].playing):
		return
	_amb_id = id
	var s: AudioStream = null
	if id != "":
		s = _loop_stream("ambient", id)
	_amb_cur = _crossfade(_amb, _amb_cur, s, fade)


func _play_jingle(id: String) -> void:
	var path := "%smusic/%s.ogg" % [BASE, id]
	var s := _load(path)
	if s == null:
		_warn_once(path, "Sound: missing jingle '%s' (%s)" % [id, path])
		return
	if "loop" in s:
		s.set("loop", false)
	_jingle.stream = s
	_jingle.play()
	_duck_target = DUCK_LEVEL
