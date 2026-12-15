class_name HUD
extends Control
## HUD durante a partida: pontuação atual e recorde.

@onready var score_label: Label = $Margin/TopBar/ScoreLabel
@onready var best_label: Label = $Margin/TopBar/BestLabel


func set_score(value: int) -> void:
	score_label.text = "PONTOS  %06d" % value


func set_high_score(value: int) -> void:
	best_label.text = "RECORDE  %06d" % value
