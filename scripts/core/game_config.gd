class_name GameConfig
extends RefCounted
## Constantes compartilhadas de layout, cenas e identidade visual.

const VIEW_WIDTH := 1280.0
const VIEW_HEIGHT := 720.0

## Distância, em pixels lógicos, entre o chão e a borda inferior da tela.
const GROUND_BOTTOM_MARGIN := 118.0

## Regra única de posicionamento horizontal do personagem (jogo e menu).
const PLAYER_X_RATIO := 0.16
const PLAYER_X_MIN := 150.0
const PLAYER_X_MAX := 260.0

## Caminhos das cenas principais, para evitar strings duplicadas nos scripts.
const SCENE_MAIN_MENU := "res://scenes/main_menu.tscn"
const SCENE_GAME := "res://scenes/game.tscn"

## Posição X (px) em que obstáculos e coletáveis saem da tela e são liberados.
const DESPAWN_X := -520.0

## Cor do céu (também usada para preencher telas mais altas que 16:9).
const SKY_COLOR := Color(0.717647, 0.905882, 0.901961, 1.0)


## Linha do chão para uma altura de viewport.
static func ground_y_for(view_height: float) -> float:
	return view_height - GROUND_BOTTOM_MARGIN


## Posição X do jogador para uma largura de viewport.
static func player_x_for(view_width: float) -> float:
	return clampf(view_width * PLAYER_X_RATIO, PLAYER_X_MIN, PLAYER_X_MAX)


## Formata uma pontuação para exibição (seis dígitos, ex.: "000350").
## Fonte única usada por HUD, menu e Game Over.
static func format_score(value: int) -> String:
	return "%06d" % maxi(value, 0)
