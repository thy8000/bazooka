class_name Player
extends CharacterBody2D
## Personagem controlável: corre automaticamente, pula e escorrega.
##
## A origem do nó fica nos pés do personagem. O movimento horizontal é
## simulado pelo cenário e pelos obstáculos, então o jogador só se move no eixo Y.

signal jumped
signal slide_started
signal landed
signal dash_started

## Centro vertical do corpo em relação aos pés (usado por efeitos e ímã).
const BODY_CENTER_Y := -43.0
const GRAVITY := 2600.0
const JUMP_VELOCITY := -1080.0
const FAST_FALL_ADD := 900.0
const FAST_FALL_MIN := 800.0
## Teto da velocidade de queda: limita o dash aéreo repetido e evita que o
## jogador atravesse hitboxes (tunneling) ou ganhe velocidade infinita ao
## repetir o swipe para baixo no ar.
const MAX_FALL_SPEED := 1500.0
const SLIDE_DURATION := 0.7

# Limites de velocidade vertical para escolher o quadro da animação de pulo.
const JUMP_TAKEOFF_MAX_VY := -650.0
const JUMP_RISING_MAX_VY := -150.0
const JUMP_APEX_MAX_VY := 160.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var standing_shape: CollisionShape2D = $StandingShape
@onready var sliding_shape: CollisionShape2D = $SlidingShape

var ground_y: float = GameConfig.ground_y_for(GameConfig.VIEW_HEIGHT)
var is_grounded: bool = true
var is_sliding: bool = false
var controls_enabled: bool = true
## Escudo ativo (power-up): absorve a próxima colisão.
var has_shield: bool = false
var _slide_time_left: float = 0.0
var _pending_slide: bool = false


func _ready() -> void:
	reset_state()


func reset_state() -> void:
	controls_enabled = true
	is_grounded = true
	is_sliding = false
	has_shield = false
	_pending_slide = false
	velocity = Vector2.ZERO
	_slide_time_left = 0.0
	_apply_standing_shape()
	_play_run()


func set_ground_y(value: float) -> void:
	var height_above_ground := ground_y - position.y
	ground_y = value
	if is_grounded:
		position.y = ground_y
	elif height_above_ground > 0.0:
		# Preserva a altura em relação ao chão (ex.: redimensionamento da tela
		# enquanto o personagem está no ar).
		position.y = ground_y - height_above_ground
	elif position.y > ground_y:
		position.y = ground_y


## Inicia um pulo. Retorna false se não for possível (ex.: já está no ar).
func jump() -> bool:
	if not controls_enabled or not is_grounded:
		return false
	if is_sliding:
		_finish_slide()
	_pending_slide = false
	velocity.y = JUMP_VELOCITY
	is_grounded = false
	_play_jump_frame(0)
	jumped.emit()
	return true


## Inicia um escorregão no chão ou, no ar, acelera a queda e agenda um
## escorregão para o momento do pouso.
func slide() -> bool:
	if not controls_enabled:
		return false
	if not is_grounded:
		velocity.y = minf(velocity.y + FAST_FALL_ADD, MAX_FALL_SPEED)
		velocity.y = maxf(velocity.y, FAST_FALL_MIN)
		_pending_slide = true
		dash_started.emit()
		return true
	if is_sliding:
		_slide_time_left = SLIDE_DURATION
		return true
	_begin_slide()
	return true


## Aplica a paleta da skin equipada (variação de `modulate` no sprite).
func apply_skin(tint: Color) -> void:
	if sprite != null:
		sprite.modulate = tint


## Congela o personagem ao fim da partida.
func freeze() -> void:
	controls_enabled = false
	_pending_slide = false
	velocity = Vector2.ZERO
	sprite.pause()


## Retângulo global da hitbox ativa (em pé ou escorregando), usado em
## cálculos de quase colisão.
func get_hit_rect() -> Rect2:
	var shape_node := sliding_shape if is_sliding else standing_shape
	return _global_rect_for(shape_node)


func _global_rect_for(shape_node: CollisionShape2D) -> Rect2:
	var rect_shape := shape_node.shape as RectangleShape2D
	if rect_shape == null:
		push_warning("Player espera RectangleShape2D na hitbox ativa.")
		return Rect2(global_position, Vector2.ZERO)
	return Rect2(shape_node.global_position - rect_shape.size / 2.0, rect_shape.size)


## Centro do corpo em coordenadas globais (alvo do ímã, por exemplo).
func get_center_position() -> Vector2:
	return global_position + Vector2(0.0, BODY_CENTER_Y)


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		return

	if not is_grounded:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		position.y += velocity.y * delta
		sprite.frame = _jump_frame_for_velocity()
		if position.y >= ground_y:
			position.y = ground_y
			velocity.y = 0.0
			is_grounded = true
			if _pending_slide:
				_pending_slide = false
				_begin_slide()
			elif is_sliding:
				sprite.play(&"slide")
			else:
				_play_run()
			landed.emit()
	elif is_sliding:
		_slide_time_left -= delta
		if _slide_time_left <= 0.0:
			_finish_slide()


func _begin_slide() -> void:
	is_sliding = true
	_slide_time_left = SLIDE_DURATION
	_apply_sliding_shape()
	sprite.play(&"slide")
	slide_started.emit()


func _play_run() -> void:
	if sprite.animation != &"run" or not sprite.is_playing():
		sprite.play(&"run")


func _play_jump_frame(frame_index: int) -> void:
	sprite.play(&"jump")
	sprite.pause()
	sprite.frame = frame_index


func _jump_frame_for_velocity() -> int:
	if velocity.y < JUMP_TAKEOFF_MAX_VY:
		return 0
	if velocity.y < JUMP_RISING_MAX_VY:
		return 1
	if velocity.y < JUMP_APEX_MAX_VY:
		return 2
	return 3


func _apply_standing_shape() -> void:
	standing_shape.disabled = false
	sliding_shape.disabled = true


func _apply_sliding_shape() -> void:
	standing_shape.disabled = true
	sliding_shape.disabled = false


func _finish_slide() -> void:
	is_sliding = false
	_slide_time_left = 0.0
	_apply_standing_shape()
	if is_grounded and controls_enabled:
		_play_run()
