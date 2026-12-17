class_name Collectible
extends Area2D
## Base dos coletáveis que rolam com o mundo (moeda, power-up): movimento
## horizontal compartilhado, despawn, congelamento no Game Over e detecção de
## contato com o jogador. Subclasses definem aparência e o efeito da coleta.

const DESPAWN_X := GameConfig.DESPAWN_X

var move_speed: float = 0.0
var taken: bool = false
## Tempo de animação visual (acumulado em `_process`).
var _time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if taken:
		return
	if move_speed > 0.0:
		position.x -= move_speed * delta
	if position.x < DESPAWN_X:
		queue_free()


func _process(delta: float) -> void:
	_time += delta
	# Coletáveis criados além da borda direita só precisam redesenhar quando
	# entram na área visível (economiza comandos de desenho de moedas fora da tela).
	var view_width := get_viewport().get_visible_rect().size.x
	if position.x >= -80.0 and position.x <= view_width + 100.0:
		queue_redraw()


## Congela movimento e animação (ex.: Game Over).
func freeze() -> void:
	move_speed = 0.0
	set_physics_process(false)
	set_process(false)


func _on_body_entered(body: Node2D) -> void:
	if taken:
		return
	if body is Player:
		taken = true
		_collect()


func _collect() -> void:
	queue_free()
