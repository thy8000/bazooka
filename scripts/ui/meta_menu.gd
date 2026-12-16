class_name MetaMenu
extends Control
## Painel de meta-jogo do menu principal (loja, missões, estatísticas e
## configurações), montado inteiro em código sobre a cena do menu.
##
## Todo estado vive no `SaveData`; este painel só exibe e dispara ações.
## Sinais: `closed` (para o menu atualizar a carteira) e `skin_changed`
## (para o menu aplicar a paleta no personagem que corre no fundo).

signal closed
signal skin_changed(skin_id: String)

const MODE_SHOP := "shop"
const MODE_MISSIONS := "missions"
const MODE_STATS := "stats"
const MODE_SETTINGS := "settings"

var _title_label: Label
var _content_label: Label
var _actions_box: VBoxContainer
var _mode: String = MODE_SHOP


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	hide()


func open_mode(mode: String) -> void:
	_mode = mode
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
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.22, 0.145, 0.08, 0.97)
	panel_style.border_color = Color(1.0, 0.82, 0.3, 1.0)
	panel_style.set_border_width_all(4)
	panel_style.set_corner_radius_all(22)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	panel_style.shadow_size = 18
	panel.add_theme_stylebox_override("panel", panel_style)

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
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3, 1.0))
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
	hide()
	closed.emit()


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
		if skin_id == SaveData.get_equipped_skin():
			_add_action_button("%s — EQUIPADA" % skin_name, true)
		elif SaveData.has_skin(skin_id):
			var equip_id := skin_id
			_add_action_button("Equipar %s" % skin_name).pressed.connect(func() -> void:
				if SaveData.equip_skin(equip_id):
					skin_changed.emit(equip_id)
					_refresh()
			)
		elif SaveData.wallet_coins >= price:
			var buy_id := skin_id
			_add_action_button("Comprar %s — %d moedas" % [skin_name, price]).pressed.connect(func() -> void:
				if SaveData.buy_skin(buy_id):
					skin_changed.emit(buy_id)
					_refresh()
			)
		else:
			_add_action_button(
				"Comprar %s — %d moedas (faltam %d)" % [skin_name, price, price - SaveData.wallet_coins],
				true
			)


func _refresh_missions() -> void:
	_title_label.text = "MISSÕES"
	var lines := ["Moedas: %d" % SaveData.wallet_coins, "", "Missões de hoje:"]
	for def in SaveData.get_daily_missions():
		var mission_id := String(def.id)
		var progress := SaveData.mission_progress_value(mission_id)
		var target := int(def.target)
		var reward := int(def.reward)
		var line := "• %s: %d/%d (+%d)" % [String(def.description), progress, target, reward]
		if SaveData.is_mission_claimed(mission_id):
			line += "  [resgatada]"
		elif SaveData.is_mission_complete(mission_id):
			line += "  [completa!]"
		lines.append(line)
	_content_label.text = "\n".join(lines)
	for def in SaveData.get_daily_missions():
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
		"Distância total: %d m" % (SaveData.total_distance_px / 20),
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
	var medal_names: Array[String] = []
	for medal_id in SaveData.unlocked_medals:
		for def in SaveData.MEDALS:
			if String(def.id) == medal_id:
				medal_names.append(String(def.name))
	lines.append("Medalhas (%d/4): %s" % [
		SaveData.unlocked_medals.size(),
		", ".join(medal_names) if not medal_names.is_empty() else "—",
	])
	_content_label.text = "\n".join(lines)


func _refresh_settings() -> void:
	_title_label.text = "CONFIGURAÇÕES"
	_content_label.text = "Som, música e vibração valem já nesta sessão.\nIdioma (PT/EN/ES): em breve."
	_add_action_button("Som: %s" % _on_off(SaveData.sfx_enabled)).pressed.connect(func() -> void:
		SaveData.set_sfx_enabled(not SaveData.sfx_enabled)
		AudioManager.set_sfx_enabled(SaveData.sfx_enabled)
		_refresh()
	)
	_add_action_button("Música: %s" % _on_off(SaveData.music_enabled)).pressed.connect(func() -> void:
		SaveData.set_music_enabled(not SaveData.music_enabled)
		AudioManager.set_music_enabled(SaveData.music_enabled)
		_refresh()
	)
	_add_action_button("Vibração: %s" % _on_off(SaveData.vibration_enabled)).pressed.connect(func() -> void:
		SaveData.set_vibration_enabled(not SaveData.vibration_enabled)
		_refresh()
	)
	_add_action_button("Apagar todo o progresso").pressed.connect(func() -> void:
		SaveData.reset_all_progress()
		AudioManager.set_sfx_enabled(SaveData.sfx_enabled)
		AudioManager.set_music_enabled(SaveData.music_enabled)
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
	AudioManager.bind_button(button)
	return button
