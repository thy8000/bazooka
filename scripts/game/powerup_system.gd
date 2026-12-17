class_name PowerUpSystem
extends Node2D
## Controla os power-ups temporários e seus efeitos de gameplay: escudo
## (estado em `Player.has_shield`), bazooka (foguetes que destroem obstáculos)
## e ímã (atrai moedas). Emite sinais para o `Game` aplicar HUD/áudio/tremor,
## mantendo a coordenação de cena fora deste sistema.

signal activated(kind: PowerUp.Kind)
signal projectile_fired
signal obstacle_exploded(obstacle: Obstacle)

const BAZOOKA_DURATION := 6.0
const BAZOOKA_FIRE_INTERVAL := 0.7
const PROJECTILE_SPEED := 1500.0
const PROJECTILE_SIZE := Vector2(48.0, 48.0)
const PROJECTILE_OFFSET := Vector2(34.0, -35.0)
const PROJECTILE_DESPAWN_MARGIN := 200.0
const EXPLOSION_BONUS := 15
const MAGNET_DURATION := 8.0
const MAGNET_RADIUS := 260.0
const MAGNET_PULL_SPEED := 900.0

var player: Player
var obstacles_root: Node2D
var magnet_time_left: float = 0.0
var bazooka_time_left: float = 0.0

var _fire_timer: float = 0.0
var _projectiles: Array[Projectile] = []


func setup(target_player: Player, target_obstacles_root: Node2D) -> void:
	player = target_player
	obstacles_root = target_obstacles_root


## Aplica o efeito do power-up coletado e avisa ouvintes (HUD/áudio/vibração).
func collect(kind: PowerUp.Kind) -> void:
	match kind:
		PowerUp.Kind.SHIELD:
			if player != null:
				player.has_shield = true
		PowerUp.Kind.BAZOOKA:
			bazooka_time_left = BAZOOKA_DURATION
			_fire_timer = 0.0
		PowerUp.Kind.MAGNET:
			magnet_time_left = MAGNET_DURATION
	activated.emit(kind)


## Atualiza timers, ímã de moedas e foguetes (chamado pelo Game por tick).
func update(delta: float) -> void:
	if magnet_time_left > 0.0:
		magnet_time_left = maxf(magnet_time_left - delta, 0.0)
		apply_magnet(delta)
	if bazooka_time_left > 0.0:
		bazooka_time_left = maxf(bazooka_time_left - delta, 0.0)
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = BAZOOKA_FIRE_INTERVAL
			_spawn_projectile()
	_update_projectiles(delta)


## Puxa moedas dentro do raio do ímã na direção do corpo do jogador.
func apply_magnet(delta: float) -> void:
	if player == null or obstacles_root == null:
		return
	var target := player.get_center_position()
	for child in obstacles_root.get_children():
		if child is Coin and not child.taken:
			if child.position.distance_to(target) <= MAGNET_RADIUS:
				child.position = child.position.move_toward(target, MAGNET_PULL_SPEED * delta)


func _spawn_projectile() -> void:
	if player == null:
		return
	var projectile := Projectile.new()
	projectile.position = player.position + PROJECTILE_OFFSET
	add_child(projectile)
	_projectiles.append(projectile)
	projectile_fired.emit()


func _update_projectiles(delta: float) -> void:
	if obstacles_root == null:
		return
	var despawn_x := get_viewport().get_visible_rect().size.x + PROJECTILE_DESPAWN_MARGIN
	for i in range(_projectiles.size() - 1, -1, -1):
		var projectile := _projectiles[i]
		if not is_instance_valid(projectile):
			_projectiles.remove_at(i)
			continue
		projectile.position.x += PROJECTILE_SPEED * delta
		var proj_rect := Rect2(projectile.position - PROJECTILE_SIZE / 2.0, PROJECTILE_SIZE)
		var exploded := false
		for child in obstacles_root.get_children():
			if not child is Obstacle:
				continue
			for rect in child.get_hit_rects():
				if rect.intersects(proj_rect):
					_destroy_obstacle(child)
					exploded = true
					break
			if exploded:
				break
		if exploded or projectile.position.x > despawn_x:
			projectile.queue_free()
			_projectiles.remove_at(i)


func _destroy_obstacle(obstacle: Obstacle) -> void:
	obstacle.queue_free()
	obstacle_exploded.emit(obstacle)


## Quantidade de foguetes ativos (leitura para testes/observabilidade).
func get_projectile_count() -> int:
	return _projectiles.size()


## Remove foguetes/timers (fim de partida).
func reset() -> void:
	magnet_time_left = 0.0
	bazooka_time_left = 0.0
	_fire_timer = 0.0
	for projectile in _projectiles:
		if is_instance_valid(projectile):
			projectile.queue_free()
	_projectiles.clear()
