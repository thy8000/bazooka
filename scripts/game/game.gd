extends Node2D
## Cena principal de gameplay: coordena jogador, cenário, obstáculos,
## pontuação, gestos de toque/teclado e a transição para o Game Over.

enum State { PLAYING, GAME_OVER }

const PLAYER_X_RATIO := 0.16
const PLAYER_X_MIN := 150.0
const PLAYER_X_MAX := 260.0
const SWIPE_MIN_DISTANCE := 45.0

const MOUSE_POINTER_INDEX := -2
const NO_POINTER_INDEX := -1

@onready var background: ScrollingBackground = $Background
@onready var obstacles_root: Node2D = $Obstacles
@onready var spawner: ObstacleSpawner = $Spawner
@onready var player: Player = $Player
@onready var hud: HUD = $UI/HUD
@onready var game_over: GameOver = $UI/GameOver

var state: State = State.PLAYING
var score: int = 0

var _ground_y: float = GameConfig.VIEW_HEIGHT - GameConfig.GROUND_BOTTOM_MARGIN
var _pointer_down: bool = false
var _pointer_index: int = NO_POINTER_INDEX
var _pointer_start: Vector2 = Vector2.ZERO
var _pointer_consumed: bool = false
var _leaving: bool = false


func _ready() -> void:
	background.scroll_speed = 0.0
	game_over.hide()
	game_over.restart_requested.connect(_on_restart_requested)
	game_over.menu_requested.connect(_on_menu_requested)
	spawner.obstacle_spawned.connect(_on_obstacle_spawned)
	get_viewport().size_changed.connect(_on_viewport_resized)

	_update_layout()
	hud.set_score(0)
	hud.set_high_score(SaveData.high_score)
	spawner.start(obstacles_root, _ground_y, _view_width())
	background.scroll_speed = spawner.current_speed


func _physics_process(_delta: float) -> void:
	if state != State.PLAYING:
		return
	score = spawner.get_score()
	hud.set_score(score)
	background.scroll_speed = spawner.current_speed


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
		return

	if state != State.PLAYING:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_pointer(event.position, event.index)
		elif event.index == _pointer_index:
			_end_pointer(event.position)
	elif event is InputEventScreenDrag:
		if event.index == _pointer_index:
			_update_pointer(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_pointer(event.position, MOUSE_POINTER_INDEX)
		elif _pointer_index == MOUSE_POINTER_INDEX:
			_end_pointer(event.position)
	elif event is InputEventMouseMotion and _pointer_index == MOUSE_POINTER_INDEX:
		_update_pointer(event.position)


func _handle_key(keycode: Key) -> void:
	match state:
		State.PLAYING:
			if keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W:
				player.jump()
			elif keycode == KEY_DOWN or keycode == KEY_S:
				player.slide()
		State.GAME_OVER:
			if keycode == KEY_R:
				_on_restart_requested()
			elif keycode == KEY_ESCAPE:
				_on_menu_requested()


func _begin_pointer(position: Vector2, index: int) -> void:
	if _pointer_down:
		return
	_pointer_down = true
	_pointer_index = index
	_pointer_start = position
	_pointer_consumed = false


func _update_pointer(position: Vector2) -> void:
	if not _pointer_down or _pointer_consumed or state != State.PLAYING:
		return
	var delta := position - _pointer_start
	if delta.length() < SWIPE_MIN_DISTANCE:
		return
	_pointer_consumed = true
	if absf(delta.y) >= absf(delta.x):
		if delta.y < 0.0:
			player.jump()
		else:
			player.slide()


func _end_pointer(position: Vector2) -> void:
	if not _pointer_down:
		return
	# Alguns dispositivos podem entregar o toque completo sem eventos de drag.
	if not _pointer_consumed and state == State.PLAYING:
		var delta := position - _pointer_start
		if delta.length() >= SWIPE_MIN_DISTANCE and absf(delta.y) >= absf(delta.x):
			if delta.y < 0.0:
				player.jump()
			else:
				player.slide()
	_reset_pointer()


func _on_obstacle_spawned(obstacle: Obstacle) -> void:
	obstacle.player_hit.connect(_on_player_hit)


func _on_player_hit() -> void:
	if state != State.PLAYING:
		return
	score = spawner.get_score()
	state = State.GAME_OVER
	_reset_pointer()

	spawner.stop()
	background.scroll_speed = 0.0
	player.freeze()

	var is_new_record := SaveData.submit_score(score)
	hud.set_score(score)
	hud.set_high_score(SaveData.high_score)
	game_over.show_result(score, SaveData.high_score, is_new_record)


func _on_restart_requested() -> void:
	if _leaving:
		return
	_leaving = true
	var err := get_tree().reload_current_scene()
	if err != OK:
		_leaving = false
		push_error("Não foi possível reiniciar a partida (erro %d)." % err)


func _on_menu_requested() -> void:
	if _leaving:
		return
	_leaving = true
	var err := get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	if err != OK:
		_leaving = false
		push_error("Não foi possível abrir o menu principal (erro %d)." % err)


func _reset_pointer() -> void:
	_pointer_down = false
	_pointer_index = NO_POINTER_INDEX
	_pointer_consumed = false


func _notification(what: int) -> void:
	# Se o app perder o foco com o dedo na tela, o evento de soltar pode nunca
	# chegar; limpar o estado evita que os controles fiquem travados.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_reset_pointer()


func _on_viewport_resized() -> void:
	_update_layout()


func _update_layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	_ground_y = view_size.y - GameConfig.GROUND_BOTTOM_MARGIN

	if player != null:
		player.position.x = _player_x(view_size.x)
		player.set_ground_y(_ground_y)

	if spawner != null:
		spawner.set_layout(_ground_y, view_size.x)

	if obstacles_root != null:
		for child in obstacles_root.get_children():
			if child is Obstacle:
				child.position.y = _ground_y


func _view_width() -> float:
	return get_viewport().get_visible_rect().size.x


func _player_x(view_width: float) -> float:
	return clampf(view_width * PLAYER_X_RATIO, PLAYER_X_MIN, PLAYER_X_MAX)
