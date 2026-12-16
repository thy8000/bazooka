class_name SkinCatalog
extends RefCounted
## Catálogo de skins do personagem: variações de paleta aplicadas via
## `modulate` no sprite (sem sprites novos do designer por enquanto).
## `SaveData` persiste apenas IDs possuidos/equipados; os dados visuais e
## preços vivem aqui, em fonte única.

const SKIN_CLASSIC := "classic"
const SKIN_GREEN := "verde"
const SKIN_SAND := "areia"
const SKIN_GOLD := "dourado"

const SKINS := {
	SKIN_CLASSIC: {"name": "Clássico", "price": 0, "color": Color(1.0, 1.0, 1.0)},
	SKIN_GREEN: {"name": "Soldado Verde", "price": 150, "color": Color(0.72, 1.0, 0.78)},
	SKIN_SAND: {"name": "Deserto", "price": 300, "color": Color(1.0, 0.88, 0.66)},
	SKIN_GOLD: {"name": "Dourado", "price": 600, "color": Color(1.0, 0.8, 0.35)},
}

const ALL_SKIN_IDS: Array[String] = [SKIN_CLASSIC, SKIN_GREEN, SKIN_SAND, SKIN_GOLD]


static func has_skin(skin_id: String) -> bool:
	return SKINS.has(skin_id)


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
