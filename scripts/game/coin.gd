class_name Coin
extends Area2D
## Moeda coletável da corrida. Move-se com o mundo (como os obstáculos),
## gira desenhando um disco dourado e é recolhida ao encostar no jogador.

signal collected

const RADIUS := 15.0
const DESPAWN_X := -520.0
const GOLD := Color(1.0, 0.84, 0.25)
const GOLD_DARK := Color(0.78, 0.58, 0.12)
const GOLD_LIGHT := Color(1.0, 0.94, 0.55)

var move_speed: float = 0.0
var taken: bool = false

var _spin_time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func setup(start_x: float, center_y: float, speed: float) -> void:
	position = Vector2(start_x, center_y)
	move_speed = speed
	taken = false


func _physics_process(delta: float) -> void:
	if taken:
		return
	if move_speed > 0.0:
		position.x -= move_speed * delta
	if position.x < DESPAWN_X:
		queue_free()


func _process(delta: float) -> void:
	_spin_time += delta
	queue_redraw()


func _draw() -> void:
	var squash := 0.35 + 0.65 * absf(cos(_spin_time * 4.0))
	var center := Vector2.ZERO
	draw_circle(center, RADIUS, GOLD)
	draw_arc(center, RADIUS, 0.0, TAU, 32, GOLD_DARK, 3.0)
	# Face interna e brilho acompanham o giro da moeda.
	draw_circle(center, RADIUS * 0.68 * squash, GOLD_LIGHT)
	draw_circle(center + Vector2(-RADIUS * 0.32 * squash, -RADIUS * 0.35), RADIUS * 0.2, Color(1.0, 1.0, 1.0, 0.75))


func _on_body_entered(body: Node2D) -> void:
	if taken:
		return
	if body is Player:
		taken = true
		collected.emit()
		queue_free()
