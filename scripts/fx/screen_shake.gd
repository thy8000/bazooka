class_name ScreenShake
extends Camera2D
## Câmera fixa usada apenas para o tremor de tela (screen shake).
##
## Fica ancorada no canto superior esquerdo (mesma origem do jogo, sem
## Camera2D ele deslocaria a visão), então o único efeito é o `offset`
## aleatório que decai com o tempo quando `shake()` é chamado.

var _time_left: float = 0.0
var _duration: float = 0.0
var _strength: float = 0.0


func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	position = Vector2.ZERO
	offset = Vector2.ZERO
	enabled = true


## Inicia (ou reforça) um tremor com intensidade em pixels e duração em segundos.
func shake(strength: float, duration: float) -> void:
	if strength <= 0.0 or duration <= 0.0:
		return
	_strength = maxf(strength, _current_strength())
	_duration = maxf(duration, _time_left)
	_time_left = _duration


func is_shaking() -> bool:
	return _time_left > 0.0


func _current_strength() -> float:
	if _duration <= 0.0:
		return 0.0
	return _strength * (_time_left / _duration)


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		return
	_time_left = maxf(_time_left - delta, 0.0)
	var ratio := _time_left / _duration if _duration > 0.0 else 0.0
	offset = Vector2(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	) * _strength * ratio
	if _time_left <= 0.0:
		offset = Vector2.ZERO
