extends Node
## Teste de estresse/carga (headless): simula 10 minutos de partida na
## prorrogação completa (velocidade crescente, duplos no chão e sequências),
## verificando que a quantidade de obstáculos vivos permanece limitada, que a
## pontuação/velocidade evoluem corretamente e que todos os obstáculos são
## liberados ao sair da tela.
##
## Execução:
##   godot --headless --path . res://tests/stress_test.tscn

const SIM_DURATION := 600.0
const STEP := 1.0 / 60.0
const MAX_LIVE_OBSTACLES := 60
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
	add_child(spawner)
	spawner.set_physics_process(false)
	spawner.start(root, ground_y, 1280.0)
	spawner._rng.seed = 2026
	spawner.distance = 999999.0

	var total_steps := int(SIM_DURATION / STEP)
	var max_live := 0
	var spawned_total := 0
	var start_usec := Time.get_ticks_usec()
	for step in total_steps:
		spawner._physics_process(STEP)
		for child in root.get_children():
			if child is Obstacle:
				child._physics_process(STEP)
		var child_count := root.get_child_count()
		max_live = maxi(max_live, child_count)
		spawned_total = maxi(spawned_total, spawner._spawn_count)
		if (step + 1) % FLUSH_INTERVAL_STEPS == 0:
			await get_tree().process_frame
	var elapsed_ms := (Time.get_ticks_usec() - start_usec) / 1000.0

	_check(absf(spawner.elapsed - SIM_DURATION) < 0.1, "tempo simulado chega aos 10 min (%.1f s)" % spawner.elapsed)
	_check(spawner.enabled, "gerador permaneceu ativo durante toda a simulação")
	_check(spawner._spawn_count > 300, "muitas ondas geradas em 10 min (%d)" % spawner._spawn_count)
	_check(max_live <= MAX_LIVE_OBSTACLES, "obstáculos vivos ficam limitados (máximo %d, teto %d)" % [max_live, MAX_LIVE_OBSTACLES])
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
	print("  [INFO]  %d ondas geradas, máximo de %d obstáculos vivos" % [spawner._spawn_count, max_live])

	# Para de gerar e deixa os últimos obstáculos saírem da tela e serem liberados.
	spawner.enabled = false
	for step in 240:
		for child in root.get_children():
			if child is Obstacle:
				child._physics_process(STEP)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(root.get_child_count() == 0, "todos os obstáculos são liberados após sair da tela (%d restantes)" % root.get_child_count())

	spawner.stop()
	_check(not spawner.enabled, "stop desativa o gerador")
	spawner.queue_free()
	root.queue_free()
	await get_tree().process_frame
