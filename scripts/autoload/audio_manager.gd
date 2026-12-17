extends Node
## Autoload "AudioManager": centraliza efeitos sonoros e músicas do jogo.
##
## - SFX usam um pool fixo de players (sem instanciar nós por som).
## - A música atual faz fade-in e troca de faixa sem estourar no ouvido.
## - Arquivos ausentes são ignorados com aviso, sem quebrar o gameplay
##   (os sons provisórios podem ser substituídos mantendo os mesmos nomes).
##   Os WAVs gerados por `tools/generate_audio.gd` já vêm equalizados em RMS,
##   então todos usam o mesmo volume-base (sem ajustes por som).
## - Em execuções headless (testes/CI) os streams são carregados e validados,
##   mas a saída física não é iniciada: o driver "Dummy" não tem saída de
##   áudio e segura playbacks em loop até o encerramento do processo.
##
## Registrado em project.godot como "AudioManager".

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"

const SFX_TRACKS := {
	&"jump": "jump",
	&"slide": "slide",
	&"dash": "dash",
	&"land": "land",
	&"hit": "hit",
	&"near_miss": "near_miss",
	&"new_record": "new_record",
	&"click": "click",
	&"coin": "coin",
	&"powerup": "powerup",
	&"shield": "shield",
	&"shoot": "shoot",
	&"explosion": "explosion",
}

const MUSIC_TRACKS := {
	&"menu": "menu_theme",
	&"run": "run_theme",
}

const SFX_POOL_SIZE := 8
const SFX_VOLUME_DB := -4.0
const MUSIC_VOLUME_DB := -12.0
const MUSIC_FADE_IN_TIME := 0.4
const MUSIC_FADE_OUT_TIME := 0.35
const MUSIC_FADED_DB := -45.0

var _sfx_streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _next_sfx: int = 0
var _music_player: AudioStreamPlayer
var _current_music: StringName = &""
var _music_tween: Tween
var _playback_enabled: bool = true
## Configurações do jogador (persistidas no SaveData, seção [settings]).
var _sfx_enabled: bool = true
var _music_enabled: bool = true
## Última faixa solicitada (para retomar ao religar a música nas opções).
var _requested_music: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_playback_enabled = DisplayServer.get_name() != "headless"
	_load_streams()
	_build_sfx_pool()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.volume_db = MUSIC_VOLUME_DB
	add_child(_music_player)
	# Sincroniza após todos os autoloads estarem prontos (não depende da ordem
	# em project.godot) e escuta mudanças persistidas no SaveData.
	_bind_settings.call_deferred()


func _bind_settings() -> void:
	var save_data := get_node_or_null("/root/SaveData")
	if save_data == null:
		return
	_apply_save_settings(save_data)
	if not save_data.settings_changed.is_connected(_on_save_settings_changed):
		save_data.settings_changed.connect(_on_save_settings_changed)


func _on_save_settings_changed() -> void:
	var save_data := get_node_or_null("/root/SaveData")
	if save_data != null:
		_apply_save_settings(save_data)


func _apply_save_settings(save_data: Node) -> void:
	set_sfx_enabled(bool(save_data.sfx_enabled))
	set_music_enabled(bool(save_data.music_enabled))


func _load_streams() -> void:
	for sound_name in SFX_TRACKS:
		var path: String = SFX_DIR + SFX_TRACKS[sound_name] + ".wav"
		var stream := _load_wav(path)
		if stream != null:
			_sfx_streams[sound_name] = stream
	for track_name in MUSIC_TRACKS:
		var path: String = MUSIC_DIR + MUSIC_TRACKS[track_name] + ".wav"
		var stream := _load_wav(path)
		if stream != null:
			# Músicas tocam em loop contínuo, do início ao fim do arquivo.
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(round(stream.get_length() * stream.mix_rate))
			_music_streams[track_name] = stream


func _load_wav(path: String) -> AudioStreamWAV:
	if not ResourceLoader.exists(path):
		push_warning("Áudio não encontrado: %s" % path)
		return null
	var stream := load(path) as AudioStreamWAV
	if stream == null:
		push_warning("Áudio inválido em %s" % path)
	return stream


func _build_sfx_pool() -> void:
	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		player.volume_db = SFX_VOLUME_DB
		add_child(player)
		_sfx_pool.append(player)


## Toca um efeito sonoro pelo nome lógico (ex.: &"jump"). Retorna false se o
## som não estiver disponível.
func play_sfx(sound: StringName, pitch_variation: float = 0.0) -> bool:
	var stream: AudioStream = _sfx_streams.get(sound)
	if stream == null or _sfx_pool.is_empty():
		return false
	if not _sfx_enabled or not _playback_enabled:
		return true
	var player: AudioStreamPlayer = _pick_sfx_player()
	player.stream = stream
	player.pitch_scale = 1.0 + (randf_range(-pitch_variation, pitch_variation) if pitch_variation > 0.0 else 0.0)
	player.play()
	return true


func _pick_sfx_player() -> AudioStreamPlayer:
	for i in _sfx_pool.size():
		var index := (_next_sfx + i) % _sfx_pool.size()
		if not _sfx_pool[index].playing:
			_next_sfx = (index + 1) % _sfx_pool.size()
			return _sfx_pool[index]
	var fallback := _sfx_pool[_next_sfx]
	_next_sfx = (_next_sfx + 1) % _sfx_pool.size()
	return fallback


## Inicia (com fade-in) a música de fundo. Repetir a faixa atual não reinicia
## a música. Trocar de faixa substitui o stream imediatamente (as trocas
## ocorrem durante o fade escuro de transição de cena).
func play_music(track: StringName) -> bool:
	var stream: AudioStream = _music_streams.get(track)
	if stream == null:
		return false
	_requested_music = track
	if not _music_enabled:
		_current_music = &""
		if _music_player != null and _music_player.playing:
			_music_player.stop()
		return true
	if _current_music == track:
		return true
	_current_music = track
	if not _playback_enabled:
		return true
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_player.stream = stream
	_music_player.volume_db = MUSIC_FADED_DB
	_music_player.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", MUSIC_VOLUME_DB, MUSIC_FADE_IN_TIME)
	return true


## Para a música com fade-out (o estado lógico é limpo imediatamente).
func stop_music() -> void:
	_current_music = &""
	if not _playback_enabled or not _music_player.playing:
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	var tween := create_tween()
	_music_tween = tween
	tween.tween_property(_music_player, "volume_db", MUSIC_FADED_DB, MUSIC_FADE_OUT_TIME)
	tween.tween_callback(_music_player.stop)


## Associa o som de clique a um botão da interface.
func bind_button(button: BaseButton) -> void:
	if button == null:
		return
	button.pressed.connect(func() -> void: play_sfx(&"click"))


func get_current_music() -> StringName:
	return _current_music


## Liga/desliga os efeitos sonoros nesta sessão. A persistência fica no
## SaveData, que avisa via sinal `settings_changed`.
func set_sfx_enabled(value: bool) -> void:
	_sfx_enabled = value


## Liga/desliga a música nesta sessão. Ao religar, retoma a última faixa
## solicitada. A persistência fica no SaveData (`settings_changed`).
func set_music_enabled(value: bool) -> void:
	_music_enabled = value
	if value:
		if _requested_music != &"":
			play_music(_requested_music)
	else:
		stop_music()


func is_sfx_enabled() -> bool:
	return _sfx_enabled


func is_music_enabled() -> bool:
	return _music_enabled


func has_sfx(sound: StringName) -> bool:
	return _sfx_streams.has(sound)


func has_music(track: StringName) -> bool:
	return _music_streams.has(track)


## Verdadeiro se a faixa existe e está configurada em loop contínuo.
func has_music_loop(track: StringName) -> bool:
	var stream := _music_streams.get(track) as AudioStreamWAV
	return stream != null and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end > 0


func _exit_tree() -> void:
	# Libera streams e players no encerramento para não deixar áudio pendurado.
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for player in _sfx_pool:
		player.stop()
		player.stream = null
	_sfx_pool.clear()
	_sfx_streams.clear()
	_music_streams.clear()
