class_name MetaMenu
extends Control
## Painel de meta-jogo do menu principal (loja, missões, estatísticas e
## configurações), montado inteiro em código sobre a cena do menu.
##
## Todo estado e regra vivem no `SaveData`/catálogos; este painel só exibe,
## consulta o domínio e dispara ações. Sinais: `closed` (para o menu atualizar
## carteira/recorde) e `skin_changed` (para aplicar a paleta no personagem).

signal closed
signal skin_changed(skin_id: String)

const MODE_SHOP := "shop"
const MODE_MISSIONS := "missions"
const MODE_STATS := "stats"
const MODE_SETTINGS := "settings"

const COLOR_PANEL_BG := Color(0.22, 0.145, 0.08, 0.97)
const COLOR_PANEL_BORDER := Color(1.0, 0.82, 0.3, 1.0)
const COLOR_BUTTON_BG := Color(0.29, 0.52, 0.18, 1.0)
const COLOR_BUTTON_HOVER := Color(0.36, 0.63, 0.23, 1.0)
const COLOR_BUTTON_PRESSED := Color(0.2, 0.37, 0.13, 1.0)
const COLOR_BUTTON_BORDER := Color(0.13, 0.25, 0.08, 1.0)

var _title_label: Label
var _content_label: Label
var _actions_box: VBoxContainer
var _mode: String = MODE_SHOP
var _confirm_reset: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	hide()


func open_mode(mode: String) -> void:
	_mode = mode
	_confirm_reset = false
	show()
	_refresh()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.07, 0.04, 0.02, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(640.0, 0.0)
	center.add_child(panel)
	panel.add_theme_stylebox_override("panel", _make_panel_style())

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.add_theme_color_override("font_color", COLOR_PANEL_BORDER)
	_title_label.add_theme_constant_override("outline_size", 10)
	_title_label.add_theme_font_size_override("font_size", 42)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	_content_label = Label.new()
	_content_label.name = "ContentLabel"
	_content_label.add_theme_color_override("font_color", Color(1.0, 0.956, 0.82, 1.0))
	_content_label.add_theme_font_size_override("font_size", 23)
	_content_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_label.custom_minimum_size = Vector2(560.0, 0.0)
	vbox.add_child(_content_label)

	_actions_box = VBoxContainer.new()
	_actions_box.name = "ActionsBox"
	_actions_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_actions_box)

	var close_button := _make_button("FECHAR")
	close_button.pressed.connect(close_panel)
	vbox.add_child(close_button)


func close_panel() -> void:
	_confirm_reset = false
	hide()
	closed.emit()


## Texto atual do painel (leitura para testes/observabilidade).
func get_content_text() -> String:
	return _content_label.text


## Botões de ação atualmente exibidos (leitura para testes/observabilidade).
func get_action_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child in _actions_box.get_children():
		if child is Button:
			buttons.append(child)
	return buttons


func find_action_button(text_part: String) -> Button:
	for button in get_action_buttons():
		if button.text.contains(text_part):
			return button
	return null


func _refresh() -> void:
	for child in _actions_box.get_children():
		_actions_box.remove_child(child)
		child.queue_free()
	match _mode:
		MODE_SHOP:
			_refresh_shop()
		MODE_MISSIONS:
			_refresh_missions()
		MODE_STATS:
			_refresh_stats()
		MODE_SETTINGS:
			_refresh_settings()
		_:
			_refresh_shop()


func _refresh_shop() -> void:
	_title_label.text = "LOJA"
	_content_label.text = "Moedas: %d\n\nEscolha uma skin (comprar já equipa):" % SaveData.wallet_coins
	for skin_id in SkinCatalog.ALL_SKIN_IDS:
		var skin_name := SkinCatalog.skin_name(skin_id)
		var price := SkinCatalog.skin_price(skin_id)
		var status := SaveData.get_skin_shop_status(skin_id)
		match status:
			"equipped":
				_add_action_button("%s — EQUIPADA" % skin_name, true)
			"owned":
				var equip_id := skin_id
				_add_action_button("Equipar %s" % skin_name).pressed.connect(func() -> void:
					if SaveData.equip_skin(equip_id):
						skin_changed.emit(equip_id)
						_refresh()
				)
			"buyable":
				var buy_id := skin_id
				_add_action_button("Comprar %s — %d moedas" % [skin_name, price]).pressed.connect(func() -> void:
					if SaveData.buy_skin(buy_id):
						skin_changed.emit(buy_id)
						_refresh()
				)
			_:
				_add_action_button(
					"Comprar %s — %d moedas (faltam %d)" % [skin_name, price, price - SaveData.wallet_coins],
					true
				)


func _refresh_missions() -> void:
	_title_label.text = "MISSÕES"
	var missions := SaveData.get_daily_missions()
	var lines := ["Moedas: %d" % SaveData.wallet_coins, "", "Missões de hoje:"]
	for def in missions:
		var mission_id := String(def.id)
		var progress := SaveData.mission_progress_value(mission_id)
		var line := "• %s: %d/%d (+%d)" % [
			String(def.description), progress, int(def.target), int(def.reward)
		]
		if SaveData.is_mission_claimed(mission_id):
			line += "  [resgatada]"
		elif SaveData.is_mission_complete(mission_id):
			line += "  [completa!]"
		lines.append(line)
	_content_label.text = "\n".join(lines)
	for def in missions:
		var mission_id := String(def.id)
		if SaveData.is_mission_complete(mission_id) and not SaveData.is_mission_claimed(mission_id):
			var claim_id := mission_id
			_add_action_button(
				"Resgatar: %s (+%d moedas)" % [String(def.description), int(def.reward)]
			).pressed.connect(func() -> void:
				if SaveData.claim_mission(claim_id):
					_refresh()
			)


func _refresh_stats() -> void:
	_title_label.text = "ESTATÍSTICAS"
	var lines := [
		"Partidas: %d" % SaveData.total_runs,
		"Distância total: %d m" % StatsRules.px_to_meters(SaveData.total_distance_px),
		"Moedas ganhas: %d" % SaveData.total_coins_earned,
		"Recorde: %s" % GameConfig.format_score(SaveData.high_score),
		"",
		"Top 5 corridas:",
	]
	if SaveData.top_scores.is_empty():
		lines.append("— nenhuma ainda —")
	else:
		for i in SaveData.top_scores.size():
			lines.append("%d. %s" % [i + 1, GameConfig.format_score(SaveData.top_scores[i])])
	lines.append("")
	var medal_names := SaveData.get_unlocked_medal_names()
	lines.append("Medalhas (%d/%d): %s" % [
		SaveData.unlocked_medals.size(),
		MedalRules.MEDALS.size(),
		", ".join(medal_names) if not medal_names.is_empty() else "—",
	])
	_content_label.text = "\n".join(lines)


func _refresh_settings() -> void:
	_title_label.text = "CONFIGURAÇÕES"
	_content_label.text = "Som, música e vibração valem já nesta sessão.\nIdioma (PT/EN/ES): em breve."
	_add_action_button("Som: %s" % _on_off(SaveData.sfx_enabled)).pressed.connect(func() -> void:
		SaveData.set_sfx_enabled(not SaveData.sfx_enabled)
		_refresh()
	)
	_add_action_button("Música: %s" % _on_off(SaveData.music_enabled)).pressed.connect(func() -> void:
		SaveData.set_music_enabled(not SaveData.music_enabled)
		_refresh()
	)
	_add_action_button("Vibração: %s" % _on_off(SaveData.vibration_enabled)).pressed.connect(func() -> void:
		SaveData.set_vibration_enabled(not SaveData.vibration_enabled)
		_refresh()
	)
	var reset_text := "Confirmar apagar tudo?" if _confirm_reset else "Apagar todo o progresso"
	_add_action_button(reset_text).pressed.connect(func() -> void:
		if not _confirm_reset:
			_confirm_reset = true
			_refresh()
			return
		_confirm_reset = false
		SaveData.reset_all_progress()
		skin_changed.emit(SaveData.get_equipped_skin())
		_refresh()
	)


func _on_off(value: bool) -> String:
	return "Ligado" if value else "Desligado"


func _add_action_button(text: String, disabled: bool = false) -> Button:
	var button := _make_button(text)
	button.disabled = disabled
	_actions_box.add_child(button)
	return button


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 54.0)
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", Color(1.0, 0.956, 0.82, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.9, 0.88, 0.75, 1.0))
	button.add_theme_color_override("font_focus_color", Color(1.0, 1.0, 1.0, 1.0))
	button.add_theme_color_override("font_outline_color", Color(0.17, 0.105, 0.055, 1.0))
	button.add_theme_constant_override("outline_size", 5)
	button.add_theme_stylebox_override("normal", _make_button_style(COLOR_BUTTON_BG, COLOR_BUTTON_BORDER))
	button.add_theme_stylebox_override("hover", _make_button_style(COLOR_BUTTON_HOVER, COLOR_PANEL_BORDER))
	button.add_theme_stylebox_override("pressed", _make_button_style(COLOR_BUTTON_PRESSED, COLOR_BUTTON_BORDER))
	button.add_theme_stylebox_override("focus", _make_button_style(COLOR_BUTTON_HOVER, COLOR_PANEL_BORDER))
	button.add_theme_stylebox_override("disabled", _make_button_style(COLOR_BUTTON_BG.darkened(0.35), COLOR_BUTTON_BORDER))
	AudioManager.bind_button(button)
	return button


func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_PANEL_BG
	style.border_color = COLOR_PANEL_BORDER
	style.set_border_width_all(4)
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 18
	return style


func _make_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	return style
