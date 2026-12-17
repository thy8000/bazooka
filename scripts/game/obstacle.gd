class_name Obstacle
extends Area2D
## Obstáculo genérico do endless runner.
##
## Um mesmo prefab é configurado por `setup()` de acordo com o tipo:
## - rochas e soldado atirador: obstáculos baixos (pular);
## - soldado pendurado: fica suspenso, deixando espaço apenas para escorregar;
## - tanques: obstáculos largos e altos (pular no momento certo).

signal player_hit

const TEX_ROCK_A := preload("res://assets/sprites/obstacles/rock_pile_a.png")
const TEX_ROCK_B := preload("res://assets/sprites/obstacles/rock_pile_b.png")
const TEX_SHOOTER := preload("res://assets/sprites/obstacles/shooter.png")

const FRAMES_HANGING := preload("res://assets/animations/hanging_frames.tres")
const FRAMES_TANK_DRIVE := preload("res://assets/animations/tank_drive_frames.tres")
const FRAMES_TANK_WAVE := preload("res://assets/animations/tank_wave_frames.tres")

const TANK_SCALE := 0.72
const TANK_BOTTOM_MARGIN := 4.0
const HANGING_GAP := 76.0
const HANGING_CANVAS_SIZE := Vector2(64.0, 1000.0)
const HANGING_BODY_SIZE := Vector2(44.0, 50.0)
const HANGING_BODY_CENTER_Y := -HANGING_GAP - 26.0
# A corda balança durante a animação (aprox. x = -14..18 em relação ao centro
# do obstáculo); a hitbox cobre toda essa oscilação.
const HANGING_ROPE_WIDTH := 36.0
const HANGING_ROPE_X := 2.0
# A corda vai do topo do canvas até dentro da hitbox do soldado, sem deixar vão.
const HANGING_ROPE_BOTTOM := -HANGING_GAP - 20.0
const DESPAWN_X := GameConfig.DESPAWN_X
## Meia-largura máxima de uma hitbox de obstáculo (tanque com 168 px). Usada
## para descartar cedo obstáculos que ainda estão à direita do jogador.
const MAX_HALF_WIDTH := 90.0
const FALLBACK_TYPE := ObstacleTypes.ROCK_A

## Cache de shapes retangulares por tamanho (recursos imutáveis compartilhados;
## evita alocar um `RectangleShape2D` novo a cada obstáculo instanciado).
static var _shape_cache: Dictionary = {}

const STATIC_TYPES := {
	ObstacleTypes.ROCK_A: {"texture": TEX_ROCK_A, "size": Vector2(54.0, 24.0), "center": Vector2(0.0, -12.0)},
	ObstacleTypes.ROCK_B: {"texture": TEX_ROCK_B, "size": Vector2(68.0, 30.0), "center": Vector2(0.0, -15.0)},
	ObstacleTypes.SHOOTER: {"texture": TEX_SHOOTER, "size": Vector2(42.0, 58.0), "center": Vector2(-2.0, -29.0)},
}

const TANK_TYPES := {
	ObstacleTypes.TANK_DRIVE: {
		"frames": FRAMES_TANK_DRIVE,
		"animation": &"drive",
		"canvas_size": Vector2(284.0, 184.0),
		"hitbox_size": Vector2(160.0, 100.0),
	},
	ObstacleTypes.TANK_WAVE: {
		"frames": FRAMES_TANK_WAVE,
		"animation": &"wave",
		"canvas_size": Vector2(294.0, 224.0),
		"hitbox_size": Vector2(168.0, 128.0),
	},
}

@onready var sprite: Sprite2D = $Sprite
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite
@onready var collision: CollisionShape2D = $CollisionShape
@onready var rope_collision: CollisionShape2D = $RopeCollision

var move_speed: float = 0.0
var type_id: String = ""
## Posição X no passo anterior de física. Usada para montar o retângulo
## varrido e não deixar obstáculos em alta velocidade saltarem sobre o
## jogador sem nunca sobrepor a hitbox num passo amostrado (tunneling).
var prev_position_x: float = 0.0
## Indica que a passagem pelo jogador já foi avaliada (bônus contado uma vez).
var pass_checked: bool = false
## Menor folga vertical (px) entre as hitboxes enquanto o obstáculo passava
## pelo jogador. Base para o bônus de quase colisão e para as faixas de pulo.
var pass_min_gap: float = INF
var _hit_emitted: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


## Configura o obstáculo. Deve ser chamado após o nó entrar na árvore.
func setup(obstacle_type: String, ground_y: float, start_x: float, speed: float) -> void:
	type_id = obstacle_type
	move_speed = speed
	position = Vector2(start_x, ground_y)
	prev_position_x = start_x
	_hit_emitted = false
	pass_checked = false
	pass_min_gap = INF

	if STATIC_TYPES.has(obstacle_type):
		_setup_static(STATIC_TYPES[obstacle_type])
	elif obstacle_type == ObstacleTypes.HANGING:
		_setup_hanging()
	elif TANK_TYPES.has(obstacle_type):
		_setup_tank(TANK_TYPES[obstacle_type])
	else:
		push_warning("Tipo de obstáculo desconhecido: %s" % obstacle_type)
		_setup_static(STATIC_TYPES[FALLBACK_TYPE])


func _physics_process(delta: float) -> void:
	prev_position_x = position.x
	if move_speed > 0.0:
		position.x -= move_speed * delta
	if position.x < DESPAWN_X:
		queue_free()


## Congela movimento e animação (Game Over / saída da pausa).
func freeze() -> void:
	move_speed = 0.0
	set_physics_process(false)
	if animated_sprite != null:
		animated_sprite.pause()


func _setup_static(config: Dictionary) -> void:
	var texture: Texture2D = config.texture
	animated_sprite.visible = false
	rope_collision.disabled = true
	sprite.visible = true
	sprite.texture = texture
	sprite.scale = Vector2.ONE
	sprite.centered = true
	sprite.offset = Vector2(0.0, -texture.get_height() / 2.0)
	_set_collision_shape(config.size, config.center)


func _setup_hanging() -> void:
	sprite.visible = false
	animated_sprite.visible = true
	animated_sprite.sprite_frames = FRAMES_HANGING
	animated_sprite.scale = Vector2.ONE
	animated_sprite.offset = Vector2(0.0, -HANGING_GAP - HANGING_CANVAS_SIZE.y / 2.0)
	animated_sprite.play(&"hang")
	_set_collision_shape(HANGING_BODY_SIZE, Vector2(0.0, HANGING_BODY_CENTER_Y))
	_set_rope_collision()


func _setup_tank(spec: Dictionary) -> void:
	var frames: SpriteFrames = spec.frames
	var animation_name: StringName = spec.animation
	var canvas_size: Vector2 = spec.canvas_size
	var hitbox_size: Vector2 = spec.hitbox_size
	sprite.visible = false
	animated_sprite.visible = true
	animated_sprite.sprite_frames = frames
	animated_sprite.scale = Vector2(TANK_SCALE, TANK_SCALE)
	# Mantém a base do canvas (rodas do tanque) sobre a linha do chão.
	animated_sprite.offset = Vector2(0.0, -(canvas_size.y / 2.0 - TANK_BOTTOM_MARGIN))
	animated_sprite.play(animation_name)
	rope_collision.disabled = true
	_set_collision_shape(hitbox_size, Vector2(0.0, -hitbox_size.y / 2.0))


## Adiciona a hitbox vertical da corda: encostar na corda também derruba o
## jogador, então o soldado pendurado só pode ser vencido escorregando por
## baixo (não é possível pular por cima).
func _set_rope_collision() -> void:
	var top := -HANGING_GAP - HANGING_CANVAS_SIZE.y
	var bottom := HANGING_ROPE_BOTTOM
	rope_collision.shape = _shared_rect_shape(Vector2(HANGING_ROPE_WIDTH, bottom - top))
	rope_collision.position = Vector2(HANGING_ROPE_X, (top + bottom) / 2.0)
	rope_collision.disabled = false


func _set_collision_shape(size: Vector2, center: Vector2) -> void:
	collision.shape = _shared_rect_shape(size)
	collision.position = center
	collision.disabled = false


static func _shared_rect_shape(size: Vector2) -> RectangleShape2D:
	if not _shape_cache.has(size):
		var shape := RectangleShape2D.new()
		shape.size = size
		_shape_cache[size] = shape
	return _shape_cache[size]


## Registra uma folga vertical observada durante a passagem (mantém a menor).
func record_pass_gap(gap: float) -> void:
	pass_min_gap = minf(pass_min_gap, gap)


## Verdadeiro se a passagem pelo jogador já foi avaliada.
func is_pass_checked() -> bool:
	return pass_checked


## Encerra a avaliação da passagem e devolve a menor folga registrada,
## marcando o obstáculo como já avaliado (bônus contado uma vez).
func consume_pass() -> float:
	pass_checked = true
	return pass_min_gap


## Tenta emitir o acerto no jogador uma única vez. Retorna true se emitiu.
func try_hit() -> bool:
	if _hit_emitted:
		return false
	_hit_emitted = true
	player_hit.emit()
	return true


## Retângulos globais das hitboxes ativas (corpo e, no soldado pendurado,
## também a corda). Usado para detectar quase colisões.
func get_hit_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	_append_shape_rect(rects, collision)
	if not rope_collision.disabled:
		_append_shape_rect(rects, rope_collision)
	return rects


func _append_shape_rect(rects: Array[Rect2], shape_node: CollisionShape2D) -> void:
	var rect := _rect_for_shape(shape_node)
	if rect.size == Vector2.ZERO:
		return
	rects.append(rect)


func _rect_for_shape(shape_node: CollisionShape2D) -> Rect2:
	if shape_node.disabled:
		return Rect2()
	var rect_shape := shape_node.shape as RectangleShape2D
	if rect_shape == null:
		push_warning("Obstacle espera RectangleShape2D em %s." % shape_node.name)
		return Rect2()
	return Rect2(shape_node.global_position - rect_shape.size / 2.0, rect_shape.size)


## Retângulos varridos: cada hitbox esticada do passo anterior até o atual.
## Em velocidades altas o obstáculo pode cruzar o jogador inteiro entre dois
## passos; cruzar este retângulo conta como colisão (ver `try_hit`).
func get_swept_hit_rects() -> Array[Rect2]:
	var delta_x := prev_position_x - position.x
	if is_zero_approx(delta_x):
		return get_hit_rects()
	var swept: Array[Rect2] = []
	_append_swept_rect(swept, collision, delta_x)
	if not rope_collision.disabled:
		_append_swept_rect(swept, rope_collision, delta_x)
	return swept


func _append_swept_rect(swept: Array[Rect2], shape_node: CollisionShape2D, delta_x: float) -> void:
	var rect := _rect_for_shape(shape_node)
	if rect.size == Vector2.ZERO:
		return
	var prev_left := rect.position.x + delta_x
	var swept_x := minf(rect.position.x, prev_left)
	var swept_width := rect.size.x + absf(delta_x)
	swept.append(Rect2(Vector2(swept_x, rect.position.y), Vector2(swept_width, rect.size.y)))


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		try_hit()
