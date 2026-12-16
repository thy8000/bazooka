extends Node
## Menu principal: cenário em movimento, personagem correndo e botão de início.

const MENU_SCROLL_SPEED := 180.0

@onready var background: ScrollingBackground = $Background
@onready var runner: AnimatedSprite2D = $Runner
@onready var high_score_label: Label = $UI/Root/Center/MenuBox/HighScoreLabel
@onready var start_button: Button = $UI/Root/Center/MenuBox/StartButton

var _starting: bool = false


func _ready() -> void:
	get_tree().paused = false
	background.scroll_speed = MENU_SCROLL_SPEED
	AudioManager.bind_button(start_button)
	start_button.pressed.connect(_on_start_pressed)
	SceneTransition.transition_failed.connect(_on_transition_failed)
	high_score_label.text = "RECORDE  %s" % GameConfig.format_score(SaveData.high_score)
	get_viewport().size_changed.connect(_layout)
	_layout()
	runner.play(&"run")
	start_button.grab_focus.call_deferred()
	AudioManager.play_music(&"menu")


func _layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	runner.position = Vector2(GameConfig.player_x_for(view_size.x), GameConfig.ground_y_for(view_size.y))


func _on_start_pressed() -> void:
	if _starting or SceneTransition.is_transitioning():
		return
	_starting = true
	SceneTransition.change_scene(GameConfig.SCENE_GAME)


func _on_transition_failed() -> void:
	_starting = false
