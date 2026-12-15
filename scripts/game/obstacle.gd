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
const HANGING_GAP := 76.0
const HANGING_CANVAS_SIZE := Vector2(64.0, 1000.0)
# A corda balança durante a animação (aprox. x = -14..18 em relação ao centro
# do obstáculo); a hitbox cobre toda essa oscilação.
const HANGING_ROPE_WIDTH := 36.0
const HANGING_ROPE_X := 2.0
# A corda vai do topo do canvas até dentro da hitbox do soldado, sem deixar vão.
const HANGING_ROPE_BOTTOM := -HANGING_GAP - 20.0
const DESPAWN_X := -520.0

const STATIC_TYPES := {
	"rock_a": {"texture": TEX_ROCK_A, "size": Vector2(54.0, 24.0), "center": Vector2(0.0, -12.0)},
	"rock_b": {"texture": TEX_ROCK_B, "size": Vector2(68.0, 30.0), "center": Vector2(0.0, -15.0)},
	"shooter": {"texture": TEX_SHOOTER, "size": Vector2(42.0, 58.0), "center": Vector2(-2.0, -29.0)},
}

@onready var sprite: Sprite2D = $Sprite
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite
@onready var collision: CollisionShape2D = $CollisionShape
@onready var rope_collision: CollisionShape2D = $RopeCollision

var move_speed: float = 0.0
var type_id: String = ""
var _hit_emitted: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


## Configura o obstáculo. Deve ser chamado após o nó entrar na árvore.
func setup(obstacle_type: String, ground_y: float, start_x: float, speed: float) -> void:
	type_id = obstacle_type
	move_speed = speed
	position = Vector2(start_x, ground_y)
	_hit_emitted = false

	if STATIC_TYPES.has(obstacle_type):
		_setup_static(STATIC_TYPES[obstacle_type])
	elif obstacle_type == "hanging":
		_setup_hanging()
	elif obstacle_type == "tank_drive":
		_setup_tank(FRAMES_TANK_DRIVE, &"drive", Vector2(284.0, 184.0), Vector2(160.0, 100.0))
	elif obstacle_type == "tank_wave":
		_setup_tank(FRAMES_TANK_WAVE, &"wave", Vector2(294.0, 224.0), Vector2(168.0, 128.0))
	else:
		push_warning("Tipo de obstáculo desconhecido: %s" % obstacle_type)
		_setup_static(STATIC_TYPES["rock_a"])


func _physics_process(delta: float) -> void:
	if move_speed > 0.0:
		position.x -= move_speed * delta
	if position.x < DESPAWN_X:
		queue_free()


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
	_set_collision_shape(Vector2(44.0, 50.0), Vector2(0.0, -HANGING_GAP - 26.0))
	_set_rope_collision()


func _setup_tank(
	frames: SpriteFrames,
	animation_name: StringName,
	canvas_size: Vector2,
	hitbox_size: Vector2
) -> void:
	sprite.visible = false
	animated_sprite.visible = true
	animated_sprite.sprite_frames = frames
	animated_sprite.scale = Vector2(TANK_SCALE, TANK_SCALE)
	# Mantém a base do canvas (rodas do tanque) sobre a linha do chão.
	var bottom_margin := 4.0
	animated_sprite.offset = Vector2(0.0, -(canvas_size.y / 2.0 - bottom_margin))
	animated_sprite.play(animation_name)
	rope_collision.disabled = true
	_set_collision_shape(hitbox_size, Vector2(0.0, -hitbox_size.y / 2.0))


## Adiciona a hitbox vertical da corda: encostar na corda também derruba o
## jogador, então o soldado pendurado só pode ser vencido escorregando por
## baixo (não é possível pular por cima).
func _set_rope_collision() -> void:
	var top := -HANGING_GAP - HANGING_CANVAS_SIZE.y
	var bottom := HANGING_ROPE_BOTTOM
	var shape := RectangleShape2D.new()
	shape.size = Vector2(HANGING_ROPE_WIDTH, bottom - top)
	rope_collision.shape = shape
	rope_collision.position = Vector2(HANGING_ROPE_X, (top + bottom) / 2.0)
	rope_collision.disabled = false


func _set_collision_shape(size: Vector2, center: Vector2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	collision.position = center
	collision.disabled = false


func _on_body_entered(body: Node2D) -> void:
	if _hit_emitted:
		return
	if body is Player:
		_hit_emitted = true
		player_hit.emit()
