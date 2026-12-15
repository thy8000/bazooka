class_name GameConfig
extends RefCounted
## Constantes compartilhadas de layout e identidade visual.

const VIEW_WIDTH := 1280.0
const VIEW_HEIGHT := 720.0

## Distância, em pixels lógicos, entre o chão e a borda inferior da tela.
const GROUND_BOTTOM_MARGIN := 118.0

## Cor do céu (também usada para preencher telas mais altas que 16:9).
const SKY_COLOR := Color(0.717647, 0.905882, 0.901961, 1.0)

# Paleta da interface, inspirada no cenário desértico e no personagem.
const COLOR_CREAM := Color(1.0, 0.956, 0.82, 1.0)
const COLOR_GOLD := Color(1.0, 0.82, 0.3, 1.0)
const COLOR_DARK := Color(0.17, 0.105, 0.055, 1.0)
const COLOR_GREEN := Color(0.29, 0.52, 0.18, 1.0)
const COLOR_GREEN_LIGHT := Color(0.36, 0.63, 0.23, 1.0)
const COLOR_GREEN_DARK := Color(0.19, 0.35, 0.12, 1.0)
