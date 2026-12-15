extends Node
## Armazena dados persistentes locais do jogo (por enquanto, apenas o recorde).
##
## Autoload registrado em project.godot como "SaveData".

const DEFAULT_SAVE_PATH := "user://save.cfg"
const SECTION_PROGRESS := "progress"
const KEY_HIGH_SCORE := "high_score"
## Limite de sanidade para o recorde local (evita valores absurdos em saves
## editados/corrompidos e mantém a formatação da interface previsível).
const MAX_HIGH_SCORE := 999_999_999

## Caminho do arquivo de salvamento. Pode ser alterado em testes.
var save_path: String = DEFAULT_SAVE_PATH
var high_score: int = 0


func _ready() -> void:
	load_data()


## Carrega os dados salvos do disco. Em caso de falha, arquivo corrompido ou
## valor inválido (tipo errado, NaN, infinito, negativo), mantém o padrão 0.
func load_data() -> void:
	high_score = 0
	var config := ConfigFile.new()
	var err := config.load(save_path)
	if err != OK:
		return
	var raw: Variant = config.get_value(SECTION_PROGRESS, KEY_HIGH_SCORE, 0)
	match typeof(raw):
		TYPE_INT:
			if raw >= 0 and raw <= MAX_HIGH_SCORE:
				high_score = raw
		TYPE_FLOAT:
			if is_nan(raw) or is_inf(raw) or raw < 0.0 or raw > float(MAX_HIGH_SCORE):
				return
			high_score = int(raw)
		_:
			# Tipo inesperado (string, lista, dicionário, bool etc.): ignora o
			# valor inválido sem lançar erro de conversão.
			high_score = 0


## Salva os dados atuais no disco de forma atômica: grava em um arquivo
## temporário e só então substitui o arquivo definitivo. Se a gravação falhar,
## o save anterior permanece intacto.
func save_data() -> void:
	high_score = clampi(high_score, 0, MAX_HIGH_SCORE)
	var config := ConfigFile.new()
	config.set_value(SECTION_PROGRESS, KEY_HIGH_SCORE, high_score)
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
