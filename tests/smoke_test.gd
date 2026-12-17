extends Node
## Testes de fumaça (headless) da lógica principal do protótipo.
##
## Execução:
##   godot --headless --path . res://tests/smoke_test.tscn

const SAVE_TEST_PATH := "user://smoke_test_save.cfg"
const GAME_SAVE_TEST_PATH := "user://smoke_test_game_save.cfg"

var _checks: int = 0
var _failures: int = 0
var _measured_jump_apex: float = 0.0


func _ready() -> void:
	await get_tree().process_frame
	_test_save_data()
	_test_swipe_detector()
	_test_pass_bonus()
	_test_economy()
	_test_audio_manager()
	await _test_player()
	await _test_obstacles()
	await _test_background()
	await _test_fx()
	await _test_spawner()
	await _test_coin_patterns()
	await _test_game_integration()
	await _test_main_menu()
	_print_summary()
	get_tree().quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  [OK]    ", label)
	else:
		_failures += 1
		printerr("  [FALHA] ", label)


func _print_summary() -> void:
	print("")
	if _failures == 0:
		print("Testes concluídos: %d verificações, nenhuma falha." % _checks)
	else:
		printerr("Testes concluídos: %d verificações, %d falha(s)." % [_checks, _failures])


func _remove_file(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)


func _remove_save_files(path: String) -> void:
	_remove_file(path)
	_remove_file(path + ".tmp")
	_remove_file(path + ".bak")


func _snapshot_save_state() -> Dictionary:
	return {
		"wallet": SaveData.wallet_coins,
		"runs": SaveData.total_runs,
		"distance": SaveData.total_distance_px,
		"coins_earned": SaveData.total_coins_earned,
		"top": SaveData.top_scores.duplicate(),
		"owned": SaveData.owned_skins.duplicate(),
		"equipped": SaveData.equipped_skin,
		"music": SaveData.music_enabled,
		"sfx": SaveData.sfx_enabled,
		"vibration": SaveData.vibration_enabled,
		"day": SaveData.missions_day,
		"progress": SaveData.mission_progress.duplicate(true),
		"claimed": SaveData.mission_claimed.duplicate(true),
		"medals": SaveData.unlocked_medals.duplicate(),
		"high": SaveData.high_score,
		"hints": SaveData.seen_hints.duplicate(true),
	}


func _restore_save_state(snap: Dictionary) -> void:
	SaveData.wallet_coins = int(snap.wallet)
	SaveData.total_runs = int(snap.runs)
	SaveData.total_distance_px = int(snap.distance)
	SaveData.total_coins_earned = int(snap.coins_earned)
	SaveData.top_scores = snap.top
	SaveData.owned_skins = snap.owned
	SaveData.equipped_skin = String(snap.equipped)
	SaveData.music_enabled = bool(snap.music)
	SaveData.sfx_enabled = bool(snap.sfx)
	SaveData.vibration_enabled = bool(snap.vibration)
	SaveData.missions_day = String(snap.day)
	SaveData.mission_progress = snap.progress
	SaveData.mission_claimed = snap.claimed
	SaveData.unlocked_medals = snap.medals
	SaveData.high_score = int(snap.high)
	SaveData.seen_hints = snap.hints
	AudioManager.set_sfx_enabled(bool(snap.sfx))
	AudioManager.set_music_enabled(bool(snap.music))


func _write_save_value(path: String, value: Variant) -> void:
	# Remove backups/temporários para o caso de teste refletir só o arquivo escrito.
	_remove_file(path + ".tmp")
	_remove_file(path + ".bak")
	var config := ConfigFile.new()
	config.set_value("progress", "high_score", value)
	config.save(path)


func _test_save_data() -> void:
	print("SaveData")
	var original_path := SaveData.save_path
	var original_score := SaveData.high_score
	var original_hints: Dictionary = SaveData.seen_hints.duplicate()
	_remove_save_files(SAVE_TEST_PATH)
	SaveData.save_path = SAVE_TEST_PATH
	SaveData.load_data()

	_check(SaveData.submit_score(120), "primeira pontuação vira recorde")
	_check(SaveData.high_score == 120, "recorde atualizado em memória")
	_check(not SaveData.submit_score(120), "pontuação igual não vira recorde")
	_check(not SaveData.submit_score(80), "pontuação menor não vira recorde")
	_check(SaveData.high_score == 120, "recorde permanece o maior")

	SaveData.high_score = 0
	SaveData.load_data()
	_check(SaveData.high_score == 120, "recorde carregado do disco")

	_check(SaveData.submit_score(450), "novo recorde salvo")
	SaveData.high_score = 0
	SaveData.load_data()
	_check(SaveData.high_score == 450, "recorde atualizado persistido")
	_check(not FileAccess.file_exists(SAVE_TEST_PATH + ".tmp"), "save atômico não deixa arquivo temporário")
	_check(not SaveData.submit_score(-10), "pontuação negativa é rejeitada")
	_check(SaveData.high_score == 450, "pontuação negativa não altera o recorde")

	# Saves corrompidos ou editados não devem lançar erro nem virar recorde.
	_write_save_value(SAVE_TEST_PATH, [1, 2])
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save com tipo inválido (lista) é ignorado sem erro")
	_write_save_value(SAVE_TEST_PATH, "123")
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save com string é ignorado")
	_write_save_value(SAVE_TEST_PATH, true)
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save com booleano é ignorado")
	_write_save_value(SAVE_TEST_PATH, NAN)
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save com NaN é ignorado")
	_write_save_value(SAVE_TEST_PATH, INF)
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save com infinito é ignorado")
	_write_save_value(SAVE_TEST_PATH, -50)
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save com valor negativo é ignorado")
	_write_save_value(SAVE_TEST_PATH, SaveData.MAX_HIGH_SCORE + 1)
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save acima do limite de sanidade é ignorado")
	_write_save_value(SAVE_TEST_PATH, 1e300)
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "save com valor gigante é ignorado")
	_remove_file(SAVE_TEST_PATH + ".tmp")
	_remove_file(SAVE_TEST_PATH + ".bak")
	var bad_file := FileAccess.open(SAVE_TEST_PATH, FileAccess.WRITE)
	if bad_file != null:
		bad_file.store_string("isto não é um config válido {{{")
		bad_file.close()
	SaveData.high_score = 999
	SaveData.load_data()
	_check(SaveData.high_score == 0, "arquivo de save corrompido cai no padrão sem travar")

	# Recuperação: principal corrompido + .tmp íntegro.
	var tmp_config := ConfigFile.new()
	tmp_config.set_value(SaveData.SECTION_PROGRESS, SaveData.KEY_HIGH_SCORE, 777)
	tmp_config.save(SAVE_TEST_PATH + ".tmp")
	SaveData.load_data()
	_check(SaveData.high_score == 777, "save recupera .tmp quando o principal está corrompido")
	_remove_file(SAVE_TEST_PATH + ".tmp")
	# Recuperação: principal corrompido + .bak íntegro.
	var bak_config := ConfigFile.new()
	bak_config.set_value(SaveData.SECTION_PROGRESS, SaveData.KEY_HIGH_SCORE, 555)
	bak_config.save(SAVE_TEST_PATH + ".bak")
	SaveData.load_data()
	_check(SaveData.high_score == 555, "save recupera .bak quando o principal está corrompido")
	_remove_file(SAVE_TEST_PATH + ".bak")
	_remove_file(SAVE_TEST_PATH + ".tmp")
	_write_save_value(SAVE_TEST_PATH, 450)
	SaveData.load_data()
	_check(SaveData.submit_score(SaveData.MAX_HIGH_SCORE + 1000), "pontuação acima do limite é limitada")
	_check(SaveData.high_score == SaveData.MAX_HIGH_SCORE, "recorde respeita o limite de sanidade")

	# Dicas de tutorial: persistência, IDs desconhecidos e valores inválidos.
	SaveData.seen_hints.clear()
	_check(not SaveData.has_seen_hint(SaveData.HINT_JUMP), "dica começa não vista")
	SaveData.mark_hint_seen(SaveData.HINT_JUMP)
	SaveData.mark_hint_seen("desconhecido")
	_check(SaveData.has_seen_hint(SaveData.HINT_JUMP), "dica marcada como vista em memória")
	_check(not SaveData.seen_hints.has("desconhecido"), "ID de dica desconhecido é ignorado")
	SaveData.mark_hint_seen(SaveData.HINT_SLIDE)
	SaveData.mark_hint_seen(SaveData.HINT_SLIDE)
	SaveData.load_data()
	_check(
		SaveData.has_seen_hint(SaveData.HINT_JUMP) and SaveData.has_seen_hint(SaveData.HINT_SLIDE),
		"dicas vistas são persistidas e recarregadas"
	)
	_check(not SaveData.has_seen_hint(SaveData.HINT_DASH), "dica ainda não vista permanece falsa")
	_check(SaveData.high_score == SaveData.MAX_HIGH_SCORE, "marcar dica preserva o recorde")
	var hint_config := ConfigFile.new()
	hint_config.load(SAVE_TEST_PATH)
	hint_config.set_value(SaveData.SECTION_TUTORIAL, "seen_dash", "sim")
	hint_config.save(SAVE_TEST_PATH)
	SaveData.load_data()
	_check(not SaveData.has_seen_hint(SaveData.HINT_DASH), "valor inválido de dica é ignorado")
	_check(SaveData.has_seen_hint(SaveData.HINT_JUMP), "dicas válidas continuam carregando")

	SaveData.save_path = original_path
	SaveData.high_score = original_score
	SaveData.seen_hints = original_hints
	_remove_save_files(SAVE_TEST_PATH)


func _test_swipe_detector() -> void:
	print("SwipeDetector")
	var swipe := SwipeDetector.new()
	_check(not swipe.is_active(), "começa inativo")
	_check(swipe.begin(Vector2(100.0, 300.0), 0), "aceita o primeiro ponteiro")
	_check(swipe.tracks(0) and not swipe.tracks(1), "acompanha apenas o ponteiro ativo")
	_check(not swipe.begin(Vector2(200.0, 300.0), 1), "ignora segundo ponteiro enquanto há toque ativo")
	_check(swipe.update(Vector2(100.0, 260.0)) == SwipeDetector.Action.NONE, "movimento abaixo do limiar não dispara ação")
	_check(swipe.update(Vector2(100.0, 250.0)) == SwipeDetector.Action.JUMP, "swipe para cima vira pulo")
	_check(swipe.update(Vector2(100.0, 100.0)) == SwipeDetector.Action.NONE, "cada toque gera no máximo uma ação")
	_check(
		swipe.end(Vector2(100.0, 100.0)) == SwipeDetector.Action.NONE and not swipe.is_active(),
		"soltar após ação apenas limpa o estado"
	)

	# Dispositivos que entregam só o toque completo, sem eventos de drag.
	swipe.begin(Vector2(300.0, 300.0), 1)
	_check(swipe.end(Vector2(300.0, 360.0)) == SwipeDetector.Action.SLIDE, "soltar o toque após arrasto para baixo vira escorregão")
	_check(not swipe.is_active(), "estado limpo após soltar")
	swipe.begin(Vector2(300.0, 300.0), 1)
	_check(swipe.end(Vector2(300.0, 320.0)) == SwipeDetector.Action.NONE, "toque curto sem drag não dispara ação")
	_check(not swipe.is_active(), "toque curto limpa o estado")

	# Swipe horizontal consome o gesto sem ação.
	swipe.begin(Vector2(300.0, 300.0), 2)
	_check(swipe.update(Vector2(360.0, 300.0)) == SwipeDetector.Action.NONE, "swipe horizontal não dispara ação")
	_check(swipe.update(Vector2(300.0, 200.0)) == SwipeDetector.Action.NONE, "gesto horizontal consumido não dispara ação depois")
	swipe.cancel()
	_check(not swipe.is_active(), "cancel limpa o estado")

	# Mouse usa um ID reservado.
	_check(swipe.begin(Vector2(10.0, 10.0), SwipeDetector.MOUSE_POINTER_ID), "aceita ponteiro de mouse")
	_check(swipe.tracks(SwipeDetector.MOUSE_POINTER_ID), "rastreia ponteiro de mouse")
	_check(swipe.update(Vector2(10.0, 60.0)) == SwipeDetector.Action.SLIDE, "swipe de mouse para baixo vira escorregão")
	swipe.cancel()


func _test_pass_bonus() -> void:
	print("PassBonus")
	_check(
		is_equal_approx(PassBonus.vertical_gap(Rect2(0.0, 100.0, 10.0, 10.0), Rect2(0.0, 130.0, 10.0, 10.0)), 20.0),
		"folga vertical entre retângulos separados"
	)
	_check(
		is_equal_approx(PassBonus.vertical_gap(Rect2(0.0, 130.0, 10.0, 10.0), Rect2(0.0, 100.0, 10.0, 10.0)), 20.0),
		"folga vertical é simétrica"
	)
	_check(
		is_equal_approx(PassBonus.vertical_gap(Rect2(0.0, 100.0, 10.0, 10.0), Rect2(0.0, 105.0, 10.0, 10.0)), 0.0),
		"sobreposição vertical tem folga zero"
	)
	var near_result := PassBonus.evaluate(PassBonus.JUMP_NEAR_GAP, false)
	_check(
		int(near_result.points) == PassBonus.JUMP_BONUS_NEAR and bool(near_result.play_sound),
		"folga no limite do pulo rende bônus máximo com som"
	)
	_check(
		int(PassBonus.evaluate(PassBonus.JUMP_NEAR_GAP + 1.0, false).points) == PassBonus.JUMP_BONUS_MEDIUM,
		"logo acima do limite cai para a faixa apertada"
	)
	_check(
		int(PassBonus.evaluate(PassBonus.JUMP_MEDIUM_GAP, false).points) == PassBonus.JUMP_BONUS_MEDIUM,
		"limite superior da faixa apertada"
	)
	var long_result := PassBonus.evaluate(PassBonus.JUMP_MEDIUM_GAP + 1.0, false)
	_check(
		int(long_result.points) == PassBonus.JUMP_BONUS_LONG and not bool(long_result.play_sound),
		"folga grande rende bônus seguro sem som"
	)
	_check(
		int(PassBonus.evaluate(PassBonus.SLIDE_NEAR_MISS_GAP, true).points) == PassBonus.SLIDE_NEAR_MISS_BONUS,
		"escorregão raspando rende quase colisão"
	)
	_check(
		int(PassBonus.evaluate(PassBonus.SLIDE_NEAR_MISS_GAP + 1.0, true).points) == 0,
		"escorregão com folga maior não rende quase colisão"
	)
	_check(GameConfig.format_score(35) == "000035", "format_score preenche com zeros")
	_check(GameConfig.format_score(-1) == "000000", "format_score ignora valores negativos")
	_check(int(PassBonus.evaluate(0.0, false).points) == 0, "folga zero (colisão) não rende bônus")
	_check(int(PassBonus.evaluate(INF, false).points) == 0, "folga infinita não avaliada rende zero")


func _test_economy() -> void:
	print("SaveData Sprint 2 (economia, stats, missões, skins)")
	var original_path := SaveData.save_path
	var snap := {
		"wallet": SaveData.wallet_coins,
		"runs": SaveData.total_runs,
		"distance": SaveData.total_distance_px,
		"coins_earned": SaveData.total_coins_earned,
		"top": SaveData.top_scores.duplicate(),
		"owned": SaveData.owned_skins.duplicate(),
		"equipped": SaveData.equipped_skin,
		"music": SaveData.music_enabled,
		"sfx": SaveData.sfx_enabled,
		"vibration": SaveData.vibration_enabled,
		"day": SaveData.missions_day,
		"progress": SaveData.mission_progress.duplicate(),
		"claimed": SaveData.mission_claimed.duplicate(),
		"medals": SaveData.unlocked_medals.duplicate(),
		"high": SaveData.high_score,
		"hints": SaveData.seen_hints.duplicate(),
	}
	_remove_save_files(SAVE_TEST_PATH)
	SaveData.save_path = SAVE_TEST_PATH
	SaveData.load_data()
	_check(
		SaveData.wallet_coins == 0 and SaveData.total_runs == 0 and SaveData.top_scores.is_empty(),
		"economia/stats começam zerados em save novo"
	)
	_check(
		SaveData.get_equipped_skin() == SkinCatalog.SKIN_CLASSIC and SaveData.owned_skins.size() == 1,
		"skin clássica equipada e única possuída no início"
	)

	SaveData.record_run(800, 20000, 12, 3, 1)
	_check(SaveData.wallet_coins == 12, "moedas da corrida creditadas na carteira")
	_check(
		SaveData.total_runs == 1 and SaveData.total_distance_px == 20000 and SaveData.total_coins_earned == 12,
		"estatísticas da corrida acumuladas"
	)
	_check(SaveData.top_scores.size() == 1 and SaveData.top_scores[0] == 800, "corrida entra no top 5")
	_check(SaveData.medal_for_score(800) == "Bronze", "800 pontos rendem medalha de Bronze")
	_check(SaveData.medal_for_score(100) == "", "abaixo de 500 não há medalha")
	_check(SaveData.unlocked_medals.has("bronze"), "medalha desbloqueada é persistida")
	_check(SaveData.mission_progress_value("distance_2000") == 1000, "missão de distância soma metros da corrida")
	_check(SaveData.mission_progress_value("coins_50") == 12, "missão de moedas soma a corrida")
	_check(SaveData.mission_progress_value("cleared_25") == 3, "missão de obstáculos soma a corrida")
	_check(SaveData.mission_progress_value("near_5") == 1, "missão de risco soma a corrida")

	_check(not SaveData.buy_skin(SkinCatalog.SKIN_GREEN), "compra sem moedas suficientes é recusada")

	SaveData.record_run(100, 20000, 0, 0, 0)
	_check(SaveData.is_mission_complete("distance_2000"), "missão de distância completa ao atingir o alvo")
	var daily_ids := SaveData.get_daily_mission_ids()
	_check(daily_ids.size() == 3, "três missões diárias sorteadas")
	var total_reward := 0
	for id in daily_ids:
		var mission_def := MissionRules.mission_def(id)
		SaveData.mission_progress[String(mission_def.metric)] = int(mission_def.target)
		total_reward += int(mission_def.reward)
	var wallet_before_claims := SaveData.wallet_coins
	for id in daily_ids:
		_check(SaveData.claim_mission(id), "recompensa da missão diária pode ser resgatada (%s)" % id)
	_check(SaveData.wallet_coins == wallet_before_claims + total_reward, "resgates creditam as moedas das missões")
	_check(not SaveData.claim_mission(daily_ids[0]), "missão não pode ser resgatada duas vezes")
	var non_daily_id := ""
	for def in SaveData.MISSION_DEFS:
		if not daily_ids.has(String(def.id)):
			non_daily_id = String(def.id)
			break
	if non_daily_id != "":
		var non_daily_def := MissionRules.mission_def(non_daily_id)
		SaveData.mission_progress[String(non_daily_def.metric)] = int(non_daily_def.target)
		_check(not SaveData.claim_mission(non_daily_id), "missão fora das 3 do dia não pode ser resgatada")

	# Liquidação única (recorde + estatísticas + moedas/missões/medalhas).
	var runs_before_finish := SaveData.total_runs
	var finish := SaveData.finish_run(2000, 40000, 5, 2, 1)
	_check(
		bool(finish.is_new_record) and int(finish.high_score) == 2000 and String(finish.medal) == "Prata",
		"finish_run liquida recorde e medalha em uma chamada"
	)
	_check(SaveData.total_runs == runs_before_finish + 1, "finish_run atualiza estatísticas")

	SaveData.wallet_coins = 300
	SaveData.save_data()
	_check(SaveData.buy_skin(SkinCatalog.SKIN_GREEN), "compra de skin com saldo é aceita")
	_check(SaveData.wallet_coins == 150, "preço da skin é descontado da carteira")
	_check(
		SaveData.has_skin(SkinCatalog.SKIN_GREEN) and SaveData.get_equipped_skin() == SkinCatalog.SKIN_GREEN,
		"comprar uma skin já a equipa"
	)
	_check(not SaveData.buy_skin(SkinCatalog.SKIN_GREEN), "skin já possuída não é vendida de novo")
	_check(SaveData.equip_skin(SkinCatalog.SKIN_CLASSIC), "skin possuída pode ser equipada")
	_check(not SaveData.equip_skin(SkinCatalog.SKIN_GOLD), "skin não possuída não pode ser equipada")

	SaveData.load_data()
	_check(SaveData.wallet_coins == 150 and SaveData.get_equipped_skin() == SkinCatalog.SKIN_CLASSIC, "carteira e skin equipada persistem")
	_check(SaveData.top_scores.size() == 3 and SaveData.top_scores[0] == 2000, "top 5 persiste ordenado")
	_check(SaveData.is_mission_claimed(daily_ids[0]), "resgate da missão persiste")
	_check(SaveData.missions_day == Time.get_date_string_from_system(), "dia das missões é o dia atual")

	# Virada do dia zera progresso e resgates (data injetada para ser determinístico).
	SaveData.mission_progress["coins"] = 99
	SaveData.ensure_missions_day("2000-01-01")
	_check(SaveData.missions_day == "2000-01-01", "virada do dia aceita data injetada")
	_check(
		SaveData.mission_progress_value("coins_50") == 0 and not SaveData.is_mission_claimed(daily_ids[0]),
		"virada do dia zera progresso e resgates"
	)
	SaveData.ensure_missions_day()

	# Valor inválido em configuração volta ao padrão ligado.
	var cfg := ConfigFile.new()
	cfg.load(SAVE_TEST_PATH)
	cfg.set_value(SaveData.SECTION_SETTINGS, SaveData.KEY_SFX_ENABLED, "sim")
	cfg.save(SAVE_TEST_PATH)
	SaveData.load_data()
	_check(SaveData.sfx_enabled, "configuração inválida cai no padrão ligado")

	SaveData.reset_all_progress()
	_check(
		SaveData.wallet_coins == 0 and SaveData.total_runs == 0 and SaveData.high_score == 0,
		"reset total apaga progresso"
	)
	_check(
		SaveData.owned_skins.size() == 1 and SaveData.get_equipped_skin() == SkinCatalog.SKIN_CLASSIC,
		"reset total volta à skin clássica"
	)

	SaveData.save_path = original_path
	SaveData.wallet_coins = int(snap.wallet)
	SaveData.total_runs = int(snap.runs)
	SaveData.total_distance_px = int(snap.distance)
	SaveData.total_coins_earned = int(snap.coins_earned)
	SaveData.top_scores = snap.top
	SaveData.owned_skins = snap.owned
	SaveData.equipped_skin = String(snap.equipped)
	SaveData.music_enabled = bool(snap.music)
	SaveData.sfx_enabled = bool(snap.sfx)
	SaveData.vibration_enabled = bool(snap.vibration)
	SaveData.missions_day = String(snap.day)
	SaveData.mission_progress = snap.progress
	SaveData.mission_claimed = snap.claimed
	SaveData.unlocked_medals = snap.medals
	SaveData.high_score = int(snap.high)
	SaveData.seen_hints = snap.hints
	_remove_save_files(SAVE_TEST_PATH)


func _test_audio_manager() -> void:
	print("AudioManager")
	for sound_name in [&"jump", &"slide", &"dash", &"land", &"hit", &"near_miss", &"new_record", &"click", &"coin", &"powerup", &"shield", &"shoot", &"explosion"]:
		_check(AudioManager.has_sfx(sound_name), "efeito %s disponível" % sound_name)
	_check(
		AudioManager.has_music(&"menu") and AudioManager.has_music(&"run"),
		"músicas de menu e corrida disponíveis"
	)
	_check(AudioManager.has_music_loop(&"run"), "música de corrida configurada em loop")
	_check(AudioManager.play_sfx(&"click"), "tocar efeito existente retorna true")
	_check(not AudioManager.play_sfx(&"nao_existe"), "efeito inexistente é ignorado sem erro")
	_check(AudioManager.play_music(&"menu"), "música do menu inicia")
	_check(AudioManager.get_current_music() == &"menu", "faixa atual registrada")
	_check(AudioManager.play_music(&"menu"), "repetir a faixa atual não reinicia")
	_check(AudioManager.play_music(&"run"), "troca para a música da corrida")
	_check(AudioManager.get_current_music() == &"run", "música da corrida ativa")
	AudioManager.stop_music()
	_check(AudioManager.get_current_music() == &"", "stop_music limpa a faixa atual")

	# Configurações de som/música: desligado silencia, religar retoma a faixa.
	AudioManager.set_sfx_enabled(false)
	_check(not AudioManager.is_sfx_enabled(), "efeitos podem ser desligados")
	_check(AudioManager.play_sfx(&"click"), "efeito desligado é ignorado sem erro")
	AudioManager.set_sfx_enabled(true)
	_check(AudioManager.is_sfx_enabled(), "efeitos podem ser religados")
	AudioManager.set_music_enabled(false)
	_check(AudioManager.play_music(&"menu"), "pedir música desligada não falha")
	_check(AudioManager.get_current_music() == &"", "música desligada não toca")
	AudioManager.set_music_enabled(true)
	_check(AudioManager.get_current_music() == &"menu", "religar a música retoma a faixa pedida")
	AudioManager.stop_music()
	_check(AudioManager._sfx_pool.size() == AudioManager.SFX_POOL_SIZE, "pool de efeitos tem tamanho fixo")

	# Equalização: WAVs padrão em RMS 0.15, clique/quase em 0.11 e dash em 0.06;
	# todos com pico abaixo do teto de saturação. Lê os arquivos .wav direto (o
	# Godot importa em PCM/QOA, então `stream.data` não contém o PCM original).
	var wav_paths: Array[String] = []
	for sound_name in AudioManager.SFX_TRACKS:
		wav_paths.append(AudioManager.SFX_DIR + AudioManager.SFX_TRACKS[sound_name] + ".wav")
	for track_name in AudioManager.MUSIC_TRACKS:
		wav_paths.append(AudioManager.MUSIC_DIR + AudioManager.MUSIC_TRACKS[track_name] + ".wav")
	var rms_targets := {
		"dash.wav": 0.06,
		"click.wav": 0.11,
		"coin.wav": 0.11,
		"near_miss.wav": 0.11,
	}
	var rms_ok := true
	var max_peak := 0.0
	for wav_path in wav_paths:
		var stats := _wav_rms_and_peak(wav_path)
		var target_rms: float = rms_targets.get(wav_path.get_file(), 0.15)
		if absf(stats.rms - target_rms) > 0.006:
			rms_ok = false
		max_peak = maxf(max_peak, stats.peak)
	_check(wav_paths.size() == 15, "todos os áudios carregados para equalização")
	_check(rms_ok, "áudios nos alvos de RMS (0,15 padrão; 0,11 suaves; 0,06 dash)")
	_check(max_peak <= 0.851, "nenhum áudio satura (pico máx %.2f)" % max_peak)
	_check(
		is_equal_approx(AudioManager._sfx_pool[0].volume_db, AudioManager.SFX_VOLUME_DB),
		"pool de efeitos usa o volume padrão inicial (-4 dB)"
	)
	_check(
		is_equal_approx(AudioManager._music_player.volume_db, AudioManager.MUSIC_VOLUME_DB),
		"música usa o volume padrão inicial (-12 dB)"
	)


func _wav_rms_and_peak(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"rms": 0.0, "peak": 0.0}
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() <= 44:
		return {"rms": 0.0, "peak": 0.0}
	var data := bytes.slice(44)
	var count := data.size() / 2
	var sum_sq := 0.0
	var peak := 0.0
	for i in count:
		var sample := data.decode_s16(i * 2) / 32768.0
		sum_sq += sample * sample
		peak = maxf(peak, absf(sample))
	var rms := sqrt(sum_sq / float(count)) if count > 0 else 0.0
	return {"rms": rms, "peak": peak}


func _test_player() -> void:
	print("Player")
	var world := Node2D.new()
	add_child(world)
	var player: Player = preload("res://scenes/prefabs/player.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2(205.0, 602.0)
	player.set_ground_y(602.0)
	await get_tree().physics_frame

	_check(player.get_node_or_null("Fx") != null, "jogador tem efeitos visuais (poeira)")
	var standing_rect := player.get_hit_rect()
	_check(
		standing_rect.size.is_equal_approx(Vector2(46.0, 86.0)),
		"hitbox em pé usada no cálculo de quase colisão"
	)
	_check(player.is_grounded, "começa no chão")
	_check(player.jump(), "pulo é aceito no chão")
	_check(not player.is_grounded, "fica no ar após pular")
	_check(not player.jump(), "não permite pulo duplo")

	var min_y := player.position.y
	var frames := 0
	while not player.is_grounded and frames < 240:
		await get_tree().physics_frame
		min_y = minf(min_y, player.position.y)
		frames += 1
	_measured_jump_apex = 602.0 - min_y
	_check(player.is_grounded, "volta ao chão")
	_check(absf(player.position.y - 602.0) < 0.01, "pousa exatamente na linha do chão")
	_check(_measured_jump_apex > 200.0, "altura do pulo é suficiente (%.1f px)" % _measured_jump_apex)

	await get_tree().physics_frame
	_check(player.slide(), "escorregão é aceito no chão")
	_check(player.is_sliding, "entra no estado de escorregão")
	_check(player.standing_shape.disabled and not player.sliding_shape.disabled, "hitbox baixa é ativada")
	_check(
		player.get_hit_rect().size.is_equal_approx(Vector2(96.0, 38.0)),
		"hitbox de escorregão é usada no cálculo de quase colisão"
	)

	var slide_frames := 0
	while player.is_sliding and slide_frames < 180:
		await get_tree().physics_frame
		slide_frames += 1
	_check(not player.is_sliding, "escorregão termina sozinho")
	_check(not player.standing_shape.disabled and player.sliding_shape.disabled, "hitbox normal é restaurada")

	player.jump()
	await get_tree().physics_frame
	_check(not player.is_grounded, "novo pulo inicia")
	var dash_count := [0]
	player.dash_started.connect(func() -> void: dash_count[0] += 1)
	player.slide()
	_check(dash_count[0] == 1, "dash aéreo emite sinal para áudio/partículas")
	_check(player.velocity.y >= 800.0, "deslizar no ar acelera a queda")
	_check(not player.is_sliding, "escorregão no ar fica agendado até o pouso")
	frames = 0
	while not player.is_grounded and frames < 240:
		await get_tree().physics_frame
		frames += 1
	_check(player.is_grounded, "pousa após queda acelerada")
	_check(player.is_sliding, "inicia escorregão automaticamente ao pousar")
	_check(player.standing_shape.disabled and not player.sliding_shape.disabled, "hitbox baixa ativa no escorregão após pouso")
	_check(player.sprite.animation == &"slide" and player.sprite.is_playing(), "animação de escorregão toca após pouso")
	frames = 0
	while player.is_sliding and frames < 180:
		await get_tree().physics_frame
		frames += 1
	_check(not player.is_sliding and not player.standing_shape.disabled, "escorregão após pouso termina e restaura a hitbox")

	# Dash aéreo repetido respeita o teto de velocidade (evita tunneling/exploit).
	player.jump()
	await get_tree().physics_frame
	for i in 12:
		player.slide()
	_check(
		player.velocity.y <= Player.MAX_FALL_SPEED + 0.001,
		"dash aéreo repetido respeita o teto de velocidade (%.0f px/s)" % player.velocity.y
	)
	_check(player.velocity.y >= Player.FAST_FALL_MIN, "dash aéreo continua acelerando a queda dentro do limite")
	frames = 0
	while not player.is_grounded and frames < 240:
		await get_tree().physics_frame
		frames += 1
	_check(player.is_grounded, "pousa após dash com velocidade limitada")
	frames = 0
	while player.is_sliding and frames < 180:
		await get_tree().physics_frame
		frames += 1

	# Mudar a linha do chão no ar preserva a altura em relação ao chão.
	player.jump()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var height_before: float = player.ground_y - player.position.y
	player.set_ground_y(702.0)
	_check(
		is_equal_approx(player.ground_y - player.position.y, height_before),
		"mudar a linha do chão no ar preserva a altura do jogador"
	)
	player.set_ground_y(602.0)
	frames = 0
	while not player.is_grounded and frames < 240:
		await get_tree().physics_frame
		frames += 1
	frames = 0
	while player.is_sliding and frames < 180:
		await get_tree().physics_frame
		frames += 1
	_check(player.is_grounded and absf(player.position.y - 602.0) < 0.01, "pousa no chão após redimensionamento")

	player.freeze()
	_check(not player.controls_enabled, "freeze desativa controles")
	_check(not player.jump(), "não pula congelado")
	_check(not player.slide(), "não escorrega congelado")

	world.queue_free()
	await get_tree().process_frame


func _test_obstacles() -> void:
	print("Obstáculos")
	var world := Node2D.new()
	add_child(world)
	var obstacle_scene: PackedScene = preload("res://scenes/prefabs/obstacle.tscn")
	var boxes := {}

	for type_id in ObstacleTypes.ALL_TYPES:
		var obstacle: Obstacle = obstacle_scene.instantiate()
		world.add_child(obstacle)
		obstacle.setup(type_id, 602.0, 900.0, 100.0)
		var shape := obstacle.collision.shape as RectangleShape2D
		_check(shape != null and shape.size.x > 0.0 and shape.size.y > 0.0, "%s tem hitbox" % type_id)
		_check(absf(obstacle.position.y - 602.0) < 0.01, "%s fica apoiado no chão" % type_id)
		var has_visual: bool = obstacle.sprite.visible != obstacle.animated_sprite.visible
		_check(has_visual, "%s tem exatamente um visual ativo" % type_id)
		var hit_rects := obstacle.get_hit_rects()
		var expected_rects := 2 if type_id == ObstacleTypes.HANGING else 1
		_check(hit_rects.size() == expected_rects, "%s expõe %d hitbox(es) para quase colisão" % [type_id, expected_rects])
		_check(
			hit_rects[0].size.is_equal_approx(shape.size),
			"%s retângulo de colisão corresponde à hitbox" % type_id
		)
		boxes[type_id] = {
			"size": shape.size,
			"center": obstacle.collision.position,
		}
		var rope: CollisionShape2D = obstacle.rope_collision
		if type_id == ObstacleTypes.HANGING:
			var rope_shape := rope.shape as RectangleShape2D
			_check(not rope.disabled and rope_shape != null, "corda do soldado pendurado tem colisão ativa")
			boxes[type_id]["rope_size"] = rope_shape.size if rope_shape != null else Vector2.ZERO
			boxes[type_id]["rope_center"] = rope.position
		else:
			_check(rope.disabled, "%s não tem colisão de corda ativa" % type_id)
		if type_id == ObstacleTypes.HANGING or (type_id == ObstacleTypes.TANK_DRIVE or type_id == ObstacleTypes.TANK_WAVE):
			_check(obstacle.animated_sprite.visible and obstacle.animated_sprite.is_playing(), "%s usa animação" % type_id)
		obstacle.free()

	# Geometria de colisão: escorregar passa sob o soldado pendurado e ficar em
	# pé colide; o pulo tem altura para passar por cima dos tanques.
	var standing_top: float = -86.0
	var sliding_top: float = -38.0
	var hanging: Dictionary = boxes[ObstacleTypes.HANGING]
	var hanging_bottom: float = hanging.center.y + hanging.size.y / 2.0
	var hanging_top: float = hanging.center.y - hanging.size.y / 2.0
	_check(hanging_bottom < sliding_top, "soldado pendurado não atinge o jogador escorregando")
	_check(hanging_bottom > standing_top, "soldado pendurado atinge o jogador em pé")
	_check(hanging_top > -300.0, "soldado pendurado está na altura esperada")

	# A corda do soldado pendurado também é sólida: vem de cima da tela,
	# conecta com o soldado, não atrapalha o escorregão e impede pular por cima.
	var hanging_rope_size: Vector2 = hanging["rope_size"]
	var hanging_rope_center: Vector2 = hanging["rope_center"]
	var rope_top: float = hanging_rope_center.y - hanging_rope_size.y / 2.0
	var rope_bottom: float = hanging_rope_center.y + hanging_rope_size.y / 2.0
	_check(rope_top < -602.0, "corda do soldado pendurado vem de cima da tela")
	_check(rope_bottom > hanging_top and rope_top < hanging_bottom, "corda e soldado formam uma barreira contínua")
	_check(rope_bottom < sliding_top, "corda não atinge o jogador escorregando")
	_check(rope_bottom > -_measured_jump_apex, "corda impede pular por cima do soldado pendurado")
	_check(hanging_rope_size.x >= 30.0, "hitbox da corda cobre a oscilação da animação")

	for tank_type in [ObstacleTypes.TANK_DRIVE, ObstacleTypes.TANK_WAVE]:
		var tank: Dictionary = boxes[tank_type]
		var tank_top: float = tank.center.y - tank.size.y / 2.0
		_check(_measured_jump_apex > absf(tank_top) + 20.0, "pulo passa por cima de %s (topo %.0f px)" % [tank_type, absf(tank_top)])

	# Teste funcional: encostar apenas na corda (acima do soldado) derruba.
	var rope_player: Player = preload("res://scenes/prefabs/player.tscn").instantiate()
	world.add_child(rope_player)
	rope_player.position = Vector2(205.0, 602.0)
	rope_player.set_ground_y(602.0)
	await get_tree().physics_frame
	rope_player.freeze()
	rope_player.position = Vector2(205.0, 602.0 - 200.0)
	var rope_obstacle: Obstacle = obstacle_scene.instantiate()
	world.add_child(rope_obstacle)
	var rope_hits := [0]
	rope_obstacle.player_hit.connect(func() -> void: rope_hits[0] += 1)
	rope_obstacle.setup(ObstacleTypes.HANGING, 602.0, 205.0, 0.0)
	for i in 4:
		await get_tree().physics_frame
	_check(rope_hits[0] == 1, "colisão apenas com a corda derruba o jogador")
	rope_obstacle.queue_free()
	rope_player.queue_free()

	world.queue_free()
	await get_tree().process_frame


func _test_background() -> void:
	print("Cenário")
	var background: ScrollingBackground = preload("res://scenes/prefabs/scrolling_background.tscn").instantiate()
	add_child(background)
	await get_tree().process_frame

	_check(background._layers.size() == 6, "cenário tem 6 camadas")
	var foreground_factor := 0.0
	var gameplay_factor := 0.0
	for layer in background._layers:
		if layer.name == "foreground":
			foreground_factor = layer.factor
		elif layer.name == "ground":
			gameplay_factor = layer.factor
	_check(foreground_factor > gameplay_factor, "árvores do primeiro plano se movem mais rápido que os obstáculos")
	_check(
		foreground_factor - gameplay_factor >= 0.8,
		"diferença de velocidade do primeiro plano evita cobrir inimigos (%.2f)" % foreground_factor
	)
	var previous_max_z := -100000
	for layer in background._layers:
		_check(layer.sprites.size() >= 2, "camada %s tem cópias para cobrir a tela" % layer.name)
		var min_z := 100000
		var max_z := -100000
		for sprite in layer.sprites:
			min_z = mini(min_z, sprite.z_index)
			max_z = maxi(max_z, sprite.z_index)
		_check(min_z > previous_max_z, "camada %s não é sobreposta pelas camadas de trás" % layer.name)
		previous_max_z = max_z

	# Com o cenário rolado, as cópias continuam respeitando a ordem das camadas.
	background.scroll_speed = 600.0
	background._process(2.5)
	previous_max_z = -100000
	var order_ok := true
	for layer in background._layers:
		var min_z := 100000
		var max_z := -100000
		for sprite in layer.sprites:
			min_z = mini(min_z, sprite.z_index)
			max_z = maxi(max_z, sprite.z_index)
		if min_z <= previous_max_z:
			order_ok = false
		previous_max_z = max_z
	_check(order_ok, "ordem das camadas permanece após rolar o cenário")

	background.queue_free()
	await get_tree().process_frame


func _test_fx() -> void:
	print("ScreenShake")
	var shake := ScreenShake.new()
	add_child(shake)
	await get_tree().process_frame
	_check(
		shake.anchor_mode == Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT,
		"câmera de tremor ancorada no canto superior esquerdo"
	)
	_check(not shake.is_shaking(), "começa sem tremor")
	shake.shake(10.0, 0.2)
	_check(shake.is_shaking(), "shake ativa o tremor")
	shake._process(0.1)
	_check(shake.offset.length() > 0.0, "tremor desloca a câmera")
	shake._process(0.2)
	_check(not shake.is_shaking() and shake.offset == Vector2.ZERO, "tremor decai e zera o deslocamento")
	shake.queue_free()
	await get_tree().process_frame

	print("PlayerFx")
	var fx_player: Player = preload("res://scenes/prefabs/player.tscn").instantiate()
	add_child(fx_player)
	fx_player.position = Vector2(205.0, 602.0)
	fx_player.set_ground_y(602.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fx: Node = fx_player.get_node("Fx")
	_check(
		fx.get("_burst_dust") != null and fx.get("_run_dust") != null,
		"poeira de rajada e trilha de corrida criadas"
	)
	fx._process(0.016)
	_check(fx.get("_run_dust").emitting, "trilha de corrida emite enquanto corre no chão")
	fx_player.jump()
	_check(fx.get("_burst_dust").emitting, "pulo dispara rajada de poeira")
	fx_player.queue_free()
	await get_tree().process_frame


func _test_spawner() -> void:
	print("ObstacleSpawner")
	var root := Node2D.new()
	add_child(root)
	var spawner: ObstacleSpawner = preload("res://scripts/game/obstacle_spawner.gd").new()
	spawner.obstacle_scene = preload("res://scenes/prefabs/obstacle.tscn")
	add_child(spawner)
	spawner.set_physics_process(false)
	spawner.start(root, 602.0, 1280.0)
	spawner.seed_rng(4242)

	_check(spawner.enabled, "gerador ativo após start")
	_check(is_equal_approx(spawner.current_speed, spawner.BASE_SPEED), "velocidade inicial correta")
	_check(spawner.get_score() == 0, "pontuação inicial zero")

	for i in 70:
		spawner._physics_process(0.1)

	_check(spawner.elapsed > 6.9 and spawner.elapsed < 7.1, "tempo acumulado")
	_check(spawner.distance > 0.0, "distância acumulada")
	var distance_score := int(spawner.distance * spawner.POINTS_PER_PIXEL)
	_check(spawner.get_score() == distance_score, "pontuação proporcional à distância")
	spawner.add_bonus_points(25)
	_check(spawner.get_score() == distance_score + 25, "bônus (quase colisão) soma à pontuação")
	spawner.add_bonus_points(-10)
	spawner.add_bonus_points(0)
	_check(spawner.get_bonus_score() == 25, "bônus não positivo é ignorado")
	spawner.bonus_score = 0
	_check(spawner.current_speed > spawner.BASE_SPEED, "velocidade aumenta com o tempo")
	_check(spawner.current_speed <= spawner.FIRST_RAMP_END_SPEED + 0.01, "velocidade respeita a primeira rampa")

	var obstacles := root.get_children()
	_check(obstacles.size() >= 3, "obstáculos foram gerados (%d)" % obstacles.size())
	if obstacles.size() >= 2:
		_check(obstacles[0] is Obstacle and obstacles[0].type_id == ObstacleTypes.ROCK_A, "primeiro obstáculo é rock_a")
		_check(obstacles[1] is Obstacle and obstacles[1].type_id == ObstacleTypes.ROCK_B, "segundo obstáculo é rock_b")
	for obstacle in obstacles:
		if obstacle is Obstacle:
			_check(absf(obstacle.position.y - 602.0) < 0.01, "obstáculo gerado na linha do chão")
			_check(is_equal_approx(obstacle.move_speed, spawner.current_speed), "obstáculo acompanha a velocidade atual")
			break

	# Tipos bloqueados por pontuação não devem aparecer.
	while spawner.get_spawn_count() < 10:
		spawner._spawn_obstacle()
	spawner.distance = 0.0
	var early_types := {}
	for i in 60:
		early_types[spawner._pick_type()] = true
	_check(early_types.has(ObstacleTypes.ROCK_A) and early_types.has(ObstacleTypes.ROCK_B), "tipos iniciais disponíveis")
	_check(not early_types.has(ObstacleTypes.SHOOTER) and not early_types.has(ObstacleTypes.HANGING) and not early_types.has(ObstacleTypes.TANK_DRIVE), "tipos avançados bloqueados no início")

	# Com pontuação alta, todos os tipos podem aparecer.
	var unlock_score := maxi(
		maxi(spawner.UNLOCK_SHOOTER, spawner.UNLOCK_HANGING),
		maxi(spawner.UNLOCK_TANK, spawner.UNLOCK_TANK_WAVE)
	)
	spawner.distance = unlock_score * 20.0 + 20.0
	var all_types := {}
	for i in 300:
		all_types[spawner._pick_type()] = true
	for type_id in ObstacleTypes.ALL_TYPES:
		_check(all_types.has(type_id), "tipo %s liberado com pontuação alta" % type_id)

	# Fim da primeira rampa: a velocidade chega a 1200 px/s e continua subindo
	# devagar até 1 min 30 s; os intervalos ficam no patamar da primeira fase.
	spawner.elapsed = spawner.SPEED_RAMP_DURATION
	spawner._physics_process(0.0)
	_check(is_equal_approx(spawner.current_speed, spawner.FIRST_RAMP_END_SPEED), "primeira rampa termina em %.0f px/s" % spawner.FIRST_RAMP_END_SPEED)
	spawner.elapsed = spawner.SPEED_RAMP_DURATION + 6.0
	spawner._physics_process(0.1)
	_check(
		spawner.current_speed > spawner.FIRST_RAMP_END_SPEED
		and is_equal_approx(
			spawner.current_speed,
			spawner.FIRST_RAMP_END_SPEED + (spawner.elapsed - spawner.SPEED_RAMP_DURATION) * spawner.MID_SPEED_ACCELERATION
		),
		"velocidade continua subindo após a primeira rampa (%.0f px/s aos %.0f s)" % [spawner.current_speed, spawner.elapsed]
	)
	spawner.elapsed = spawner.RAMP_DURATION
	spawner._physics_process(0.0)
	var late_min := 1000.0
	var late_max := 0.0
	var late_sum := 0.0
	for i in 200:
		var interval := spawner._next_interval()
		late_min = minf(late_min, interval)
		late_max = maxf(late_max, interval)
		late_sum += interval
	var early_avg := (spawner.GAP_MIN_START + spawner.GAP_MAX_START) / 2.0
	var late_avg := late_sum / 200.0
	_check(late_min >= spawner.GAP_MIN_END - 0.001 and late_max <= spawner.GAP_MAX_END + 0.001, "intervalos finais dentro da faixa")
	_check(late_avg < early_avg * 0.7, "intervalo médio no fim é bem menor que no início (%.2f s vs %.2f s)" % [late_avg, early_avg])
	_check(spawner.GAP_MIN_END >= 0.85, "intervalo mínimo final ainda permite pulo completo")

	# Prorrogação (depois de 1 min 30 s): velocidade volta a subir mais rápido,
	# intervalos ficam mais curtos e podem surgir extras e sequências na onda.
	var speed_at_overtime: float = spawner.FIRST_RAMP_END_SPEED + (spawner.OVERTIME_START - spawner.SPEED_RAMP_DURATION) * spawner.MID_SPEED_ACCELERATION
	spawner.elapsed = spawner.OVERTIME_START - 0.1
	_check(
		is_zero_approx(spawner.get_companion_chance()) and is_zero_approx(spawner.get_sequence_chance()),
		"sem duplos nem sequências antes de 1:30"
	)
	spawner._physics_process(0.1)
	_check(is_equal_approx(spawner.current_speed, speed_at_overtime), "velocidade aos 1:30 é contínua (%.0f px/s)" % speed_at_overtime)
	_check(is_equal_approx(spawner.OVERTIME_START, 90.0), "prorrogação começa em 1 min 30 s")

	spawner.elapsed = spawner.OVERTIME_START + 60.0
	spawner._physics_process(0.0)
	_check(
		is_equal_approx(spawner.current_speed, speed_at_overtime + 60.0 * spawner.OVERTIME_SPEED_ACCELERATION),
		"aceleração de 4 px/s² aplicada entre 1:30 e 3 min (%.0f px/s aos 2:30)" % spawner.current_speed
	)

	var speed_at_late: float = speed_at_overtime + (spawner.LATE_SPEED_START - spawner.OVERTIME_START) * spawner.OVERTIME_SPEED_ACCELERATION
	spawner.elapsed = spawner.LATE_SPEED_START
	spawner._physics_process(0.0)
	_check(
		is_equal_approx(spawner.current_speed, speed_at_late) and is_equal_approx(speed_at_late, 1596.0),
		"velocidade aos 3 min é contínua (%.0f px/s)" % spawner.current_speed
	)
	spawner.elapsed = spawner.LATE_SPEED_START + 60.0
	spawner._physics_process(0.0)
	_check(
		is_equal_approx(spawner.current_speed, speed_at_late + 60.0 * spawner.LATE_SPEED_ACCELERATION),
		"aceleração sobe para %.0f px/s² a partir de 3 min (%.0f px/s aos 4 min)" % [spawner.LATE_SPEED_ACCELERATION, spawner.current_speed]
	)
	_check(
		is_equal_approx(spawner.LATE_SPEED_ACCELERATION, 5.0) and spawner.LATE_SPEED_ACCELERATION > spawner.OVERTIME_SPEED_ACCELERATION,
		"aceleração após 3 min é maior que a de 1:30"
	)

	spawner.elapsed = 300.0
	spawner._physics_process(0.0)
	var speed_at_5min := spawner.current_speed
	spawner.elapsed = 600.0
	spawner._physics_process(0.0)
	var speed_at_10min := spawner.current_speed
	spawner.elapsed = 3600.0
	spawner._physics_process(0.0)
	var speed_at_1h := spawner.current_speed
	_check(
		speed_at_5min < speed_at_10min and speed_at_10min < speed_at_1h,
		"velocidade cresce sem teto (5 min %.0f, 10 min %.0f, 1 h %.0f px/s)" % [speed_at_5min, speed_at_10min, speed_at_1h]
	)
	_check(
		is_equal_approx(speed_at_1h, speed_at_late + (3600.0 - spawner.LATE_SPEED_START) * spawner.LATE_SPEED_ACCELERATION),
		"crescimento linear a 5 px/s² continua após horas de jogo"
	)
	spawner.elapsed = 100000.0
	spawner._physics_process(0.0)
	_check(
		spawner.current_speed > speed_at_1h * 20.0,
		"velocidade não possui limite superior (%.0f px/s após ~27 h)" % spawner.current_speed
	)

	var overtime_min := 1000.0
	var overtime_max := 0.0
	var overtime_sum := 0.0
	for i in 300:
		var interval := spawner._next_interval()
		overtime_min = minf(overtime_min, interval)
		overtime_max = maxf(overtime_max, interval)
		overtime_sum += interval
	var overtime_avg := overtime_sum / 300.0
	_check(
		overtime_min >= spawner.OVERTIME_GAP_MIN - 0.001 and overtime_max <= spawner.OVERTIME_GAP_MAX + 0.001,
		"intervalos da prorrogação dentro da faixa final (%.2f–%.2f s)" % [spawner.OVERTIME_GAP_MIN, spawner.OVERTIME_GAP_MAX]
	)
	_check(overtime_avg < late_avg * 0.85, "intervalo médio da prorrogação é menor que o do patamar anterior (%.2f s vs %.2f s)" % [overtime_avg, late_avg])
	_check(spawner.OVERTIME_GAP_MIN < 0.7, "prorrogação encurta ainda mais os intervalos (%.2f–%.2f s)" % [spawner.OVERTIME_GAP_MIN, spawner.OVERTIME_GAP_MAX])
	_check(spawner.OVERTIME_GAP_MIN >= 0.55, "intervalo mínimo da prorrogação continua possível com dash-cancel")
	_check(spawner.SEQUENCE_GAP_MIN >= 0.55, "sequências de reação continuam possíveis com dash-cancel")
	_check(
		spawner.COMPANION_GAP_MIN > 0.8 and spawner.COMPANION_GAP_MIN < spawner.COMPANION_GAP_MAX,
		"obstáculo duplo espaçado exige pulo + dash-cancel + pulo (%.2f–%.2f s)" % [spawner.COMPANION_GAP_MIN, spawner.COMPANION_GAP_MAX]
	)

	# Modificadores especiais: 50% em 1:30, 75% em 3 min, 100% em 5 min.
	spawner.elapsed = spawner.OVERTIME_START
	_check(
		is_equal_approx(spawner.get_companion_chance(), 0.5) and is_equal_approx(spawner.get_sequence_chance(), 0.5),
		"duplos e sequências começam em 1:30 com 50% de chance"
	)
	spawner.elapsed = 135.0
	_check(
		is_equal_approx(spawner.get_companion_chance(), 0.625) and is_equal_approx(spawner.get_sequence_chance(), 0.625),
		"chance cresce linearmente entre 1:30 e 3 min (62,5% em 2:15)"
	)
	spawner.elapsed = 180.0
	_check(
		is_equal_approx(spawner.get_companion_chance(), 0.75) and is_equal_approx(spawner.get_sequence_chance(), 0.75),
		"duplos e sequências têm 75% de chance aos 3 min"
	)
	spawner.elapsed = 240.0
	_check(
		is_equal_approx(spawner.get_companion_chance(), 0.875) and is_equal_approx(spawner.get_sequence_chance(), 0.875),
		"chance cresce linearmente entre 3 e 5 min (87,5% aos 4 min)"
	)
	spawner.elapsed = 300.0
	_check(
		is_equal_approx(spawner.get_companion_chance(), 1.0) and is_equal_approx(spawner.get_sequence_chance(), 1.0),
		"duplos e sequências têm 100% de chance aos 5 min"
	)
	spawner.elapsed = 600.0
	_check(
		is_equal_approx(spawner.get_companion_chance(), 1.0) and is_equal_approx(spawner.get_sequence_chance(), 1.0),
		"chance permanece em 100% depois dos 5 min"
	)

	# Antes da prorrogação, cada onda gera exatamente um obstáculo.
	var early_root := Node2D.new()
	add_child(early_root)
	var early_spawner: ObstacleSpawner = preload("res://scripts/game/obstacle_spawner.gd").new()
	early_spawner.obstacle_scene = preload("res://scenes/prefabs/obstacle.tscn")
	add_child(early_spawner)
	early_spawner.set_physics_process(false)
	early_spawner.start(early_root, 602.0, 1280.0)
	early_spawner.seed_rng(1234)
	early_spawner.elapsed = 60.0
	early_spawner.current_speed = early_spawner._speed_at(early_spawner.elapsed)
	for i in 40:
		early_spawner._spawn_obstacle()
	_check(early_root.get_child_count() == 40, "antes de 1:30 cada onda gera um único obstáculo")
	early_spawner.queue_free()
	early_root.queue_free()

	# Na prorrogação, cada onda pode ter: principal + obstáculo duplo no chão
	# (rocha/atirador espaçado) OU sequência de reação do lado oposto
	# (cima ↔ baixo), nunca os dois na mesma onda.
	var overtime_root := Node2D.new()
	add_child(overtime_root)
	var overtime_spawner: ObstacleSpawner = preload("res://scripts/game/obstacle_spawner.gd").new()
	overtime_spawner.obstacle_scene = preload("res://scenes/prefabs/obstacle.tscn")
	add_child(overtime_spawner)
	overtime_spawner.set_physics_process(false)
	overtime_spawner.start(overtime_root, 602.0, 1280.0)
	overtime_spawner.seed_rng(4321)
	overtime_spawner.elapsed = spawner.OVERTIME_START + 600.0
	overtime_spawner.current_speed = overtime_spawner._speed_at(overtime_spawner.elapsed)
	overtime_spawner.distance = 999999.0
	var waves := 60
	var emitted := [0]
	overtime_spawner.obstacle_spawned.connect(func(_obstacle: Obstacle) -> void: emitted[0] += 1)
	var companions := 0
	var sequences := 0
	var composition_ok := true
	var positions_ok := true
	var returned_delay_ok := true
	for i in waves:
		var before := overtime_root.get_child_count()
		var extra_delay := overtime_spawner._spawn_obstacle()
		var after := overtime_root.get_child_count()
		var new_nodes := overtime_root.get_children().slice(before, after)
		if new_nodes.is_empty():
			composition_ok = false
			continue
		var main: Obstacle = new_nodes[0]
		var has_sequence := false
		var has_companion := false
		for j in range(1, new_nodes.size()):
			var extra: Obstacle = new_nodes[j]
			var offset: float = extra.position.x - overtime_spawner._spawn_x
			var gap: float = offset / overtime_spawner.current_speed
			if gap >= overtime_spawner.COMPANION_GAP_MIN - 0.001 and gap <= overtime_spawner.COMPANION_GAP_MAX + 0.001:
				companions += 1
				has_companion = true
				if not ObstacleTypes.COMPANION_TYPES.has(extra.type_id) or main.type_id == ObstacleTypes.HANGING:
					composition_ok = false
			elif gap >= overtime_spawner.SEQUENCE_GAP_MIN - 0.001 and gap <= overtime_spawner.SEQUENCE_GAP_MAX + 0.001:
				has_sequence = true
				sequences += 1
				var expected_type_ok: bool
				if main.type_id == ObstacleTypes.HANGING:
					expected_type_ok = ObstacleTypes.SEQUENCE_GROUND_TYPES.has(extra.type_id)
				else:
					expected_type_ok = extra.type_id == ObstacleTypes.HANGING
				if not expected_type_ok:
					composition_ok = false
			else:
				positions_ok = false
		if has_companion and has_sequence:
			composition_ok = false
		if has_companion:
			if extra_delay < overtime_spawner.COMPANION_GAP_MIN - 0.001 or extra_delay > overtime_spawner.COMPANION_GAP_MAX + 0.001:
				returned_delay_ok = false
		elif has_sequence:
			if extra_delay < overtime_spawner.SEQUENCE_GAP_MIN - 0.001 or extra_delay > overtime_spawner.SEQUENCE_GAP_MAX + 0.001:
				returned_delay_ok = false
		elif not is_zero_approx(extra_delay):
			returned_delay_ok = false
		for node in new_nodes:
			if node is Obstacle and absf(node.position.y - 602.0) > 0.01:
				positions_ok = false
	var spawned_count := overtime_root.get_child_count()
	_check(spawned_count > waves, "prorrogação aumenta o número de obstáculos por onda (%d em %d ondas)" % [spawned_count, waves])
	_check(emitted[0] == spawned_count, "sinal emitido para todos os obstáculos da onda")
	_check(companions > 0 and sequences > 0, "ondas têm duplos no chão (%d) e sequências de reação (%d)" % [companions, sequences])
	_check(composition_ok, "duplos usam rochas/atirador e sequências alternam cima ↔ baixo, sem misturar os dois na mesma onda")
	_check(positions_ok, "obstáculos extras ficam alinhados ao chão e nas distâncias corretas")
	_check(returned_delay_ok, "atraso retornado corresponde ao fim da onda")
	overtime_spawner.queue_free()
	overtime_root.queue_free()

	# Cadência real de geração: em 30 s de prorrogação cheia saem bem mais
	# obstáculos do que no patamar anterior aos 1 min 30 s.
	var pre_root := Node2D.new()
	add_child(pre_root)
	# Ritmo logo ao entrar na prorrogação (1:30): intervalos já mais curtos e
	# inimigos suficientes para manter 2–3 na tela ao mesmo tempo.
	spawner.elapsed = spawner.OVERTIME_START + 0.01
	var start_min := 1000.0
	var start_max := 0.0
	var start_sum := 0.0
	for i in 300:
		var start_interval := spawner._next_interval()
		start_min = minf(start_min, start_interval)
		start_max = maxf(start_max, start_interval)
		start_sum += start_interval
	var start_avg := start_sum / 300.0
	_check(
		start_min >= spawner.OVERTIME_GAP_START_MIN - 0.001
		and start_max <= spawner.OVERTIME_GAP_START_MAX + 0.001,
		"intervalos logo após 1:30 na faixa inicial da prorrogação (%.2f–%.2f s)" % [spawner.OVERTIME_GAP_START_MIN, spawner.OVERTIME_GAP_START_MAX]
	)
	_check(
		start_avg < spawner.GAP_MIN_END,
		"intervalo médio já cai ao entrar na prorrogação (%.2f s)" % start_avg
	)
	var visible_time: float = (GameConfig.VIEW_WIDTH + spawner.SPAWN_MARGIN - Obstacle.DESPAWN_X) / speed_at_overtime
	var avg_enemies_on_screen: float = visible_time / start_avg * (1.0 + spawner.SPECIAL_CHANCE_START)
	_check(
		avg_enemies_on_screen >= 2.0 and avg_enemies_on_screen <= 3.5,
		"após 1:30 há em média 2–3 inimigos na tela (%.1f)" % avg_enemies_on_screen
	)
	spawner.elapsed = spawner.OVERTIME_START + spawner.OVERTIME_GAP_RAMP
	var ramp_min := 1000.0
	var ramp_max := 0.0
	for i in 200:
		var ramp_interval := spawner._next_interval()
		ramp_min = minf(ramp_min, ramp_interval)
		ramp_max = maxf(ramp_max, ramp_interval)
	_check(
		ramp_min >= spawner.OVERTIME_GAP_MIN - 0.001 and ramp_max <= spawner.OVERTIME_GAP_MAX + 0.001,
		"rampa da prorrogação atinge a faixa final em 2 min"
	)

	var pre_spawner: ObstacleSpawner = preload("res://scripts/game/obstacle_spawner.gd").new()
	pre_spawner.obstacle_scene = preload("res://scenes/prefabs/obstacle.tscn")
	add_child(pre_spawner)
	pre_spawner.set_physics_process(false)
	pre_spawner.start(pre_root, 602.0, 1280.0)
	pre_spawner.seed_rng(777)
	pre_spawner.elapsed = 40.0
	pre_spawner.distance = 999999.0
	for i in 300:
		pre_spawner._physics_process(0.1)
	var pre_count := pre_root.get_child_count()

	var late_root := Node2D.new()
	add_child(late_root)
	var late_spawner: ObstacleSpawner = preload("res://scripts/game/obstacle_spawner.gd").new()
	late_spawner.obstacle_scene = preload("res://scenes/prefabs/obstacle.tscn")
	add_child(late_spawner)
	late_spawner.set_physics_process(false)
	late_spawner.start(late_root, 602.0, 1280.0)
	late_spawner.seed_rng(777)
	late_spawner.elapsed = spawner.OVERTIME_START + 600.0
	late_spawner.distance = 999999.0
	for i in 300:
		late_spawner._physics_process(0.1)
	var late_count := late_root.get_child_count()
	_check(pre_count > 0 and late_count >= pre_count * 1.5, "prorrogação gera bem mais obstáculos em 30 s (%d contra %d antes de 1:30)" % [late_count, pre_count])
	pre_spawner.queue_free()
	pre_root.queue_free()
	late_spawner.queue_free()
	late_root.queue_free()

	var stop_coin: Coin = preload("res://scenes/prefabs/coin.tscn").instantiate()
	root.add_child(stop_coin)
	stop_coin.setup(100.0, 500.0, 400.0)
	var stop_powerup: PowerUp = preload("res://scenes/prefabs/power_up.tscn").instantiate()
	root.add_child(stop_powerup)
	stop_powerup.setup(PowerUp.Kind.SHIELD, 120.0, 450.0, 400.0)

	spawner.stop()
	_check(not spawner.enabled, "stop desativa o gerador")
	var all_stopped := true
	var all_paused := true
	var collectibles_covered := 0
	for child in root.get_children():
		if child is Obstacle or child is Coin or child is PowerUp:
			if child is Coin or child is PowerUp:
				collectibles_covered += 1
			if not is_zero_approx(child.move_speed):
				all_stopped = false
			if child.is_physics_processing():
				all_paused = false
	_check(collectibles_covered == 2, "moeda e power-up presentes no teste de stop")
	_check(all_stopped, "stop imobiliza obstáculos e coletáveis existentes")
	_check(all_paused, "stop pausa o processamento dos obstáculos e coletáveis")
	_check(not stop_coin.is_processing() and not stop_powerup.is_processing(), "stop pausa o giro/balanço dos coletáveis")

	spawner.queue_free()
	root.queue_free()
	await get_tree().process_frame


func _test_coin_patterns() -> void:
	print("Padrões de moedas")
	var root := Node2D.new()
	add_child(root)
	var spawner: ObstacleSpawner = preload("res://scripts/game/obstacle_spawner.gd").new()
	spawner.coin_scene = preload("res://scenes/prefabs/coin.tscn")
	spawner.obstacles_root = root
	spawner._ground_y = 602.0
	spawner._spawn_x = 1440.0
	add_child(spawner)
	spawner.set_physics_process(false)

	_check(spawner.COIN_LINE_HEIGHT <= 53.0, "moedas sob o pendurado ficam ao alcance do escorregão")
	spawner.current_speed = 420.0
	var low_end := spawner._arc_coin_height(-124.0)
	var low_peak := spawner._arc_coin_height(0.0)
	spawner.current_speed = 1236.0
	var high_end := spawner._arc_coin_height(-124.0)
	var high_peak := spawner._arc_coin_height(0.0)
	_check(low_peak > low_end + 50.0, "em baixa velocidade o arco é bem curvado (%.0f → %.0f)" % [low_end, low_peak])
	_check(high_end > low_end + 50.0, "em alta velocidade os extremos sobem para acompanhar o pulo (%.0f vs %.0f)" % [high_end, low_end])
	_check(
		is_equal_approx(low_peak, high_peak) and is_equal_approx(spawner._arc_coin_height(124.0), high_end),
		"arco de moedas é simétrico e tem ápice fixo"
	)

	# Padrão do soldado pendurado: centrado no obstáculo e na linha baixa.
	spawner.current_speed = 800.0
	for attempt in 30:
		spawner.seed_rng(attempt + 1)
		spawner._maybe_spawn_coin_pattern(ObstacleTypes.HANGING)
		if root.get_child_count() > 0:
			break
	var hanging_coins := root.get_children()
	var hanging_avg_x := 0.0
	var hanging_all_low := hanging_coins.size() == spawner.COIN_PATTERN_COUNT
	for child in hanging_coins:
		if child is Coin:
			hanging_avg_x += child.position.x
			if not is_equal_approx(child.position.y, spawner._ground_y - spawner.COIN_LINE_HEIGHT):
				hanging_all_low = false
	_check(hanging_coins.size() == spawner.COIN_PATTERN_COUNT, "padrão do pendurado cria 5 moedas")
	_check(
		is_equal_approx(hanging_avg_x / float(spawner.COIN_PATTERN_COUNT), spawner._spawn_x) and hanging_all_low,
		"moedas do pendurado ficam centradas e na linha baixa"
	)
	for child in hanging_coins:
		child.queue_free()
	await get_tree().process_frame

	# Padrão de obstáculo do chão: arco centrado no obstáculo, simétrico.
	for attempt in 30:
		spawner.seed_rng(attempt + 1)
		spawner.current_speed = 800.0
		spawner._maybe_spawn_coin_pattern(ObstacleTypes.ROCK_A)
		if root.get_child_count() > 0:
			break
	var arc_coins := root.get_children()
	var arc_ok := arc_coins.size() == spawner.COIN_PATTERN_COUNT
	if arc_ok:
		for i in spawner.COIN_PATTERN_COUNT:
			var arc_dx := (float(i) - float(spawner.COIN_PATTERN_COUNT - 1) / 2.0) * spawner.COIN_SPACING
			var arc_coin := arc_coins[i] as Coin
			if arc_coin == null \
					or not is_equal_approx(arc_coin.position.x, spawner._spawn_x + arc_dx) \
					or not is_equal_approx(arc_coin.position.y, spawner._ground_y - spawner._arc_coin_height(arc_dx)):
				arc_ok = false
	_check(arc_ok, "arco de moedas fica centrado no obstáculo com alturas do pulo")
	for child in arc_coins:
		child.queue_free()
	await get_tree().process_frame

	# Moedas neutras: linha reta no chão, no meio do intervalo entre ondas.
	spawner.current_speed = 800.0
	for attempt in 30:
		spawner.seed_rng(attempt + 1)
		spawner._maybe_spawn_neutral_coins(0.5, 1.0)
		if root.get_child_count() > 0:
			break
	var neutral_nodes := root.get_children()
	var neutral_ok := neutral_nodes.size() == spawner.NEUTRAL_COIN_COUNT
	var neutral_avg_x := 0.0
	if neutral_ok:
		for child in neutral_nodes:
			if child is Coin:
				neutral_avg_x += child.position.x
				if not is_equal_approx(child.position.y, spawner._ground_y - spawner.NEUTRAL_COIN_HEIGHT):
					neutral_ok = false
			else:
				neutral_ok = false
		var expected_center_x := spawner._spawn_x + (0.5 + 1.0 * 0.5) * spawner.current_speed
		neutral_ok = neutral_ok and is_equal_approx(neutral_avg_x / float(spawner.NEUTRAL_COIN_COUNT), expected_center_x)
	_check(neutral_ok, "moedas neutras nascem no meio do intervalo entre ondas")
	for child in neutral_nodes:
		child.queue_free()
	await get_tree().process_frame

	# Coleta real com física: pulo pega as 5 do arco em baixa e alta velocidade.
	var world := Node2D.new()
	add_child(world)
	var player: Player = preload("res://scenes/prefabs/player.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2(205.0, 602.0)
	player.set_ground_y(602.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	spawner.obstacles_root = world
	for speed_value in [420.0, 1236.0]:
		var speed: float = speed_value
		player.reset_state()
		player.position = Vector2(205.0, 602.0)
		spawner.current_speed = speed
		var jump_frames := 25
		var center_x := player.position.x + speed * (float(jump_frames) / 60.0)
		var jumped_collected := [0]
		for i in spawner.COIN_PATTERN_COUNT:
			var dx := (float(i) - float(spawner.COIN_PATTERN_COUNT - 1) / 2.0) * spawner.COIN_SPACING
			var coin: Coin = spawner._create_coin(center_x + dx, 602.0 - spawner._arc_coin_height(dx))
			coin.collected.connect(func() -> void: jumped_collected[0] += 1)
		player.jump()
		for frame in 70:
			await get_tree().physics_frame
		_check(jumped_collected[0] == spawner.COIN_PATTERN_COUNT, "pulo coleta as 5 moedas do arco a %.0f px/s" % speed)
		await get_tree().process_frame

	# Rasteira pega as 5 moedas sob o pendurado.
	player.reset_state()
	player.position = Vector2(205.0, 602.0)
	var slide_speed := 800.0
	spawner.current_speed = slide_speed
	var slide_center_x := player.position.x + slide_speed * (20.0 / 60.0)
	var slid_collected := [0]
	for i in spawner.COIN_PATTERN_COUNT:
		var slide_dx := (float(i) - float(spawner.COIN_PATTERN_COUNT - 1) / 2.0) * spawner.COIN_SPACING
		var slide_coin: Coin = spawner._create_coin(slide_center_x + slide_dx, 602.0 - spawner.COIN_LINE_HEIGHT)
		slide_coin.collected.connect(func() -> void: slid_collected[0] += 1)
	player.slide()
	for frame in 50:
		await get_tree().physics_frame
	_check(slid_collected[0] == spawner.COIN_PATTERN_COUNT, "escorregão coleta as 5 moedas sob o pendurado")
	await get_tree().process_frame

	# Moedas neutras são coletadas correndo (sem pular).
	player.reset_state()
	player.position = Vector2(205.0, 602.0)
	spawner.current_speed = 800.0
	var neutral_collected := [0]
	var neutral_start_x := player.position.x + 120.0
	for i in spawner.NEUTRAL_COIN_COUNT:
		var neutral_coin: Coin = spawner._create_coin(
			neutral_start_x + i * spawner.NEUTRAL_COIN_SPACING,
			602.0 - spawner.NEUTRAL_COIN_HEIGHT
		)
		neutral_coin.collected.connect(func() -> void: neutral_collected[0] += 1)
	for frame in 35:
		await get_tree().physics_frame
	_check(
		neutral_collected[0] == spawner.NEUTRAL_COIN_COUNT,
		"moedas neutras são coletadas correndo (%d/%d)" % [neutral_collected[0], spawner.NEUTRAL_COIN_COUNT]
	)
	spawner.obstacles_root = root
	spawner.queue_free()
	root.queue_free()
	world.queue_free()
	await get_tree().process_frame


func _test_game_integration() -> void:
	print("Integração da cena de jogo")
	var original_path := SaveData.save_path
	var original_score := SaveData.high_score
	var original_hints: Dictionary = SaveData.seen_hints.duplicate()
	_remove_save_files(GAME_SAVE_TEST_PATH)
	SaveData.save_path = GAME_SAVE_TEST_PATH
	SaveData.high_score = 0
	SaveData.seen_hints.clear()

	var game: Node2D = preload("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().physics_frame
	await get_tree().physics_frame

	_check(game.state == 0, "partida começa em PLAYING")
	_check(game.player.is_grounded, "jogador começa no chão")
	_check(is_equal_approx(game.player.position.y, game._ground_y), "jogador alinhado à linha do chão")
	_check(game.background.scroll_speed > 0.0, "cenário em movimento")
	_check(game.hud.score_label.text.contains("000000"), "HUD mostra pontuação inicial")
	_check(AudioManager.get_current_music() == &"run", "música de corrida inicia com a partida")
	_check(not game.pause_menu.visible, "menu de pausa começa oculto")

	# HUD: dicas e avisos de bônus.
	game.hud.show_hint("Dica de teste", 0.05)
	_check(game.hud.hint_label.visible and game.hud.hint_label.text == "Dica de teste", "HUD exibe dica contextual")
	game.hud.show_bonus("+10 QUASE!")
	_check(game.hud.bonus_label.visible and game.hud.bonus_label.text.contains("QUASE"), "HUD exibe aviso de bônus")
	game.hud.hide_bonus()
	_check(not game.hud.bonus_label.visible, "aviso de bônus pode ser escondido")

	# Pausa pelo botão do HUD e retomada.
	game.hud.pause_button.pressed.emit()
	_check(game.state == game.State.PAUSED, "botão de pausa pausa a partida")
	_check(game.pause_menu.visible and get_tree().paused, "painel de pausa exibido e árvore pausada")
	game.resume()
	_check(
		game.state == game.State.PLAYING and not game.pause_menu.visible and not get_tree().paused,
		"retomar fecha o painel e volta a jogar"
	)

	# Sinais e teclado do próprio menu de pausa retomam a partida.
	game.hud.pause_button.pressed.emit()
	game.pause_menu.resume_button.pressed.emit()
	_check(
		game.state == game.State.PLAYING and not get_tree().paused and not game.pause_menu.visible,
		"botão Continuar do menu de pausa retoma a partida"
	)
	game.hud.pause_button.pressed.emit()
	var escape_event := InputEventKey.new()
	escape_event.keycode = KEY_ESCAPE
	escape_event.pressed = true
	game.pause_menu._unhandled_input(escape_event)
	_check(
		game.state == game.State.PLAYING and not get_tree().paused,
		"Esc no menu de pausa retoma a partida"
	)

	# Guarda da auditoria: resume durante a saída (reiniciar/menu em transição)
	# não pode recolocar a partida em PLAYING atrás do fade.
	game.hud.pause_button.pressed.emit()
	game._leaving = true
	game.resume()
	_check(
		game.state == game.State.PAUSED and get_tree().paused and game.pause_menu.visible,
		"resume é ignorado enquanto a saída está em andamento"
	)
	game._leaving = false
	game.resume()
	_check(game.state == game.State.PLAYING and not get_tree().paused, "resume volta a funcionar após a saída ser cancelada")

	# Perda de foco no meio de um toque cancela o gesto e pausa automaticamente.
	game._begin_pointer(Vector2(400.0, 300.0), 3)
	_check(game._swipe.is_active(), "toque é registrado")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not game._swipe.is_active(), "perda de foco limpa o estado do toque")
	_check(game.state == game.State.PAUSED and game.pause_menu.visible, "perda de foco pausa a partida")
	game.resume()
	_check(game.state == game.State.PLAYING and not get_tree().paused, "partida é retomada após pausa automática")

	# Tutorial contextual: primeira dica de pulo aparece uma única vez.
	game.spawner._create_obstacle(ObstacleTypes.ROCK_A, 5000.0)
	_check(game.hud.hint_label.visible and game.hud.hint_label.text.contains("cima"), "primeira dica ensina a pular")
	_check(SaveData.has_seen_hint(SaveData.HINT_JUMP), "dica de pulo marcada como vista")
	_check(game._spawned_count >= 1, "contador de obstáculos vistos atualizado")
	_check(not SaveData.has_seen_hint(SaveData.HINT_SLIDE), "dica de escorregão continua pendente")
	for child in game.obstacles_root.get_children():
		child.queue_free()
	await get_tree().process_frame

	# Bônus de pulo por faixa de folga. A folga considerada é a MENOR durante
	# toda a sobreposição horizontal, mesmo que o jogador já tenha pousado
	# quando o obstáculo termina de passar.
	var obstacle_scene: PackedScene = preload("res://scenes/prefabs/obstacle.tscn")
	var jump_cases := [
		{"altitude": 50.0, "tier": PassBonus.JUMP_BONUS_NEAR, "label": PassBonus.JUMP_LABEL_NEAR, "name": "no limite"},
		{"altitude": 24.0 + 85.0, "tier": PassBonus.JUMP_BONUS_MEDIUM, "label": PassBonus.JUMP_LABEL_MEDIUM, "name": "apertado"},
		{"altitude": 24.0 + 150.0, "tier": PassBonus.JUMP_BONUS_LONG, "label": PassBonus.JUMP_LABEL_LONG, "name": "seguro"},
	]
	for jump_case in jump_cases:
		var jump_rock: Obstacle = obstacle_scene.instantiate()
		game.obstacles_root.add_child(jump_rock)
		jump_rock.setup(ObstacleTypes.ROCK_A, game._ground_y, game.player.position.x + 80.0, 0.0)
		game.player.position.y = game._ground_y - jump_case.altitude
		var jump_bonus_before: int = game.spawner.get_bonus_score()
		game._check_obstacle_passes()
		_check(
			game.spawner.get_bonus_score() == jump_bonus_before,
			"pulo %s ainda não pontua antes da sobreposição" % jump_case.name
		)
		jump_rock.position.x = game.player.position.x
		game._check_obstacle_passes()
		# Pousa antes de o obstáculo terminar de passar; a menor folga registrada
		# durante a sobreposição deve prevalecer (antes o jogo olhava só o fim).
		game.player.position.y = game._ground_y
		jump_rock.position.x = game.player.position.x - 80.0
		game._check_obstacle_passes()
		_check(
			game.spawner.get_bonus_score() == jump_bonus_before + jump_case.tier,
			"pulo %s concede +%d pontos" % [jump_case.name, jump_case.tier]
		)
		_check(jump_rock.is_pass_checked(), "passagem do pulo %s avaliada uma vez" % jump_case.name)
		_check(
			game.hud.bonus_label.visible and game.hud.bonus_label.text.contains(jump_case.label),
			"HUD mostra aviso do pulo %s" % jump_case.name
		)
		game._check_obstacle_passes()
		_check(
			game.spawner.get_bonus_score() == jump_bonus_before + jump_case.tier,
			"pulo %s não pontua duas vezes" % jump_case.name
		)
		jump_rock.queue_free()
	game.player.position.y = game._ground_y

	# Fallback: se a sobreposição não foi amostrada, usa a folga no instante
	# em que o obstáculo já está passando.
	game.player.position.y = game._ground_y - 50.0
	var passed_rock: Obstacle = obstacle_scene.instantiate()
	game.obstacles_root.add_child(passed_rock)
	passed_rock.setup(ObstacleTypes.ROCK_A, game._ground_y, game.player.position.x - 55.0, 0.0)
	var fallback_before: int = game.spawner.get_bonus_score()
	game._check_obstacle_passes()
	_check(
		game.spawner.get_bonus_score() == fallback_before + PassBonus.JUMP_BONUS_NEAR,
		"passagem não amostrada usa a folga no instante da passagem"
	)
	passed_rock.queue_free()
	game.player.position.y = game._ground_y

	# Quase colisão de escorregão sob o soldado pendurado.
	var hanging: Obstacle = obstacle_scene.instantiate()
	game.obstacles_root.add_child(hanging)
	hanging.setup(ObstacleTypes.HANGING, game._ground_y, game.player.position.x + 80.0, 0.0)
	game.player.reset_state()
	game.player.slide()
	var slide_bonus_before: int = game.spawner.get_bonus_score()
	game._check_obstacle_passes()
	hanging.position.x = game.player.position.x
	game._check_obstacle_passes()
	hanging.position.x = game.player.position.x - 80.0
	game._check_obstacle_passes()
	_check(
		game.spawner.get_bonus_score() == slide_bonus_before + PassBonus.SLIDE_NEAR_MISS_BONUS,
		"escorregão raspando concede bônus de quase colisão"
	)
	_check(hanging.is_pass_checked(), "quase colisão de escorregão é contada uma vez por obstáculo")
	_check(
		game.hud.bonus_label.visible and game.hud.bonus_label.text.contains(PassBonus.SLIDE_NEAR_MISS_LABEL),
		"HUD mostra aviso de quase colisão"
	)
	game._check_obstacle_passes()
	_check(
		game.spawner.get_bonus_score() == slide_bonus_before + PassBonus.SLIDE_NEAR_MISS_BONUS,
		"mesmo obstáculo de escorregão não concede bônus duas vezes"
	)
	hanging.queue_free()
	game.player.reset_state()
	game.player.position.y = game._ground_y

	# Tunneling: a 10.000 px/s o atirador salta sobre o jogador em um único
	# passo de física; o retângulo varrido precisa contar a colisão uma vez.
	var tunnel_hits := [0]
	var tunnel_rock: Obstacle = obstacle_scene.instantiate()
	game.obstacles_root.add_child(tunnel_rock)
	tunnel_rock.setup(ObstacleTypes.SHOOTER, game._ground_y, game.player.position.x + 40.0, 10000.0)
	tunnel_rock.player_hit.connect(func() -> void: tunnel_hits[0] += 1)
	tunnel_rock._physics_process(0.1)
	game._check_obstacle_passes()
	_check(tunnel_hits[0] == 1, "obstáculo em alta velocidade não atravessa o jogador (tunneling)")
	game._check_obstacle_passes()
	_check(tunnel_hits[0] == 1, "colisão varrida é emitida uma única vez")
	tunnel_rock.queue_free()
	await get_tree().process_frame

	# Moeda coletável soma na corrida e aparece no HUD.
	var coin: Coin = preload("res://scenes/prefabs/coin.tscn").instantiate()
	game.obstacles_root.add_child(coin)
	coin.setup(game.player.position.x, game.player.position.y - 43.0, 0.0)
	coin.collected.connect(game._on_coin_collected)
	var coins_before: int = game.run_coins
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(game.run_coins == coins_before + 1, "moeda coletada soma na corrida")
	_check(
		game.hud.coins_label.text == "MOEDAS  %s" % GameConfig.format_score(game.run_coins),
		"HUD mostra as moedas da corrida"
	)
	if is_instance_valid(coin):
		coin.queue_free()

	# Power-up coletável de verdade (sinal via Area2D body_entered).
	var physical_powerup: PowerUp = preload("res://scenes/prefabs/power_up.tscn").instantiate()
	game.obstacles_root.add_child(physical_powerup)
	physical_powerup.setup(PowerUp.Kind.SHIELD, game.player.position.x, game.player.position.y - 43.0, 0.0)
	game.spawner.powerup_spawned.emit(physical_powerup)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(game.player.has_shield, "power-up físico coletado ativa o escudo")

	# Coletáveis acompanham a linha do chão ao redimensionar a tela.
	var layout_coin: Coin = preload("res://scenes/prefabs/coin.tscn").instantiate()
	game.obstacles_root.add_child(layout_coin)
	game._ground_y -= 100.0
	layout_coin.setup(game.player.position.x + 300.0, game._ground_y - 70.0, 0.0)
	game._update_layout()
	_check(
		is_equal_approx(layout_coin.position.y, game._ground_y - 70.0),
		"coletável acompanha a linha do chão ao redimensionar"
	)
	layout_coin.queue_free()
	await get_tree().process_frame

	# Escudo absorve um golpe, destrói o obstáculo e abre invulnerabilidade.
	game.player.has_shield = true
	var shield_rock: Obstacle = obstacle_scene.instantiate()
	game.obstacles_root.add_child(shield_rock)
	shield_rock.setup(ObstacleTypes.ROCK_A, game._ground_y, game.player.position.x, 0.0)
	shield_rock.player_hit.connect(game._on_player_hit.bind(shield_rock))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(
		game.state == game.State.PLAYING and not game.player.has_shield,
		"escudo absorve a colisão sem encerrar a partida"
	)
	_check(
		not is_instance_valid(shield_rock) or shield_rock.is_queued_for_deletion(),
		"obstáculo absorvido pelo escudo é destruído"
	)
	for i in 50:
		await get_tree().physics_frame
	_check(game._invuln_frames_left == 0, "invulnerabilidade do escudo expira")

	# Bazooka: foguete destrói o obstáculo à frente e paga bônus de explosão.
	game._on_powerup_collected(PowerUp.Kind.BAZOOKA)
	_check(game.powerups.bazooka_time_left > 0.0, "bazooka ativa ao ser coletada")
	var boom_rock: Obstacle = obstacle_scene.instantiate()
	game.obstacles_root.add_child(boom_rock)
	boom_rock.setup(ObstacleTypes.ROCK_B, game._ground_y, game.player.position.x + 300.0, 0.0)
	var boom_bonus_before: int = game.spawner.get_bonus_score()
	game.powerups.update(0.1)
	game.powerups.update(0.1)
	_check(
		not is_instance_valid(boom_rock) or boom_rock.is_queued_for_deletion(),
		"foguete da bazooka destrói obstáculo à frente"
	)
	_check(
		game.spawner.get_bonus_score() == boom_bonus_before + game.EXPLOSION_BONUS,
		"explosão concede bônus"
	)
	game.powerups.reset()
	await get_tree().process_frame

	# Ímã puxa moedas próximas na direção do jogador.
	game._on_powerup_collected(PowerUp.Kind.MAGNET)
	_check(game.powerups.magnet_time_left > 0.0, "ímã ativa ao ser coletado")
	var magnet_coin: Coin = preload("res://scenes/prefabs/coin.tscn").instantiate()
	game.obstacles_root.add_child(magnet_coin)
	magnet_coin.setup(game.player.position.x + 180.0, game.player.position.y - 43.0, 0.0)
	var magnet_target: Vector2 = game.player.position + Vector2(0.0, -43.0)
	var magnet_distance_before := magnet_coin.position.distance_to(magnet_target)
	game.powerups.apply_magnet(0.1)
	_check(
		magnet_coin.position.distance_to(magnet_target) < magnet_distance_before,
		"ímã aproxima a moeda do jogador"
	)
	game.powerups.magnet_time_left = 0.0
	magnet_coin.queue_free()
	await get_tree().process_frame

	# Simula distância e posiciona uma rocha sobre o jogador.
	var wallet_before := SaveData.wallet_coins
	var runs_before := SaveData.total_runs
	game.spawner.distance = 500.0
	var rock: Obstacle = obstacle_scene.instantiate()
	game.obstacles_root.add_child(rock)
	rock.setup(ObstacleTypes.ROCK_A, game._ground_y, game.player.position.x, 0.0)
	rock.player_hit.connect(game._on_player_hit)

	await get_tree().physics_frame
	await get_tree().physics_frame

	_check(game.state == 1, "colisão encerra a partida")
	_check(game.game_over.visible, "painel de Game Over exibido")
	_check(not game.spawner.enabled, "gerador parado no Game Over")
	_check(not game.player.controls_enabled, "jogador congelado no Game Over")
	_check(game.score >= 25, "pontuação final calculada (%d)" % game.score)
	_check(game.score >= game.spawner.get_bonus_score(), "pontuação final inclui bônus de pulo e quase colisão")
	_check(SaveData.high_score == game.score, "recorde salvo ao fim da partida")
	_check(game.game_over.new_record_label.visible, "aviso de novo recorde exibido")
	_check(game.game_over.score_label.text.contains(str(game.score)), "Game Over mostra a pontuação final")
	_check(game.hud.score_label.text.contains(str(game.score)), "HUD mostra a pontuação final")
	_check(game.hud.best_label.text.contains("%06d" % game.score), "HUD atualizado com o recorde")
	_check(game.shake_camera.is_shaking(), "colisão dispara tremor de tela")
	_check(AudioManager.get_current_music() == &"", "música para no Game Over")
	_check(is_zero_approx(game.background.scroll_speed), "cenário para no Game Over")
	var game_over_bg_offset: float = game.background._layers[0].offset
	for frame in 10:
		await get_tree().physics_frame
	_check(
		is_zero_approx(game.background.scroll_speed)
		and is_equal_approx(game.background._layers[0].offset, game_over_bg_offset),
		"cenário permanece congelado após o Game Over"
	)
	_check(SaveData.total_runs == runs_before + 1, "corrida registrada nas estatísticas")
	_check(
		SaveData.wallet_coins >= wallet_before + game.run_coins,
		"moedas da corrida creditadas na carteira"
	)
	_check(
		SaveData.top_scores.size() > 0 and SaveData.top_scores[0] == game.score,
		"pontuação entra no top 5"
	)
	_check(
		game.game_over.medals_label.visible == (game.score >= 500),
		"medalha exibida apenas ao atingir a faixa"
	)

	var saved_score: int = game.score
	SaveData.high_score = 0
	SaveData.load_data()
	_check(SaveData.high_score == saved_score, "recorde persistido em disco")
	_check(
		SaveData.wallet_coins >= wallet_before + game.run_coins,
		"carteira persistida ao recarregar o save"
	)
	_check(SaveData.has_seen_hint(SaveData.HINT_JUMP), "dica vista é persistida junto ao save")

	game.player.freeze()
	game._handle_key(KEY_SPACE)
	_check(game.state == 1, "teclado de pulo não reinicia partida acidentalmente")

	# Pausar e descarregar a cena não pode deixar a árvore pausada.
	game.queue_free()
	await get_tree().process_frame

	SaveData.save_path = original_path
	SaveData.high_score = original_score
	SaveData.seen_hints = original_hints
	_remove_save_files(GAME_SAVE_TEST_PATH)


func _test_main_menu() -> void:
	print("Integração do menu principal")
	var menu: Node = preload("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	_check(not get_tree().paused, "menu principal garante árvore despausada")
	var menu_box: Control = menu.get_node("UI/Root/Center/MenuBox")
	var menu_rect := menu_box.get_global_rect()
	var view_height := get_viewport().get_visible_rect().size.y
	_check(
		menu_box.size.y <= 720.0 and menu_rect.position.y >= -0.01 and menu_rect.end.y <= view_height + 0.01,
		"menu principal cabe na altura lógica de 720 px (altura %.0f)" % menu_box.size.y
	)
	_check(menu.runner.animation == &"run" and menu.runner.is_playing(), "personagem corre no menu")
	_check(menu.start_button.visible, "botão JOGAR visível")
	_check(AudioManager.get_current_music() == &"menu", "música do menu toca ao abrir o menu")
	_check(SceneTransition._fade_rect != null, "transição de cena tem camada de fade")
	_check(not SceneTransition.is_transitioning(), "transição começa ociosa")

	# Caminho inválido emite falha sem travar; pedido durante transição é ignorado.
	# (A troca válida em si é validada fora da suíte: trocar de cena aqui
	# substituiria a própria cena de testes antes do resumo final.)
	var transition_failures := [0]
	var failure_handler := func() -> void: transition_failures[0] += 1
	SceneTransition.transition_failed.connect(failure_handler)
	SceneTransition.change_scene("res://cena_inexistente.tscn")
	_check(transition_failures[0] == 1, "caminho inválido emite transition_failed")
	_check(not SceneTransition.is_transitioning(), "caminho inválido não trava a transição")
	SceneTransition._transitioning = true
	SceneTransition.change_scene(GameConfig.SCENE_GAME)
	_check(transition_failures[0] == 1, "pedido durante transição em andamento é ignorado")
	SceneTransition._transitioning = false
	SceneTransition.transition_failed.disconnect(failure_handler)

	# Painel de meta-jogo (loja/missões/estatísticas/configurações) do menu,
	# com ações reais nos botões usando um save temporário.
	var meta_original_path := SaveData.save_path
	var meta_snapshot := _snapshot_save_state()
	SaveData.save_path = SAVE_TEST_PATH
	_remove_save_files(SAVE_TEST_PATH)
	SaveData.reset_all_progress()

	menu.meta_menu.open_mode(MetaMenu.MODE_STATS)
	_check(
		menu.meta_menu.visible and menu.meta_menu.get_content_text().contains("Partidas"),
		"painel de estatísticas abre com o resumo"
	)
	# Resgate real de missão diária pelo botão do painel.
	var daily_missions := SaveData.get_daily_missions()
	var first_daily: Dictionary = daily_missions[0]
	SaveData.mission_progress[String(first_daily.metric)] = int(first_daily.target)
	menu.meta_menu.open_mode(MetaMenu.MODE_MISSIONS)
	var claim_button: Button = menu.meta_menu.find_action_button("Resgatar:")
	_check(claim_button != null, "botão de resgate da missão diária disponível")
	if claim_button != null:
		claim_button.pressed.emit()
	_check(
		SaveData.wallet_coins == int(first_daily.reward),
		"resgatar missão pelo botão credita a recompensa"
	)

	menu.meta_menu.open_mode(MetaMenu.MODE_SHOP)
	var shop_buttons_text := ""
	for action_child in menu.meta_menu.get_action_buttons():
		shop_buttons_text += String(action_child.text) + " "
	_check(shop_buttons_text.contains("Clássico"), "loja lista as skins")
	menu.meta_menu.open_mode(MetaMenu.MODE_SETTINGS)
	_check(
		menu.meta_menu.get_content_text().contains("Som"),
		"configurações mostram os toggles de áudio"
	)

	# Compra real pelo botão da loja (skin Verde por 150 moedas).
	SaveData.wallet_coins = 200
	menu.meta_menu.open_mode(MetaMenu.MODE_SHOP)
	var buy_green: Button = menu.meta_menu.find_action_button("Verde")
	_check(buy_green != null, "botão de compra da skin Verde disponível")
	if buy_green != null:
		buy_green.pressed.emit()
	_check(
		SaveData.has_skin(SkinCatalog.SKIN_GREEN)
		and SaveData.get_equipped_skin() == SkinCatalog.SKIN_GREEN
		and SaveData.wallet_coins == 50,
		"comprar skin pelo botão debita moedas e equipa"
	)
	_check(
		menu.runner.modulate.is_equal_approx(SkinCatalog.skin_color(SkinCatalog.SKIN_GREEN)),
		"skin comprada é aplicada ao personagem do menu"
	)
	var equip_classic: Button = menu.meta_menu.find_action_button("Equipar Clássico")
	if equip_classic != null:
		equip_classic.pressed.emit()
	_check(SaveData.get_equipped_skin() == SkinCatalog.SKIN_CLASSIC, "botão Equipar troca a skin equipada")

	# Toggle de som propaga para o AudioManager via sinal do SaveData.
	menu.meta_menu.open_mode(MetaMenu.MODE_SETTINGS)
	var sfx_button: Button = menu.meta_menu.find_action_button("Som:")
	var sfx_before := SaveData.sfx_enabled
	if sfx_button != null:
		sfx_button.pressed.emit()
	_check(
		SaveData.sfx_enabled != sfx_before and AudioManager.is_sfx_enabled() == SaveData.sfx_enabled,
		"toggle de som persiste e sincroniza o AudioManager"
	)

	# Reset exige confirmação em dois toques.
	var reset_button: Button = menu.meta_menu.find_action_button("Apagar todo o progresso")
	_check(reset_button != null, "botão de apagar progresso presente")
	if reset_button != null:
		reset_button.pressed.emit()
	_check(SaveData.wallet_coins == 50, "primeiro toque não apaga o progresso")
	var confirm_button: Button = menu.meta_menu.find_action_button("Confirmar apagar tudo?")
	_check(confirm_button != null, "segundo toque pede confirmação explícita")
	if confirm_button != null:
		confirm_button.pressed.emit()
	_check(
		SaveData.wallet_coins == 0 and SaveData.high_score == 0 and SaveData.owned_skins.size() == 1,
		"confirmar apaga o progresso"
	)

	SaveData.wallet_coins = 77
	SaveData.high_score = 4321
	menu.meta_menu.close_panel()
	_check(not menu.meta_menu.visible, "painel de meta fecha")
	_check(menu.wallet_label.text.contains("000077"), "fechar o painel atualiza a carteira do menu")
	_check(menu.high_score_label.text.contains("004321"), "fechar o painel atualiza o recorde do menu")

	SaveData.save_path = meta_original_path
	_restore_save_state(meta_snapshot)
	_remove_save_files(SAVE_TEST_PATH)
	menu.queue_free()
	await get_tree().process_frame
