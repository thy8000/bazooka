extends Node
## Menu principal: cenário em movimento, personagem correndo e botão de início.

const MENU_SCROLL_SPEED := 180.0

@onready var background: ScrollingBackground = $Background
@onready var runner: AnimatedSprite2D = $Runner
@onready var high_score_label: Label = $UI/Root/Center/MenuBox/HighScoreLabel
@onready var start_button: Button = $UI/Root/Center/MenuBox/StartButton

var _starting: bool = false


func _ready() -> void:
	background.scroll_speed = MENU_SCROLL_SPEED
	start_button.pressed.connect(_on_start_pressed)
	high_score_label.text = "RECORDE  %06d" % SaveData.high_score
	get_viewport().size_changed.connect(_layout)
	_layout()
	runner.play(&"run")
	start_button.grab_focus.call_deferred()


func _layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	var ground_y := view_size.y - GameConfig.GROUND_BOTTOM_MARGIN
	var runner_x := clampf(view_size.x * 0.16, 150.0, 260.0)
	runner.position = Vector2(runner_x, ground_y)


func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	var err := get_tree().change_scene_to_file("res://scenes/game.tscn")
	if err != OK:
		_starting = false
		push_error("Não foi possível abrir a cena de jogo (erro %d)." % err)
