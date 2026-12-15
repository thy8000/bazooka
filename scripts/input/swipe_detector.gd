class_name SwipeDetector
extends RefCounted
## Reconhecedor puro de gestos de swipe (toque ou mouse).
##
## Mantém o estado de um único ponteiro ativo e traduz o deslocamento em uma
## ação (`JUMP` ou `SLIDE`). Não depende de cena, jogador ou engine de input,
## o que permite testar a lógica de gestos isoladamente.
##
## Regras:
## - só um ponteiro é acompanhado por vez;
## - o gesto exige deslocamento total >= `min_distance` e predominantemente
##   vertical (`|dy| >= |dx|`);
## - cada toque gera no máximo uma ação;
## - um swipe horizontal que ultrapassa o limiar é consumido sem ação;
## - soltar o dedo também resolve o gesto (dispositivos que não emitem drag).

enum Action { NONE, JUMP, SLIDE }

const DEFAULT_MIN_DISTANCE := 45.0
## Índice reservado para eventos de mouse (toques usam índices >= 0).
const MOUSE_POINTER_ID := -2
const NO_POINTER_ID := -1

var min_distance: float = DEFAULT_MIN_DISTANCE

var _active: bool = false
var _pointer_id: int = NO_POINTER_ID
var _start_position: Vector2 = Vector2.ZERO
var _consumed: bool = false


## Começa a acompanhar um ponteiro. Retorna false se já houver um ativo.
func begin(position: Vector2, pointer_id: int) -> bool:
	if _active:
		return false
	_active = true
	_pointer_id = pointer_id
	_start_position = position
	_consumed = false
	return true


## Atualiza o ponteiro durante o arrasto. Retorna a ação reconhecida, se houver.
func update(position: Vector2) -> Action:
	if not _active or _consumed:
		return Action.NONE
	var delta := position - _start_position
	if delta.length() < min_distance:
		return Action.NONE
	_consumed = true
	return _action_from_delta(delta)


## Finaliza o ponteiro (soltar o dedo/botão). Também resolve um swipe que não
## tenha recebido eventos de drag e sempre limpa o estado.
func end(position: Vector2) -> Action:
	if not _active:
		return Action.NONE
	var action := Action.NONE
	if not _consumed:
		var delta := position - _start_position
		if delta.length() >= min_distance:
			action = _action_from_delta(delta)
	cancel()
	return action


## Cancela o gesto atual (perda de foco, colisão, troca de estado).
func cancel() -> void:
	_active = false
	_pointer_id = NO_POINTER_ID
	_start_position = Vector2.ZERO
	_consumed = false


## Verdadeiro enquanto há um ponteiro sendo acompanhado.
func is_active() -> bool:
	return _active


## Verdadeiro se o ponteiro sendo acompanhado é `pointer_id`.
func tracks(pointer_id: int) -> bool:
	return _active and _pointer_id == pointer_id


## ID do ponteiro ativo, ou `NO_POINTER_ID` se nenhum.
func get_pointer_id() -> int:
	return _pointer_id


## Converte um deslocamento já validado em ação. Gestos horizontais não agem.
func _action_from_delta(delta: Vector2) -> Action:
	if absf(delta.y) < absf(delta.x):
		return Action.NONE
	if delta.y < 0.0:
		return Action.JUMP
	return Action.SLIDE
