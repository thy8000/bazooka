class_name HUD
extends Control
## HUD durante a partida: pontuação atual e recorde.

@onready var score_label: Label = $Margin/TopBar/ScoreLabel
@onready var best_label: Label = $Margin/TopBar/BestLabel

var _shown_score: int = -1
var _shown_high_score: int = -1


func set_score(value: int) -> void:
	if value == _shown_score:
		return
	_shown_score = value
	score_label.text = "PONTOS  %06d" % value


func set_high_score(value: int) -> void:
	if value == _shown_high_score:
		return
	_shown_high_score = value
	best_label.text = "RECORDE  %06d" % value
