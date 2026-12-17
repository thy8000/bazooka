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


## Resultado tipado de uma avaliação de passagem.
class Result:
	extends RefCounted

	var points: int
	var label: String
	var play_sound: bool

	func _init(result_points: int, result_label: String, result_play_sound: bool) -> void:
		points = result_points
		label = result_label
		play_sound = result_play_sound


## Folga vertical entre dois retângulos: 0 se há sobreposição vertical,
## positiva nos demais casos.
static func vertical_gap(a: Rect2, b: Rect2) -> float:
	if a.end.y <= b.position.y:
		return b.position.y - a.end.y
	if b.end.y <= a.position.y:
		return a.position.y - b.end.y
	return 0.0


## Avalia o bônus de uma passagem concluída. Folga zerada (colisão), infinita
## (passagem não amostrada) ou maior que a faixa de quase colisão de um
## escorregão rendem 0 pontos.
static func evaluate(clearance: float, is_hanging: bool) -> Result:
	if clearance <= 0.0 or is_inf(clearance):
		return Result.new(0, "", false)
	if is_hanging:
		if clearance <= SLIDE_NEAR_MISS_GAP:
			return Result.new(SLIDE_NEAR_MISS_BONUS, SLIDE_NEAR_MISS_LABEL, true)
		return Result.new(0, "", false)
	if clearance <= JUMP_NEAR_GAP:
		return Result.new(JUMP_BONUS_NEAR, JUMP_LABEL_NEAR, true)
	if clearance <= JUMP_MEDIUM_GAP:
		return Result.new(JUMP_BONUS_MEDIUM, JUMP_LABEL_MEDIUM, false)
	return Result.new(JUMP_BONUS_LONG, JUMP_LABEL_LONG, false)
