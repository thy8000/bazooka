class_name TutorialCoach
extends RefCounted
## Regras puras do tutorial contextual: decide quais dicas devem aparecer em
## um evento de spawn (primeiro obstáculo, primeiro pendurado, início da
## prorrogação). Quem verifica se a dica já foi vista e a exibe é o `Game`.

const HINT_DURATION := 2.4
const HINT_JUMP := "jump"
const HINT_SLIDE := "slide"
const HINT_DASH := "dash"
const TEXT_JUMP := "Deslize para cima para pular"
const TEXT_SLIDE := "Deslize para baixo para escorregar"
const TEXT_DASH := "No ar, deslize para baixo para cair rápido"


## Retorna as dicas candidatas para este spawn, em ordem de exibição.
## Cada item é um Dictionary `{ "id": String, "text": String }`.
static func hints_for(obstacle_type: String, spawned_count: int, is_overtime: bool) -> Array[Dictionary]:
	var hints: Array[Dictionary] = []
	if obstacle_type == ObstacleTypes.HANGING:
		hints.append({"id": HINT_SLIDE, "text": TEXT_SLIDE})
	elif spawned_count == 1:
		hints.append({"id": HINT_JUMP, "text": TEXT_JUMP})
	if is_overtime:
		hints.append({"id": HINT_DASH, "text": TEXT_DASH})
	return hints
