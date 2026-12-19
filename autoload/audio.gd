extends Node
## Музыка с кроссфейдом и пул звуковых эффектов. Ресурсы, которых нет,
## аккуратно игнорируются, чтобы проект запускался даже без аудио.

const MUSIC_DB := -11.0
const AMBIENT_DB := -19.0
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const AMBIENT_BUS := "Ambient"

const MUSIC := {
	"menu": "res://audio/music_menu.wav",
	"wastes": "res://audio/music_wastes.wav",
	"mines": "res://audio/music_mines.wav",
	"vow": "res://audio/music_vow.wav",
	"tower": "res://audio/music_tower.wav",
	"boss": "res://audio/music_boss.wav",
	"boss_rage": "res://audio/music_boss_rage.wav",
}

## Фоновые эмбиент-петли локаций (тихий ветер, капель, шёпот).
const AMBIENT := {
	"wastes": "res://audio/amb_wastes.wav",
	"mines": "res://audio/amb_mines.wav",
	"vow": "res://audio/amb_vow.wav",
	"tower": "res://audio/amb_tower.wav",
}

const SFX_PATHS := {
	"shoot": "res://audio/sfx_shoot.wav",
	"hit": "res://audio/sfx_hit.wav",
	"hurt": "res://audio/sfx_hurt.wav",
	"pickup": "res://audio/sfx_pickup.wav",
	"coin": "res://audio/sfx_coin.wav",
	"item": "res://audio/sfx_item.wav",
	"levelup": "res://audio/sfx_levelup.wav",
	"dash": "res://audio/sfx_dash.wav",
	"explosion": "res://audio/sfx_explosion.wav",
	"roar": "res://audio/sfx_roar.wav",
	"gate": "res://audio/sfx_gate.wav",
	"click": "res://audio/sfx_click.wav",
	"craft": "res://audio/sfx_craft.wav",
	"death": "res://audio/sfx_death.wav",
	"victory": "res://audio/sfx_victory.wav",
	"boss_shot": "res://audio/sfx_boss_shot.wav",
	"gift": "res://audio/sfx_gift.wav",
	"altar": "res://audio/sfx_altar.wav",
	"block": "res://audio/sfx_block.wav",
	"heal": "res://audio/sfx_heal.wav",
	"crit": "res://audio/sfx_crit.wav",
	"whistle": "res://audio/sfx_whistle.wav",
	"campfire": "res://audio/sfx_campfire.wav",
	"fork": "res://audio/sfx_fork.wav",
	"legendary": "res://audio/sfx_legendary.wav",
	"dodge": "res://audio/sfx_dodge.wav",
}

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _current_key := ""
var _fading := false
var _fade_t := 0.0
var _fade_dur := 0.6
var _fade_old: AudioStreamPlayer

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var _cache := {}
var _warned := {}

var _amb_a: AudioStreamPlayer
var _amb_b: AudioStreamPlayer
var _amb_active: AudioStreamPlayer
var _amb_key := ""
var _ducked := false
var _duck_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_ensure_bus(AMBIENT_BUS)
	_music_a = _make_player()
	_music_b = _make_player()
	_active = _music_a
	_amb_a = _make_ambient_player()
	_amb_b = _make_ambient_player()
	_amb_active = null
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.bus = SFX_BUS
		add_child(p)
		_sfx_players.append(p)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")


func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.bus = MUSIC_BUS
	p.volume_db = MUSIC_DB
	add_child(p)
	return p


func _make_ambient_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.bus = AMBIENT_BUS
	p.volume_db = -60.0
	add_child(p)
	return p


## Эмбиент локации (ветер, капель, шёпот) с плавным кроссфейдом.
func play_ambient(key: String, fade: float = 1.2) -> void:
	if key == _amb_key and _amb_active != null and _amb_active.playing:
		return
	_amb_key = key
	if not AMBIENT.has(key):
		stop_ambient(fade)
		return
	var stream := _load_stream(AMBIENT[key])
	if stream == null:
		return
	_prepare_loop(stream, true)
	if _amb_active != null:
		var old := _amb_active
		var otw := create_tween()
		otw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		otw.tween_property(old, "volume_db", -60.0, maxf(0.05, fade))
		otw.tween_callback(old.stop)
	_amb_active = _amb_b if _amb_active == _amb_a else _amb_a
	_amb_active.stream = stream
	_amb_active.volume_db = -50.0
	_amb_active.play()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_amb_active, "volume_db", AMBIENT_DB, maxf(0.05, fade))


func stop_ambient(fade: float = 0.8) -> void:
	_amb_key = ""
	if _amb_active == null:
		return
	var player := _amb_active
	_amb_active = null
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(player, "volume_db", -60.0, maxf(0.05, fade))
	tw.tween_callback(player.stop)


## Приглушение музыки, когда открыто меню/пауза/лавка/выбор.
func set_overlay_duck(on: bool) -> void:
	if on == _ducked:
		return
	_ducked = on
	var idx := AudioServer.get_bus_index(MUSIC_BUS)
	if idx < 0:
		return
	var target := -10.0 if on else 0.0
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_duck_tween.tween_method(func(v: float): AudioServer.set_bus_volume_db(idx, v), AudioServer.get_bus_volume_db(idx), target, 0.2)


func play_music(key: String, fade: float = 0.8) -> void:
	if key == "menu":
		stop_ambient(fade)
	set_overlay_duck(false)
	if key == _current_key and _active != null and _active.playing:
		return
	if not MUSIC.has(key):
		return
	var stream := _load_stream(MUSIC[key])
	if stream == null:
		_current_key = key
		return
	_current_key = key
	_prepare_loop(stream, true)
	_fade_old = _active
	if _fade_old != null:
		_fade_old.volume_db = MUSIC_DB
	_active = _music_b if _active == _music_a else _music_a
	_active.stream = stream
	_active.volume_db = -60.0
	_active.play()
	_fading = true
	_fade_t = 0.0
	_fade_dur = maxf(0.05, fade)


func stop_music(fade: float = 0.6) -> void:
	_current_key = ""
	_fade_old = _active
	_active = null
	_fading = false
	if _fade_old != null:
		var player := _fade_old
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(player, "volume_db", -60.0, fade)
		tween.tween_callback(player.stop)


func _process(delta: float) -> void:
	if not _fading or _active == null:
		return
	_fade_t += delta
	var k := clampf(_fade_t / _fade_dur, 0.0, 1.0)
	_active.volume_db = lerpf(-60.0, MUSIC_DB, k)
	if _fade_old != null:
		_fade_old.volume_db = lerpf(MUSIC_DB, -60.0, k)
	if k >= 1.0:
		_fading = false
		if _fade_old != null:
			_fade_old.stop()
			_fade_old.volume_db = MUSIC_DB
		_fade_old = null


func sfx(key: String, volume_db: float = -4.0, pitch: float = 1.0, pitch_jitter: float = 0.06) -> void:
	if not SFX_PATHS.has(key):
		return
	var stream := _load_stream(SFX_PATHS[key])
	if stream == null:
		return
	var p := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.05, pitch + randf_range(-pitch_jitter, pitch_jitter))
	p.play()


func click() -> void:
	sfx("click", -8.0, 1.0, 0.02)


func _load_stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		if not _warned.has(path):
			_warned[path] = true
			push_warning("Аудиофайл не найден: %s" % path)
		_cache[path] = null
		return null
	var stream := load(path)
	if stream is AudioStreamWAV:
		_prepare_loop(stream, false)
	_cache[path] = stream
	return stream


func _prepare_loop(stream: AudioStream, looped: bool) -> void:
	if not (stream is AudioStreamWAV):
		return
	var wav := stream as AudioStreamWAV
	if wav.data.is_empty():
		return
	var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
	var channels := 2 if wav.stereo else 1
	var frames := wav.data.size() / maxi(1, bytes_per_sample * channels)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
	wav.loop_begin = 0
	wav.loop_end = frames
