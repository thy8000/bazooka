class_name PowerUp
extends Area2D
## Power-up coletável: escudo (absorve um golpe), bazooka (dano temporário)
## ou ímã (atraí moedas). Desenho placeholder por `_draw`, substituível por
## sprite do designer mantendo `kind`/`setup`/sinal.

signal collected(kind: Kind)

enum Kind { SHIELD, BAZOOKA, MAGNET }

const RADIUS := 26.0
const DESPAWN_X := -520.0

const KIND_COLORS := {
	Kind.SHIELD: Color(0.3, 0.65, 1.0),
	Kind.BAZOOKA: Color(0.95, 0.45, 0.2),
	Kind.MAGNET: Color(0.75, 0.35, 0.95),
}

var kind: Kind = Kind.SHIELD
var move_speed: float = 0.0
var taken: bool = false

var _time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func setup(powerup_kind: Kind, start_x: float, center_y: float, speed: float) -> void:
	kind = powerup_kind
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
	_time += delta
	queue_redraw()


func _draw() -> void:
	var bob := sin(_time * 3.0) * 4.0
	var center := Vector2(0.0, bob)
	var color: Color = KIND_COLORS[kind]
	# Medalha de fundo do ícone.
	draw_circle(center, RADIUS, color)
	draw_arc(center, RADIUS, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.55), 3.0)
	match kind:
		Kind.SHIELD:
			_draw_shield(center)
		Kind.BAZOOKA:
			_draw_bazooka(center)
		Kind.MAGNET:
			_draw_magnet(center)


func _draw_shield(center: Vector2) -> void:
	var points := PackedVector2Array([
		center + Vector2(-11.0, -12.0),
		center + Vector2(11.0, -12.0),
		center + Vector2(11.0, 2.0),
		center + Vector2(0.0, 14.0),
		center + Vector2(-11.0, 2.0),
	])
	draw_colored_polygon(points, Color(1.0, 1.0, 1.0, 0.92))


func _draw_bazooka(center: Vector2) -> void:
	# Tubo diagonal com boca mais larga na ponta.
	var tube := Rect2(center + Vector2(-13.0, -5.0), Vector2(24.0, 10.0))
	draw_rect(tube, Color(1.0, 1.0, 1.0, 0.92))
	draw_rect(Rect2(center + Vector2(9.0, -7.0), Vector2(6.0, 14.0)), Color(1.0, 1.0, 1.0, 0.92))
	draw_rect(Rect2(center + Vector2(-6.0, -11.0), Vector2(5.0, 7.0)), Color(1.0, 1.0, 1.0, 0.92))


func _draw_magnet(center: Vector2) -> void:
	# Ferradura: arco grosso com pontas brancas.
	draw_arc(center + Vector2(0.0, -2.0), 10.0, PI, TAU, 24, Color(1.0, 1.0, 1.0, 0.92), 7.0)
	draw_rect(Rect2(center + Vector2(-13.5, -2.0), Vector2(7.0, 12.0)), Color(1.0, 1.0, 1.0, 0.92))
	draw_rect(Rect2(center + Vector2(6.5, -2.0), Vector2(7.0, 12.0)), Color(1.0, 1.0, 1.0, 0.92))


func _on_body_entered(body: Node2D) -> void:
	if taken:
		return
	if body is Player:
		taken = true
		collected.emit(kind)
		queue_free()
