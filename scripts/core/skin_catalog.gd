class_name SkinCatalog
extends RefCounted
## Catálogo de skins do personagem: variações de paleta aplicadas via
## `modulate` no sprite (sem sprites novos do designer por enquanto).
## `SaveData` persiste apenas IDs possuídos/equipados; os dados visuais e
## preços vivem aqui, em fonte única.

const SKIN_CLASSIC := "classico"
const SKIN_GREEN := "verde"
const SKIN_SAND := "areia"
const SKIN_GOLD := "dourado"
## ID antigo (save da Sprint 2 inicial) migrado na leitura para `SKIN_CLASSIC`.
const LEGACY_SKIN_CLASSIC := "classic"

const SKINS := {
	SKIN_CLASSIC: {"name": "Clássico", "price": 0, "color": Color(1.0, 1.0, 1.0)},
	SKIN_GREEN: {"name": "Soldado Verde", "price": 150, "color": Color(0.72, 1.0, 0.78)},
	SKIN_SAND: {"name": "Deserto", "price": 300, "color": Color(1.0, 0.88, 0.66)},
	SKIN_GOLD: {"name": "Dourado", "price": 600, "color": Color(1.0, 0.8, 0.35)},
}

const ALL_SKIN_IDS: Array[String] = [SKIN_CLASSIC, SKIN_GREEN, SKIN_SAND, SKIN_GOLD]


static func has_skin(skin_id: String) -> bool:
	return SKINS.has(skin_id)


## Normaliza IDs legados para o ID canônico atual.
static func normalize_id(skin_id: String) -> String:
	if skin_id == LEGACY_SKIN_CLASSIC:
		return SKIN_CLASSIC
	return skin_id


static func skin_name(skin_id: String) -> String:
	var spec: Dictionary = SKINS.get(skin_id, {})
	return String(spec.get("name", skin_id))


static func skin_price(skin_id: String) -> int:
	var spec: Dictionary = SKINS.get(skin_id, {})
	return int(spec.get("price", 0))


static func skin_color(skin_id: String) -> Color:
	var spec: Dictionary = SKINS.get(skin_id, {})
	var color: Color = spec.get("color", Color.WHITE)
	return color


static func owned_default() -> Array[String]:
	return [SKIN_CLASSIC]


## Verdadeiro se a skin existe, ainda não foi comprada e o saldo cobre o preço.
static func can_buy(skin_id: String, owned: Array[String], coins: int) -> bool:
	if not has_skin(skin_id) or owned.has(skin_id):
		return false
	return coins >= skin_price(skin_id)
