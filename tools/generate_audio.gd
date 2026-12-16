extends SceneTree
## Gera os efeitos sonoros e as músicas provisórias do jogo de forma
## procedural (WAV 16-bit mono, 22.050 Hz), sem depender de assets externos.
##
## Os arquivos ficam em `assets/audio/sfx/` e `assets/audio/music/` e podem ser
## substituídos depois por sons licenciados ou produzidos sob medida, mantendo
## os mesmos nomes.
##
## Uso (na raiz do projeto):
##   godot --headless --path . --script res://tools/generate_audio.gd
##   godot --headless --path . --import

const SAMPLE_RATE := 22050
const SFX_DIR := "res://assets/audio/sfx"
const MUSIC_DIR := "res://assets/audio/music"
## Teto de pico para evitar clipping/saturação.
const PEAK := 0.85
## Alvo de RMS para todos os arquivos: equaliza a intensidade percebida entre
## efeitos e músicas (antes cada faixa era normalizada só pelo pico, deixando
## pulo/clique/novo recorde bem mais altos que os demais).
const TARGET_RMS := 0.15
## Alvo mais baixo para sons que precisam ficar mais discretos/suaves
## (clique e quase/no limite), evitando que se destaquem no mix.
const SOFT_RMS := 0.11
## Dash ainda mais discreto que os demais sons suaves.
const DASH_RMS := 0.06

## Acordes usados nas músicas: nota do baixo e tríade (em MIDI).
const CHORDS := {
	"am": {"bass": 45, "notes": [57, 60, 64]},
	"f": {"bass": 41, "notes": [57, 60, 65]},
	"c": {"bass": 48, "notes": [55, 60, 64]},
	"g": {"bass": 43, "notes": [55, 59, 62]},
}

var _rng := RandomNumberGenerator.new()
var _failures: int = 0


func _init() -> void:
	_rng.seed = 20261215
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SFX_DIR)) != OK:
		push_error("Não foi possível criar %s" % SFX_DIR)
		_failures += 1
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MUSIC_DIR)) != OK:
		push_error("Não foi possível criar %s" % MUSIC_DIR)
		_failures += 1
	_generate_sfx()
	_generate_music()
	if _failures > 0:
		push_error("Geração de áudio concluída com %d falha(s)." % _failures)
		quit(1)
		return
	print("Áudio gerado com sucesso.")
	quit(0)


func _generate_sfx() -> void:
	if not _write_wav("%s/jump.wav" % SFX_DIR, _make_jump()):
		_failures += 1
	if not _write_wav("%s/slide.wav" % SFX_DIR, _make_slide()):
		_failures += 1
	if not _write_wav("%s/dash.wav" % SFX_DIR, _make_dash(), DASH_RMS):
		_failures += 1
	if not _write_wav("%s/land.wav" % SFX_DIR, _make_land()):
		_failures += 1
	if not _write_wav("%s/hit.wav" % SFX_DIR, _make_hit()):
		_failures += 1
	if not _write_wav("%s/near_miss.wav" % SFX_DIR, _make_near_miss(), SOFT_RMS):
		_failures += 1
	if not _write_wav("%s/new_record.wav" % SFX_DIR, _make_new_record()):
		_failures += 1
	if not _write_wav("%s/click.wav" % SFX_DIR, _make_click(), SOFT_RMS):
		_failures += 1
	if not _write_wav("%s/coin.wav" % SFX_DIR, _make_coin(), SOFT_RMS):
		_failures += 1
	if not _write_wav("%s/powerup.wav" % SFX_DIR, _make_powerup()):
		_failures += 1
	if not _write_wav("%s/shield.wav" % SFX_DIR, _make_shield()):
		_failures += 1
	if not _write_wav("%s/shoot.wav" % SFX_DIR, _make_shoot()):
		_failures += 1
	if not _write_wav("%s/explosion.wav" % SFX_DIR, _make_explosion()):
		_failures += 1


func _generate_music() -> void:
	if not _write_wav("%s/menu_theme.wav" % MUSIC_DIR, _make_music(
		108.0,
		["am", "f", "c", "g", "am", "f", "c", "g"],
		false
	)):
		_failures += 1
	if not _write_wav("%s/run_theme.wav" % MUSIC_DIR, _make_music(
		138.0,
		["am", "f", "c", "g", "am", "f", "g", "am"],
		true
	)):
		_failures += 1


func _new_track(seconds: float) -> PackedFloat32Array:
	var track := PackedFloat32Array()
	track.resize(int(round(seconds * SAMPLE_RATE)))
	return track


# --- Efeitos sonoros -------------------------------------------------------

func _make_jump() -> PackedFloat32Array:
	var out := _new_track(0.2)
	_add_tone(out, 0.0, 0.17, 300.0, 760.0, 0.55, "sine", 6.0)
	# Camada triangular suave no lugar da quadrada (que soava estourada).
	_add_tone(out, 0.0, 0.13, 300.0, 760.0, 0.12, "triangle", 8.0)
	_add_tone(out, 0.0, 0.1, 600.0, 1500.0, 0.1, "sine", 10.0)
	return out


func _make_slide() -> PackedFloat32Array:
	var out := _new_track(0.3)
	_add_noise(out, 0.0, 0.27, 0.5, 6.0, 0.75)
	_add_tone(out, 0.0, 0.22, 260.0, 110.0, 0.26, "sine", 5.0)
	return out


func _make_dash() -> PackedFloat32Array:
	var out := _new_track(0.26)
	# Varredura bem grave e macia, sem harmônicos ásperos, com ruído quase
	# inaudível apenas para textura de "whoosh" e passa-baixa no final.
	_add_tone(out, 0.0, 0.22, 520.0, 120.0, 0.55, "sine", 4.0, 0.02, 0.07)
	_add_tone(out, 0.0, 0.18, 520.0, 120.0, 0.06, "triangle", 5.0, 0.02, 0.06)
	_add_noise(out, 0.0, 0.2, 0.06, 6.0, 0.05)
	return _lowpass(out, 1200.0)


func _make_land() -> PackedFloat32Array:
	var out := _new_track(0.14)
	_add_tone(out, 0.0, 0.12, 150.0, 65.0, 0.38, "sine", 12.0)
	_add_noise(out, 0.0, 0.1, 0.2, 20.0, 0.85)
	return out


func _make_hit() -> PackedFloat32Array:
	var out := _new_track(0.45)
	_add_tone(out, 0.0, 0.4, 190.0, 45.0, 0.55, "square", 5.0)
	_add_tone(out, 0.0, 0.42, 90.0, 38.0, 0.5, "sine", 4.0)
	_add_noise(out, 0.0, 0.3, 0.55, 9.0, 0.5)
	return out


func _make_near_miss() -> PackedFloat32Array:
	var out := _new_track(0.28)
	# Subida grave e bem suave (quase só seno), ataque/release longos, ruído
	# mínimo e passa-baixa para não soar como um apito estourado.
	_add_noise(out, 0.0, 0.14, 0.05, 6.0, 0.05)
	_add_tone(out, 0.0, 0.24, 420.0, 640.0, 0.55, "sine", 4.0, 0.025, 0.09)
	_add_tone(out, 0.0, 0.18, 420.0, 640.0, 0.06, "sine", 5.0, 0.02, 0.06)
	return _lowpass(out, 1600.0)


func _make_new_record() -> PackedFloat32Array:
	var out := _new_track(0.85)
	var notes := [72, 76, 79, 84]
	for i in notes.size():
		var start := 0.0 + i * 0.11
		var freq := _midi_to_freq(notes[i])
		_add_tone(out, start, 0.24, freq, freq, 0.22, "square", 4.0)
		_add_tone(out, start, 0.26, freq, freq, 0.26, "triangle", 4.0)
	_add_tone(out, 0.55, 0.28, _midi_to_freq(84), _midi_to_freq(84), 0.2, "sine", 4.0)
	_add_tone(out, 0.55, 0.28, _midi_to_freq(88), _midi_to_freq(88), 0.14, "sine", 4.0)
	return out


func _make_click() -> PackedFloat32Array:
	var out := _new_track(0.1)
	# Clique curto, grave e macio (seno com ataque/release suaves e passa-baixa),
	# pensado para não soar como um estalo estridente no menu.
	_add_tone(out, 0.0, 0.085, 440.0, 360.0, 0.55, "sine", 20.0, 0.01, 0.04)
	_add_tone(out, 0.0, 0.07, 440.0, 360.0, 0.03, "triangle", 22.0, 0.01, 0.03)
	return _lowpass(out, 1200.0)


func _make_coin() -> PackedFloat32Array:
	var out := _new_track(0.18)
	# "Ding" curto da moeda: subida senoidal com decaimento rápido.
	_add_tone(out, 0.0, 0.09, 1046.0, 1318.0, 0.32, "sine", 14.0, 0.002, 0.04)
	_add_tone(out, 0.05, 0.11, 1568.0, 1568.0, 0.26, "sine", 12.0, 0.002, 0.05)
	return out


func _make_powerup() -> PackedFloat32Array:
	var out := _new_track(0.35)
	var notes := [60, 64, 67, 72]
	for i in notes.size():
		var freq := _midi_to_freq(notes[i])
		var start := i * 0.07
		_add_tone(out, start, 0.18, freq, freq, 0.22, "sine", 4.0)
		_add_tone(out, start, 0.16, freq, freq, 0.1, "triangle", 4.0)
	return out


func _make_shield() -> PackedFloat32Array:
	var out := _new_track(0.2)
	# Estalo do escudo absorvendo o golpe: queda senoidal + ruído curto.
	_add_tone(out, 0.0, 0.16, 700.0, 180.0, 0.5, "sine", 10.0, 0.004, 0.05)
	_add_noise(out, 0.0, 0.08, 0.15, 18.0, 0.3)
	return out


func _make_shoot() -> PackedFloat32Array:
	var out := _new_track(0.18)
	_add_tone(out, 0.0, 0.15, 320.0, 55.0, 0.55, "sine", 14.0, 0.002, 0.04)
	_add_noise(out, 0.0, 0.13, 0.3, 16.0, 0.2)
	return out


func _make_explosion() -> PackedFloat32Array:
	var out := _new_track(0.45)
	_add_tone(out, 0.0, 0.4, 170.0, 38.0, 0.6, "sine", 7.0, 0.003, 0.08)
	_add_noise(out, 0.0, 0.32, 0.45, 8.0, 0.45)
	return out


# --- Música ----------------------------------------------------------------

func _make_music(bpm: float, progression: Array, energetic: bool) -> PackedFloat32Array:
	var beat_s := 60.0 / bpm
	var bars := progression.size()
	var total_beats := bars * 4
	var out := _new_track(total_beats * beat_s + 0.1)
	var arp_pattern := [0, 1, 2, 1, 0, 1, 2, 1]

	for bar in bars:
		var chord: Dictionary = CHORDS[progression[bar]]
		var bar_start := bar * 4.0 * beat_s
		var notes: Array = chord["notes"]
		var bass_midi: int = chord["bass"]

		# Pad sustentado da tríade durante o compasso.
		for note in notes:
			var freq := _midi_to_freq(note)
			_add_tone(out, bar_start, 4.0 * beat_s, freq, freq, 0.055, "triangle", 0.0, 0.08, 0.25)

		# Linha de baixo.
		for beat in 4:
			var beat_start := bar_start + beat * beat_s
			var bass_note := bass_midi
			if beat == 3:
				bass_note = bass_midi + 7
			var bass_freq := _midi_to_freq(bass_note)
			_add_tone(out, beat_start, 0.85 * beat_s, bass_freq, bass_freq, 0.2, "sine", 1.2, 0.006, 0.05)
			if energetic:
				var off_freq := _midi_to_freq(bass_note + 12)
				_add_tone(out, beat_start + 0.5 * beat_s, 0.4 * beat_s, off_freq, off_freq, 0.09, "triangle", 2.0, 0.004, 0.04)

		# Arpejo em colcheias.
		for step in 8:
			var step_start := bar_start + step * 0.5 * beat_s
			var note_index: int = arp_pattern[step]
			var arp_freq := _midi_to_freq(int(notes[note_index]) + 12)
			var wave := "square" if energetic else "triangle"
			var amp := 0.045 if energetic else 0.06
			_add_tone(out, step_start, 0.42 * beat_s, arp_freq, arp_freq, amp, wave, 3.0, 0.004, 0.03)

		# Percussão.
		for step in 8:
			var step_start := bar_start + step * 0.5 * beat_s
			if energetic:
				_add_noise(out, step_start, 0.035, 0.05, 60.0, 0.0)
			elif step % 2 == 1:
				_add_noise(out, step_start, 0.05, 0.022, 40.0, 0.6)

		if energetic:
			for beat in 4:
				var beat_start := bar_start + beat * beat_s
				if beat == 0 or beat == 2:
					_add_tone(out, beat_start, 0.16, 140.0, 45.0, 0.36, "sine", 16.0, 0.001, 0.02)
				else:
					_add_noise(out, beat_start, 0.1, 0.2, 24.0, 0.1)
					_add_tone(out, beat_start, 0.08, 210.0, 180.0, 0.06, "triangle", 20.0)
		else:
			_add_tone(out, bar_start, 0.18, 110.0, 55.0, 0.16, "sine", 14.0, 0.001, 0.02)

	return out


# --- Síntese ---------------------------------------------------------------

func _add_tone(
	out: PackedFloat32Array,
	start_s: float,
	dur_s: float,
	f0: float,
	f1: float,
	amp: float,
	wave: String = "sine",
	decay: float = 0.0,
	attack: float = 0.004,
	release: float = 0.03
) -> void:
	if wave not in ["sine", "triangle", "square"]:
		push_warning("Forma de onda desconhecida '%s'; usando seno." % wave)
		wave = "sine"
	var start_i := int(round(start_s * SAMPLE_RATE))
	var count := int(round(dur_s * SAMPLE_RATE))
	if count <= 0:
		return
	var phase := 0.0
	for i in count:
		var idx := start_i + i
		if idx < 0 or idx >= out.size():
			continue
		var t := float(i) / SAMPLE_RATE
		var frac := float(i) / float(count)
		var freq := lerpf(f0, f1, frac)
		phase += TAU * freq / SAMPLE_RATE
		var env := 1.0
		if attack > 0.0:
			env *= minf(t / attack, 1.0)
		if release > 0.0:
			env *= minf((dur_s - t) / release, 1.0)
		if decay > 0.0:
			env *= exp(-decay * t)
		out[idx] += _wave_sample(wave, phase) * amp * env


func _add_noise(
	out: PackedFloat32Array,
	start_s: float,
	dur_s: float,
	amp: float,
	decay: float = 0.0,
	smoothing: float = 0.0
) -> void:
	var start_i := int(round(start_s * SAMPLE_RATE))
	var count := int(round(dur_s * SAMPLE_RATE))
	if count <= 0:
		return
	var smoothed := 0.0
	for i in count:
		var idx := start_i + i
		if idx < 0 or idx >= out.size():
			continue
		var t := float(i) / SAMPLE_RATE
		var white := _rng.randf_range(-1.0, 1.0)
		smoothed = lerpf(white, smoothed, smoothing)
		var value := smoothed if smoothing > 0.0 else white
		var env := minf((dur_s - t) / 0.01, 1.0)
		if decay > 0.0:
			env *= exp(-decay * t)
		out[idx] += value * amp * env


## Filtro passa-baixa de um polo (exponencial), usado para suavizar sons
## que não devem ter brilho/chiado áspero.
func _lowpass(samples: PackedFloat32Array, cutoff_hz: float) -> PackedFloat32Array:
	if cutoff_hz <= 0.0:
		return samples
	var alpha := 1.0 - exp(-TAU * cutoff_hz / SAMPLE_RATE)
	var state := 0.0
	for i in samples.size():
		state += alpha * (samples[i] - state)
		samples[i] = state
	return samples


func _wave_sample(wave: String, phase: float) -> float:
	match wave:
		"square":
			return 1.0 if sin(phase) >= 0.0 else -1.0
		"triangle":
			return 2.0 / PI * asin(sin(phase))
		_:
			return sin(phase)


func _midi_to_freq(midi: int) -> float:
	return 440.0 * pow(2.0, float(midi - 69) / 12.0)


func _write_wav(path: String, samples: PackedFloat32Array, target_rms: float = TARGET_RMS) -> bool:
	if samples.is_empty():
		push_error("Faixa vazia: %s" % path)
		return false
	var max_abs := 0.0
	var sum_sq := 0.0
	for value in samples:
		max_abs = maxf(max_abs, absf(value))
		sum_sq += value * value
	if max_abs <= 0.0:
		push_error("Faixa silenciosa: %s" % path)
		return false
	# Normaliza pelo RMS para equalizar a intensidade e depois respeita o teto
	# de pico (se o teto limitar, a faixa fica um pouco abaixo do alvo, mas sem
	# saturar).
	var rms := sqrt(sum_sq / float(samples.size()))
	if rms <= 0.000001:
		push_error("Faixa silenciosa: %s" % path)
		return false
	var gain := target_rms / rms
	var peak_gain := PEAK / max_abs
	if gain > peak_gain:
		gain = peak_gain
	var final_rms := rms * gain
	var final_peak := max_abs * gain

	var data_size := samples.size() * 2
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Não foi possível criar %s (erro %d)." % [path, FileAccess.get_open_error()])
		return false

	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data_size)
	file.store_buffer("WAVE".to_ascii_buffer())
	file.store_buffer("fmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1) # PCM
	file.store_16(1) # mono
	file.store_32(SAMPLE_RATE)
	file.store_32(SAMPLE_RATE * 2) # byte rate
	file.store_16(2) # block align
	file.store_16(16) # bits por amostra
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data_size)
	for value in samples:
		var pcm := int(round(clampf(value * gain, -1.0, 1.0) * 32767.0))
		file.store_16(pcm)
	file.close()
	var seconds := float(samples.size()) / SAMPLE_RATE
	print("  -> %s (%.2f s, pico %.2f, rms %.3f)" % [path, seconds, final_peak, final_rms])
	return true
