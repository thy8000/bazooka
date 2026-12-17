extends Node2D
## Efeitos visuais do jogador: poeira ao pousar, escorregar e usar o dash,
## além de uma trilha leve de poeira enquanto corre.
##
## Fica como nó filho do Player e escuta os sinais dele, mantendo o controle
## do personagem livre de código de partículas.

const DUST_COLOR := Color(0.88, 0.8, 0.64, 0.78)
const TRAIL_COLOR := Color(0.88, 0.8, 0.64, 0.42)
const TEXTURE_SIZE := 10
const BURST_AMOUNT_STANDARD := 12
const BURST_AMOUNT_DASH := 7

var _player: Player
var _burst_dust: CPUParticles2D
var _run_dust: CPUParticles2D
var _shield_shown: bool = false


func _ready() -> void:
	_player = get_parent() as Player
	if _player == null:
		push_warning("PlayerFx precisa ser filho de um Player.")
		return
	var dust_texture := _make_soft_circle_texture(TEXTURE_SIZE)
	_burst_dust = _create_burst_dust(dust_texture)
	_run_dust = _create_run_dust(dust_texture)
	_player.jumped.connect(_on_jumped)
	_player.landed.connect(_on_landed)
	_player.slide_started.connect(_on_slide_started)
	_player.dash_started.connect(_on_dash_started)


func _process(_delta: float) -> void:
	if _player == null or _run_dust == null:
		return
	var should_emit := (
		_player.controls_enabled
		and _player.is_grounded
		and not _player.is_sliding
	)
	if _run_dust.emitting != should_emit:
		_run_dust.emitting = should_emit
	if _player.has_shield != _shield_shown:
		_shield_shown = _player.has_shield
		queue_redraw()


func _draw() -> void:
	if not _shield_shown or _player == null:
		return
	var center := Vector2(0.0, Player.BODY_CENTER_Y)
	draw_circle(center, 58.0, Color(0.35, 0.75, 1.0, 0.13))
	draw_arc(center, 58.0, 0.0, TAU, 64, Color(0.5, 0.85, 1.0, 0.85), 4.0)


func _create_burst_dust(texture: Texture2D) -> CPUParticles2D:
	var dust := CPUParticles2D.new()
	dust.name = "BurstDust"
	dust.texture = texture
	dust.emitting = false
	dust.one_shot = true
	dust.amount = BURST_AMOUNT_STANDARD
	dust.lifetime = 0.5
	dust.explosiveness = 0.85
	dust.local_coords = false
	dust.position = Vector2(0.0, -4.0)
	dust.direction = Vector2(-0.8, -0.45)
	dust.spread = 35.0
	dust.gravity = Vector2(0.0, 180.0)
	dust.initial_velocity_min = 70.0
	dust.initial_velocity_max = 170.0
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.1
	dust.color = DUST_COLOR
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 5.0
	add_child(dust)
	return dust


func _create_run_dust(texture: Texture2D) -> CPUParticles2D:
	var dust := CPUParticles2D.new()
	dust.name = "RunDust"
	dust.texture = texture
	dust.emitting = false
	dust.amount = 6
	dust.lifetime = 0.38
	dust.local_coords = false
	dust.position = Vector2(-10.0, -2.0)
	dust.direction = Vector2(-1.0, -0.3)
	dust.spread = 18.0
	dust.gravity = Vector2(0.0, 120.0)
	dust.initial_velocity_min = 40.0
	dust.initial_velocity_max = 95.0
	dust.scale_amount_min = 0.35
	dust.scale_amount_max = 0.75
	dust.color = TRAIL_COLOR
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 3.0
	add_child(dust)
	return dust


func _on_jumped() -> void:
	_emit_burst(BURST_AMOUNT_STANDARD)


func _on_landed() -> void:
	_emit_burst(BURST_AMOUNT_STANDARD)


func _on_slide_started() -> void:
	_emit_burst(BURST_AMOUNT_STANDARD)


func _on_dash_started() -> void:
	_emit_burst(BURST_AMOUNT_DASH)


func _emit_burst(amount: int) -> void:
	if _burst_dust == null:
		return
	_burst_dust.amount = amount
	_burst_dust.restart()


func _make_soft_circle_texture(size: int) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := (float(size) - 1.0) / 2.0
	var radius := float(size) / 2.0
	for y in size:
		for x in size:
			var distance := Vector2(x - center, y - center).length()
			var alpha := clampf(1.0 - distance / radius, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha * alpha))
	return ImageTexture.create_from_image(image)
