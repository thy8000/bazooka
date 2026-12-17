extends Node
## Teste de estresse/carga (headless): simula 10 minutos de partida na
## prorrogação completa (velocidade crescente, duplos no chão, sequências,
## moedas, power-ups, foguetes e ímã), verificando que a quantidade de nós
## vivos permanece limitada, que não há acúmulo de órfãos, que a
## pontuação/velocidade evoluem corretamente e que tudo é liberado ao sair
## da tela.
##
## Execução:
##   godot --headless --path . res://tests/stress_test.tscn

const SIM_DURATION := 600.0
const STEP := 1.0 / 60.0
const MAX_LIVE_TOTAL := 90
const MAX_LIVE_OBSTACLES := 40
const MAX_LIVE_COINS := 50
const MAX_LIVE_POWERUPS := 5
const FLUSH_INTERVAL_STEPS := 180

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	await get_tree().process_frame
	await _run_stress()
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
		print("Estresse concluído: %d verificações, nenhuma falha." % _checks)
	else:
		printerr("Estresse concluído: %d verificações, %d falha(s)." % [_checks, _failures])


func _run_stress() -> void:
	print("Simulação de 10 minutos na prorrogação completa (headless)")
	var ground_y := 602.0
	var root := Node2D.new()
	add_child(root)
	var spawner: ObstacleSpawner = preload("res://scripts/game/obstacle_spawner.gd").new()
	spawner.obstacle_scene = preload("res://scenes/prefabs/obstacle.tscn")
	spawner.coin_scene = preload("res://scenes/prefabs/coin.tscn")
	spawner.power_up_scene = preload("res://scenes/prefabs/power_up.tscn")
	add_child(spawner)
	spawner.set_physics_process(false)
	spawner.start(root, ground_y, 1280.0)
	spawner.seed_rng(2026)
	spawner.distance = 999999.0

	var player: Player = preload("res://scenes/prefabs/player.tscn").instantiate()
	add_child(player)
	player.position = Vector2(205.0, ground_y)
	player.set_ground_y(ground_y)
	player.freeze()
	var powerups := PowerUpSystem.new()
	add_child(powerups)
	powerups.setup(player, root)

	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var total_steps := int(SIM_DURATION / STEP)
	var max_live_total := 0
	var max_live_obstacles := 0
	var max_live_coins := 0
	var max_live_powerups := 0
	var max_live_projectiles := 0
	var start_usec := Time.get_ticks_usec()
	for step in total_steps:
		# Reativa bazooka e ímã periodicamente para exercitar foguetes/ímã.
		if step % 300 == 0:
			powerups.collect(PowerUp.Kind.BAZOOKA)
			powerups.collect(PowerUp.Kind.MAGNET)
		spawner._physics_process(STEP)
		powerups.update(STEP)
		var live_total := 0
		var live_obstacles := 0
		var live_coins := 0
		var live_powerups := 0
		for child in root.get_children():
			if child.is_queued_for_deletion():
				continue
			live_total += 1
			if child is Obstacle:
				live_obstacles += 1
			elif child is Coin:
				live_coins += 1
			elif child is PowerUp:
				live_powerups += 1
			if child is Obstacle or child is Coin or child is PowerUp:
				child._physics_process(STEP)
		max_live_total = maxi(max_live_total, live_total)
		max_live_obstacles = maxi(max_live_obstacles, live_obstacles)
		max_live_coins = maxi(max_live_coins, live_coins)
		max_live_powerups = maxi(max_live_powerups, live_powerups)
		max_live_projectiles = maxi(max_live_projectiles, powerups.get_projectile_count())
		if (step + 1) % FLUSH_INTERVAL_STEPS == 0:
			await get_tree().process_frame
	var elapsed_ms := (Time.get_ticks_usec() - start_usec) / 1000.0

	_check(absf(spawner.elapsed - SIM_DURATION) < 0.1, "tempo simulado chega aos 10 min (%.1f s)" % spawner.elapsed)
	_check(spawner.enabled, "gerador permaneceu ativo durante toda a simulação")
	_check(spawner.get_spawn_count() > 300, "muitas ondas geradas em 10 min (%d)" % spawner.get_spawn_count())
	_check(
		max_live_total <= MAX_LIVE_TOTAL,
		"nós vivos ficam limitados (máximo %d, teto %d)" % [max_live_total, MAX_LIVE_TOTAL]
	)
	_check(
		max_live_obstacles <= MAX_LIVE_OBSTACLES,
		"obstáculos vivos ficam limitados (máximo %d, teto %d)" % [max_live_obstacles, MAX_LIVE_OBSTACLES]
	)
	_check(
		max_live_coins > 0 and max_live_coins <= MAX_LIVE_COINS,
		"moedas vivas ficam limitadas (máximo %d, teto %d)" % [max_live_coins, MAX_LIVE_COINS]
	)
	_check(
		max_live_powerups > 0 and max_live_powerups <= MAX_LIVE_POWERUPS,
		"power-ups vivos ficam limitados (máximo %d, teto %d)" % [max_live_powerups, MAX_LIVE_POWERUPS]
	)
	_check(max_live_projectiles > 0, "bazooka gerou foguetes durante a simulação (%d)" % max_live_projectiles)
	_check(spawner.get_score() > 0, "pontuação acumulada em 10 min (%d)" % spawner.get_score())
	_check(
		is_equal_approx(spawner.current_speed, spawner._speed_at(spawner.elapsed)) and spawner.current_speed >= 3695.5,
		"velocidade aos 10 min em ~3696 px/s (%.0f px/s)" % spawner.current_speed
	)
	print("  [INFO]  %d passos de física simulados em %.1f ms (%.2f ms por segundo simulado)" % [
		total_steps,
		elapsed_ms,
		elapsed_ms / SIM_DURATION,
	])
	print("  [INFO]  %d ondas; máx vivos: %d total (%d obstáculos, %d moedas, %d power-ups, %d foguetes)" % [
		spawner.get_spawn_count(), max_live_total, max_live_obstacles,
		max_live_coins, max_live_powerups, max_live_projectiles,
	])

	# Para de gerar e deixa os últimos nós saírem da tela e serem liberados.
	spawner.enabled = false
	powerups.reset()
	_check(powerups.get_projectile_count() == 0, "reset do sistema libera os foguetes")
	for step in 240:
		for child in root.get_children():
			if child is Obstacle or child is Coin or child is PowerUp:
				child._physics_process(STEP)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(root.get_child_count() == 0, "todos os nós são liberados após sair da tela (%d restantes)" % root.get_child_count())
	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_check(orphans_after <= orphans_before, "sem acúmulo de nós órfãos (%d antes, %d depois)" % [orphans_before, orphans_after])

	spawner.stop()
	_check(not spawner.enabled, "stop desativa o gerador")
	spawner.queue_free()
	powerups.queue_free()
	player.queue_free()
	root.queue_free()
	await get_tree().process_frame
