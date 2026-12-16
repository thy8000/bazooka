class_name GameOver
extends Control
## Painel de fim de partida com pontuação, recorde e opções de reinício.

signal restart_requested
signal menu_requested

const FADE_IN_TIME := 0.25

@onready var score_label: Label = $Center/Panel/Margin/VBox/ScoreLabel
@onready var best_label: Label = $Center/Panel/Margin/VBox/BestLabel
@onready var new_record_label: Label = $Center/Panel/Margin/VBox/NewRecordLabel
@onready var medals_label: Label = $Center/Panel/Margin/VBox/MedalsLabel
@onready var restart_button: Button = $Center/Panel/Margin/VBox/RestartButton
@onready var menu_button: Button = $Center/Panel/Margin/VBox/MenuButton

var _appear_tween: Tween


func _ready() -> void:
	hide()
	AudioManager.bind_button(restart_button)
	AudioManager.bind_button(menu_button)
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	menu_button.pressed.connect(func() -> void: menu_requested.emit())


func show_result(final_score: int, high_score: int, is_new_record: bool, medal_text: String = "") -> void:
	score_label.text = "PONTUAÇÃO  %s" % GameConfig.format_score(final_score)
	best_label.text = "RECORDE  %s" % GameConfig.format_score(high_score)
	new_record_label.visible = is_new_record
	medals_label.visible = medal_text != ""
	medals_label.text = "MEDALHA  %s" % medal_text.to_upper()
	show()
	restart_button.grab_focus.call_deferred()
	_play_appear_animation()


func _play_appear_animation() -> void:
	if _appear_tween != null and _appear_tween.is_valid():
		_appear_tween.kill()
	modulate.a = 0.0
	_appear_tween = create_tween()
	_appear_tween.tween_property(self, "modulate:a", 1.0, FADE_IN_TIME)
