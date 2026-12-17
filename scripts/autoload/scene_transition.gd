extends CanvasLayer
## Autoload "SceneTransition": faz transições com fade entre cenas.
##
## Cobre a tela com um ColorRect escuro em uma camada acima de toda a UI,
## escurece, troca/reinicia a cena e clareia de volta. Enquanto a transição
## acontece, cliques/toques são bloqueados para evitar trocas duplicadas.
## Falhas avisam por `transition_failed` para a tela de origem liberar o botão.
##
## Registrado em project.godot como "SceneTransition".

signal transition_failed

const FADE_OUT_TIME := 0.22
const FADE_IN_TIME := 0.25
const FADE_COLOR := Color(0.07, 0.04, 0.02, 1.0)

var _fade_rect: ColorRect
var _transitioning: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = Color(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func is_transitioning() -> bool:
	return _transitioning


## Troca para a cena indicada com fade. Ignorado se já houver transição em
## andamento; caminho inválido emite `transition_failed`.
func change_scene(path: String) -> void:
	if _transitioning:
		return
	if not ResourceLoader.exists(path):
		push_error("Cena não encontrada: %s" % path)
		transition_failed.emit()
		return
	_perform_change(path)


## Recarrega a cena atual com fade.
func reload_scene() -> void:
	if _transitioning:
		return
	_perform_reload()


func _perform_change(path: String) -> void:
	_perform_transition(
		get_tree().change_scene_to_file.bind(path),
		"Não foi possível abrir a cena %s" % path
	)


func _perform_reload() -> void:
	_perform_transition(
		get_tree().reload_current_scene,
		"Não foi possível reiniciar a cena"
	)


## Esqueleto comum das transições: escurece, executa a ação, clareia de volta.
## `action.call()` deve retornar um `Error`; a mensagem não depende do caminho
## fazer parte de uma string de formatação.
func _perform_transition(action: Callable, failure_message: String) -> void:
	_transitioning = true
	_fade_rect.visible = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade_out()

	var err := int(action.call())
	if err != OK:
		push_error("%s (erro %d)." % [failure_message, err])
		await _recover_from_failure()
		return
	await _fade_in()


func _fade_out() -> void:
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", 1.0, FADE_OUT_TIME)
	await tween.finished


func _fade_in() -> void:
	await get_tree().process_frame
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", 0.0, FADE_IN_TIME)
	await tween.finished
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	_transitioning = false


func _recover_from_failure() -> void:
	await _fade_in()
	transition_failed.emit()
