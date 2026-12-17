class_name PowerUp
extends Collectible
## Power-up coletável: escudo (absorve um golpe), bazooka (dano temporário)
## ou ímã (atrai moedas). Herda movimento/despawn de `Collectible`; ícones são
## placeholders por `_draw`, substituíveis por sprite mantendo a API.

signal collected(kind: Kind)

enum Kind { SHIELD, BAZOOKA, MAGNET }

const RADIUS := 26.0

const KIND_COLORS := {
	Kind.SHIELD: Color(0.3, 0.65, 1.0),
	Kind.BAZOOKA: Color(0.95, 0.45, 0.2),
	Kind.MAGNET: Color(0.75, 0.35, 0.95),
}

var _shield_points: PackedVector2Array = PackedVector2Array([
	Vector2(-11.0, -12.0), Vector2(11.0, -12.0), Vector2(11.0, 2.0),
	Vector2(0.0, 14.0), Vector2(-11.0, 2.0),
])
var _bazooka_rects: Array[Rect2] = [
	Rect2(-13.0, -5.0, 24.0, 10.0),
	Rect2(9.0, -7.0, 6.0, 14.0),
	Rect2(-6.0, -11.0, 5.0, 7.0),
]
var _magnet_arc_points: PackedVector2Array = PackedVector2Array()
var kind: Kind = Kind.SHIELD


func _init() -> void:
	# Pontos do arco da ferradura do ímã (ângulo de PI a TAU, centro 0,-2).
	for i in 25:
		var angle := PI + PI * float(i) / 24.0
		_magnet_arc_points.append(Vector2(cos(angle) * 10.0, -2.0 + sin(angle) * 10.0))


func setup(powerup_kind: Kind, start_x: float, center_y: float, speed: float) -> void:
	kind = powerup_kind
	position = Vector2(start_x, center_y)
	move_speed = speed
	taken = false


func _draw() -> void:
	var center := Vector2(0.0, sin(_time * 3.0) * 4.0)
	var color: Color = KIND_COLORS[kind]
	draw_set_transform(center, 0.0, Vector2.ONE)
	# Medalha de fundo do ícone.
	draw_circle(Vector2.ZERO, RADIUS, color)
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.55), 3.0)
	match kind:
		Kind.SHIELD:
			draw_colored_polygon(_shield_points, Color(1.0, 1.0, 1.0, 0.92))
		Kind.BAZOOKA:
			for rect in _bazooka_rects:
				draw_rect(rect, Color(1.0, 1.0, 1.0, 0.92))
		Kind.MAGNET:
			draw_polyline(_magnet_arc_points, Color(1.0, 1.0, 1.0, 0.92), 7.0)
			draw_rect(Rect2(-13.5, -2.0, 7.0, 12.0), Color(1.0, 1.0, 1.0, 0.92))
			draw_rect(Rect2(6.5, -2.0, 7.0, 12.0), Color(1.0, 1.0, 1.0, 0.92))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _collect() -> void:
	collected.emit(kind)
	queue_free()
