extends Node
## Armazena dados persistentes locais do jogo: recorde, dicas de tutorial já
## exibidas, economia (moedas), estatísticas/histórico, medalhas, missões
## diárias, skins e configurações.
##
## Fachada persistente: as regras puras de missões, medalhas e estatísticas
## ficam em `MissionRules`, `MedalRules` e `StatsRules`; aqui ficam o estado,
## a validação de dados e a gravação atômica com backup/recuperação.
##
## Fronteira de confiança: o save é local, em texto claro e editável de
## propósito para um jogo offline — a validação de tipo/faixa é sanidade
## contra corrupção, não integridade. Nunca usar este arquivo como fonte
## autoritativa de placar online ou economia sem validação no servidor.
##
## Autoload registrado em project.godot como "SaveData".
## Saves antigos (só [progress]/[tutorial]) continuam válidos: as seções da
## Sprint 2 são opcionais na leitura e preenchidas com padrões seguros.

signal settings_changed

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
const MAX_TOP_SCORES := StatsRules.MAX_TOP_SCORES
## Distância total (px) sã: teto bem acima de qualquer sessão plausível.
const MAX_DISTANCE_PX := 2_147_483_647
const MAX_TOTAL_RUNS := 2_147_483_647
const MAX_MISSION_PROGRESS := 999_999_999
## Teto de tamanho do arquivo de save lido (evita parsear arquivo gigante).
const MAX_SAVE_BYTES := 262_144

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

## Aliases mantidos para compatibilidade com UI/testes existentes.
const MISSION_DEFS := MissionRules.DEFINITIONS
const MEDALS := MedalRules.MEDALS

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
	owned_skins = SkinCatalog.owned_default()
	equipped_skin = SkinCatalog.SKIN_CLASSIC
	music_enabled = true
	sfx_enabled = true
	vibration_enabled = true
	missions_day = ""
	mission_progress.clear()
	mission_claimed.clear()
	unlocked_medals = []


## Carrega os dados salvos do disco. Tenta o arquivo principal, depois o
## backup `.bak` e por fim o `.tmp` (gravação interrompida). Em caso de
## falha, arquivo corrompido ou valor inválido (tipo errado, NaN, infinito,
## negativo), mantém o padrão e ignora o registro inválido correspondente.
func load_data() -> void:
	_apply_defaults()
	var config := ConfigFile.new()
	if not _load_best_config(config):
		return
	high_score = _parse_capped_int(config.get_value(SECTION_PROGRESS, KEY_HIGH_SCORE, 0), MAX_HIGH_SCORE)
	for hint_id in HINT_IDS:
		var raw_hint: Variant = config.get_value(SECTION_TUTORIAL, _hint_key(hint_id), false)
		if typeof(raw_hint) == TYPE_BOOL and raw_hint:
			seen_hints[hint_id] = true

	wallet_coins = _parse_capped_int(config.get_value(SECTION_ECONOMY, KEY_COINS, 0), MAX_COINS)
	total_runs = _parse_capped_int(config.get_value(SECTION_STATS, KEY_TOTAL_RUNS, 0), MAX_TOTAL_RUNS)
	total_distance_px = _parse_capped_int(config.get_value(SECTION_STATS, KEY_TOTAL_DISTANCE_PX, 0), MAX_DISTANCE_PX)
	total_coins_earned = _parse_capped_int(config.get_value(SECTION_STATS, KEY_TOTAL_COINS_EARNED, 0), MAX_COINS)
	top_scores = _parse_top_scores(config.get_value(SECTION_STATS, KEY_TOP_SCORES, []))

	owned_skins = _parse_owned_skins(config.get_value(SECTION_SKINS, KEY_OWNED_SKINS, []))
	var raw_equipped: Variant = config.get_value(SECTION_SKINS, KEY_EQUIPPED_SKIN, SkinCatalog.SKIN_CLASSIC)
	var equipped_id := SkinCatalog.normalize_id(String(raw_equipped)) if typeof(raw_equipped) == TYPE_STRING else SkinCatalog.SKIN_CLASSIC
	equipped_skin = equipped_id if owned_skins.has(equipped_id) else SkinCatalog.SKIN_CLASSIC

	music_enabled = _parse_bool(config.get_value(SECTION_SETTINGS, KEY_MUSIC_ENABLED, true))
	sfx_enabled = _parse_bool(config.get_value(SECTION_SETTINGS, KEY_SFX_ENABLED, true))
	vibration_enabled = _parse_bool(config.get_value(SECTION_SETTINGS, KEY_VIBRATION_ENABLED, true))

	var raw_day: Variant = config.get_value(SECTION_MISSIONS, KEY_MISSIONS_DAY, "")
	missions_day = String(raw_day) if typeof(raw_day) == TYPE_STRING else ""
	for def in MISSION_DEFS:
		var mission_id := String(def.id)
		var metric := String(def.metric)
		mission_progress[metric] = _parse_capped_int(
			config.get_value(SECTION_MISSIONS, _mission_progress_key(mission_id), 0), MAX_MISSION_PROGRESS
		)
		var raw_claimed: Variant = config.get_value(SECTION_MISSIONS, _mission_claimed_key(mission_id), false)
		if typeof(raw_claimed) == TYPE_BOOL and raw_claimed:
			mission_claimed[mission_id] = true
	ensure_missions_day()

	unlocked_medals = _parse_medal_ids(config.get_value(SECTION_MEDALS, KEY_UNLOCKED_MEDALS, []))


## Tenta carregar o save principal; se estiver ausente/corrompido/grande
## demais, tenta o backup e depois o temporário. Retorna true se carregou.
func _load_best_config(config: ConfigFile) -> bool:
	for candidate in [save_path, save_path + ".bak", save_path + ".tmp"]:
		if not FileAccess.file_exists(candidate):
			continue
		var size := _file_size(candidate)
		if size < 0 or size > MAX_SAVE_BYTES:
			continue
		if config.load(candidate) == OK and config.has_section_key(SECTION_PROGRESS, KEY_HIGH_SCORE):
			return true
	return false


func _file_size(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return -1
	var length := file.get_length()
	file.close()
	return length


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


func _parse_bool(raw: Variant) -> bool:
	if typeof(raw) == TYPE_BOOL:
		return bool(raw)
	return true


func _parse_top_scores(raw: Variant) -> Array[int]:
	var result: Array[int] = []
	if typeof(raw) == TYPE_ARRAY:
		var count := mini(raw.size(), StatsRules.MAX_PARSE_ENTRIES)
		for i in count:
			var parsed := _parse_capped_int(raw[i], MAX_HIGH_SCORE)
			StatsRules.insert_top_score(result, parsed)
	return result


func _parse_owned_skins(raw: Variant) -> Array[String]:
	var result: Array[String] = SkinCatalog.owned_default()
	if typeof(raw) == TYPE_ARRAY:
		var count := mini(raw.size(), StatsRules.MAX_PARSE_ENTRIES)
		for i in count:
			var value: Variant = raw[i]
			if typeof(value) == TYPE_STRING:
				var skin_id := SkinCatalog.normalize_id(String(value))
				if SkinCatalog.has_skin(skin_id) and not result.has(skin_id):
					result.append(skin_id)
	return result


func _parse_medal_ids(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(raw) == TYPE_ARRAY:
		var count := mini(raw.size(), StatsRules.MAX_PARSE_ENTRIES)
		for i in count:
			var value: Variant = raw[i]
			if typeof(value) == TYPE_STRING:
				var medal_id := String(value)
				if MedalRules.has_def(medal_id) and not result.has(medal_id):
					result.append(medal_id)
	return result


## Salva os dados atuais no disco de forma atômica: grava em um arquivo
## temporário e só então substitui o arquivo definitivo. Se a gravação direta
## (fallback) falhar, o `.tmp` íntegro é preservado para recuperação; após
## sucesso, mantém uma cópia `.bak` do último save válido.
func save_data() -> void:
	high_score = clampi(high_score, 0, MAX_HIGH_SCORE)
	wallet_coins = clampi(wallet_coins, 0, MAX_COINS)
	total_coins_earned = clampi(total_coins_earned, 0, MAX_COINS)
	total_distance_px = clampi(total_distance_px, 0, MAX_DISTANCE_PX)
	total_runs = clampi(total_runs, 0, MAX_TOTAL_RUNS)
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
		config.set_value(
			SECTION_MISSIONS, _mission_progress_key(mission_id), int(mission_progress.get(metric, 0))
		)
		if mission_claimed.get(mission_id, false):
			config.set_value(SECTION_MISSIONS, _mission_claimed_key(mission_id), true)

	config.set_value(SECTION_MEDALS, KEY_UNLOCKED_MEDALS, unlocked_medals)

	var tmp_path := save_path + ".tmp"
	var err := config.save(tmp_path)
	if err != OK:
		push_warning("Não foi possível salvar em %s (erro %d)." % [tmp_path, err])
		return
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_save := ProjectSettings.globalize_path(save_path)
	var saved := false
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_save)
	if rename_err == OK:
		saved = true
	else:
		# Fallback para sistemas de arquivos que não sobrescrevem no rename.
		err = config.save(save_path)
		if err == OK:
			saved = true
			DirAccess.remove_absolute(abs_tmp)
		else:
			# Mantém o .tmp íntegro para recuperação na próxima carga.
			push_warning("Não foi possível salvar em %s (erro %d)." % [save_path, err])
	if saved:
		_backup_current_save()


func _backup_current_save() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var abs_save := ProjectSettings.globalize_path(save_path)
	var abs_bak := ProjectSettings.globalize_path(save_path + ".bak")
	if DirAccess.copy_absolute(abs_save, abs_bak) != OK:
		push_warning("Não foi possível atualizar o backup do save em %s." % save_path)


## Registra uma pontuação isolada. Retorna true se ela se tornar o novo recorde.
func submit_score(score: int) -> bool:
	if not _apply_score(score):
		return false
	save_data()
	return true


func _apply_score(score: int) -> bool:
	if score < 0:
		return false
	var clamped := mini(score, MAX_HIGH_SCORE)
	if clamped <= high_score:
		return false
	high_score = clamped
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


## Registra o fim de uma corrida inteira (sem alterar o recorde): estatísticas,
## top 5, moedas para a carteira, missões e medalhas, com um único save.
func record_run(score: int, distance_px: int, coins: int, cleared: int, near: int) -> void:
	_apply_run_stats(score, distance_px, coins, cleared, near)
	save_data()


## Liquida a corrida de uma vez: recorde + estatísticas/moedas/missões/medalhas,
## persistindo em um único save. Retorna `is_new_record`, `high_score` e `medal`.
func finish_run(score: int, distance_px: int, coins: int, cleared: int, near: int) -> Dictionary:
	var is_new_record := _apply_score(score)
	_apply_run_stats(score, distance_px, coins, cleared, near)
	save_data()
	return {
		"is_new_record": is_new_record,
		"high_score": high_score,
		"medal": MedalRules.medal_for_score(score),
	}


func _apply_run_stats(score: int, distance_px: int, coins: int, cleared: int, near: int) -> void:
	ensure_missions_day()
	var gained_coins := clampi(coins, 0, MAX_COINS)
	var gained_distance := maxi(distance_px, 0)
	total_runs = clampi(total_runs + 1, 0, MAX_TOTAL_RUNS)
	total_distance_px = clampi(total_distance_px + gained_distance, 0, MAX_DISTANCE_PX)
	wallet_coins = clampi(wallet_coins + gained_coins, 0, MAX_COINS)
	total_coins_earned = clampi(total_coins_earned + gained_coins, 0, MAX_COINS)
	StatsRules.insert_top_score(top_scores, mini(score, MAX_HIGH_SCORE))
	_add_mission_progress("distance_m", StatsRules.px_to_meters(gained_distance))
	_add_mission_progress("cleared", maxi(cleared, 0))
	_add_mission_progress("coins", gained_coins)
	_add_mission_progress("near", maxi(near, 0))
	for medal_id in MedalRules.unlocked_ids_for_score(score):
		if not unlocked_medals.has(medal_id):
			unlocked_medals.append(medal_id)


func _add_mission_progress(metric: String, amount: int) -> void:
	if amount <= 0:
		return
	mission_progress[metric] = clampi(
		int(mission_progress.get(metric, 0)) + amount, 0, MAX_MISSION_PROGRESS
	)


## Garante que o estado das missões pertence ao dia informado (ou à data do
## sistema, quando vazio). Na virada do dia, progresso e resgates são zerados.
func ensure_missions_day(today: String = "") -> void:
	var current_day := today if today != "" else Time.get_date_string_from_system()
	if missions_day != current_day:
		missions_day = current_day
		mission_progress.clear()
		mission_claimed.clear()


## IDs das três missões do dia (sorteio determinístico pela data).
func get_daily_mission_ids(today: String = "") -> Array[String]:
	ensure_missions_day(today)
	return MissionRules.daily_ids(missions_day)


## Definições das missões do dia (descrição, alvo, recompensa).
func get_daily_missions(today: String = "") -> Array:
	ensure_missions_day(today)
	return MissionRules.daily_missions(missions_day)


## Progresso atual (unidade da métrica) de uma missão.
func mission_progress_value(mission_id: String) -> int:
	var def := MissionRules.mission_def(mission_id)
	if def.is_empty():
		return 0
	return int(mission_progress.get(String(def.metric), 0))


## Verdadeiro se o progresso atingiu o alvo da missão.
func is_mission_complete(mission_id: String) -> bool:
	var def := MissionRules.mission_def(mission_id)
	if def.is_empty():
		return false
	return mission_progress_value(mission_id) >= int(def.target)


## Verdadeiro se a recompensa da missão do dia já foi resgatada.
func is_mission_claimed(mission_id: String) -> bool:
	ensure_missions_day()
	return mission_claimed.get(mission_id, false) == true


## Resgata a recompensa de uma missão concluída do dia: credita moedas e
## persiste. Retorna false se a missão não existe, não é uma das sorteadas do
## dia, está incompleta ou já foi resgatada.
func claim_mission(mission_id: String) -> bool:
	ensure_missions_day()
	var def := MissionRules.mission_def(mission_id)
	if def.is_empty() or is_mission_claimed(mission_id) or not is_mission_complete(mission_id):
		return false
	if not get_daily_mission_ids().has(mission_id):
		return false
	mission_claimed[mission_id] = true
	wallet_coins = clampi(wallet_coins + int(def.reward), 0, MAX_COINS)
	save_data()
	return true


## Nome da medalha mais alta alcançada por `score` ("" se nenhuma).
func medal_for_score(score: int) -> String:
	return MedalRules.medal_for_score(score)


## Nomes das medalhas já desbloqueadas, na ordem do catálogo.
func get_unlocked_medal_names() -> Array[String]:
	var names: Array[String] = []
	for def in MedalRules.MEDALS:
		if unlocked_medals.has(String(def.id)):
			names.append(String(def.name))
	return names


## Estado de uma skin na loja: "equipped", "owned", "buyable" ou "locked".
func get_skin_shop_status(skin_id: String) -> String:
	if skin_id == equipped_skin:
		return "equipped"
	if has_skin(skin_id):
		return "owned"
	if can_buy_skin(skin_id):
		return "buyable"
	return "locked"


func can_buy_skin(skin_id: String) -> bool:
	return SkinCatalog.can_buy(skin_id, owned_skins, wallet_coins)


## Compra uma skin com moedas da carteira. Retorna false se o ID não existe,
## já é possuidor ou as moedas não bastam.
func buy_skin(skin_id: String) -> bool:
	if not can_buy_skin(skin_id):
		return false
	var price := SkinCatalog.skin_price(skin_id)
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


## Configurações (som/música/vibração): atualizam o estado, persistem e
## avisam ouvintes (ex.: AudioManager) via `settings_changed`.
func set_music_enabled(value: bool) -> void:
	music_enabled = value
	save_data()
	settings_changed.emit()


func set_sfx_enabled(value: bool) -> void:
	sfx_enabled = value
	save_data()
	settings_changed.emit()


func set_vibration_enabled(value: bool) -> void:
	vibration_enabled = value
	save_data()
	settings_changed.emit()


## Apaga todo o progresso (recorde, dicas, moedas, estatísticas, skins,
## missões e medalhas) e volta às configurações padrão, persistindo.
func reset_all_progress() -> void:
	_apply_defaults()
	ensure_missions_day()
	save_data()
	settings_changed.emit()


func _hint_key(hint_id: String) -> String:
	return "seen_" + hint_id


func _mission_progress_key(mission_id: String) -> String:
	return "progress_" + mission_id


func _mission_claimed_key(mission_id: String) -> String:
	return "claimed_" + mission_id
