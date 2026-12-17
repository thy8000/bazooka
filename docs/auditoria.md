# Auditoria técnica — segurança, performance e estabilidade

> **Snapshot histórico (15/12/2026):** números de testes, achados e recomendações referem-se ao estado do projeto nessa data e não refletem as sprints/correções posteriores.

**Data:** 15/12/2026  
**Branch:** `dev-auditoria` (criada a partir de `dev` em `ace377d`)  
**Escopo:** projeto Bazooka completo (Godot 4.8, GDScript, endless runner 2D offline para mobile).

## 1. Resumo executivo

O projeto é um jogo **single-player offline**: não possui backend, banco de dados, rede, autenticação, multiplayer nem dependências externas além da engine Godot. Por isso, várias categorias do checklist (SQL Injection, autenticação, comunicação cliente-servidor, sessões, replay, etc.) **não se aplicam** e foram verificadas apenas para confirmar a ausência desses componentes.

Foram encontrados **13 pontos de melhoria** (0 críticos, 3 altos, 3 médios, 7 baixos/recomendações). Os problemas confirmados de maior impacto foram corrigidos nesta branch e cobertos por testes:

1. **Save corrompido/editado derrubava a leitura do recorde** com erro de runtime (`int()` em tipo inválido). Corrigido com validação de tipo/limites.
2. **Gravação de save não era atômica** e não tinha limite de sanidade para o recorde. Corrigido com escrita em `.tmp` + rename e limite `999.999.999`.
3. **Dash aéreo sem teto de velocidade**: repetir o swipe para baixo no ar aumentava a velocidade de queda indefinidamente. Corrigido com `MAX_FALL_SPEED = 1500 px/s`.

Melhorias menores de estabilidade e performance também foram aplicadas: preservação da altura do jogador ao redimensionar a tela, reset do estado de toque ao perder foco, guardas de transição de cena, cache de texto do HUD, atualização da pontuação final no HUD e pausa do processamento dos obstáculos no Game Over.

**Nenhum problema crítico foi comprovado.** A avaliação detalhada de performance em dispositivo físico Android continua pendente (ver seção 9).

## 2. Metodologia e limitações

- Revisão manual de **todos** os scripts, cenas, `project.godot`, `.gitignore`, ferramentas (`tools/`) e documentação.
- Execução da suíte headless existente e de novos testes de regressão/estresse.
- Reprodução controlada do erro de save inválido usando `ConfigFile` com valor do tipo lista.
- Execução headless das cenas `main_menu.tscn` e `game.tscn` por 120 frames cada, sem erros/avisos.
- Varredura textual por segredos/tokens/credenciais no repositório: nenhum encontrado.
- **Ferramentas não utilizadas:** SonarQube, OWASP ZAP, OWASP Dependency-Check, Valgrind e profiler Android — não estão instaladas neste ambiente, não se aplicam a um projeto Godot offline sem backend, ou exigem dispositivo físico/exportação Android. Não foram instaladas ferramentas sem autorização.

## 3. Arquitetura analisada

| Módulo | Arquivos | Responsabilidade |
|--------|----------|------------------|
| Autoload | `scripts/autoload/save_data.gd` | Recorde local em `user://save.cfg`. |
| Núcleo | `scripts/core/game_config.gd` | Constantes de layout e paleta. |
| Jogo | `scripts/game/game.gd`, `obstacle.gd`, `obstacle_spawner.gd` | Fluxo da partida, entrada, colisão, geração procedural. |
| Jogador | `scripts/player/player.gd` | Movimento vertical, pulo, escorregão, dash-cancel. |
| Cenário | `scripts/world/scrolling_background.gd` | 6 camadas com paralaxe. |
| UI | `scripts/ui/main_menu.gd`, `hud.gd`, `game_over.gd` | Menu, HUD e Game Over. |
| Ferramentas | `tools/extract_assets.gd`, `build_animations.gd` | Pipeline de assets (uso de desenvolvimento). |
| Testes | `tests/smoke_test.*`, `tests/stress_test.*` | Testes headless de lógica, integração e carga. |

Dependências: apenas engine Godot 4.8 e recursos locais do projeto. Sem plugins, sem pacotes externos, sem rede.

## 4. Problemas encontrados e correções

### ALTOS

#### A1 — Save com tipo inválido causava erro de runtime ao carregar
- **Arquivo/local:** `scripts/autoload/save_data.gd`, `load_data()` (linhas 24–42; antes fazia `int(config.get_value(...))`).
- **Descrição:** um `save.cfg` editado/corrompido com `high_score` não numérico (ex.: lista `[1, 2]`) disparava `Invalid call. Nonexistent 'int' constructor` na autoload, abortando a leitura.
- **Causa provável:** conversão direta `int(Variant)` sem validar o tipo retornado pelo `ConfigFile`.
- **Impacto:** erro de script na inicialização; falha de carregamento do recorde e comportamento imprevisível em saves manipulados/corrompidos.
- **Gravidade:** ALTO.
- **Solução recomendada/implementada:** validar `typeof(raw)`: aceitar apenas `int` ou `float` finito dentro de `[0, MAX_HIGH_SCORE]`; qualquer outro tipo/valor vira `0` sem erro. Constante `MAX_HIGH_SCORE = 999_999_999`.
- **Validação:** testes com lista, string, booleano, `NAN`, `INF`, negativo, acima do limite, valor gigante e arquivo de texto corrompido — todos resultam em `0` sem erro.

#### A2 — Gravação não atômica do save e ausência de limite de sanidade
- **Arquivo/local:** `scripts/autoload/save_data.gd`, `save_data()` (linhas 48–67) e `submit_score()` (linhas 69–77).
- **Descrição:** `ConfigFile.save()` sobrescrevia `user://save.cfg` diretamente; uma interrupção no meio da escrita podia deixar o arquivo truncado. Também não havia limite superior para pontuação/recorde.
- **Causa provável:** escrita direta no arquivo final e ausência de validação de faixa.
- **Impacto:** risco de perda do recorde local em crash/fechamento durante o salvamento; valores absurdos poderiam poluir a interface.
- **Gravidade:** ALTO (integridade/perda potencial de dado local).
- **Solução implementada:** salvar em `save_path + ".tmp"` e substituir o arquivo final via `DirAccess.rename_absolute`; se o rename falhar, fallback para gravação direta com remoção do temporário. `submit_score()` rejeita negativo e limita a `MAX_HIGH_SCORE`; `save_data()` sanitiza antes de gravar.
- **Validação:** testes de salvar → recarregar → sobrescrever → recarregar; verificação de que `.tmp` não permanece; rejeição de pontuação negativa e limite da pontuação máxima. No Windows o rename com sobrescrita foi validado pelos testes.

#### A3 — Velocidade de queda sem teto com dash aéreo repetido
- **Arquivo/local:** `scripts/player/player.gd`, `slide()` (linhas 83–93) e `_physics_process()` (linha 111).
- **Descrição:** cada swipe para baixo no ar somava `+900` à velocidade vertical sem limite máximo. Repetições rápidas podiam levar a velocidade a milhares de px/s.
- **Causa provável:** ausência de clamp em `velocity.y` ao cancelar o pulo/queda.
- **Impacto:** possível exploit para atravessar hitboxes (tunneling) em passos de física, comportamento errático e quebra da dificuldade pretendida.
- **Gravidade:** ALTO (exploit/estabilidade física).
- **Solução implementada:** `MAX_FALL_SPEED = 1500.0`, aplicado tanto no dash aéreo quanto na integração da gravidade. O limite mantém o dash útil e impede acúmulo infinito.
- **Validação:** teste que chama `slide()` 12 vezes no ar e verifica que `velocity.y <= MAX_FALL_SPEED` e que o pouso ocorre normalmente. O risco específico de tunneling não foi reproduzido visualmente em dispositivo; a causa (velocidade ilimitada) foi eliminada.

### MÉDIOS

#### M1 — Redimensionamento da tela teleportava o jogador para o chão
- **Arquivo/local:** `scripts/game/game.gd`, `_update_layout()` (linhas 190–208) e `scripts/player/player.gd`, `set_ground_y()` (linhas 54–64).
- **Descrição:** ao mudar o tamanho do viewport (janela redimensionada, rotação etc.), a posição Y do jogador era forçada para `_ground_y`, mesmo estando no ar.
- **Causa provável:** atribuição direta de `Vector2(x, _ground_y)` antes de atualizar a linha do chão.
- **Impacto:** alteração indevida de altura/colisão durante um pulo em redimensionamentos.
- **Gravidade:** MÉDIO.
- **Solução implementada:** `set_ground_y()` preserva a altura em relação ao chão quando o jogador está no ar; `_update_layout()` atualiza apenas X e a linha do chão.
- **Validação:** teste de pulo com mudança da linha do chão para 702 px e restauração para 602 px, verificando altura preservada e pouso correto.

#### M2 — Estado de toque podia ficar preso ao perder foco
- **Arquivo/local:** `scripts/game/game.gd`, `_unhandled_input`/`_begin_pointer` e novo `_notification()` (linhas 173–185).
- **Descrição:** se o app perdesse foco com o dedo na tela, o evento de soltura podia não chegar e `_pointer_down` ficava verdadeiro, bloqueando novos toques.
- **Causa provável:** estado de toque sem tratamento de perda de foco/cancelamento.
- **Impacto:** controles travados até o app ser reiniciado ou um toque com o mesmo índice fosse liberado.
- **Gravidade:** MÉDIO.
- **Solução implementada:** `_notification()` escuta `NOTIFICATION_APPLICATION_FOCUS_OUT` / `NOTIFICATION_WM_WINDOW_FOCUS_OUT` e chama `_reset_pointer()`; `_end_pointer()` e `_on_player_hit()` também usam o helper.
- **Validação:** teste de integração que simula toque, envia a notificação de perda de foco e verifica que o estado volta a `NO_POINTER_INDEX`.

#### M3 — Transições de cena sem guarda de reentrância e sem checagem de erro
- **Arquivo/local:** `scripts/game/game.gd` (`_on_restart_requested`, `_on_menu_requested`) e `scripts/ui/main_menu.gd` (`_on_start_pressed`).
- **Descrição:** toques/teclas repetidos podiam chamar `reload_current_scene()`/`change_scene_to_file()` mais de uma vez antes da troca de cena; o retorno de erro era ignorado.
- **Causa provável:** ausência de flag de transição e de tratamento do `Error` retornado.
- **Impacto:** possíveis trocas duplicadas de cena ou falha silenciosa se um arquivo de cena não carregasse.
- **Gravidade:** MÉDIO.
- **Solução implementada:** flags `_leaving` (game) e `_starting` (menu), resetadas em caso de erro, com `push_error` descritivo.
- **Validação:** revisão de código e execução headless das cenas sem erros. Não há teste automatizado específico para clique duplo em troca de cena (recomendação na seção 10).

### BAIXOS

#### B1 — Alocação de string do HUD a cada frame de física
- **Arquivo/local:** `scripts/ui/hud.gd`, `set_score()`/`set_high_score()` (linhas 12–24).
- **Descrição:** `game._physics_process` chamava `hud.set_score(score)` em todo tick, formatando uma nova string mesmo quando o valor não mudava.
- **Causa provável:** falta de cache do último valor exibido.
- **Impacto:** alocações/GC desnecessários (baixo impacto, mas evitável).
- **Gravidade:** BAIXO.
- **Solução implementada:** caches `_shown_score` e `_shown_high_score` evitam reformatar quando o valor é o mesmo.
- **Validação:** testes existentes do HUD continuam passando; a atualização de recorde e pontuação inicial/final foi validada.

#### B2 — Obstáculos continuavam processando após o Game Over
- **Arquivo/local:** `scripts/game/obstacle_spawner.gd`, `stop()` (linhas 128–136).
- **Descrição:** `stop()` zerava `move_speed`, mas cada obstáculo continuava com `_physics_process` ativo.
- **Causa provável:** pausa apenas lógica.
- **Impacto:** processamento residual pequeno por obstáculo durante o Game Over.
- **Gravidade:** BAIXO.
- **Solução implementada:** `child.set_physics_process(false)` em `stop()`.
- **Validação:** novo teste verifica que todos os obstáculos ficam com processamento desligado após `stop()`.

#### B3 — HUD podia ficar com a pontuação final defasada no Game Over
- **Arquivo/local:** `scripts/game/game.gd`, `_on_player_hit()`.
- **Descrição:** a pontuação final era calculada e enviada ao Game Over, mas o HUD só atualizava no `_physics_process` anterior.
- **Causa provável:** falta de chamada `hud.set_score(score)` no encerramento da partida.
- **Impacto:** diferença visual de alguns pontos entre o HUD e o painel de Game Over.
- **Gravidade:** BAIXO.
- **Solução implementada:** `hud.set_score(score)` em `_on_player_hit()`.
- **Validação:** teste de integração verifica que o HUD contém a pontuação final.

#### B4 — Loop do spawner percorre todos os obstáculos por frame
- **Arquivo/local:** `scripts/game/obstacle_spawner.gd`, `_physics_process()` (linhas 142–158).
- **Descrição:** a cada tick o spawner percorre os filhos para atualizar `move_speed`.
- **Causa provável:** design simples para manter todos os obstáculos na velocidade atual.
- **Impacto:** custo O(n) por frame; no teste de estresse o máximo observado foi **7 obstáculos vivos**, portanto custo desprezível no estado atual.
- **Gravidade:** BAIXO (não otimizado; recomendação caso o número de obstáculos cresça).
- **Solução recomendada:** se necessário, mover a atualização de velocidade para um único ponto (ex.: velocidade compartilhada ou atualização apenas quando a velocidade muda).

#### B5 — Alocação de `RectangleShape2D` por obstáculo
- **Arquivo/local:** `scripts/game/obstacle.gd`, `_set_collision_shape()` e `_set_rope_collision()`.
- **Descrição:** cada obstáculo criado instancia suas formas de colisão.
- **Causa provável:** simplicidade de configuração por tipo.
- **Impacto:** alocações pequenas na taxa de geração atual; não foi observado vazamento no teste de estresse.
- **Gravidade:** BAIXO.
- **Solução recomendada:** cachear formas compartilhadas por tipo se a taxa de spawn crescer muito.

#### B6 — Duplicação de layout e constantes de paleta não utilizadas
- **Arquivo/local:** `scripts/game/game.gd` e `scripts/ui/main_menu.gd` (cálculo de X do jogador e linha do chão); `scripts/core/game_config.gd` (cores `COLOR_*` não referenciadas pelas cenas).
- **Descrição:** mesma regra de layout aparece em dois scripts; cores definidas em `GameConfig` são duplicadas nos `.tscn`.
- **Impacto:** manutenção (risco de divergência futura), sem impacto funcional.
- **Gravidade:** BAIXO.
- **Solução recomendada:** centralizar helpers de layout em `GameConfig` e usar as constantes de cor ou removê-las.

#### B7 — Recorde local é editável (limitação inerente ao modo offline)
- **Arquivo/local:** `scripts/autoload/save_data.gd` / `user://save.cfg`.
- **Descrição:** o recorde fica em texto/config local no dispositivo; qualquer jogador pode alterá-lo manualmente.
- **Impacto:** cheat apenas contra o próprio recorde local; não há ranking online nem recompensa econômica.
- **Gravidade:** BAIXO / limitação aceita para single-player offline.
- **Solução recomendada:** a validação de tipo/faixa evita crashes e valores absurdos, mas anti-cheat real só é possível com validação server-authoritative quando existir leaderboard online. Não foi adicionada criptografia/checksum porque não traz segurança real sem segredo no cliente e aumentaria complexidade sem benefício para o escopo atual.

## 5. Segurança

- **Sem rede/backend/banco/autenticação/multiplayer:** SQL Injection, XSS, CSRF, SSRF, replay, sessões, tokens e vazamento entre jogadores não se aplicam.
- **Segredos/credenciais:** nenhuma credencial, token ou chave encontrada no repositório.
- **Dependências:** nenhuma biblioteca externa; risco concentrado na engine Godot (manter atualizada em versões 4.8.x oficiais).
- **Desserialização:** apenas `ConfigFile` local; não executa código arbitrário. A validação de tipo/limites foi adicionada em A1.
- **Path traversal / command injection / SQLi:** não há entrada de caminho/consulta/comando pelo usuário; ferramentas de asset usam caminhos fixos de `res://`.
- **Manipulação de velocidade/vida/cooldowns:** sem estado de rede; a única manipulação de cliente relevante era o dash sem teto (A3), corrigido. O recorde local continua editável por design (B7).

## 6. Performance

- **CPU:** loops de jogo são pequenos. O teste de estresse simulou **10 minutos** (36.000 passos de física) em **~1,37 s** headless (≈2,28 ms por segundo simulado), com máximo de **7 obstáculos vivos** e **398 ondas** geradas. Esse número não representa FPS em dispositivo móvel, mas mostra que a lógica de spawn/movimento é leve.
- **Memória:** obstáculos são liberados por `queue_free()` ao sair da tela (`x < -520`) e no reset; o teste de estresse confirmou **0 obstáculos restantes** após saírem da tela. Não foram encontrados vazamentos de nós nos caminhos testados. HUD teve alocação por frame removida (B1).
- **GPU/renderização:** cenário usa 6 camadas tileáveis em 2 cópias cada (12 `Sprite2D`s + 1 `ColorRect` de céu) na largura de 1280; sem shaders, luzes ou sombras. Overdraw existe apenas onde as camadas se sobrepõem (esperado em paralaxe). Não foi feito profiling de GPU em aparelho físico.
- **FPS/frame time:** não há picos conhecidos no código; recomenda-se medir com o profiler do Godot e monitor de frame time em Android real (ver seção 10).

## 7. Estabilidade

- **Null references/exceções:** caminhos principais tratam texturas ausentes com aviso e cenas exigem a estrutura esperada; não foram encontrados erros nas execuções headless das cenas e testes.
- **Save:** endurecido contra arquivo corrompido, tipos inválidos, valores fora de faixa e falha de escrita (A1/A2).
- **Corrupção de dados:** escrita atômica com `.tmp` + rename reduz risco de truncamento.
- **Concorrência/race conditions/deadlocks:** projeto é single-threaded; não há threads, locks ou rede.
- **Recuperação de erros:** transições de cena agora registram erro se o carregamento falhar; falha ao salvar emite aviso e mantém o save anterior.

## 8. Testes executados e não executados

### Executados

| Teste | Resultado |
|-------|-----------|
| `tests/smoke_test.tscn` (headless) | **182 verificações, 0 falhas** — inclui novos testes de save inválido/atômico, limite do dash, redimensionamento no ar, reset de toque, HUD final e pausa de obstáculos. |
| `tests/stress_test.tscn` (headless) | **8 verificações, 0 falhas** — 10 min simulados, 398 ondas, máximo 7 obstáculos vivos, 1,37 s de processamento headless, 0 obstáculos restantes após saída da tela. |
| Execução headless de `main_menu.tscn` e `game.tscn` (120 frames) | Sem erros ou avisos de script. |
| Reprodução de save inválido (antes da correção) | Confirmado erro de runtime com lista em `high_score`; após correção, coberto por testes. |
| Varredura de segredos no repositório | Nenhum token/senha/chave encontrado. |

Comandos:

```bash
godot --headless --path . res://tests/smoke_test.tscn
godot --headless --path . res://tests/stress_test.tscn
```

### Não executados (limitações)

- SonarQube, OWASP ZAP, OWASP Dependency-Check e Valgrind: não instalados / não aplicáveis ao projeto offline sem backend.
- Profiling real de CPU/GPU/memória e frame time em Android físico (não há dispositivo/exportação Android configurada nesta máquina).
- Testes automatizados de clique duplo nas transições de cena e fuzz testing de eventos de toque/teclado.

## 9. Saúde técnica final

| Área | Avaliação | Evidências |
|------|-----------|-----------|
| **Segurança** | Boa para o escopo offline | Sem rede/segredos/dependências externas; save validado e protegido contra tipos inválidos; limite de sanidade; limitação conhecida: recorde local editável (B7). |
| **Performance** | Boa, com validação em mobile pendente | Lógica leve; 10 min simulados em ~1,37 s headless; máximo 7 obstáculos vivos; sem shaders; micro-otimizações B4/B5 recomendadas apenas se escalar; falta profiling em dispositivo real. |
| **Estabilidade** | Boa | 182 testes de fumaça + 8 de estresse passando; save atômico/validado; tratamento de foco, resize e transições; sem erros nas cenas. |

**Conclusão:** o projeto está em boa saúde técnica para um protótipo/MVP offline em Godot. Nenhum problema crítico foi encontrado. As correções de maior valor (save robusto, limite do dash, estabilidade de input/layout/UI) foram implementadas e validadas. Antes de publicar, recomenda-se profiling em Android real, testes de UI/transições e revisão das recomendações abaixo.

## 10. Recomendações futuras

1. Fazer profiling com o Godot Profiler/Monitor em um aparelho Android real (CPU, GPU, memória, frame time) antes de otimizações adicionais.
2. Adicionar testes automatizados/fuzz para entradas de toque e transições de cena (clique duplo, teclas repetidas, perda de foco).
3. Se surgir leaderboard online, tornar pontuação/recorde **server-authoritative** e validar no servidor; não confiar em dados do cliente.
4. Manter a engine Godot atualizada em versões 4.8.x oficiais e revisar notas de segurança da engine.
5. Se o número de obstáculos simultâneos crescer, aplicar B4 (velocidade compartilhada) e B5 (cache de formas de colisão).
6. Centralizar helpers de layout em `GameConfig` e remover/centralizar cores duplicadas (B6).
7. Considerar pausa automática ao perder foco em jogo (hoje só o estado de toque é limpo) e mapear controles via `InputMap` para facilitar remapeamento.
8. Configurar exportação Android com `export_credentials.cfg` fora do versionamento (já previsto no `.gitignore`) e nunca commitar keystores/senhas.
9. Avaliar ícone em alta resolução/adaptativo e áudio, itens já previstos no roadmap.

## 11. Arquivos modificados nesta auditoria

- `scripts/autoload/save_data.gd`
- `scripts/player/player.gd`
- `scripts/game/game.gd`
- `scripts/game/obstacle_spawner.gd`
- `scripts/ui/hud.gd`
- `scripts/ui/main_menu.gd`
- `tests/smoke_test.gd`
- `tests/stress_test.gd` / `tests/stress_test.tscn` (novos)
- `docs/auditoria.md` (este relatório), `docs/arquitetura.md`, `docs/roadmap.md`, `README.md`
