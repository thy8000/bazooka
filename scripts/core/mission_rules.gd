class_name MissionRules
extends RefCounted
## Regras puras das missões diárias: catálogo, sorteio determinístico por data
## e definições. Sem sistema de arquivos nem relógio embutido — o dia é
## sempre recebido como parâmetro, então os testes podem injetá-lo.

const DAILY_COUNT := 3
## Missões diárias possíveis. `metric` é a chave do progresso acumulado
## (restrição atual: cada missão usa uma métrica única; se duas missões
## passarem a compartilhar métrica, indexar o progresso por ID da missão).
const DEFINITIONS := [
	{"id": "distance_2000", "description": "Corra 2000 m", "metric": "distance_m", "target": 2000, "reward": 150},
	{"id": "cleared_25", "description": "Ultrapasse 25 obstáculos", "metric": "cleared", "target": 25, "reward": 100},
	{"id": "coins_50", "description": "Colete 50 moedas", "metric": "coins", "target": 50, "reward": 120},
	{"id": "near_5", "description": "Faça 5 pulos no limite ou quase", "metric": "near", "target": 5, "reward": 150},
]


static func mission_def(mission_id: String) -> Dictionary:
	for def in DEFINITIONS:
		if String(def.id) == mission_id:
			return def
	return {}


static func has_def(mission_id: String) -> bool:
	return not mission_def(mission_id).is_empty()


## IDs das missões sorteadas para um dia ("AAAA-MM-DD"), de forma determinística.
static func daily_ids(day: String) -> Array[String]:
	var ids: Array[String] = []
	for def in DEFINITIONS:
		ids.append(String(def.id))
	var rng := RandomNumberGenerator.new()
	rng.seed = day.hash()
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var word := ids[i]
		ids[i] = ids[j]
		ids[j] = word
	var picked: Array[String] = []
	for i in mini(DAILY_COUNT, ids.size()):
		picked.append(ids[i])
	return picked


## Definições completas das missões sorteadas para o dia.
static func daily_missions(day: String) -> Array:
	var result: Array = []
	for mission_id in daily_ids(day):
		result.append(mission_def(mission_id))
	return result
