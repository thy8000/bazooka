class_name ObstacleSpawner
extends Node
## Controla a velocidade da corrida, a pontuação por distância e a geração
## procedural de obstáculos com dificuldade crescente.

signal obstacle_spawned(obstacle: Obstacle)
signal coin_spawned(coin: Coin)
signal powerup_spawned(powerup: PowerUp)

const BASE_SPEED := 420.0
const SPEED_ACCELERATION := 10.0
## Tempo para a primeira rampa levar BASE_SPEED até FIRST_RAMP_END_SPEED (78 s).
const SPEED_RAMP_DURATION := 78.0
## Velocidade ao fim da primeira rampa; não é um teto: a velocidade continua
## subindo pelo resto da partida.
const FIRST_RAMP_END_SPEED := 1200.0
## Aceleração entre o fim da primeira rampa e 1 min 30 s.
const MID_SPEED_ACCELERATION := 3.0
const POINTS_PER_PIXEL := 1.0 / StatsRules.PIXELS_PER_METER
const RAMP_DURATION := 85.0

const GAP_MIN_START := 1.55
const GAP_MIN_END := 0.9
const GAP_MAX_START := 2.4
const GAP_MAX_END := 1.15

## Prorrogação: a partir de 1 min 30 s a aceleração aumenta e a velocidade
## cresce indefinidamente (sem teto), passando a 5 px/s² a partir de 3 min.
## Os intervalos entre obstáculos ficam bem mais curtos, podem surgir
## obstáculos duplos no chão e sequências alternando obstáculo de baixo
## (pulo) e de cima (escorregão), exigindo cancelar o pulo com o dash
## (swipe para baixo no ar). Ambos os modificadores têm chance de 50% em
## 1:30, 75% em 3 min e 100% em 5 min.
const OVERTIME_START := 90.0
const OVERTIME_SPEED_ACCELERATION := 4.0
## A partir de 3 minutos a aceleração da velocidade sobe de 4 para 5 px/s²,
## continuando sem teto.
const LATE_SPEED_START := 180.0
const LATE_SPEED_ACCELERATION := 5.0
## Ao entrar na prorrogação (1:30) os intervalos já caem para 0,74–0,94 s
## (o suficiente para manter 2–3 inimigos visíveis na tela) e encurtam até
## 0,58–0,78 s ao longo de 2 min.
const OVERTIME_GAP_RAMP := 120.0
const OVERTIME_GAP_START_MIN := 0.74
const OVERTIME_GAP_START_MAX := 0.94
const OVERTIME_GAP_MIN := 0.58
const OVERTIME_GAP_MAX := 0.78
## Chance dos modificadores especiais (obstáculo duplo no chão e sequência
## cima ↔ baixo): 50% já em 1:30, 75% em 3 min, 100% em 5 min e depois.
const SPECIAL_CHANCE_START := 0.5
const SPECIAL_CHANCE_MID_TIME := 180.0
const SPECIAL_CHANCE_MID := 0.75
const SPECIAL_CHANCE_MAX_TIME := 300.0
const SPECIAL_CHANCE_MAX := 1.0
## Obstáculo duplo no chão: o segundo surge 0,82–0,90 s depois do principal
## (a distância em pixels acompanha a velocidade). Esse intervalo não cabe em
## um pulo simples, então exige pular, cancelar com dash, pousar e pular de
## novo. É maior que o tempo de voo de um pulo (≈0,83 s) e menor que o mínimo
## para dois pulos normais, por isso o dash-cancel é obrigatório.
const COMPANION_GAP_MIN := 0.82
const COMPANION_GAP_MAX := 0.9
## Sequência de reação: depois do obstáculo principal surge um obstáculo do
## lado oposto — de cima (pendurado) se o principal for do chão, ou do chão se
## o principal for pendurado.
const SEQUENCE_GAP_MIN := 0.6
const SEQUENCE_GAP_MAX := 0.68

const UNLOCK_SHOOTER := 60
const UNLOCK_HANGING := 160
const UNLOCK_TANK := 320
const UNLOCK_TANK_WAVE := 600

const FIRST_SPAWN_DELAY := 1.6
const SPAWN_MARGIN := 160.0

## Moedas: padrão ligado à onda do obstáculo principal, centrado no
## obstáculo. Sobre obstáculos do chão o arco acompanha a altura do pulo na
## velocidade atual (ápice ~215 px); sob o soldado pendurado a linha fica a
## 44 px do chão para ser alcançada escorregando (hitbox baixa vai até 38 px
## + 15 px de raio da moeda).
const COIN_PATTERN_CHANCE := 0.45
const COIN_PATTERN_COUNT := 5
const COIN_SPACING := 62.0
const COIN_ARC_APEX_HEIGHT := 215.0
const COIN_ARC_LIFT := 40.0
const COIN_ARC_MIN_HEIGHT := 60.0
const COIN_LINE_HEIGHT := 44.0
## Moedas da "parte neutra": linha reta no chão entre duas ondas de obstáculos.
const NEUTRAL_COIN_CHANCE := 0.7
const NEUTRAL_COIN_COUNT := 4
const NEUTRAL_COIN_SPACING := 56.0
const NEUTRAL_COIN_HEIGHT := 52.0

## Power-ups: surgem em timer próprio, pairando a 150 px do chão (exige pulo).
const FIRST_POWERUP_DELAY := 10.0
const POWERUP_INTERVAL_MIN := 16.0
const POWERUP_INTERVAL_MAX := 26.0
const POWERUP_HEIGHT_ABOVE_GROUND := 150.0
const POWERUP_WEIGHT_SHIELD := 0.4
const POWERUP_WEIGHT_BAZOOKA := 0.35

const BASE_WEIGHTS := {
	ObstacleTypes.ROCK_A: 3.0,
	ObstacleTypes.ROCK_B: 3.0,
	ObstacleTypes.SHOOTER: 2.2,
	ObstacleTypes.HANGING: 2.4,
	ObstacleTypes.TANK_DRIVE: 1.5,
	ObstacleTypes.TANK_WAVE: 1.1,
}

@export var obstacle_scene: PackedScene
@export var coin_scene: PackedScene
@export var power_up_scene: PackedScene

var obstacles_root: Node2D
var enabled: bool = false
var elapsed: float = 0.0
## Delegam ao contador puro; mantidos como propriedades para compatibilidade.
var distance: float:
	get:
		return _score.distance
	set(value):
		_score.distance = value
var bonus_score: int:
	get:
		return _score.bonus_score
	set(value):
		_score.bonus_score = value
var current_speed: float = BASE_SPEED

var _score := ScoreCounter.new()

var _ground_y: float = GameConfig.ground_y_for(GameConfig.VIEW_HEIGHT)
var _spawn_x: float = GameConfig.VIEW_WIDTH + SPAWN_MARGIN
var _spawn_timer: float = 0.0
var _powerup_timer: float = FIRST_POWERUP_DELAY
var _spawn_count: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Inicia a geração de obstáculos. Limpa quaisquer obstáculos anteriores.
func start(root: Node2D, ground_y: float, viewport_width: float) -> void:
	obstacles_root = root
	reset()
	set_layout(ground_y, viewport_width)
	enabled = true
	_spawn_timer = FIRST_SPAWN_DELAY


## Reinicia contadores e remove os obstáculos existentes.
func reset() -> void:
	enabled = false
	elapsed = 0.0
	_score.reset()
	current_speed = BASE_SPEED
	_spawn_count = 0
	_spawn_timer = 0.0
	_powerup_timer = FIRST_POWERUP_DELAY
	if obstacles_root != null:
		for child in obstacles_root.get_children():
			child.queue_free()


## Atualiza a linha do chão e a posição horizontal de surgimento.
func set_layout(ground_y: float, viewport_width: float) -> void:
	_ground_y = ground_y
	_spawn_x = viewport_width + SPAWN_MARGIN


## Para a geração e imobiliza os obstáculos atuais (fim de jogo).
func stop() -> void:
	enabled = false
	if obstacles_root == null:
		return
	for child in obstacles_root.get_children():
		if child is Obstacle or child is Coin or child is PowerUp:
			child.freeze()


## Pontuação atual: distância percorrida mais bônus (ex.: quase colisões).
func get_score() -> int:
	return _score.get_score()


## Soma pontos de bônus (ex.: quase colisões). Valores não positivos são ignorados.
func add_bonus_points(points: int) -> void:
	_score.add_bonus(points)


## Bônus acumulados na corrida (leitura pública).
func get_bonus_score() -> int:
	return _score.bonus_score


## Distância percorrida em pixels (leitura pública).
func get_distance() -> float:
	return _score.distance


## Tempo de corrida em segundos (leitura pública).
func get_elapsed() -> float:
	return elapsed


## Verdadeiro a partir de 1 min 30 s (início da prorrogação).
func is_overtime() -> bool:
	return elapsed >= OVERTIME_START


## Quantidade de ondas geradas até agora (leitura pública para testes/UI).
func get_spawn_count() -> int:
	return _spawn_count


## Fixa a semente do gerador (testes determinísticos, sem acessar o RNG interno).
func seed_rng(seed_value: int) -> void:
	_rng.seed = seed_value


func _physics_process(delta: float) -> void:
	if not enabled:
		return

	elapsed += delta
	current_speed = _speed_at(elapsed)
	_score.add_distance(current_speed * delta)

	if obstacles_root != null:
		for child in obstacles_root.get_children():
			if child is Obstacle or child is Coin or child is PowerUp:
				child.move_speed = current_speed

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var extra_delay := _spawn_obstacle()
		var interval := _next_interval()
		_maybe_spawn_neutral_coins(extra_delay, interval)
		_spawn_timer = extra_delay + interval

	if power_up_scene != null:
		_powerup_timer -= delta
		if _powerup_timer <= 0.0:
			_spawn_powerup()
			_powerup_timer = _rng.randf_range(POWERUP_INTERVAL_MIN, POWERUP_INTERVAL_MAX)


## Velocidade da corrida ao longo do tempo. A velocidade nunca para de subir:
## acelera a 10 px/s² até 1200 px/s (78 s), continua a 3 px/s² até 1 min 30 s,
## a 4 px/s² até 3 min e, a partir daí, a 5 px/s² indefinidamente, sem teto.
func _speed_at(time: float) -> float:
	if time <= SPEED_RAMP_DURATION:
		return BASE_SPEED + time * SPEED_ACCELERATION
	if time <= OVERTIME_START:
		return FIRST_RAMP_END_SPEED + (time - SPEED_RAMP_DURATION) * MID_SPEED_ACCELERATION
	var speed_at_overtime := FIRST_RAMP_END_SPEED + (OVERTIME_START - SPEED_RAMP_DURATION) * MID_SPEED_ACCELERATION
	if time <= LATE_SPEED_START:
		return speed_at_overtime + (time - OVERTIME_START) * OVERTIME_SPEED_ACCELERATION
	var speed_at_late := speed_at_overtime + (LATE_SPEED_START - OVERTIME_START) * OVERTIME_SPEED_ACCELERATION
	return speed_at_late + (time - LATE_SPEED_START) * LATE_SPEED_ACCELERATION


## Chance (0 a 1) dos modificadores especiais em função do tempo:
## 0 antes de 1:30; 50% em 1:30; sobe até 75% em 3 min; chega a 100% em
## 5 min e permanece em 100% depois.
func _special_chance_at(time: float) -> float:
	if time < OVERTIME_START:
		return 0.0
	if time <= SPECIAL_CHANCE_MID_TIME:
		var progress := (time - OVERTIME_START) / (SPECIAL_CHANCE_MID_TIME - OVERTIME_START)
		return lerpf(SPECIAL_CHANCE_START, SPECIAL_CHANCE_MID, progress)
	if time <= SPECIAL_CHANCE_MAX_TIME:
		var progress := (time - SPECIAL_CHANCE_MID_TIME) / (SPECIAL_CHANCE_MAX_TIME - SPECIAL_CHANCE_MID_TIME)
		return lerpf(SPECIAL_CHANCE_MID, SPECIAL_CHANCE_MAX, progress)
	return SPECIAL_CHANCE_MAX


## Chance (0 a 1) de surgir um obstáculo duplo no chão (segundo obstáculo
## espaçado 0,82–0,90 s depois do principal).
func get_companion_chance() -> float:
	return _special_chance_at(elapsed)


## Chance (0 a 1) de surgir uma sequência com um obstáculo do lado oposto
## (baixo → cima ou cima → baixo) logo depois do principal.
func get_sequence_chance() -> float:
	return _special_chance_at(elapsed)


## Gera uma onda de obstáculos e retorna o atraso extra (em segundos lógicos)
## até o último obstáculo da onda, para que o intervalo seguinte seja contado
## a partir dele.
func _spawn_obstacle() -> float:
	if obstacle_scene == null or obstacles_root == null:
		return 0.0
	var main_type := _pick_type()
	var obstacle := _create_obstacle(main_type, _spawn_x)
	if obstacle == null:
		return 0.0
	_maybe_spawn_coin_pattern(main_type)

	var extra_delay := 0.0
	var has_companion := false

	# Obstáculo duplo no chão: só em ondas do chão (mantém as ondas de cima
	# limpas) e espaçado para exigir pulo + dash-cancel + pulo.
	if main_type != ObstacleTypes.HANGING:
		var companion_chance := get_companion_chance()
		if companion_chance > 0.0 and _rng.randf() < companion_chance:
			var companion_type: String = ObstacleTypes.COMPANION_TYPES[_rng.randi_range(0, ObstacleTypes.COMPANION_TYPES.size() - 1)]
			var companion_gap := _rng.randf_range(COMPANION_GAP_MIN, COMPANION_GAP_MAX)
			_create_obstacle(companion_type, _spawn_x + companion_gap * current_speed)
			extra_delay = companion_gap
			has_companion = true

	# A sequência cima ↔ baixo não entra na mesma onda do obstáculo duplo.
	var sequence_chance := get_sequence_chance()
	if not has_companion and sequence_chance > 0.0 and _rng.randf() < sequence_chance:
		var follow_gap := _rng.randf_range(SEQUENCE_GAP_MIN, SEQUENCE_GAP_MAX)
		var follow_type: String
		if main_type == ObstacleTypes.HANGING:
			follow_type = ObstacleTypes.SEQUENCE_GROUND_TYPES[_rng.randi_range(0, ObstacleTypes.SEQUENCE_GROUND_TYPES.size() - 1)]
		else:
			follow_type = ObstacleTypes.HANGING
		_create_obstacle(follow_type, _spawn_x + follow_gap * current_speed)
		extra_delay = follow_gap

	_spawn_count += 1
	return extra_delay


func _create_obstacle(type_id: String, start_x: float) -> Obstacle:
	var obstacle := obstacle_scene.instantiate() as Obstacle
	if obstacle == null:
		push_error("A cena de obstáculo precisa ter o script Obstacle na raiz.")
		return null
	obstacles_root.add_child(obstacle)
	obstacle.setup(type_id, _ground_y, start_x, current_speed)
	obstacle_spawned.emit(obstacle)
	return obstacle


## Padrão de moedas da onda: arco centrado sobre o obstáculo do chão
## (recompensa o pulo) ou linha baixa centrada sob o pendurado (recompensa o
## escorregão).
func _maybe_spawn_coin_pattern(main_type: String) -> void:
	if coin_scene == null or obstacles_root == null:
		return
	if _rng.randf() > COIN_PATTERN_CHANCE:
		return
	if main_type == ObstacleTypes.HANGING:
		for i in COIN_PATTERN_COUNT:
			var dx := (float(i) - float(COIN_PATTERN_COUNT - 1) / 2.0) * COIN_SPACING
			_create_coin(_spawn_x + dx, _ground_y - COIN_LINE_HEIGHT)
	else:
		for i in COIN_PATTERN_COUNT:
			var dx := (float(i) - float(COIN_PATTERN_COUNT - 1) / 2.0) * COIN_SPACING
			_create_coin(_spawn_x + dx, _ground_y - _arc_coin_height(dx))


## Altura (px acima do chão) da moeda no arco do pulo: segue a parábola do
## pulo (ápice `COIN_ARC_APEX_HEIGHT`, gravidade do Player) no tempo em que a
## moeda cruza o jogador — `dx / current_speed` — e sobe `COIN_ARC_LIFT` para
## ficar na altura do corpo do personagem.
func _arc_coin_height(dx: float) -> float:
	var speed := maxf(current_speed, 1.0)
	var time_offset := dx / speed
	var feet_height := COIN_ARC_APEX_HEIGHT - 0.5 * Player.GRAVITY * time_offset * time_offset
	return maxf(feet_height + COIN_ARC_LIFT, COIN_ARC_MIN_HEIGHT)


## Moedas da parte neutra: surgem no meio do intervalo entre o último
## obstáculo da onda atual e a próxima onda, fora do alcance dos dois.
func _maybe_spawn_neutral_coins(extra_delay: float, interval: float) -> void:
	if coin_scene == null or obstacles_root == null:
		return
	if _rng.randf() > NEUTRAL_COIN_CHANCE:
		return
	var mid_time := extra_delay + interval * 0.5
	var center_x := _spawn_x + mid_time * current_speed
	var first_x := center_x - float(NEUTRAL_COIN_COUNT - 1) / 2.0 * NEUTRAL_COIN_SPACING
	for i in NEUTRAL_COIN_COUNT:
		_create_coin(first_x + i * NEUTRAL_COIN_SPACING, _ground_y - NEUTRAL_COIN_HEIGHT)


func _create_coin(start_x: float, center_y: float) -> Coin:
	var coin := coin_scene.instantiate() as Coin
	if coin == null:
		push_error("A cena de moeda precisa ter o script Coin na raiz.")
		return null
	obstacles_root.add_child(coin)
	coin.setup(start_x, center_y, current_speed)
	coin_spawned.emit(coin)
	return coin


## Power-up aleatório (escudo mais comum; bazooka e ímã dividem o resto).
func _spawn_powerup() -> PowerUp:
	if power_up_scene == null or obstacles_root == null:
		return null
	var roll := _rng.randf()
	var kind: PowerUp.Kind
	if roll < POWERUP_WEIGHT_SHIELD:
		kind = PowerUp.Kind.SHIELD
	elif roll < POWERUP_WEIGHT_SHIELD + POWERUP_WEIGHT_BAZOOKA:
		kind = PowerUp.Kind.BAZOOKA
	else:
		kind = PowerUp.Kind.MAGNET
	var powerup := power_up_scene.instantiate() as PowerUp
	if powerup == null:
		push_error("A cena de power-up precisa ter o script PowerUp na raiz.")
		return null
	obstacles_root.add_child(powerup)
	powerup.setup(kind, _spawn_x, _ground_y - POWERUP_HEIGHT_ABOVE_GROUND, current_speed)
	powerup_spawned.emit(powerup)
	return powerup


func _pick_type() -> String:
	# Os primeiros obstáculos são sempre rochas, para apresentar o pulo.
	if _spawn_count == 0:
		return ObstacleTypes.ROCK_A
	if _spawn_count == 1:
		return ObstacleTypes.ROCK_B

	var score := get_score()
	var total_weight := 0.0
	for type_id in BASE_WEIGHTS:
		if _is_type_unlocked(type_id, score):
			total_weight += BASE_WEIGHTS[type_id]

	var roll := _rng.randf() * total_weight
	for type_id in BASE_WEIGHTS:
		if not _is_type_unlocked(type_id, score):
			continue
		roll -= BASE_WEIGHTS[type_id]
		if roll <= 0.0:
			return type_id
	return ObstacleTypes.ROCK_A


func _is_type_unlocked(type_id: String, score: int) -> bool:
	match type_id:
		ObstacleTypes.ROCK_A, ObstacleTypes.ROCK_B:
			return true
		ObstacleTypes.SHOOTER:
			return score >= UNLOCK_SHOOTER
		ObstacleTypes.HANGING:
			return score >= UNLOCK_HANGING
		ObstacleTypes.TANK_DRIVE:
			return score >= UNLOCK_TANK
		ObstacleTypes.TANK_WAVE:
			return score >= UNLOCK_TANK_WAVE
	return false


func _next_interval() -> float:
	var min_gap: float
	var max_gap: float
	if elapsed <= OVERTIME_START:
		var difficulty := clampf(elapsed / RAMP_DURATION, 0.0, 1.0)
		min_gap = lerpf(GAP_MIN_START, GAP_MIN_END, difficulty)
		max_gap = lerpf(GAP_MAX_START, GAP_MAX_END, difficulty)
	else:
		var overtime := clampf((elapsed - OVERTIME_START) / OVERTIME_GAP_RAMP, 0.0, 1.0)
		min_gap = lerpf(OVERTIME_GAP_START_MIN, OVERTIME_GAP_MIN, overtime)
		max_gap = lerpf(OVERTIME_GAP_START_MAX, OVERTIME_GAP_MAX, overtime)
	return _rng.randf_range(min_gap, max_gap)
