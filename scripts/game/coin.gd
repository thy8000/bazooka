class_name Coin
extends Collectible
## Moeda coletável da corrida. Herda movimento/despawn de `Collectible` e
## desenha um disco dourado girando via `_draw`.

signal collected

const RADIUS := 15.0
const GOLD := Color(1.0, 0.84, 0.25)
const GOLD_DARK := Color(0.78, 0.58, 0.12)
const GOLD_LIGHT := Color(1.0, 0.94, 0.55)


func setup(start_x: float, center_y: float, speed: float) -> void:
	position = Vector2(start_x, center_y)
	move_speed = speed
	taken = false


func _draw() -> void:
	var squash := 0.35 + 0.65 * absf(cos(_time * 4.0))
	var center := Vector2.ZERO
	draw_circle(center, RADIUS, GOLD)
	draw_arc(center, RADIUS, 0.0, TAU, 32, GOLD_DARK, 3.0)
	# Face interna e brilho acompanham o giro da moeda.
	draw_circle(center, RADIUS * 0.68 * squash, GOLD_LIGHT)
	draw_circle(center + Vector2(-RADIUS * 0.32 * squash, -RADIUS * 0.35), RADIUS * 0.2, Color(1.0, 1.0, 1.0, 0.75))


func _collect() -> void:
	collected.emit()
	queue_free()
