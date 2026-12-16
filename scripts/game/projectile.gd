class_name Projectile
extends Node2D
## Foguete da bazooka: nó visual movido manualmente pelo `Game`
## (a colisão com obstáculos é retangular, via `get_hit_rects`).

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# Corpo do foguete apontando para a direita.
	draw_rect(Rect2(-16.0, -6.0, 30.0, 12.0), Color(0.35, 0.5, 0.2))
	draw_colored_polygon(
		PackedVector2Array([Vector2(14.0, -6.0), Vector2(26.0, 0.0), Vector2(14.0, 6.0)]),
		Color(0.85, 0.3, 0.15)
	)
	# Aletas traseiras.
	draw_rect(Rect2(-20.0, -10.0, 6.0, 5.0), Color(0.85, 0.3, 0.15))
	draw_rect(Rect2(-20.0, 5.0, 6.0, 5.0), Color(0.85, 0.3, 0.15))
	# Chama trêmula atrás do foguete.
	var flame := 10.0 + 6.0 * sin(_time * 40.0)
	draw_colored_polygon(
		PackedVector2Array([Vector2(-16.0, -4.0), Vector2(-16.0 - flame, 0.0), Vector2(-16.0, 4.0)]),
		Color(1.0, 0.72, 0.2)
	)
