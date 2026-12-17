class_name StatsRules
extends RefCounted
## Regras puras de estatísticas e pontuação: conversão pixels→metros e
## manutenção do top 5 de corridas. Sem dependência de cena, disco ou autoload.

const PIXELS_PER_METER := 20
const MAX_TOP_SCORES := 5
## Teto de itens lidos de arrays do save antes de descartar o excesso.
const MAX_PARSE_ENTRIES := 256


## Converte distância em pixels para metros (1 m = 20 px, mesma escala dos
## pontos por distância do spawner).
static func px_to_meters(distance_px: int) -> int:
	return maxi(distance_px, 0) / PIXELS_PER_METER


## Insere uma pontuação no top (ordenado decrescente, limitado a `max_entries`).
static func insert_top_score(scores: Array[int], score: int, max_entries: int = MAX_TOP_SCORES) -> void:
	if score <= 0:
		return
	scores.append(score)
	scores.sort_custom(func(a: int, b: int) -> bool: return a > b)
	if scores.size() > max_entries:
		scores.resize(max_entries)
