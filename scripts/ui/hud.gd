class_name HUD
extends Control
## HUD durante a partida: pontuação atual, recorde, botão de pausa,
## dicas contextuais do tutorial e avisos de bônus (quase colisão).

signal pause_requested

const HINT_FADE_IN := 0.18
const HINT_FADE_OUT := 0.35
const BONUS_POP_TIME := 0.18
const BONUS_FADE_TIME := 0.55
const BONUS_FADE_DELAY := 0.15

@onready var score_label: Label = $Margin/TopBar/ScoreLabel
@onready var coins_label: Label = $Margin/TopBar/CoinsLabel
@onready var best_label: Label = $Margin/TopBar/BestLabel
@onready var pause_button: Button = $Margin/TopBar/PauseButton
@onready var hint_label: Label = $HintLabel
@onready var bonus_label: Label = $BonusLabel

var _shown_score: int = -1
var _shown_high_score: int = -1
var _shown_coins: int = -1
var _hint_tween: Tween
var _bonus_tween: Tween


func _ready() -> void:
	hint_label.hide()
	bonus_label.hide()
	AudioManager.bind_button(pause_button)
	pause_button.pressed.connect(func() -> void: pause_requested.emit())


func set_score(value: int) -> void:
	if value == _shown_score:
		return
	_shown_score = value
	score_label.text = "PONTOS  %s" % GameConfig.format_score(value)


func set_high_score(value: int) -> void:
	if value == _shown_high_score:
		return
	_shown_high_score = value
	best_label.text = "RECORDE  %s" % GameConfig.format_score(value)


## Moedas coletadas na corrida atual.
func set_coins(value: int) -> void:
	if value == _shown_coins:
		return
	_shown_coins = value
	coins_label.text = "MOEDAS  %s" % GameConfig.format_score(value)


## Exibe uma dica contextual por alguns segundos, com fade de entrada e saída.
func show_hint(text: String, duration: float) -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	hint_label.text = text
	hint_label.modulate.a = 0.0
	hint_label.show()
	_hint_tween = create_tween()
	_hint_tween.tween_property(hint_label, "modulate:a", 1.0, HINT_FADE_IN)
	_hint_tween.tween_interval(maxf(duration, 0.0))
	_hint_tween.tween_property(hint_label, "modulate:a", 0.0, HINT_FADE_OUT)
	_hint_tween.tween_callback(hint_label.hide)


## Exibe um aviso rápido de bônus (ex.: "+10 QUASE!").
func show_bonus(text: String) -> void:
	if _bonus_tween != null and _bonus_tween.is_valid():
		_bonus_tween.kill()
	bonus_label.text = text
	bonus_label.modulate.a = 1.0
	bonus_label.show()
	bonus_label.pivot_offset = bonus_label.size / 2.0
	bonus_label.scale = Vector2(1.2, 1.2)
	_bonus_tween = create_tween()
	_bonus_tween.set_parallel(true)
	_bonus_tween.tween_property(bonus_label, "scale", Vector2.ONE, BONUS_POP_TIME)
	_bonus_tween.tween_property(bonus_label, "modulate:a", 0.0, BONUS_FADE_TIME).set_delay(BONUS_FADE_DELAY)
	_bonus_tween.chain().tween_callback(bonus_label.hide)


## Esconde imediatamente o aviso de bônus (ex.: ao pausar).
func hide_bonus() -> void:
	if _bonus_tween != null and _bonus_tween.is_valid():
		_bonus_tween.kill()
	bonus_label.hide()
