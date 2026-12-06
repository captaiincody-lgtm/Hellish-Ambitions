extends Node
## Global AudioManager autoload: handles looping dark-fantasy music tracks and pooled SFX.

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _current_track: String = ""
var _stream_cache: Dictionary = {}

var music_muted: bool = false
var sfx_muted: bool = false
var music_volume_db: float = -8.0
var sfx_volume_db: float = -4.0

const SFX_POOL_SIZE := 10


func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.volume_db = music_volume_db
	add_child(_music_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.volume_db = sfx_volume_db
		add_child(p)
		_sfx_players.append(p)


func _load_wav(res_path: String, loop: bool) -> AudioStream:
	var key := "%s|%s" % [res_path, str(loop)]
	if _stream_cache.has(key):
		return _stream_cache[key]

	if not ResourceLoader.exists(res_path):
		return null
	var stream := load(res_path)
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream.duplicate()
		if loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var channels := 2 if wav.stereo else 1
			wav.loop_end = int(wav.data.size() / max(1, bytes_per_sample * channels))
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		_stream_cache[key] = wav
		return wav
	_stream_cache[key] = stream
	return stream


func play_music(track_name: String) -> void:
	if track_name == _current_track and _music_player.playing:
		return
	_current_track = track_name
	if music_muted:
		_music_player.stop()
		return
	var path := "res://assets/audio/music/%s.wav" % track_name
	var stream := _load_wav(path, true)
	if stream == null:
		return
	_music_player.stream = stream
	_music_player.volume_db = music_volume_db
	_music_player.play()


func stop_music() -> void:
	_current_track = ""
	_music_player.stop()


func play_sfx(sfx_name: String, pitch_jitter: float = 0.06, vol_offset_db: float = 0.0) -> void:
	if sfx_muted:
		return
	var path := "res://assets/audio/sfx/%s.wav" % sfx_name
	var stream := _load_wav(path, false)
	if stream == null:
		return
	var player := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % SFX_POOL_SIZE
	player.stream = stream
	player.volume_db = sfx_volume_db + vol_offset_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()


func toggle_music_mute() -> bool:
	music_muted = not music_muted
	if music_muted:
		_music_player.stop()
	elif _current_track != "":
		var t := _current_track
		_current_track = ""
		play_music(t)
	return music_muted


func toggle_sfx_mute() -> bool:
	sfx_muted = not sfx_muted
	return sfx_muted
