class_name PassBonus
extends RefCounted
## Cálculo puro do bônus de passagem de um obstáculo pelo jogador.
##
## Recebe a menor folga vertical (px) durante a sobreposição horizontal e diz
## quantos pontos valem e qual rótulo exibir. Não depende de cena, HUD ou áudio
## (quem aplica os efeitos é o `Game`), o que permite testar as faixas
## isoladamente, sem instanciar a partida inteira.

## Quase colisão ao escorregar por baixo do soldado pendurado.
const SLIDE_NEAR_MISS_GAP := 44.0
const SLIDE_NEAR_MISS_BONUS := 10
const SLIDE_NEAR_MISS_LABEL := "QUASE!"

## Bônus de pulo por faixa de folga: quanto menor a folga, mais arriscado o
## pulo e maior o bônus.
const JUMP_NEAR_GAP := 60.0
const JUMP_MEDIUM_GAP := 110.0
const JUMP_BONUS_NEAR := 30
const JUMP_BONUS_MEDIUM := 15
const JUMP_BONUS_LONG := 5
const JUMP_LABEL_NEAR := "PULO NO LIMITE!"
const JUMP_LABEL_MEDIUM := "PULO APERTADO"
const JUMP_LABEL_LONG := "PULO SEGURO"


## Folga vertical entre dois retângulos: 0 se há sobreposição vertical,
## positiva nos demais casos.
static func vertical_gap(a: Rect2, b: Rect2) -> float:
	if a.end.y <= b.position.y:
		return b.position.y - a.end.y
	if b.end.y <= a.position.y:
		return a.position.y - b.end.y
	return 0.0


## Avalia o bônus de uma passagem concluída.
## Retorna Dictionary com `points` (int), `label` (String) e `play_sound` (bool).
## Folga zerada (colisão), infinita (passagem não amostrada) ou maior que a
## faixa de quase colisão de um escorregão rendem 0 pontos.
static func evaluate(clearance: float, is_hanging: bool) -> Dictionary:
	var result := {"points": 0, "label": "", "play_sound": false}
	if clearance <= 0.0 or is_inf(clearance):
		return result
	if is_hanging:
		if clearance <= SLIDE_NEAR_MISS_GAP:
			result.points = SLIDE_NEAR_MISS_BONUS
			result.label = SLIDE_NEAR_MISS_LABEL
			result.play_sound = true
		return result
	if clearance <= JUMP_NEAR_GAP:
		result.points = JUMP_BONUS_NEAR
		result.label = JUMP_LABEL_NEAR
		result.play_sound = true
	elif clearance <= JUMP_MEDIUM_GAP:
		result.points = JUMP_BONUS_MEDIUM
		result.label = JUMP_LABEL_MEDIUM
	else:
		result.points = JUMP_BONUS_LONG
		result.label = JUMP_LABEL_LONG
	return result
