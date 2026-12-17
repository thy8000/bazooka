class_name MedalRules
extends RefCounted
## Regras puras das medalhas por pontuação da corrida (pontos ≈ metros).

const MEDALS := [
	{"id": "bronze", "name": "Bronze", "min_score": 500},
	{"id": "silver", "name": "Prata", "min_score": 1500},
	{"id": "gold", "name": "Ouro", "min_score": 3000},
	{"id": "diamond", "name": "Diamante", "min_score": 6000},
]


static func medal_def(medal_id: String) -> Dictionary:
	for def in MEDALS:
		if String(def.id) == medal_id:
			return def
	return {}


static func has_def(medal_id: String) -> bool:
	return not medal_def(medal_id).is_empty()


## Nome da medalha mais alta alcançada por `score` ("" se nenhuma).
static func medal_for_score(score: int) -> String:
	var best := ""
	for def in MEDALS:
		if score >= int(def.min_score):
			best = String(def.name)
	return best


## IDs de todas as medalhas desbloqueadas por `score`.
static func unlocked_ids_for_score(score: int) -> Array[String]:
	var result: Array[String] = []
	for def in MEDALS:
		if score >= int(def.min_score):
			result.append(String(def.id))
	return result
