extends Node
## Armazena dados persistentes locais do jogo: recorde, dicas de tutorial já
## exibidas, economia (moedas), estatísticas/histórico, medalhas, missões
## diárias, skins e configurações.
##
## Fronteira de confiança: o save é local, em texto claro e editável de
## propósito para um jogo offline — a validação de tipo/faixa é sanidade
## contra corrupção, não integridade. Nunca usar este arquivo como fonte
## autoritativa de placar online ou economia sem validação no servidor.
##
## Autoload registrado em project.godot como "SaveData".
## Saves antigos (só [progress]/[tutorial]) continuam válidos: as seções da
## Sprint 2 são opcionais na leitura e preenchidas com padrões seguros.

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

const SECTION_ECONOMY := "economy"
const KEY_COINS := "coins"
const SECTION_STATS := "stats"
const KEY_TOTAL_RUNS := "total_runs"
const KEY_TOTAL_DISTANCE_PX := "total_distance_px"
const KEY_TOTAL_COINS_EARNED := "total_coins_earned"
const KEY_TOP_SCORES := "top_scores"
const MAX_COINS := 999_999_999
const MAX_TOP_SCORES := 5
## Distância total (px) sã: teto bem acima de qualquer sessão plausível.
const MAX_DISTANCE_PX := 2_147_483_647

const SECTION_SKINS := "skins"
const KEY_OWNED_SKINS := "owned"
const KEY_EQUIPPED_SKIN := "equipped"
const SECTION_SETTINGS := "settings"
const KEY_MUSIC_ENABLED := "music_enabled"
const KEY_SFX_ENABLED := "sfx_enabled"
const KEY_VIBRATION_ENABLED := "vibration_enabled"
const SECTION_MISSIONS := "missions"
const KEY_MISSIONS_DAY := "day"
const SECTION_MEDALS := "medals"
const KEY_UNLOCKED_MEDALS := "unlocked"

## Missões diárias possíveis. Três são sorteadas por dia (ver
## `get_daily_mission_ids`); `metric` é a chave do progresso acumulado.
const MISSION_DEFS := [
	{"id": "distance_2000", "description": "Corra 2000 m", "metric": "distance_m", "target": 2000, "reward": 150},
	{"id": "cleared_25", "description": "Ultrapasse 25 obstáculos", "metric": "cleared", "target": 25, "reward": 100},
	{"id": "coins_50", "description": "Colete 50 moedas", "metric": "coins", "target": 50, "reward": 120},
	{"id": "near_5", "description": "Faça 5 pulos no limite ou quase", "metric": "near", "target": 5, "reward": 150},
]

## Medalhas por pontuação da corrida (pontos ≈ metros: 1 ponto a cada 20 px).
const MEDALS := [
	{"id": "bronze", "name": "Bronze", "min_score": 500},
	{"id": "silver", "name": "Prata", "min_score": 1500},
	{"id": "gold", "name": "Ouro", "min_score": 3000},
	{"id": "diamond", "name": "Diamante", "min_score": 6000},
]

## Caminho do arquivo de salvamento. Pode ser alterado em testes.
var save_path: String = DEFAULT_SAVE_PATH
var high_score: int = 0
## Dicas de tutorial já vistas (chave = ID da dica, valor = true).
var seen_hints: Dictionary = {}

var wallet_coins: int = 0
var total_runs: int = 0
var total_distance_px: int = 0
var total_coins_earned: int = 0
var top_scores: Array[int] = []
var owned_skins: Array[String] = [SkinCatalog.SKIN_CLASSIC]
var equipped_skin: String = SkinCatalog.SKIN_CLASSIC
var music_enabled: bool = true
var sfx_enabled: bool = true
var vibration_enabled: bool = true
## Dia das missões atuais ("AAAA-MM-DD") e progresso por métrica/ID resgatado.
var missions_day: String = ""
var mission_progress: Dictionary = {}
var mission_claimed: Dictionary = {}
var unlocked_medals: Array[String] = []


func _ready() -> void:
	load_data()


func _apply_defaults() -> void:
	high_score = 0
	seen_hints.clear()
	wallet_coins = 0
	total_runs = 0
	total_distance_px = 0
	total_coins_earned = 0
	top_scores = []
	owned_skins = [SkinCatalog.SKIN_CLASSIC]
	equipped_skin = SkinCatalog.SKIN_CLASSIC
	music_enabled = true
	sfx_enabled = true
	vibration_enabled = true
	missions_day = ""
	mission_progress.clear()
	mission_claimed.clear()
	unlocked_medals = []


## Carrega os dados salvos do disco. Em caso de falha, arquivo corrompido ou
## valor inválido (tipo errado, NaN, infinito, negativo), mantém o padrão e
## ignora o registro inválido correspondente.
func load_data() -> void:
	_apply_defaults()
	var config := ConfigFile.new()
	var err := config.load(save_path)
	if err != OK:
		return
	high_score = _parse_capped_int(config.get_value(SECTION_PROGRESS, KEY_HIGH_SCORE, 0), MAX_HIGH_SCORE)
	for hint_id in HINT_IDS:
		var raw_hint: Variant = config.get_value(SECTION_TUTORIAL, _hint_key(hint_id), false)
		if typeof(raw_hint) == TYPE_BOOL and raw_hint:
			seen_hints[hint_id] = true

	wallet_coins = _parse_capped_int(config.get_value(SECTION_ECONOMY, KEY_COINS, 0), MAX_COINS)
	total_runs = _parse_capped_int(config.get_value(SECTION_STATS, KEY_TOTAL_RUNS, 0), MAX_DISTANCE_PX)
	total_distance_px = _parse_capped_int(config.get_value(SECTION_STATS, KEY_TOTAL_DISTANCE_PX, 0), MAX_DISTANCE_PX)
	total_coins_earned = _parse_capped_int(config.get_value(SECTION_STATS, KEY_TOTAL_COINS_EARNED, 0), MAX_COINS)
	top_scores = _parse_top_scores(config.get_value(SECTION_STATS, KEY_TOP_SCORES, []))

	owned_skins = _parse_owned_skins(config.get_value(SECTION_SKINS, KEY_OWNED_SKINS, []))
	var raw_equipped: Variant = config.get_value(SECTION_SKINS, KEY_EQUIPPED_SKIN, SkinCatalog.SKIN_CLASSIC)
	equipped_skin = String(raw_equipped) if typeof(raw_equipped) == TYPE_STRING and owned_skins.has(String(raw_equipped)) else SkinCatalog.SKIN_CLASSIC

	music_enabled = _parse_bool(config.get_value(SECTION_SETTINGS, KEY_MUSIC_ENABLED, true), true)
	sfx_enabled = _parse_bool(config.get_value(SECTION_SETTINGS, KEY_SFX_ENABLED, true), true)
	vibration_enabled = _parse_bool(config.get_value(SECTION_SETTINGS, KEY_VIBRATION_ENABLED, true), true)

	var raw_day: Variant = config.get_value(SECTION_MISSIONS, KEY_MISSIONS_DAY, "")
	missions_day = String(raw_day) if typeof(raw_day) == TYPE_STRING else ""
	for def in MISSION_DEFS:
		var mission_id := String(def.id)
		var metric := String(def.metric)
		mission_progress[metric] = _parse_capped_int(
			config.get_value(SECTION_MISSIONS, "progress_" + mission_id, 0), MAX_COINS
		)
		var raw_claimed: Variant = config.get_value(SECTION_MISSIONS, "claimed_" + mission_id, false)
		if typeof(raw_claimed) == TYPE_BOOL and raw_claimed:
			mission_claimed[mission_id] = true
	ensure_missions_day()

	unlocked_medals = _parse_medal_ids(config.get_value(SECTION_MEDALS, KEY_UNLOCKED_MEDALS, []))


func _parse_capped_int(raw: Variant, max_value: int) -> int:
	match typeof(raw):
		TYPE_INT:
			if raw >= 0 and raw <= max_value:
				return int(raw)
		TYPE_FLOAT:
			if is_nan(raw) or is_inf(raw) or raw < 0.0 or raw > float(max_value):
				return 0
			return int(raw)
	return 0


func _parse_bool(raw: Variant, fallback: bool) -> bool:
	if typeof(raw) == TYPE_BOOL:
		return bool(raw)
	return fallback


func _parse_top_scores(raw: Variant) -> Array[int]:
	var result: Array[int] = []
	if typeof(raw) == TYPE_ARRAY:
		for value in raw:
			var parsed := _parse_capped_int(value, MAX_HIGH_SCORE)
			if parsed > 0:
				result.append(parsed)
	result.sort_custom(func(a: int, b: int) -> bool: return a > b)
	if result.size() > MAX_TOP_SCORES:
		result.resize(MAX_TOP_SCORES)
	return result


func _parse_owned_skins(raw: Variant) -> Array[String]:
	var result: Array[String] = [SkinCatalog.SKIN_CLASSIC]
	if typeof(raw) == TYPE_ARRAY:
		for value in raw:
			if typeof(value) == TYPE_STRING:
				var skin_id := String(value)
				if SkinCatalog.has_skin(skin_id) and not result.has(skin_id):
					result.append(skin_id)
	return result


func _parse_medal_ids(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(raw) == TYPE_ARRAY:
		for value in raw:
			if typeof(value) == TYPE_STRING:
				var medal_id := String(value)
				if _medal_def(medal_id) != {} and not result.has(medal_id):
					result.append(medal_id)
	return result


func _medal_def(medal_id: String) -> Dictionary:
	for def in MEDALS:
		if String(def.id) == medal_id:
			return def
	return {}


func _mission_def(mission_id: String) -> Dictionary:
	for def in MISSION_DEFS:
		if String(def.id) == mission_id:
			return def
	return {}


## Salva os dados atuais no disco de forma atômica: grava em um arquivo
## temporário e só então substitui o arquivo definitivo. Se a gravação falhar,
## o save anterior permanece intacto.
func save_data() -> void:
	high_score = clampi(high_score, 0, MAX_HIGH_SCORE)
	wallet_coins = clampi(wallet_coins, 0, MAX_COINS)
	total_coins_earned = clampi(total_coins_earned, 0, MAX_COINS)
	total_distance_px = clampi(total_distance_px, 0, MAX_DISTANCE_PX)
	total_runs = clampi(total_runs, 0, MAX_DISTANCE_PX)
	var config := ConfigFile.new()
	config.set_value(SECTION_PROGRESS, KEY_HIGH_SCORE, high_score)
	for hint_id in HINT_IDS:
		if seen_hints.get(hint_id, false):
			config.set_value(SECTION_TUTORIAL, _hint_key(hint_id), true)

	config.set_value(SECTION_ECONOMY, KEY_COINS, wallet_coins)
	config.set_value(SECTION_STATS, KEY_TOTAL_RUNS, total_runs)
	config.set_value(SECTION_STATS, KEY_TOTAL_DISTANCE_PX, total_distance_px)
	config.set_value(SECTION_STATS, KEY_TOTAL_COINS_EARNED, total_coins_earned)
	config.set_value(SECTION_STATS, KEY_TOP_SCORES, top_scores)

	config.set_value(SECTION_SKINS, KEY_OWNED_SKINS, owned_skins)
	config.set_value(SECTION_SKINS, KEY_EQUIPPED_SKIN, equipped_skin)

	config.set_value(SECTION_SETTINGS, KEY_MUSIC_ENABLED, music_enabled)
	config.set_value(SECTION_SETTINGS, KEY_SFX_ENABLED, sfx_enabled)
	config.set_value(SECTION_SETTINGS, KEY_VIBRATION_ENABLED, vibration_enabled)

	config.set_value(SECTION_MISSIONS, KEY_MISSIONS_DAY, missions_day)
	for def in MISSION_DEFS:
		var mission_id := String(def.id)
		var metric := String(def.metric)
		config.set_value(SECTION_MISSIONS, "progress_" + mission_id, int(mission_progress.get(metric, 0)))
		if mission_claimed.get(mission_id, false):
			config.set_value(SECTION_MISSIONS, "claimed_" + mission_id, true)

	config.set_value(SECTION_MEDALS, KEY_UNLOCKED_MEDALS, unlocked_medals)

	var tmp_path := save_path + ".tmp"
	var err := config.save(tmp_path)
	if err != OK:
		push_warning("Não foi possível salvar em %s (erro %d)." % [tmp_path, err])
		return
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_save := ProjectSettings.globalize_path(save_path)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_save)
	if rename_err != OK:
		# Fallback para sistemas de arquivos que não sobrescrevem no rename.
		err = config.save(save_path)
		DirAccess.remove_absolute(abs_tmp)
		if err != OK:
			push_warning("Não foi possível salvar em %s (erro %d)." % [save_path, err])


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


## Registra o fim de uma corrida inteira: estatísticas, top 5, moedas da
## corrida para a carteira, progresso das missões e medalhas por pontuação.
## Chamado uma única vez por partida (no Game Over), com um único save.
func record_run(score: int, distance_px: int, coins: int, cleared: int, near: int) -> void:
	ensure_missions_day()
	var gained_coins := clampi(coins, 0, MAX_COINS)
	var gained_distance := maxi(distance_px, 0)
	total_runs = clampi(total_runs + 1, 0, MAX_DISTANCE_PX)
	total_distance_px = clampi(total_distance_px + gained_distance, 0, MAX_DISTANCE_PX)
	wallet_coins = clampi(wallet_coins + gained_coins, 0, MAX_COINS)
	total_coins_earned = clampi(total_coins_earned + gained_coins, 0, MAX_COINS)
	if score > 0:
		top_scores.append(mini(score, MAX_HIGH_SCORE))
		top_scores.sort_custom(func(a: int, b: int) -> bool: return a > b)
		if top_scores.size() > MAX_TOP_SCORES:
			top_scores.resize(MAX_TOP_SCORES)
	_add_mission_progress("distance_m", gained_distance / 20)
	_add_mission_progress("cleared", maxi(cleared, 0))
	_add_mission_progress("coins", gained_coins)
	_add_mission_progress("near", maxi(near, 0))
	for def in MEDALS:
		var medal_id := String(def.id)
		if score >= int(def.min_score) and not unlocked_medals.has(medal_id):
			unlocked_medals.append(medal_id)
	save_data()


func _add_mission_progress(metric: String, amount: int) -> void:
	if amount <= 0:
		return
	mission_progress[metric] = clampi(int(mission_progress.get(metric, 0)) + amount, 0, MAX_COINS)


## Garante que o estado das missões pertence ao dia atual (system date).
## Na virada do dia, progresso e resgates são zerados.
func ensure_missions_day() -> void:
	var today := Time.get_date_string_from_system()
	if missions_day != today:
		missions_day = today
		mission_progress.clear()
		mission_claimed.clear()


## IDs das três missões do dia atual (sorteio determinístico pela data).
func get_daily_mission_ids() -> Array[String]:
	ensure_missions_day()
	var ids: Array[String] = []
	for def in MISSION_DEFS:
		ids.append(String(def.id))
	var rng := RandomNumberGenerator.new()
	rng.seed = missions_day.hash()
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var word := ids[i]
		ids[i] = ids[j]
		ids[j] = word
	var picked: Array[String] = []
	for i in mini(3, ids.size()):
		picked.append(ids[i])
	return picked


## Definições das missões do dia (descrição, alvo, recompensa).
func get_daily_missions() -> Array:
	var result: Array = []
	for mission_id in get_daily_mission_ids():
		result.append(_mission_def(mission_id))
	return result


## Progresso atual (unidade da métrica) de uma missão.
func mission_progress_value(mission_id: String) -> int:
	var def := _mission_def(mission_id)
	if def.is_empty():
		return 0
	return int(mission_progress.get(String(def.metric), 0))


## Verdadeiro se o progresso atingiu o alvo da missão.
func is_mission_complete(mission_id: String) -> bool:
	var def := _mission_def(mission_id)
	if def.is_empty():
		return false
	return mission_progress_value(mission_id) >= int(def.target)


## Verdadeiro se a recompensa da missão do dia já foi resgatada.
func is_mission_claimed(mission_id: String) -> bool:
	ensure_missions_day()
	return mission_claimed.get(mission_id, false) == true


## Resgata a recompensa de uma missão concluída: credita moedas e persiste.
## Retorna false se a missão não existe, está incompleta ou já foi resgatada.
func claim_mission(mission_id: String) -> bool:
	ensure_missions_day()
	var def := _mission_def(mission_id)
	if def.is_empty() or is_mission_claimed(mission_id) or not is_mission_complete(mission_id):
		return false
	mission_claimed[mission_id] = true
	wallet_coins = clampi(wallet_coins + int(def.reward), 0, MAX_COINS)
	save_data()
	return true


## Nome da medalha mais alta alcançada por `score` ("" se nenhuma).
func medal_for_score(score: int) -> String:
	var best := ""
	for def in MEDALS:
		if score >= int(def.min_score):
			best = String(def.name)
	return best


## Compra uma skin com moedas da carteira. Retorna false se o ID não existe,
## já é possuidor ou as moedas não bastam.
func buy_skin(skin_id: String) -> bool:
	if not SkinCatalog.has_skin(skin_id) or has_skin(skin_id):
		return false
	var price := SkinCatalog.skin_price(skin_id)
	if wallet_coins < price:
		return false
	wallet_coins = clampi(wallet_coins - price, 0, MAX_COINS)
	owned_skins.append(skin_id)
	equipped_skin = skin_id
	save_data()
	return true


## Equipa uma skin já possuidora. Retorna false para skin que não possui.
func equip_skin(skin_id: String) -> bool:
	if not has_skin(skin_id):
		return false
	equipped_skin = skin_id
	save_data()
	return true


func has_skin(skin_id: String) -> bool:
	return owned_skins.has(skin_id)


func get_equipped_skin() -> String:
	return equipped_skin


## Configurações (som/música/vibração): atualizam o estado e persistem.
func set_music_enabled(value: bool) -> void:
	music_enabled = value
	save_data()


func set_sfx_enabled(value: bool) -> void:
	sfx_enabled = value
	save_data()


func set_vibration_enabled(value: bool) -> void:
	vibration_enabled = value
	save_data()


## Apaga todo o progresso (recorde, dicas, moedas, estatísticas, skins,
## missões e medalhas) e volta às configurações padrão, persistindo.
func reset_all_progress() -> void:
	_apply_defaults()
	ensure_missions_day()
	save_data()


func _hint_key(hint_id: String) -> String:
	return "seen_" + hint_id
