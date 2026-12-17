extends Node2D
## Cena principal de gameplay: coordenadora da partida. Delega regras puras
## para `PassBonus`, `TutorialCoach` e `RunResultFlow`, power-ups/foguetes para
## `PowerUpSystem` e entrada para `SwipeDetector`/`InputBindings`.

enum State { PLAYING, GAME_OVER, PAUSED }

## Constante mantida como fachada para bônus de explosão (regra no sistema).
const EXPLOSION_BONUS := PowerUpSystem.EXPLOSION_BONUS
## Frames de invulnerabilidade após o escudo absorver um golpe (~0,75 s).
const SHIELD_INVULN_FRAMES := 45
## Feedback de colisão, escudo e explosão.
const HIT_SHAKE_STRENGTH := 14.0
const HIT_SHAKE_DURATION := 0.35
const SHIELD_SHAKE_STRENGTH := 5.0
const SHIELD_SHAKE_DURATION := 0.15
const EXPLOSION_SHAKE_STRENGTH := 7.0
const EXPLOSION_SHAKE_DURATION := 0.2
const IMPACT_FLASH_COLOR := Color(1.0, 0.86, 0.7, 0.55)
const IMPACT_FLASH_DURATION := 0.28
## Vibração no Android (ms).
const DASH_VIBRATION_MS := 18
const HIT_VIBRATION_MS := 120
const POWERUP_VIBRATION_MS := 30
const SHIELD_ABSORB_VIBRATION_MS := 50
const EXPLOSION_VIBRATION_MS := 40
## Texto/duração das dicas e atraso do som de novo recorde.
const TUTORIAL_HINT_DURATION := TutorialCoach.HINT_DURATION
const NEW_RECORD_SFX_DELAY := 0.3
const SHIELD_ACTIVATED_LABEL := "ESCUDO ATIVADO!"
const SHIELD_ABSORBED_LABEL := "ESCUDO ABSORVEU!"
const BAZOOKA_LABEL := "BAZOOKA!"
const MAGNET_LABEL := "ÍMÃ!"
const EXPLOSION_LABEL := "BOOM!"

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
## Contadores da corrida atual (creditados no Game Over via `RunResultFlow`).
var run_coins: int = 0
var cleared_count: int = 0
var near_count: int = 0
## Sistema de power-ups/foguetes/ímã (criado em `_ready`).
var powerups: PowerUpSystem

var _ground_y: float = GameConfig.ground_y_for(GameConfig.VIEW_HEIGHT)
var _swipe := SwipeDetector.new()
var _leaving: bool = false
var _spawned_count: int = 0
var _flash_tween: Tween
var _invuln_frames_left: int = 0


func _ready() -> void:
	get_tree().paused = false
	background.scroll_speed = 0.0
	game_over.hide()
	pause_menu.hide()
	impact_flash.visible = false
	impact_flash.color = Color(IMPACT_FLASH_COLOR.r, IMPACT_FLASH_COLOR.g, IMPACT_FLASH_COLOR.b, 0.0)
	game_over.restart_requested.connect(_on_restart_requested)
	game_over.menu_requested.connect(_on_menu_requested)
	pause_menu.resume_requested.connect(resume)
	pause_menu.restart_requested.connect(_on_restart_requested)
	pause_menu.menu_requested.connect(_on_menu_requested)
	hud.pause_requested.connect(pause)
	spawner.obstacle_spawned.connect(_on_obstacle_spawned)
	spawner.coin_spawned.connect(_on_coin_spawned)
	spawner.powerup_spawned.connect(_on_powerup_spawned)
	player.apply_skin(SkinCatalog.skin_color(SaveData.get_equipped_skin()))
	get_viewport().size_changed.connect(_on_viewport_resized)
	SceneTransition.transition_failed.connect(_on_transition_failed)
	_connect_player_feedback()
	_setup_powerups()

	_update_layout()
	hud.set_score(0)
	hud.set_high_score(SaveData.high_score)
	hud.set_coins(0)
	spawner.start(obstacles_root, _ground_y, _view_width())
	background.scroll_speed = spawner.current_speed
	AudioManager.play_music(&"run")


func _setup_powerups() -> void:
	powerups = PowerUpSystem.new()
	powerups.name = "PowerUps"
	add_child(powerups)
	powerups.setup(player, obstacles_root)
	powerups.activated.connect(_on_powerup_activated)
	powerups.projectile_fired.connect(_on_projectile_fired)
	powerups.obstacle_exploded.connect(_on_obstacle_exploded)


func _connect_player_feedback() -> void:
	player.jumped.connect(func() -> void: AudioManager.play_sfx(&"jump", 0.05))
	player.landed.connect(func() -> void: AudioManager.play_sfx(&"land", 0.06))
	player.slide_started.connect(func() -> void: AudioManager.play_sfx(&"slide", 0.05))
	player.dash_started.connect(_on_player_dash)


func _physics_process(delta: float) -> void:
	if _invuln_frames_left > 0:
		_invuln_frames_left -= 1
	if state != State.PLAYING:
		return
	_check_obstacle_passes()
	if state != State.PLAYING:
		# A colisão pode ter encerrado a partida neste mesmo frame: não pode
		# continuar e reescrever o cenário (scroll_speed) que o Game Over zerou.
		return
	powerups.update(delta)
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
			if InputBindings.is_jump_key(keycode):
				player.jump()
			elif InputBindings.is_slide_key(keycode):
				player.slide()
			elif InputBindings.is_pause_key(keycode):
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
	if not SaveData.vibration_enabled:
		return
	# Em desktop e nos testes headless a chamada não tem efeito.
	Input.vibrate_handheld(duration_ms)


func _on_obstacle_spawned(obstacle: Obstacle) -> void:
	obstacle.player_hit.connect(_on_player_hit.bind(obstacle))
	_spawned_count += 1
	_maybe_show_tutorial_hint(obstacle)


## Mostra cada dica contextual apenas uma vez (persistida no SaveData).
func _maybe_show_tutorial_hint(obstacle: Obstacle) -> void:
	if state != State.PLAYING:
		return
	var hints := TutorialCoach.hints_for(obstacle.type_id, _spawned_count, spawner.is_overtime())
	for hint in hints:
		_try_show_hint(String(hint["id"]), String(hint["text"]))


func _try_show_hint(hint_id: String, text: String) -> void:
	if SaveData.has_seen_hint(hint_id):
		return
	hud.show_hint(text, TUTORIAL_HINT_DURATION)
	SaveData.mark_hint_seen(hint_id)


## Acompanha a passagem de cada obstáculo pelo jogador e pontua uma única vez
## quando ele termina de passar. A folga considerada é a MENOR durante toda a
## sobreposição horizontal; o cálculo puro do bônus vive em `PassBonus` e aqui
## só aplicamos os efeitos (pontos, HUD, som). O retângulo varrido cobre o
## tunneling em velocidades extremas.
func _check_obstacle_passes() -> void:
	var player_rect := player.get_hit_rect()
	for child in obstacles_root.get_children():
		if not child is Obstacle:
			continue
		var obstacle := child as Obstacle
		if obstacle.is_pass_checked():
			continue
		# Obstáculo ainda à direita do jogador não pode colidir nem pontuar.
		if obstacle.position.x - Obstacle.MAX_HALF_WIDTH > player_rect.end.x:
			continue
		var hit_rects := obstacle.get_hit_rects()
		if hit_rects.is_empty():
			continue
		for swept_rect in obstacle.get_swept_hit_rects():
			if swept_rect.intersects(player_rect):
				obstacle.try_hit()
				break
		if state != State.PLAYING:
			# A colisão encerrou a partida neste frame: não avalia bônus restantes.
			return
		if not is_instance_valid(obstacle) or obstacle.is_queued_for_deletion():
			# O escudo absorveu o golpe e destruiu o obstáculo.
			continue
		var overlapping := false
		var gap_while_overlapping := INF
		var fully_passed := true
		for rect in hit_rects:
			if rect.end.x > player_rect.position.x:
				fully_passed = false
			if rect.end.x > player_rect.position.x and rect.position.x < player_rect.end.x:
				overlapping = true
				gap_while_overlapping = minf(gap_while_overlapping, PassBonus.vertical_gap(player_rect, rect))
		if overlapping:
			obstacle.record_pass_gap(gap_while_overlapping)
			continue
		if not fully_passed:
			continue
		var clearance := obstacle.consume_pass()
		if is_inf(clearance):
			# Fallback quando a sobreposição não foi amostrada (ex.: teste ou
			# passo grande demais): usa a folga no instante em que passou.
			clearance = _current_pass_gap(player_rect, hit_rects)
		if clearance > 0.0 and not is_inf(clearance):
			cleared_count += 1
		var result := PassBonus.evaluate(clearance, obstacle.type_id == ObstacleTypes.HANGING)
		if result.play_sound:
			near_count += 1
		if result.points > 0:
			_register_bonus(result.points, result.label, result.play_sound)


func _current_pass_gap(player_rect: Rect2, hit_rects: Array[Rect2]) -> float:
	var min_gap := INF
	for rect in hit_rects:
		min_gap = minf(min_gap, PassBonus.vertical_gap(player_rect, rect))
	return min_gap


func _register_bonus(points: int, label: String, play_near_miss_sound: bool) -> void:
	spawner.add_bonus_points(points)
	score = spawner.get_score()
	hud.set_score(score)
	hud.show_bonus("+%d %s" % [points, label])
	if play_near_miss_sound:
		AudioManager.play_sfx(&"near_miss", 0.06)


func _on_coin_spawned(coin: Coin) -> void:
	coin.collected.connect(_on_coin_collected)


func _on_coin_collected() -> void:
	run_coins += 1
	hud.set_coins(run_coins)
	AudioManager.play_sfx(&"coin", 0.05)


func _on_powerup_spawned(powerup: PowerUp) -> void:
	powerup.collected.connect(_on_powerup_collected)


func _on_powerup_collected(kind: PowerUp.Kind) -> void:
	powerups.collect(kind)


func _on_powerup_activated(kind: PowerUp.Kind) -> void:
	match kind:
		PowerUp.Kind.SHIELD:
			hud.show_bonus(SHIELD_ACTIVATED_LABEL)
		PowerUp.Kind.BAZOOKA:
			hud.show_bonus(BAZOOKA_LABEL)
		PowerUp.Kind.MAGNET:
			hud.show_bonus(MAGNET_LABEL)
	AudioManager.play_sfx(&"powerup")
	_vibrate(POWERUP_VIBRATION_MS)


func _on_projectile_fired() -> void:
	AudioManager.play_sfx(&"shoot", 0.05)


func _on_obstacle_exploded(_obstacle: Obstacle) -> void:
	_register_bonus(EXPLOSION_BONUS, EXPLOSION_LABEL, false)
	AudioManager.play_sfx(&"explosion")
	shake_camera.shake(EXPLOSION_SHAKE_STRENGTH, EXPLOSION_SHAKE_DURATION)
	_vibrate(EXPLOSION_VIBRATION_MS)


func _on_player_hit(obstacle: Obstacle = null) -> void:
	if state != State.PLAYING or _invuln_frames_left > 0:
		return
	if player.has_shield:
		_absorb_hit_with_shield(obstacle)
		return
	_finish_run()


## O escudo absorve o golpe: consome o escudo, destrói o obstáculo e abre uma
## curta invulnerabilidade para os vizinhos da onda.
func _absorb_hit_with_shield(obstacle: Obstacle) -> void:
	player.has_shield = false
	_invuln_frames_left = SHIELD_INVULN_FRAMES
	if obstacle != null:
		obstacle.queue_free()
	AudioManager.play_sfx(&"shield")
	shake_camera.shake(SHIELD_SHAKE_STRENGTH, SHIELD_SHAKE_DURATION)
	hud.show_bonus(SHIELD_ABSORBED_LABEL)
	_vibrate(SHIELD_ABSORB_VIBRATION_MS)


## Encerra a corrida: congela mundo, liquida o resultado em um único save
## (`RunResultFlow`) e exibe o Game Over.
func _finish_run() -> void:
	score = spawner.get_score()
	state = State.GAME_OVER
	_swipe.cancel()
	spawner.stop()
	background.scroll_speed = 0.0
	player.freeze()
	powerups.reset()
	AudioManager.stop_music()
	AudioManager.play_sfx(&"hit")
	_vibrate(HIT_VIBRATION_MS)
	shake_camera.shake(HIT_SHAKE_STRENGTH, HIT_SHAKE_DURATION)
	_flash_impact()

	var result := RunResultFlow.finalize(
		SaveData, score, int(spawner.get_distance()), run_coins, cleared_count, near_count
	)
	var high_score := int(result.get("high_score", SaveData.high_score))
	var is_new_record := bool(result.get("is_new_record", false))
	var medal_text := String(result.get("medal", ""))
	hud.set_score(score)
	hud.set_high_score(high_score)
	game_over.show_result(score, high_score, is_new_record, medal_text)
	if is_new_record:
		get_tree().create_timer(NEW_RECORD_SFX_DELAY).timeout.connect(
			func() -> void: AudioManager.play_sfx(&"new_record")
		)


func _flash_impact() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	impact_flash.visible = true
	impact_flash.color = IMPACT_FLASH_COLOR
	_flash_tween = create_tween()
	_flash_tween.tween_property(impact_flash, "color:a", 0.0, IMPACT_FLASH_DURATION)
	_flash_tween.tween_callback(func() -> void: impact_flash.visible = false)


## Pausa a partida (botão do HUD, tecla Esc/P ou perda de foco).
func pause() -> void:
	if state != State.PLAYING or _leaving:
		return
	state = State.PAUSED
	_swipe.cancel()
	get_tree().paused = true
	hud.hide_bonus()
	pause_menu.open()


## Retoma a partida pausada. Chamadas durante a saída (reiniciar/menu) são
## ignoradas: sem esta guarda, Esc/Enter no fade-out retomaria o jogo atrás
## da transição e uma colisão nesse intervalo rodaria sobre a cena descartada.
func resume() -> void:
	if state != State.PAUSED or _leaving or SceneTransition.is_transitioning():
		return
	state = State.PLAYING
	get_tree().paused = false
	pause_menu.close()
	_swipe.cancel()


func _on_restart_requested() -> void:
	if _leaving or SceneTransition.is_transitioning():
		return
	_leaving = true
	pause_menu.close()
	_unpause_tree()
	SceneTransition.reload_scene()


func _on_menu_requested() -> void:
	if _leaving or SceneTransition.is_transitioning():
		return
	_leaving = true
	pause_menu.close()
	_unpause_tree()
	SceneTransition.change_scene(GameConfig.SCENE_MAIN_MENU)


func _on_transition_failed() -> void:
	_leaving = false
	if state == State.PAUSED:
		resume()


func _unpause_tree() -> void:
	if get_tree().paused:
		get_tree().paused = false


func _notification(what: int) -> void:
	# Se o app perder o foco com o dedo na tela, o evento de soltar pode nunca
	# chegar; limpar o estado evita que os controles fiquem travados. Durante
	# a partida, perder o foco também pausa o jogo automaticamente.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		_swipe.cancel()
		if state == State.PLAYING:
			pause()


func _on_viewport_resized() -> void:
	_update_layout()


func _update_layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	var previous_ground_y := _ground_y
	_ground_y = GameConfig.ground_y_for(view_size.y)

	if player != null:
		player.position.x = GameConfig.player_x_for(view_size.x)
		player.set_ground_y(_ground_y)

	if spawner != null:
		spawner.set_layout(_ground_y, view_size.x)

	if obstacles_root != null:
		for child in obstacles_root.get_children():
			if child is Obstacle:
				child.position.y = _ground_y
			elif child is Coin or child is PowerUp:
				# Coletáveis têm altura própria em relação ao chão; acompanham
				# apenas o deslocamento da linha do chão em um resize.
				child.position.y += _ground_y - previous_ground_y


func _view_width() -> float:
	return get_viewport().get_visible_rect().size.x


func _exit_tree() -> void:
	# Garante que a árvore não fique pausada se a cena for descarregada em pausa.
	if state == State.PAUSED and get_tree() != null:
		get_tree().paused = false
