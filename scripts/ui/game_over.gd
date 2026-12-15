class_name GameOver
extends Control
## Painel de fim de partida com pontuação, recorde e opções de reinício.

signal restart_requested
signal menu_requested

@onready var score_label: Label = $Center/Panel/Margin/VBox/ScoreLabel
@onready var best_label: Label = $Center/Panel/Margin/VBox/BestLabel
@onready var new_record_label: Label = $Center/Panel/Margin/VBox/NewRecordLabel
@onready var restart_button: Button = $Center/Panel/Margin/VBox/RestartButton
@onready var menu_button: Button = $Center/Panel/Margin/VBox/MenuButton


func _ready() -> void:
	hide()
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	menu_button.pressed.connect(func() -> void: menu_requested.emit())


func show_result(final_score: int, high_score: int, is_new_record: bool) -> void:
	score_label.text = "PONTUAÇÃO  %d" % final_score
	best_label.text = "RECORDE  %d" % high_score
	new_record_label.visible = is_new_record
	show()
	restart_button.grab_focus.call_deferred()
