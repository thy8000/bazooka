class_name ObstacleSpawner
extends Node
## Controla a velocidade da corrida, a pontuação por distância e a geração
## procedural de obstáculos com dificuldade crescente.

signal obstacle_spawned(obstacle: Obstacle)

const BASE_SPEED := 420.0
const MAX_SPEED := 1200.0
const SPEED_ACCELERATION := 10.0
const POINTS_PER_PIXEL := 1.0 / 20.0
const RAMP_DURATION := 85.0

const GAP_MIN_START := 1.55
const GAP_MIN_END := 0.9
const GAP_MAX_START := 2.4
const GAP_MAX_END := 1.15

const UNLOCK_SHOOTER := 60
const UNLOCK_HANGING := 160
const UNLOCK_TANK := 320
const UNLOCK_TANK_WAVE := 600

const FIRST_SPAWN_DELAY := 1.6
const SPAWN_MARGIN := 160.0

const BASE_WEIGHTS := {
	"rock_a": 3.0,
	"rock_b": 3.0,
	"shooter": 2.2,
	"hanging": 2.4,
	"tank_drive": 1.5,
	"tank_wave": 1.1,
}

@export var obstacle_scene: PackedScene

var obstacles_root: Node2D
var enabled: bool = false
var elapsed: float = 0.0
var distance: float = 0.0
var current_speed: float = BASE_SPEED

var _ground_y: float = GameConfig.VIEW_HEIGHT - GameConfig.GROUND_BOTTOM_MARGIN
var _spawn_x: float = GameConfig.VIEW_WIDTH + SPAWN_MARGIN
var _spawn_timer: float = 0.0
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
	distance = 0.0
	current_speed = BASE_SPEED
	_spawn_count = 0
	_spawn_timer = 0.0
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
		if child is Obstacle:
			child.move_speed = 0.0


## Pontuação atual baseada na distância percorrida.
func get_score() -> int:
	return int(distance * POINTS_PER_PIXEL)


func _physics_process(delta: float) -> void:
	if not enabled:
		return

	elapsed += delta
	current_speed = minf(MAX_SPEED, BASE_SPEED + elapsed * SPEED_ACCELERATION)
	distance += current_speed * delta

	if obstacles_root != null:
		for child in obstacles_root.get_children():
			if child is Obstacle:
				child.move_speed = current_speed

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_obstacle()
		_spawn_timer = _next_interval()


func _spawn_obstacle() -> void:
	if obstacle_scene == null or obstacles_root == null:
		return
	var obstacle := obstacle_scene.instantiate() as Obstacle
	if obstacle == null:
		push_error("A cena de obstáculo precisa ter o script Obstacle na raiz.")
		return
	obstacles_root.add_child(obstacle)
	obstacle.setup(_pick_type(), _ground_y, _spawn_x, current_speed)
	_spawn_count += 1
	obstacle_spawned.emit(obstacle)


func _pick_type() -> String:
	# Os primeiros obstáculos são sempre rochas, para apresentar o pulo.
	if _spawn_count == 0:
		return "rock_a"
	if _spawn_count == 1:
		return "rock_b"

	var score := get_score()
	var pool: Array[String] = ["rock_a", "rock_b"]
	if score >= UNLOCK_SHOOTER:
		pool.append("shooter")
	if score >= UNLOCK_HANGING:
		pool.append("hanging")
	if score >= UNLOCK_TANK:
		pool.append("tank_drive")
	if score >= UNLOCK_TANK_WAVE:
		pool.append("tank_wave")

	var total_weight := 0.0
	for type_id in pool:
		total_weight += BASE_WEIGHTS[type_id]

	var roll := _rng.randf() * total_weight
	for type_id in pool:
		roll -= BASE_WEIGHTS[type_id]
		if roll <= 0.0:
			return type_id
	return "rock_a"


func _next_interval() -> float:
	var difficulty := clampf(elapsed / RAMP_DURATION, 0.0, 1.0)
	var min_gap := lerpf(GAP_MIN_START, GAP_MIN_END, difficulty)
	var max_gap := lerpf(GAP_MAX_START, GAP_MAX_END, difficulty)
	return _rng.randf_range(min_gap, max_gap)
