extends Node
## Armazena dados persistentes locais do jogo: recorde e dicas de tutorial
## já exibidas.
##
## Fronteira de confiança: o save é local, em texto claro e editável de
## propósito para um jogo offline — a validação de tipo/faixa é sanidade
## contra corrupção, não integridade. Nunca usar este arquivo como fonte
## autoritativa de placar online ou economia sem validação no servidor.
##
## Autoload registrado em project.godot como "SaveData".

const DEFAULT_SAVE_PATH := "user://save.cfg"
const SECTION_PROGRESS := "progress"
const KEY_HIGH_SCORE := "high_score"
const SECTION_TUTORIAL := "tutorial"
## Dicas contextuais registradas: pulo, escorregão e dash aéreo.
const HINT_JUMP := "jump"
const HINT_SLIDE := "slide"
const HINT_DASH := "dash"
const HINT_IDS: Array[String] = [HINT_JUMP, HINT_SLIDE, HINT_DASH]
## Limite de sanidade para o recorde local (evita valores absurdos em saves
## editados/corrompidos e mantém a formatação da interface previsível).
const MAX_HIGH_SCORE := 999_999_999

## Caminho do arquivo de salvamento. Pode ser alterado em testes.
var save_path: String = DEFAULT_SAVE_PATH
var high_score: int = 0
## Dicas de tutorial já vistas (chave = ID da dica, valor = true).
var seen_hints: Dictionary = {}


func _ready() -> void:
	load_data()


## Carrega os dados salvos do disco. Em caso de falha, arquivo corrompido ou
## valor inválido (tipo errado, NaN, infinito, negativo), mantém o padrão 0 e
## ignora o registro inválido correspondente.
func load_data() -> void:
	high_score = 0
	seen_hints.clear()
	var config := ConfigFile.new()
	var err := config.load(save_path)
	if err != OK:
		return
	high_score = _parse_high_score(config.get_value(SECTION_PROGRESS, KEY_HIGH_SCORE, 0))
	for hint_id in HINT_IDS:
		var raw: Variant = config.get_value(SECTION_TUTORIAL, _hint_key(hint_id), false)
		if typeof(raw) == TYPE_BOOL and raw:
			seen_hints[hint_id] = true


func _parse_high_score(raw: Variant) -> int:
	match typeof(raw):
		TYPE_INT:
			if raw >= 0 and raw <= MAX_HIGH_SCORE:
				return raw
		TYPE_FLOAT:
			if is_nan(raw) or is_inf(raw) or raw < 0.0 or raw > float(MAX_HIGH_SCORE):
				return 0
			return int(raw)
	return 0


## Salva os dados atuais no disco de forma atômica: grava em um arquivo
## temporário e só então substitui o arquivo definitivo. Se a gravação falhar,
## o save anterior permanece intacto.
func save_data() -> void:
	high_score = clampi(high_score, 0, MAX_HIGH_SCORE)
	var config := ConfigFile.new()
	config.set_value(SECTION_PROGRESS, KEY_HIGH_SCORE, high_score)
	for hint_id in HINT_IDS:
		if seen_hints.get(hint_id, false):
			config.set_value(SECTION_TUTORIAL, _hint_key(hint_id), true)
	var tmp_path := save_path + ".tmp"
	var err := config.save(tmp_path)
	if err != OK:
		push_warning("Não foi possível salvar o recorde em %s (erro %d)." % [tmp_path, err])
		return
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_save := ProjectSettings.globalize_path(save_path)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_save)
	if rename_err != OK:
		# Fallback para sistemas de arquivos que não sobrescrevem no rename.
		err = config.save(save_path)
		DirAccess.remove_absolute(abs_tmp)
		if err != OK:
			push_warning("Não foi possível salvar o recorde em %s (erro %d)." % [save_path, err])


## Registra uma pontuação. Retorna true se ela se tornar o novo recorde.
func submit_score(score: int) -> bool:
	if score < 0:
		return false
	var clamped := mini(score, MAX_HIGH_SCORE)
	if clamped <= high_score:
		return false
	high_score = clamped
	save_data()
	return true


## Retorna true se a dica contextual já foi exibida alguma vez.
func has_seen_hint(hint_id: String) -> bool:
	return seen_hints.get(hint_id, false) == true


## Marca uma dica como vista e persiste no disco. IDs desconhecidos são
## ignorados.
func mark_hint_seen(hint_id: String) -> void:
	if not HINT_IDS.has(hint_id) or has_seen_hint(hint_id):
		return
	seen_hints[hint_id] = true
	save_data()


func _hint_key(hint_id: String) -> String:
	return "seen_" + hint_id
