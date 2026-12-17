extends Node
## Menu principal: cenário em movimento, personagem correndo e botão de início.

const MENU_SCROLL_SPEED := 180.0

@onready var background: ScrollingBackground = $Background
@onready var runner: AnimatedSprite2D = $Runner
@onready var high_score_label: Label = $UI/Root/Center/MenuBox/HighScoreLabel
@onready var wallet_label: Label = $UI/Root/Center/MenuBox/WalletLabel
@onready var start_button: Button = $UI/Root/Center/MenuBox/StartButton
@onready var shop_button: Button = $UI/Root/Center/MenuBox/ShopButton
@onready var missions_button: Button = $UI/Root/Center/MenuBox/MissionsButton
@onready var stats_button: Button = $UI/Root/Center/MenuBox/StatsButton
@onready var settings_button: Button = $UI/Root/Center/MenuBox/SettingsButton
@onready var keyboard_hint_label: Label = $UI/Root/Center/MenuBox/KeyboardHintLabel
@onready var meta_menu: MetaMenu = $UI/MetaMenu

var _starting: bool = false


func _ready() -> void:
	get_tree().paused = false
	background.scroll_speed = MENU_SCROLL_SPEED
	AudioManager.bind_button(start_button)
	start_button.pressed.connect(_on_start_pressed)
	AudioManager.bind_button(shop_button)
	shop_button.pressed.connect(func() -> void: meta_menu.open_mode(MetaMenu.MODE_SHOP))
	AudioManager.bind_button(missions_button)
	missions_button.pressed.connect(func() -> void: meta_menu.open_mode(MetaMenu.MODE_MISSIONS))
	AudioManager.bind_button(stats_button)
	stats_button.pressed.connect(func() -> void: meta_menu.open_mode(MetaMenu.MODE_STATS))
	AudioManager.bind_button(settings_button)
	settings_button.pressed.connect(func() -> void: meta_menu.open_mode(MetaMenu.MODE_SETTINGS))
	meta_menu.closed.connect(_refresh_labels)
	meta_menu.skin_changed.connect(_apply_skin)
	SceneTransition.transition_failed.connect(_on_transition_failed)
	_refresh_labels()
	_apply_skin(SaveData.get_equipped_skin())
	if DisplayServer.is_touchscreen_available():
		# Em celular/tablet a dica de teclado não se aplica e libera espaço.
		keyboard_hint_label.hide()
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


func _refresh_labels() -> void:
	wallet_label.text = "MOEDAS  %s" % GameConfig.format_score(SaveData.wallet_coins)
	high_score_label.text = "RECORDE  %s" % GameConfig.format_score(SaveData.high_score)


func _apply_skin(skin_id: String) -> void:
	runner.modulate = SkinCatalog.skin_color(skin_id)
