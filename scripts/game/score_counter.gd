class_name ScoreCounter
extends RefCounted
## Contador puro de pontuação da corrida: distância percorrida (px)
## convertida em pontos + bônus (quase colisões, explosões).

var distance: float = 0.0
var bonus_score: int = 0


func reset() -> void:
	distance = 0.0
	bonus_score = 0


func add_distance(delta_distance: float) -> void:
	if delta_distance > 0.0:
		distance += delta_distance


func add_bonus(points: int) -> void:
	if points > 0:
		bonus_score += points


func get_score() -> int:
	return int(distance * (1.0 / StatsRules.PIXELS_PER_METER)) + bonus_score
