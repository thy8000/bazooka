extends Node
## Armazena dados persistentes locais do jogo (por enquanto, apenas o recorde).
##
## Autoload registrado em project.godot como "SaveData".

const DEFAULT_SAVE_PATH := "user://save.cfg"
const SECTION_PROGRESS := "progress"
const KEY_HIGH_SCORE := "high_score"

## Caminho do arquivo de salvamento. Pode ser alterado em testes.
var save_path: String = DEFAULT_SAVE_PATH
var high_score: int = 0


func _ready() -> void:
	load_data()


## Carrega os dados salvos do disco. Em caso de falha, mantém os valores padrão.
func load_data() -> void:
	high_score = 0
	var config := ConfigFile.new()
	var err := config.load(save_path)
	if err != OK:
		return
	high_score = maxi(0, int(config.get_value(SECTION_PROGRESS, KEY_HIGH_SCORE, 0)))


## Salva os dados atuais no disco.
func save_data() -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION_PROGRESS, KEY_HIGH_SCORE, high_score)
	var err := config.save(save_path)
	if err != OK:
		push_warning("Não foi possível salvar o recorde em %s (erro %d)." % [save_path, err])


## Registra uma pontuação. Retorna true se ela se tornar o novo recorde.
func submit_score(score: int) -> bool:
	if score <= high_score:
		return false
	high_score = score
	save_data()
	return true
