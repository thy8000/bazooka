class_name RunResultFlow
extends RefCounted
## Ponto único de liquidação do fim de corrida: recorde, estatísticas, moedas,
## missões e medalhas em uma única gravação (via `SaveData.finish_run`).
## Mantido separado de `Game` para evoluir a Sprint 3 (revive/ads/billing)
## sem espalhar regras pela cena.

static func finalize(save_data: Object, score: int, distance_px: int, coins: int, cleared: int, near: int) -> Dictionary:
	return save_data.finish_run(score, distance_px, coins, cleared, near)
