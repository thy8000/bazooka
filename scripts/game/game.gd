extends Node2D
## Cena principal de gameplay: coordena jogador, cenário, obstáculos,
## pontuação, feedback (áudio, partículas, tremor), gestos de toque/teclado,
## pausa, tutorial contextual e a transição para o Game Over.

enum State { PLAYING, GAME_OVER, PAUSED }

## Quase colisão: distância vertical máxima (px) entre as hitboxes no momento
## em que o obstáculo termina de passar pelo jogador para contar o bônus.
const NEAR_MISS_GAP := 44.0
const NEAR_MISS_BONUS := 10
## Tremor de tela e flash no impacto da colisão.
const HIT_SHAKE_STRENGTH := 14.0
const HIT_SHAKE_DURATION := 0.35
const IMPACT_FLASH_COLOR := Color(1.0, 0.86, 0.7, 0.55)
const IMPACT_FLASH_DURATION := 0.28
## Vibração no Android (ms): leve no dash e mais forte na colisão.
const DASH_VIBRATION_MS := 18
const HIT_VIBRATION_MS := 120
## Dica contextual exibida por alguns segundos.
const TUTORIAL_HINT_DURATION := 2.4
## Atraso do som de novo recorde para não competir com o som de colisão.
const NEW_RECORD_SFX_DELAY := 0.3
const TUTORIAL_TEXT_JUMP := "Deslize para cima para pular"
const TUTORIAL_TEXT_SLIDE := "Deslize para baixo para escorregar"
const TUTORIAL_TEXT_DASH := "No ar, deslize para baixo para cair rápido"

@onready var background: ScrollingBackground = $Background
@onready var obstacles_root: Node2D = $Obstacles
@onready var spawner: ObstacleSpawner = $Spawner
@onready var player: Player = $Player
@onready var shake_camera: ScreenShake = $ShakeCamera
@onready var hud: HUD = $UI/HUD
@onready var game_over: GameOver = $UI/GameOver
@onready var pause_menu: PauseMenu = $UI/PauseMenu
@onready var impact_flash: ColorRect = $UI/ImpactFlash

var state: State = State.PLAYING
var score: int = 0

var _ground_y: float = GameConfig.ground_y_for(GameConfig.VIEW_HEIGHT)
var _swipe := SwipeDetector.new()
var _leaving: bool = false
var _spawned_count: int = 0
var _flash_tween: Tween


func _ready() -> void:
	get_tree().paused = false
	background.scroll_speed = 0.0
	game_over.hide()
	pause_menu.hide()
	impact_flash.color = Color(IMPACT_FLASH_COLOR.r, IMPACT_FLASH_COLOR.g, IMPACT_FLASH_COLOR.b, 0.0)
	game_over.restart_requested.connect(_on_restart_requested)
	game_over.menu_requested.connect(_on_menu_requested)
	pause_menu.resume_requested.connect(resume)
	pause_menu.restart_requested.connect(_on_restart_requested)
	pause_menu.menu_requested.connect(_on_menu_requested)
	hud.pause_requested.connect(pause)
	spawner.obstacle_spawned.connect(_on_obstacle_spawned)
	get_viewport().size_changed.connect(_on_viewport_resized)
	SceneTransition.transition_failed.connect(_on_transition_failed)
	_connect_player_feedback()

	_update_layout()
	hud.set_score(0)
	hud.set_high_score(SaveData.high_score)
	spawner.start(obstacles_root, _ground_y, _view_width())
	background.scroll_speed = spawner.current_speed
	AudioManager.play_music(&"run")


func _connect_player_feedback() -> void:
	player.jumped.connect(func() -> void: AudioManager.play_sfx(&"jump", 0.05))
	player.landed.connect(func() -> void: AudioManager.play_sfx(&"land", 0.06))
	player.slide_started.connect(func() -> void: AudioManager.play_sfx(&"slide", 0.05))
	player.dash_started.connect(_on_player_dash)


func _physics_process(_delta: float) -> void:
	if state != State.PLAYING:
		return
	_check_near_misses()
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
		elif _swipe.tracks(event.index):
			_end_pointer(event.position)
	elif event is InputEventScreenDrag:
		if _swipe.tracks(event.index):
			_update_pointer(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_pointer(event.position, SwipeDetector.MOUSE_POINTER_ID)
		elif _swipe.tracks(SwipeDetector.MOUSE_POINTER_ID):
			_end_pointer(event.position)
	elif event is InputEventMouseMotion and _swipe.tracks(SwipeDetector.MOUSE_POINTER_ID):
		_update_pointer(event.position)


func _handle_key(keycode: Key) -> void:
	match state:
		State.PLAYING:
			if keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W:
				player.jump()
			elif keycode == KEY_DOWN or keycode == KEY_S:
				player.slide()
			elif keycode == KEY_ESCAPE or keycode == KEY_P:
				pause()
		State.GAME_OVER:
			if keycode == KEY_R:
				_on_restart_requested()
			elif keycode == KEY_ESCAPE:
				_on_menu_requested()


func _begin_pointer(position: Vector2, index: int) -> void:
	_swipe.begin(position, index)


func _update_pointer(position: Vector2) -> void:
	if state != State.PLAYING:
		return
	_apply_swipe_action(_swipe.update(position))


func _end_pointer(position: Vector2) -> void:
	var action := _swipe.end(position)
	if state == State.PLAYING:
		_apply_swipe_action(action)


func _apply_swipe_action(action: SwipeDetector.Action) -> void:
	match action:
		SwipeDetector.Action.JUMP:
			player.jump()
		SwipeDetector.Action.SLIDE:
			player.slide()


func _on_player_dash() -> void:
	AudioManager.play_sfx(&"dash", 0.05)
	_vibrate(DASH_VIBRATION_MS)


func _vibrate(duration_ms: int) -> void:
	# Em desktop e nos testes headless a chamada não tem efeito.
	Input.vibrate_handheld(duration_ms)


func _on_obstacle_spawned(obstacle: Obstacle) -> void:
	obstacle.player_hit.connect(_on_player_hit)
	_spawned_count += 1
	_maybe_show_tutorial_hint(obstacle)


## Mostra cada dica contextual apenas uma vez (persistido no SaveData).
func _maybe_show_tutorial_hint(obstacle: Obstacle) -> void:
	if state != State.PLAYING:
		return
	if obstacle.type_id == ObstacleTypes.HANGING:
		_try_show_hint(SaveData.HINT_SLIDE, TUTORIAL_TEXT_SLIDE)
	elif _spawned_count == 1:
		_try_show_hint(SaveData.HINT_JUMP, TUTORIAL_TEXT_JUMP)
	if spawner.elapsed >= spawner.OVERTIME_START:
		_try_show_hint(SaveData.HINT_DASH, TUTORIAL_TEXT_DASH)


func _try_show_hint(hint_id: String, text: String) -> void:
	if SaveData.has_seen_hint(hint_id):
		return
	hud.show_hint(text, TUTORIAL_HINT_DURATION)
	SaveData.mark_hint_seen(hint_id)


## Verifica obstáculos que acabaram de passar pelo jogador raspando e concede
## o bônus de quase colisão (uma vez por obstáculo).
func _check_near_misses() -> void:
	var player_rect := player.get_hit_rect()
	for child in obstacles_root.get_children():
		if not child is Obstacle:
			continue
		var obstacle := child as Obstacle
		if obstacle.near_miss_checked:
			continue
		var passed := true
		var min_gap := INF
		for rect in obstacle.get_hit_rects():
			if rect.end.x > player_rect.position.x:
				passed = false
				break
			min_gap = minf(min_gap, _vertical_gap(player_rect, rect))
		if not passed:
			continue
		obstacle.near_miss_checked = true
		if min_gap > 0.0 and min_gap <= NEAR_MISS_GAP:
			_register_near_miss()


func _vertical_gap(a: Rect2, b: Rect2) -> float:
	if a.end.y <= b.position.y:
		return b.position.y - a.end.y
	if b.end.y <= a.position.y:
		return a.position.y - b.end.y
	return 0.0


func _register_near_miss() -> void:
	spawner.add_bonus_points(NEAR_MISS_BONUS)
	score = spawner.get_score()
	hud.set_score(score)
	hud.show_bonus("+%d QUASE!" % NEAR_MISS_BONUS)
	AudioManager.play_sfx(&"near_miss", 0.06)


func _on_player_hit() -> void:
	if state != State.PLAYING:
		return
	score = spawner.get_score()
	state = State.GAME_OVER
	_reset_pointer()

	spawner.stop()
	background.scroll_speed = 0.0
	player.freeze()
	AudioManager.stop_music()
	AudioManager.play_sfx(&"hit")
	_vibrate(HIT_VIBRATION_MS)
	shake_camera.shake(HIT_SHAKE_STRENGTH, HIT_SHAKE_DURATION)
	_flash_impact()

	var is_new_record := SaveData.submit_score(score)
	hud.set_score(score)
	hud.set_high_score(SaveData.high_score)
	game_over.show_result(score, SaveData.high_score, is_new_record)
	if is_new_record:
		get_tree().create_timer(NEW_RECORD_SFX_DELAY).timeout.connect(
			func() -> void: AudioManager.play_sfx(&"new_record")
		)


func _flash_impact() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	impact_flash.color = IMPACT_FLASH_COLOR
	_flash_tween = create_tween()
	_flash_tween.tween_property(impact_flash, "color:a", 0.0, IMPACT_FLASH_DURATION)


## Pausa a partida (botão do HUD, tecla Esc/P ou perda de foco).
func pause() -> void:
	if state != State.PLAYING or _leaving:
		return
	state = State.PAUSED
	_reset_pointer()
	get_tree().paused = true
	hud.hide_bonus()
	pause_menu.open()


## Retoma a partida pausada.
func resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	get_tree().paused = false
	pause_menu.close()
	_reset_pointer()


func _on_restart_requested() -> void:
	if _leaving or SceneTransition.is_transitioning():
		return
	_leaving = true
	_unpause_tree()
	SceneTransition.reload_scene()


func _on_menu_requested() -> void:
	if _leaving or SceneTransition.is_transitioning():
		return
	_leaving = true
	_unpause_tree()
	SceneTransition.change_scene(GameConfig.SCENE_MAIN_MENU)


func _on_transition_failed() -> void:
	_leaving = false
	if state == State.PAUSED:
		resume()


func _unpause_tree() -> void:
	if get_tree().paused:
		get_tree().paused = false


func _reset_pointer() -> void:
	_swipe.cancel()


func _notification(what: int) -> void:
	# Se o app perder o foco com o dedo na tela, o evento de soltar pode nunca
	# chegar; limpar o estado evita que os controles fiquem travados. Durante
	# a partida, perder o foco também pausa o jogo automaticamente.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		_reset_pointer()
		if state == State.PLAYING:
			pause()


func _on_viewport_resized() -> void:
	_update_layout()


func _update_layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	_ground_y = GameConfig.ground_y_for(view_size.y)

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
	return GameConfig.player_x_for(view_width)


func _exit_tree() -> void:
	# Garante que a árvore não fique pausada se a cena for descarregada em pausa.
	if state == State.PAUSED and get_tree() != null:
		get_tree().paused = false
