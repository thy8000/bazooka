class_name PauseMenu
extends Control
## Painel de pausa durante a partida (Continuar, Reiniciar, Menu Principal).
##
## Processa com PROCESS_MODE_ALWAYS para responder mesmo com a árvore pausada.

signal resume_requested
signal restart_requested
signal menu_requested

@onready var resume_button: Button = $Center/Panel/Margin/VBox/ResumeButton
@onready var restart_button: Button = $Center/Panel/Margin/VBox/RestartButton
@onready var menu_button: Button = $Center/Panel/Margin/VBox/MenuButton


func _ready() -> void:
	# Garante o modo mesmo se a cena for recriada no editor (o valor também
	# está serializado no .tscn; filhos herdam).
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	AudioManager.bind_button(resume_button)
	AudioManager.bind_button(restart_button)
	AudioManager.bind_button(menu_button)
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	menu_button.pressed.connect(func() -> void: menu_requested.emit())


func open() -> void:
	show()
	resume_button.grab_focus.call_deferred()


func close() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			get_viewport().set_input_as_handled()
			resume_requested.emit()
